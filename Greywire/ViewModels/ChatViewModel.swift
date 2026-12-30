import Foundation
import Combine

@MainActor
@Observable
final class ChatViewModel {
    var rooms: [ChatRoom] = []
    var dms: [ChatRoom] = []
    var isLoading = false
    var errorMessage: String?
    var sessionExpired = false

    /// Currently selected section
    var selectedSection: ChatSection = .rooms

    /// Pending DM to open (set by Friends tab)
    var pendingDm: ChatRoom?

    /// Total unread count across all rooms and DMs
    var totalUnreadCount: Int {
        let roomUnread = rooms.compactMap(\.unreadCount).reduce(0, +)
        let dmUnread = dms.compactMap(\.unreadCount).reduce(0, +)
        return roomUnread + dmUnread
    }

    private var socketCancellable: AnyCancellable?
    private var refreshTask: Task<Void, Never>?

    func load() async {
        isLoading = true
        errorMessage = nil

        // Load rooms, DMs, and invites in parallel
        async let roomsResult = APIClient.shared.getChatRooms()
        async let dmsResult = APIClient.shared.getDirectMessages()
        async let invitesResult = APIClient.shared.getRoomInvites()

        let (rr, dr, ir) = await (roomsResult, dmsResult, invitesResult)

        isLoading = false

        // Process rooms
        switch rr {
        case .success(let response):
            rooms = response.rooms
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            errorMessage = message
        }

        // Process DMs
        switch dr {
        case .success(let response):
            dms = response.dms
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            if errorMessage == nil { errorMessage = message }
        }

        // Process invites
        if case .success(let response) = ir {
            invites = response.invites
        }
    }

    /// Start listening for socket events (badge updates)
    func startLive() {
        Task {
            await ChatSocketManager.shared.connect()
        }

        // Listen for badge updates to refresh unread counts
        socketCancellable = ChatSocketManager.shared.$events
            .receive(on: DispatchQueue.main)
            .sink { [weak self] events in
                guard let self, let event = events.last else { return }
                if case .badgeUpdate = event {
                    // Debounce: wait 500ms then reload
                    self.refreshTask?.cancel()
                    self.refreshTask = Task {
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        guard !Task.isCancelled else { return }
                        await self.load()
                    }
                }
            }
    }

    func stopLive() {
        socketCancellable?.cancel()
        socketCancellable = nil
        refreshTask?.cancel()
        refreshTask = nil
    }

    func clearError() {
        errorMessage = nil
    }

    func clearPendingDm() {
        pendingDm = nil
    }

    // MARK: - Room Invites

    var invites: [RoomInvite] = []
    var discoverableRooms: [ChatRoom]?
    var showAddRoom = false
    var canCreateRoom = false
    var busyRoomId: Int?

    func loadInvites() async {
        let result = await APIClient.shared.getRoomInvites()
        if case .success(let response) = result {
            invites = response.invites
        }
    }

    func acceptInvite(_ invite: RoomInvite) async -> ChatRoom? {
        guard busyRoomId == nil else { return nil }
        busyRoomId = invite.roomId

        let result = await APIClient.shared.acceptRoomInvite(roomId: invite.roomId)
        busyRoomId = nil

        switch result {
        case .success:
            invites.removeAll { $0.roomId == invite.roomId }
            // Reload rooms to get the new room
            await load()
            // Return the room that was just accepted
            return rooms.first { $0.id == invite.roomId }
        case .error(_, let unauthorized, _, _):
            if unauthorized { sessionExpired = true }
            return nil
        }
    }

    func declineInvite(_ invite: RoomInvite) async {
        guard busyRoomId == nil else { return }
        busyRoomId = invite.roomId

        let result = await APIClient.shared.declineRoomInvite(roomId: invite.roomId)
        busyRoomId = nil

        if case .success = result {
            invites.removeAll { $0.roomId == invite.roomId }
        } else if case .error(_, let unauthorized, _, _) = result, unauthorized {
            sessionExpired = true
        }
    }

    func toggleAddRoom() {
        showAddRoom.toggle()
        if showAddRoom && discoverableRooms == nil {
            Task { await loadDiscoverable() }
        }
    }

    func loadDiscoverable() async {
        let result = await APIClient.shared.getDiscoverableRooms()
        if case .success(let response) = result {
            discoverableRooms = response.rooms
        } else {
            discoverableRooms = []
        }
    }

    func joinRoom(_ room: ChatRoom) async -> ChatRoom? {
        guard busyRoomId == nil else { return nil }
        busyRoomId = room.id

        let result = await APIClient.shared.joinRoom(roomId: room.id)
        busyRoomId = nil

        switch result {
        case .success:
            discoverableRooms?.removeAll { $0.id == room.id }
            showAddRoom = false
            await load()
            return rooms.first { $0.id == room.id }
        case .error(_, let unauthorized, _, _):
            if unauthorized { sessionExpired = true }
            return nil
        }
    }

    func checkCreateRoomPermission() async {
        let result = await APIClient.shared.canCreateRoom()
        if case .success(let response) = result {
            canCreateRoom = response.can
        }
    }

    // MARK: - Room Management

    var isCreatingRoom = false
    var isDeletingRoom = false
    var currentUserHandle: String?

    func loadCurrentUser() async {
        currentUserHandle = await AuthService.shared.getStoredUsername()
        await checkCreateRoomPermission()
    }

    func isRoomOwner(_ room: ChatRoom) -> Bool {
        guard let handle = currentUserHandle, let ownerHandle = room.ownerHandle else { return false }
        return handle.lowercased() == ownerHandle.lowercased()
    }

    func createRoom(name: String, description: String?) async -> ChatRoom? {
        guard !isCreatingRoom else { return nil }

        isCreatingRoom = true
        errorMessage = nil

        let result = await APIClient.shared.createChatRoom(name: name, description: description)

        isCreatingRoom = false

        switch result {
        case .success(let room):
            rooms.insert(room, at: 0)
            return room
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
            return nil
        }
    }

    func updateRoom(_ room: ChatRoom, name: String, description: String?) async -> ChatRoom? {
        errorMessage = nil

        let result = await APIClient.shared.updateChatRoom(roomId: room.id, name: name, description: description)

        switch result {
        case .success(let updated):
            if let idx = rooms.firstIndex(where: { $0.id == room.id }) {
                rooms[idx] = updated
            }
            return updated
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
            return nil
        }
    }

    func deleteRoom(_ room: ChatRoom) async -> Bool {
        guard !isDeletingRoom else { return false }

        isDeletingRoom = true
        errorMessage = nil

        let result = await APIClient.shared.deleteChatRoom(roomId: room.id)

        isDeletingRoom = false

        switch result {
        case .success:
            rooms.removeAll { $0.id == room.id }
            return true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
            return false
        }
    }
}

// MARK: - Chat Room Detail ViewModel

@MainActor
@Observable
final class ChatRoomViewModel {
    let room: ChatRoom

    var messages: [ChatMessage] = []
    var isLoading = false
    var isSending = false
    var hasMore = true
    var errorMessage: String?
    var sessionExpired = false

    var messageText = ""

    /// Handles currently typing in this room
    var typingUsers: [String] = []

    /// Current user's handle (for determining message ownership)
    var currentUserHandle: String?

    /// Message being edited
    var editingMessage: ChatMessage?
    var editText: String = ""
    var isEditing = false

    /// Message being deleted
    var deletingMessage: ChatMessage?
    var isDeleting = false

    /// Message being reported
    var reportingMessage: ChatMessage?
    var reportReason: String = ""
    var isReporting = false

    // MARK: - Invite People

    var showInviteSheet = false
    var friends: [Friend]?
    var inviteQuery = ""
    var searchResults: [FoundUser] = []
    var invitedIds: Set<Int> = []
    var inviteMessage: String?
    var isSearching = false
    var isInviting = false

    private var searchTask: Task<Void, Never>?

    private var socketCancellable: AnyCancellable?
    private var stateCancellable: AnyCancellable?
    private var typingExpiry: [String: Task<Void, Never>] = [:]
    private var typingStopTask: Task<Void, Never>?
    private var sentTyping = false
    private var isFirstConnect = true

    private let typingPauseMs: UInt64 = 3_000_000_000  // 3 seconds
    private let typingExpiryMs: UInt64 = 6_000_000_000  // 6 seconds

    init(room: ChatRoom) {
        self.room = room
        // Load current user handle
        Task {
            currentUserHandle = await AuthService.shared.getStoredUsername()
        }
    }

    /// Check if the current user owns a message
    func isOwnMessage(_ message: ChatMessage) -> Bool {
        guard let handle = currentUserHandle, let messageHandle = message.handle else { return false }
        return handle.lowercased() == messageHandle.lowercased()
    }

    func loadMessages() async {
        guard !isLoading else { return }

        isLoading = true
        errorMessage = nil

        let result = await APIClient.shared.getChatMessages(roomId: room.id)

        isLoading = false

        switch result {
        case .success(let response):
            messages = response.messages.reversed() // API returns newest first
            hasMore = response.hasMore ?? false
            // Mark as read
            let _ = await APIClient.shared.markChatRoomRead(roomId: room.id)
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func loadMore() async {
        guard !isLoading, hasMore, let oldest = messages.first else { return }

        isLoading = true

        let result = await APIClient.shared.getChatMessages(
            roomId: room.id,
            before: oldest.createdAt
        )

        isLoading = false

        switch result {
        case .success(let response):
            let olderMessages = response.messages.reversed()
            messages.insert(contentsOf: olderMessages, at: 0)
            hasMore = response.hasMore ?? false
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func sendMessage() async {
        let text = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isSending else { return }

        stopTyping()
        isSending = true
        errorMessage = nil

        let result = await APIClient.shared.sendChatMessage(roomId: room.id, message: text)

        isSending = false

        switch result {
        case .success(let newMessage):
            addMessages([newMessage])
            messageText = ""
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func sendMessageWithMedia(data: Data, mimeType: String, filename: String) async {
        guard !isSending else { return }

        stopTyping()
        isSending = true
        errorMessage = nil

        let text = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        let result = await APIClient.shared.sendChatMessageWithMedia(
            roomId: room.id,
            message: text.isEmpty ? nil : text,
            mediaData: data,
            mimeType: mimeType,
            filename: filename
        )

        isSending = false

        switch result {
        case .success(let newMessage):
            addMessages([newMessage])
            messageText = ""
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    // MARK: - Live Updates

    func startLive() {
        let socket = ChatSocketManager.shared

        // Join this room
        socket.joinRoom(room.id)

        // Listen for socket events for this room
        socketCancellable = socket.$events
            .receive(on: DispatchQueue.main)
            .sink { [weak self] events in
                guard let self, let event = events.last else { return }
                self.handleSocketEvent(event)
            }

        // Listen for reconnects to catch up
        stateCancellable = socket.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                guard let self else { return }
                if state == .connected && !self.isFirstConnect {
                    // Reconnected - catch up on missed messages
                    Task { await self.catchUp() }
                }
                self.isFirstConnect = false
            }
    }

    func stopLive() {
        ChatSocketManager.shared.leaveRoom(room.id)
        socketCancellable?.cancel()
        socketCancellable = nil
        stateCancellable?.cancel()
        stateCancellable = nil
        stopTyping()
        typingExpiry.values.forEach { $0.cancel() }
        typingExpiry.removeAll()
    }

    private func handleSocketEvent(_ event: ChatSocketEvent) {
        switch event {
        case .newMessage(let roomId, let message) where roomId == room.id:
            addMessages([message])
            // Clear typing indicator when message arrives
            if let handle = message.handle {
                setTypist(handle, isTyping: false)
            }
            // Mark as read since we're viewing
            Task { let _ = await APIClient.shared.markChatRoomRead(roomId: room.id) }

        case .messageEdited(let roomId, let message) where roomId == room.id:
            messages = messages.map { $0.id == message.id ? message : $0 }

        case .messageDeleted(let roomId, let messageId) where roomId == room.id:
            messages.removeAll { $0.id == messageId }

        case .typing(let roomId, let handle, let isTyping) where roomId == room.id:
            setTypist(handle, isTyping: isTyping)

        default:
            break
        }
    }

    private func addMessages(_ newMessages: [ChatMessage]) {
        // De-duplicate by ID
        let existingIds = Set(messages.map(\.id))
        let unique = newMessages.filter { !existingIds.contains($0.id) }
        guard !unique.isEmpty else { return }

        messages.append(contentsOf: unique)
        messages.sort { $0.id < $1.id }
    }

    private func catchUp() async {
        // Load latest messages after reconnect
        let result = await APIClient.shared.getChatMessages(roomId: room.id)
        if case .success(let response) = result {
            addMessages(response.messages)
        }
    }

    // MARK: - Typing Indicators

    func onDraftChanged(_ text: String) {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            stopTyping()
            return
        }

        if !sentTyping {
            sentTyping = true
            ChatSocketManager.shared.setTyping(roomId: room.id, isTyping: true)
        }

        // Reset the stop timer
        typingStopTask?.cancel()
        typingStopTask = Task {
            try? await Task.sleep(nanoseconds: typingPauseMs)
            guard !Task.isCancelled else { return }
            stopTyping()
        }
    }

    private func stopTyping() {
        typingStopTask?.cancel()
        typingStopTask = nil
        if sentTyping {
            sentTyping = false
            ChatSocketManager.shared.setTyping(roomId: room.id, isTyping: false)
        }
    }

    private func setTypist(_ handle: String, isTyping: Bool) {
        // Cancel existing expiry timer
        typingExpiry[handle]?.cancel()
        typingExpiry.removeValue(forKey: handle)

        var others = typingUsers.filter { $0 != handle }

        if isTyping {
            others.append(handle)
            // Auto-expire after 6 seconds if no "stopped" message
            typingExpiry[handle] = Task {
                try? await Task.sleep(nanoseconds: typingExpiryMs)
                guard !Task.isCancelled else { return }
                typingUsers = typingUsers.filter { $0 != handle }
            }
        }

        typingUsers = others
    }

    func clearError() {
        errorMessage = nil
    }

    // MARK: - Message Actions

    func startEditing(_ message: ChatMessage) {
        editingMessage = message
        editText = message.message ?? ""
    }

    func cancelEditing() {
        editingMessage = nil
        editText = ""
    }

    func confirmEdit() async {
        guard let message = editingMessage else { return }
        let newText = editText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newText.isEmpty, newText != message.message else {
            cancelEditing()
            return
        }

        isEditing = true

        let result = await APIClient.shared.editChatMessage(
            roomId: room.id,
            messageId: message.id,
            message: newText
        )

        isEditing = false

        switch result {
        case .success(let edited):
            messages = messages.map { $0.id == edited.id ? edited : $0 }
            cancelEditing()
        case .error(let msg, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = msg
            }
        }
    }

    func startDeleting(_ message: ChatMessage) {
        deletingMessage = message
    }

    func cancelDeleting() {
        deletingMessage = nil
    }

    func confirmDelete() async {
        guard let message = deletingMessage else { return }

        isDeleting = true

        let result = await APIClient.shared.deleteChatMessage(
            roomId: room.id,
            messageId: message.id
        )

        isDeleting = false

        switch result {
        case .success:
            messages.removeAll { $0.id == message.id }
            cancelDeleting()
        case .error(let msg, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = msg
            }
        }
    }

    func startReporting(_ message: ChatMessage) {
        reportingMessage = message
        reportReason = ""
    }

    func cancelReporting() {
        reportingMessage = nil
        reportReason = ""
    }

    func confirmReport() async {
        guard let message = reportingMessage else { return }

        isReporting = true

        let result = await APIClient.shared.flagContent(
            contentType: "chat_message",
            contentId: message.id,
            reason: reportReason.isEmpty ? nil : reportReason
        )

        isReporting = false

        switch result {
        case .success:
            cancelReporting()
        case .error(let msg, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = msg
            }
        }
    }

    // MARK: - Invite People

    /// Check if current user is the room owner
    var isRoomOwner: Bool {
        guard let handle = currentUserHandle, let ownerHandle = room.ownerHandle else { return false }
        return handle.lowercased() == ownerHandle.lowercased()
    }

    func openInviteSheet() {
        showInviteSheet = true
        inviteQuery = ""
        searchResults = []
        invitedIds = []
        inviteMessage = nil

        // Load friends if not cached
        if friends == nil {
            Task { await loadFriends() }
        }
    }

    func closeInviteSheet() {
        showInviteSheet = false
        searchTask?.cancel()
    }

    private func loadFriends() async {
        let result = await APIClient.shared.getFriends()
        if case .success(let response) = result {
            friends = response.friends
        } else {
            friends = []
        }
    }

    func updateInviteQuery(_ query: String) {
        inviteQuery = query
        searchTask?.cancel()

        // Clear search results if query is too short
        guard query.trimmingCharacters(in: .whitespaces).count >= 2 else {
            searchResults = []
            return
        }

        // Debounce search
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000) // 300ms
            guard !Task.isCancelled else { return }
            await searchUsers(query)
        }
    }

    private func searchUsers(_ query: String) async {
        isSearching = true

        let result = await APIClient.shared.findUsers(query: query)

        isSearching = false

        if case .success(let response) = result {
            // Filter out friends (they're shown in the friends section)
            let friendIds = Set(friends?.map(\.id) ?? [])
            searchResults = response.users.filter { !friendIds.contains($0.id) }
        }
    }

    /// Filtered friends based on query
    var filteredFriends: [Friend] {
        guard let friends else { return [] }
        let query = inviteQuery.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return friends }

        return friends.filter { friend in
            friend.handle.lowercased().contains(query) ||
            friend.displayName.lowercased().contains(query)
        }
    }

    func invitePerson(id: Int, handle: String) async {
        guard !isInviting, !invitedIds.contains(id) else { return }

        isInviting = true
        inviteMessage = nil

        let result = await APIClient.shared.inviteToRoom(roomId: room.id, userId: id)

        isInviting = false

        switch result {
        case .success:
            invitedIds.insert(id)
            inviteMessage = "Invited @\(handle)"
        case .error(let msg, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                inviteMessage = msg
            }
        }
    }
}

// MARK: - Typing Label Helper

func typingLabel(_ handles: [String]) -> String? {
    switch handles.count {
    case 0: return nil
    case 1: return "\(handles[0]) is typing…"
    case 2: return "\(handles[0]) and \(handles[1]) are typing…"
    default: return "\(handles.count) people are typing…"
    }
}

// MARK: - Chat Section

enum ChatSection: String, CaseIterable {
    case rooms
    case dms

    var label: String {
        switch self {
        case .rooms: "Rooms"
        case .dms: "Messages"
        }
    }
}
