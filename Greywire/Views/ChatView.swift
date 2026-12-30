import SwiftUI
import AVKit
import PhotosUI

/// The Chat tab showing chat rooms and direct messages.
struct ChatView: View {
    @Bindable var viewModel: ChatViewModel
    @State private var selectedRoom: ChatRoom?
    @State private var showCreateRoom = false
    @State private var editingRoom: ChatRoom?
    @State private var roomToDelete: ChatRoom?
    @State private var showDeleteConfirm = false
    let onSessionExpired: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Top bar
                ChatTopBar(title: "Chat")

                // Section picker
                ChatSectionPicker(
                    selected: $viewModel.selectedSection,
                    dmCount: viewModel.dms.count
                )

                // Content
                if viewModel.isLoading && viewModel.rooms.isEmpty && viewModel.dms.isEmpty {
                    Spacer()
                    ProgressView()
                        .tint(Color.greywireCopper)
                    Spacer()
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            Spacer().frame(height: 16)

                            switch viewModel.selectedSection {
                            case .rooms:
                                roomsContent
                            case .dms:
                                dmsContent
                            }

                            Spacer().frame(height: 24)
                        }
                        .padding(.horizontal, 16)
                        .frame(maxWidth: 632, alignment: .center)
                        .frame(maxWidth: .infinity)
                    }
                    .refreshable {
                        await viewModel.load()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.greywireBg)
            .accessibilityIdentifier("chat-screen")
            .navigationDestination(item: $selectedRoom) { room in
                ChatRoomView(room: room, onSessionExpired: onSessionExpired)
            }
        }
        .task {
            await viewModel.loadCurrentUser()
            await viewModel.load()
            viewModel.startLive()
        }
        .onDisappear {
            viewModel.stopLive()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired {
                onSessionExpired()
            }
        }
        .onChange(of: viewModel.pendingDm) { _, dm in
            if let dm {
                viewModel.selectedSection = .dms
                selectedRoom = dm
                viewModel.clearPendingDm()
            }
        }
        .sheet(isPresented: $showCreateRoom) {
            ChatRoomFormSheet(
                room: nil,
                onSave: { name, description in
                    Task {
                        if let room = await viewModel.createRoom(name: name, description: description) {
                            showCreateRoom = false
                            selectedRoom = room
                        }
                    }
                },
                onCancel: { showCreateRoom = false }
            )
        }
        .sheet(item: $editingRoom) { room in
            ChatRoomFormSheet(
                room: room,
                onSave: { name, description in
                    Task {
                        if await viewModel.updateRoom(room, name: name, description: description) != nil {
                            editingRoom = nil
                        }
                    }
                },
                onCancel: { editingRoom = nil }
            )
        }
        .confirmationDialog(
            "Delete this room?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let room = roomToDelete {
                    Task { await viewModel.deleteRoom(room) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let room = roomToDelete {
                Text("'\(room.name ?? "This room")' will be deactivated. This can't be undone.")
            }
        }
    }

    // MARK: - Rooms Content

    @ViewBuilder
    private var roomsContent: some View {
        // Add room button (toggles discoverable rooms)
        Button {
            viewModel.toggleAddRoom()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: viewModel.showAddRoom ? "chevron.up" : "plus")
                    .font(.system(size: 16))
                Text("Add a room")
                    .font(.spaceGrotesk(16, weight: .medium))
            }
            .foregroundStyle(Color.greywireCopper)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                Capsule()
                    .strokeBorder(Color.greywireCopper, lineWidth: 1)
            )
        }
        .accessibilityIdentifier("add-room-button")

        // Discoverable rooms section (when expanded)
        if viewModel.showAddRoom {
            Spacer().frame(height: 12)

            GreywireCard {
                VStack(alignment: .leading, spacing: 12) {
                    // Create room button (only if user has permission)
                    if viewModel.canCreateRoom {
                        Button {
                            showCreateRoom = true
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "plus.bubble")
                                    .font(.system(size: 16))
                                Text("Create a room")
                                    .font(.spaceGrotesk(14, weight: .medium))
                                Spacer()
                            }
                            .foregroundStyle(Color.greywireCopper)
                        }
                        .accessibilityIdentifier("create-room-button")

                        if viewModel.discoverableRooms != nil && !(viewModel.discoverableRooms?.isEmpty ?? true) {
                            Rectangle()
                                .fill(Color.greywireLine)
                                .frame(height: 1)
                        }
                    }

                    // Discoverable rooms
                    if let discoverable = viewModel.discoverableRooms {
                        if discoverable.isEmpty {
                            Text("No rooms to add. You're in every open room.")
                                .font(.greywireBody)
                                .foregroundStyle(Color.greywireMuted)
                        } else {
                            ForEach(discoverable) { room in
                                DiscoverableRoomRow(
                                    room: room,
                                    isBusy: viewModel.busyRoomId == room.id,
                                    isDisabled: viewModel.busyRoomId != nil
                                ) {
                                    Task {
                                        if let joined = await viewModel.joinRoom(room) {
                                            selectedRoom = joined
                                        }
                                    }
                                }

                                if room.id != discoverable.last?.id {
                                    Rectangle()
                                        .fill(Color.greywireLine)
                                        .frame(height: 1)
                                }
                            }
                        }
                    } else {
                        HStack {
                            Spacer()
                            ProgressView()
                                .tint(Color.greywireCopper)
                            Spacer()
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
        }

        Spacer().frame(height: 16)

        // Room invites section
        if !viewModel.invites.isEmpty {
            Eyebrow("\(viewModel.invites.count) room invite\(viewModel.invites.count == 1 ? "" : "s")")
            Spacer().frame(height: 12)

            ForEach(viewModel.invites) { invite in
                RoomInviteCard(
                    invite: invite,
                    isBusy: viewModel.busyRoomId == invite.roomId,
                    isDisabled: viewModel.busyRoomId != nil,
                    onAccept: {
                        Task {
                            if let room = await viewModel.acceptInvite(invite) {
                                selectedRoom = room
                            }
                        }
                    },
                    onDecline: {
                        Task { await viewModel.declineInvite(invite) }
                    }
                )
                .padding(.bottom, 8)
            }

            Spacer().frame(height: 16)
        }

        if viewModel.rooms.isEmpty {
            emptyRoomsCard
        } else {
            Eyebrow("\(viewModel.rooms.count) room\(viewModel.rooms.count == 1 ? "" : "s")")
            Spacer().frame(height: 12)

            ForEach(viewModel.rooms) { room in
                ChatRoomRow(room: room) {
                    selectedRoom = room
                }
                .contextMenu {
                    if viewModel.isRoomOwner(room) {
                        Button {
                            editingRoom = room
                        } label: {
                            Label("Edit Room", systemImage: "pencil")
                        }

                        Button(role: .destructive) {
                            roomToDelete = room
                            showDeleteConfirm = true
                        } label: {
                            Label("Delete Room", systemImage: "trash")
                        }
                    }
                }
                .padding(.bottom, 8)
            }
        }
    }

    private var emptyRoomsCard: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("No chat rooms yet")
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)

                Text("Join the Greywire community to participate in chat rooms with other musicians.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
            }
        }
    }

    // MARK: - DMs Content

    @ViewBuilder
    private var dmsContent: some View {
        if viewModel.dms.isEmpty {
            emptyDMsCard
        } else {
            Eyebrow("\(viewModel.dms.count) conversation\(viewModel.dms.count == 1 ? "" : "s")")
            Spacer().frame(height: 12)

            ForEach(viewModel.dms) { dm in
                DMRow(dm: dm) {
                    selectedRoom = dm
                }
                .padding(.bottom, 8)
            }
        }
    }

    private var emptyDMsCard: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("No messages yet")
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)

                Text("Start a conversation with a friend from the Friends tab.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
            }
        }
    }
}

// MARK: - Top Bar

private struct ChatTopBar: View {
    let title: String

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.greywireTitle)
                .foregroundStyle(Color.greywireText)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 12)

            Rectangle()
                .fill(Color.greywireLine)
                .frame(height: 1)
        }
    }
}

// MARK: - Section Picker

private struct ChatSectionPicker: View {
    @Binding var selected: ChatSection
    let dmCount: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ChatSection.allCases, id: \.self) { section in
                Button {
                    selected = section
                } label: {
                    HStack(spacing: 6) {
                        Text(section.label)
                            .font(.greywireBody)

                        // Badge for DMs
                        if section == .dms && dmCount > 0 {
                            Text("\(dmCount)")
                                .font(.plexMono(11, weight: .medium))
                                .foregroundStyle(Color.greywireBg)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.greywireCopper)
                                .clipShape(Capsule())
                        }
                    }
                    .foregroundStyle(section == selected ? Color.greywireCopper : Color.greywireMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
            }
        }
        .background(Color.greywireSurface)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.greywireLine)
                .frame(height: 1)
        }
    }
}

// MARK: - Chat Room Row

private struct ChatRoomRow: View {
    let room: ChatRoom
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            GreywireCard {
                HStack(spacing: 12) {
                    // Room icon
                    Circle()
                        .fill(Color.greywireSurface2)
                        .frame(width: 44, height: 44)
                        .overlay {
                            Image(systemName: "bubble.left.and.bubble.right")
                                .font(.system(size: 16))
                                .foregroundStyle(Color.greywireMuted)
                        }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(room.displayName)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)

                        if let description = room.description, !description.isEmpty {
                            Text(description)
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)
                                .lineLimit(1)
                        }
                    }

                    Spacer()

                    // Unread badge
                    if let unread = room.unreadCount, unread > 0 {
                        Text("\(unread)")
                            .font(.plexMono(11, weight: .medium))
                            .foregroundStyle(Color.greywireBg)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.greywireCopper)
                            .clipShape(Capsule())
                    }

                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(Color.greywireMuted)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Room Invite Card

private struct RoomInviteCard: View {
    let invite: RoomInvite
    let isBusy: Bool
    let isDisabled: Bool
    let onAccept: () -> Void
    let onDecline: () -> Void

    var body: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Circle()
                        .fill(Color.greywireSurface2)
                        .frame(width: 44, height: 44)
                        .overlay {
                            Image(systemName: "bubble.left.and.bubble.right")
                                .font(.system(size: 16))
                                .foregroundStyle(Color.greywireMuted)
                        }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(invite.roomName ?? "Chat Room")
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)
                            .lineLimit(1)

                        if let handle = invite.invitedByHandle {
                            Text("Invited by @\(handle)")
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)
                        }
                    }

                    Spacer()

                    StatusPill(text: "Invite", dotColor: .greywireCopper)
                }

                if let desc = invite.roomDescription, !desc.isEmpty {
                    Text(desc)
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireMuted)
                        .lineLimit(2)
                }

                HStack(spacing: 12) {
                    Button(action: onDecline) {
                        Text("Decline")
                            .font(.spaceGrotesk(14, weight: .medium))
                            .foregroundStyle(Color.greywireMuted)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(
                                Capsule()
                                    .strokeBorder(Color.greywireLine, lineWidth: 1)
                            )
                    }
                    .disabled(isDisabled)
                    .accessibilityIdentifier("decline-room-invite-\(invite.roomId)")

                    Button(action: onAccept) {
                        HStack {
                            if isBusy {
                                ProgressView()
                                    .tint(Color.greywireOnCopper)
                            } else {
                                Text("Accept")
                                    .font(.spaceGrotesk(14, weight: .medium))
                            }
                        }
                        .foregroundStyle(Color.greywireOnCopper)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(Capsule().fill(Color.greywireCopper))
                    }
                    .disabled(isDisabled)
                    .accessibilityIdentifier("accept-room-invite-\(invite.roomId)")
                }
            }
        }
        .accessibilityIdentifier("room-invite-\(invite.roomId)")
    }
}

// MARK: - Discoverable Room Row

private struct DiscoverableRoomRow: View {
    let room: ChatRoom
    let isBusy: Bool
    let isDisabled: Bool
    let onJoin: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Color.greywireSurface2)
                .frame(width: 36, height: 36)
                .overlay {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.greywireMuted)
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(room.displayName)
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)
                    .lineLimit(1)

                if let description = room.description, !description.isEmpty {
                    Text(description)
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                        .lineLimit(2)
                }
            }

            Spacer()

            Button(action: onJoin) {
                if isBusy {
                    ProgressView()
                        .tint(Color.greywireCopper)
                } else {
                    Text("Join")
                        .font(.spaceGrotesk(14, weight: .medium))
                        .foregroundStyle(Color.greywireCopper)
                }
            }
            .disabled(isDisabled)
            .accessibilityIdentifier("join-room-\(room.id)")
        }
        .padding(.vertical, 4)
    }
}

// MARK: - DM Row

private struct DMRow: View {
    let dm: ChatRoom
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            GreywireCard {
                HStack(spacing: 12) {
                    // Avatar
                    Circle()
                        .fill(Color.greywireSurface2)
                        .frame(width: 44, height: 44)
                        .overlay {
                            Text((dm.partnerHandle ?? "?").prefix(1).uppercased())
                                .font(.greywireTitle)
                                .foregroundStyle(Color.greywireMuted)
                        }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(dm.partnerHandle ?? "Unknown")
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)

                        if let lastMessage = dm.lastMessage {
                            Text(lastMessage)
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)
                                .lineLimit(1)
                        }
                    }

                    Spacer()

                    // Unread badge
                    if let unread = dm.unreadCount, unread > 0 {
                        Text("\(unread)")
                            .font(.plexMono(11, weight: .medium))
                            .foregroundStyle(Color.greywireBg)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.greywireCopper)
                            .clipShape(Capsule())
                    }

                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(Color.greywireMuted)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Chat Room Detail View

struct ChatRoomView: View {
    let room: ChatRoom
    let onSessionExpired: () -> Void

    @State private var viewModel: ChatRoomViewModel
    @Environment(\.dismiss) private var dismiss

    init(room: ChatRoom, onSessionExpired: @escaping () -> Void) {
        self.room = room
        self.onSessionExpired = onSessionExpired
        self._viewModel = State(initialValue: ChatRoomViewModel(room: room))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Messages
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        // Load more indicator
                        if viewModel.hasMore {
                            Button {
                                Task { await viewModel.loadMore() }
                            } label: {
                                if viewModel.isLoading {
                                    ProgressView()
                                        .tint(Color.greywireCopper)
                                } else {
                                    Text("Load earlier messages")
                                        .font(.greywireCaption)
                                        .foregroundStyle(Color.greywireCopper)
                                }
                            }
                            .padding(.vertical, 12)
                        }

                        ForEach(viewModel.messages) { message in
                            MessageBubble(
                                message: message,
                                isOwn: viewModel.isOwnMessage(message),
                                onEdit: { viewModel.startEditing(message) },
                                onDelete: { viewModel.startDeleting(message) },
                                onReport: { viewModel.startReporting(message) }
                            )
                            .id(message.id)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxWidth: 632, alignment: .center)
                    .frame(maxWidth: .infinity)
                }
                .onChange(of: viewModel.messages.count) { _, _ in
                    if let last = viewModel.messages.last {
                        withAnimation {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }

            // Typing indicator
            if let label = typingLabel(viewModel.typingUsers) {
                Text(label)
                    .font(.greywireCaption)
                    .foregroundStyle(Color.greywireMuted)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("typing-indicator")
            }

            // Input bar
            MessageInputBar(
                text: Binding(
                    get: { viewModel.messageText },
                    set: { newValue in
                        viewModel.messageText = newValue
                        viewModel.onDraftChanged(newValue)
                    }
                ),
                isSending: viewModel.isSending,
                onSend: {
                    Task { await viewModel.sendMessage() }
                },
                onMediaSelected: { data, mimeType, filename in
                    Task { await viewModel.sendMessageWithMedia(data: data, mimeType: mimeType, filename: filename) }
                }
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .navigationTitle(room.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireBg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            if room.type != "dm" && viewModel.isRoomOwner {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        viewModel.openInviteSheet()
                    } label: {
                        Image(systemName: "person.badge.plus")
                            .foregroundStyle(Color.greywireCopper)
                    }
                    .accessibilityIdentifier("invite-people-button")
                }
            }
        }
        .task {
            await viewModel.loadMessages()
            viewModel.startLive()
        }
        .onDisappear {
            viewModel.stopLive()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired {
                onSessionExpired()
            }
        }
        // Edit message dialog
        .sheet(item: Binding(
            get: { viewModel.editingMessage },
            set: { _ in viewModel.cancelEditing() }
        )) { message in
            EditMessageSheet(
                message: message,
                text: $viewModel.editText,
                isEditing: viewModel.isEditing,
                onCancel: { viewModel.cancelEditing() },
                onSave: { Task { await viewModel.confirmEdit() } }
            )
        }
        // Delete confirmation
        .confirmationDialog(
            "Delete message?",
            isPresented: Binding(
                get: { viewModel.deletingMessage != nil },
                set: { if !$0 { viewModel.cancelDeleting() } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                Task { await viewModel.confirmDelete() }
            }
            Button("Cancel", role: .cancel) {
                viewModel.cancelDeleting()
            }
        } message: {
            Text("This message will be permanently deleted.")
        }
        // Report dialog
        .sheet(item: Binding(
            get: { viewModel.reportingMessage },
            set: { _ in viewModel.cancelReporting() }
        )) { message in
            ReportMessageSheet(
                message: message,
                reason: $viewModel.reportReason,
                isReporting: viewModel.isReporting,
                onCancel: { viewModel.cancelReporting() },
                onReport: { Task { await viewModel.confirmReport() } }
            )
        }
        // Invite people sheet
        .sheet(isPresented: Binding(
            get: { viewModel.showInviteSheet },
            set: { if !$0 { viewModel.closeInviteSheet() } }
        )) {
            InvitePeopleSheet(viewModel: viewModel)
        }
    }
}

// MARK: - Edit Message Sheet

private struct EditMessageSheet: View {
    let message: ChatMessage
    @Binding var text: String
    let isEditing: Bool
    let onCancel: () -> Void
    let onSave: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                TextField("Message", text: $text, axis: .vertical)
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireText)
                    .padding()
                    .background(Color.greywireSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .lineLimit(3...10)
                    .padding()

                Spacer()
            }
            .background(Color.greywireBg)
            .navigationTitle("Edit Message")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                        .foregroundStyle(Color.greywireText)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isEditing {
                        ProgressView()
                            .tint(Color.greywireCopper)
                    } else {
                        Button("Save", action: onSave)
                            .foregroundStyle(Color.greywireCopper)
                            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Report Message Sheet

private struct ReportMessageSheet: View {
    let message: ChatMessage
    @Binding var reason: String
    let isReporting: Bool
    let onCancel: () -> Void
    let onReport: () -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Report this message to moderators.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
                    .padding(.horizontal)

                TextField("Reason (optional)", text: $reason, axis: .vertical)
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireText)
                    .padding()
                    .background(Color.greywireSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .lineLimit(2...5)
                    .padding(.horizontal)

                Spacer()
            }
            .padding(.top)
            .background(Color.greywireBg)
            .navigationTitle("Report Message")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                        .foregroundStyle(Color.greywireText)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isReporting {
                        ProgressView()
                            .tint(Color.greywireCopper)
                    } else {
                        Button("Report", action: onReport)
                            .foregroundStyle(Color.greywireCopper)
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Invite People Sheet

private struct InvitePeopleSheet: View {
    @Bindable var viewModel: ChatRoomViewModel

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Search input
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.body)
                        .foregroundStyle(Color.greywireMuted)

                    TextField("Search by name or username", text: Binding(
                        get: { viewModel.inviteQuery },
                        set: { viewModel.updateInviteQuery($0) }
                    ))
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireText)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("invite-search-input")

                    if !viewModel.inviteQuery.isEmpty {
                        Button {
                            viewModel.updateInviteQuery("")
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.body)
                                .foregroundStyle(Color.greywireMuted)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color.greywireSurface)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .padding()

                // Success/error message
                if let message = viewModel.inviteMessage {
                    Text(message)
                        .font(.greywireCaption)
                        .foregroundStyle(message.starts(with: "Invited") ? Color.greywireSignal : Color.red)
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                }

                // Content
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        // Friends section
                        if let friends = viewModel.friends {
                            let filtered = viewModel.filteredFriends
                            if !filtered.isEmpty {
                                VStack(alignment: .leading, spacing: 12) {
                                    Text("People you know")
                                        .font(.greywireCaption)
                                        .foregroundStyle(Color.greywireMuted)
                                        .padding(.horizontal)

                                    ForEach(filtered) { friend in
                                        InvitePersonRow(
                                            id: friend.id,
                                            handle: friend.handle,
                                            displayName: friend.displayName,
                                            photoPath: friend.photoPath,
                                            isInvited: viewModel.invitedIds.contains(friend.id),
                                            isInviting: viewModel.isInviting,
                                            onInvite: {
                                                Task { await viewModel.invitePerson(id: friend.id, handle: friend.handle) }
                                            }
                                        )
                                    }
                                }
                            } else if viewModel.inviteQuery.isEmpty && friends.isEmpty {
                                Text("No friends yet. Add friends from the Friends tab.")
                                    .font(.greywireBody)
                                    .foregroundStyle(Color.greywireMuted)
                                    .padding()
                            }
                        } else {
                            HStack {
                                Spacer()
                                ProgressView()
                                    .tint(Color.greywireCopper)
                                Spacer()
                            }
                            .padding()
                        }

                        // Search results section
                        if viewModel.inviteQuery.trimmingCharacters(in: .whitespaces).count >= 2 {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Others on Greywire")
                                    .font(.greywireCaption)
                                    .foregroundStyle(Color.greywireMuted)
                                    .padding(.horizontal)

                                if viewModel.isSearching {
                                    HStack {
                                        Spacer()
                                        ProgressView()
                                            .tint(Color.greywireCopper)
                                        Spacer()
                                    }
                                    .padding()
                                } else if viewModel.searchResults.isEmpty {
                                    Text("No other users found")
                                        .font(.greywireBody)
                                        .foregroundStyle(Color.greywireMuted)
                                        .padding(.horizontal)
                                } else {
                                    ForEach(viewModel.searchResults) { user in
                                        InvitePersonRow(
                                            id: user.id,
                                            handle: user.handle,
                                            displayName: user.displayName,
                                            photoPath: user.photoPath,
                                            isInvited: viewModel.invitedIds.contains(user.id),
                                            isInviting: viewModel.isInviting,
                                            onInvite: {
                                                Task { await viewModel.invitePerson(id: user.id, handle: user.handle) }
                                            }
                                        )
                                    }
                                }
                            }
                        }
                    }
                    .padding(.bottom, 20)
                }
            }
            .background(Color.greywireBg)
            .navigationTitle("Invite People")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        viewModel.closeInviteSheet()
                    }
                    .foregroundStyle(Color.greywireCopper)
                }
            }
        }
        .accessibilityIdentifier("invite-people-sheet")
    }
}

// MARK: - Invite Person Row

private struct InvitePersonRow: View {
    let id: Int
    let handle: String
    let displayName: String
    let photoPath: String?
    let isInvited: Bool
    let isInviting: Bool
    let onInvite: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            // Avatar
            if let photoPath {
                let fullUrl = photoPath.hasPrefix("http") ? photoPath : "\(Config.baseURL)\(photoPath)"
                AsyncImage(url: URL(string: fullUrl)) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Circle().fill(Color.greywireCopper)
                }
                .frame(width: 40, height: 40)
                .clipShape(Circle())
            } else {
                Circle()
                    .fill(Color.greywireCopper)
                    .frame(width: 40, height: 40)
                    .overlay {
                        Text(String(handle.prefix(1)).uppercased())
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireOnCopper)
                    }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(displayName)
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)
                    .lineLimit(1)

                Text("@\(handle)")
                    .font(.greywireCaption)
                    .foregroundStyle(Color.greywireMuted)
            }

            Spacer()

            Button(action: onInvite) {
                Text(isInvited ? "Invited" : "Invite")
                    .font(.spaceGrotesk(14, weight: .medium))
                    .foregroundStyle(isInvited ? Color.greywireMuted : Color.greywireCopper)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .strokeBorder(isInvited ? Color.greywireLine : Color.greywireCopper, lineWidth: 1)
                    )
            }
            .disabled(isInvited || isInviting)
            .accessibilityIdentifier("invite-user-\(id)")
        }
        .padding(.horizontal)
    }
}

// MARK: - Message Bubble

private struct MessageBubble: View {
    let message: ChatMessage
    let isOwn: Bool
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onReport: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            // Avatar
            Circle()
                .fill(Color.greywireSurface2)
                .frame(width: 32, height: 32)
                .overlay {
                    Text((message.handle ?? "?").prefix(1).uppercased())
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                }

            VStack(alignment: .leading, spacing: 4) {
                // Header
                HStack(spacing: 8) {
                    Text(message.handle ?? "Unknown")
                        .font(.greywireMonoSmall)
                        .foregroundStyle(Color.greywireCopper)

                    if let createdAt = message.createdAt {
                        Text(formatTime(createdAt))
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }

                // Message text
                if let text = message.message, !text.isEmpty {
                    Text(text)
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireText)
                }

                // Media content
                if let imagePath = message.imagePath {
                    ChatImageView(path: imagePath)
                } else if let videoPath = message.videoPath {
                    ChatVideoView(path: videoPath)
                }
            }

            Spacer(minLength: 40)
        }
        .contextMenu {
            if isOwn {
                Button {
                    onEdit()
                } label: {
                    Label("Edit", systemImage: "pencil")
                }

                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            } else {
                Button {
                    onReport()
                } label: {
                    Label("Report", systemImage: "exclamationmark.triangle")
                }
            }
        }
    }

    private func formatTime(_ dateStr: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        var date = formatter.date(from: dateStr)
        if date == nil {
            formatter.formatOptions = [.withInternetDateTime]
            date = formatter.date(from: dateStr)
        }

        guard let date else { return "" }

        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "h:mm a"
        return timeFormatter.string(from: date)
    }
}

// MARK: - Chat Image View

private struct ChatImageView: View {
    let path: String
    @State private var showFullScreen = false

    private var imageURL: URL? {
        // Path may be a full URL or a relative path
        if path.hasPrefix("http") {
            return URL(string: path)
        } else {
            return URL(string: "\(Config.baseURL)\(path)")
        }
    }

    var body: some View {
        Button {
            showFullScreen = true
        } label: {
            AsyncImage(url: imageURL) { phase in
                switch phase {
                case .empty:
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.greywireSurface2)
                        .frame(width: 200, height: 150)
                        .overlay {
                            ProgressView()
                                .tint(Color.greywireCopper)
                        }
                case .success(let image):
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(maxWidth: 250, maxHeight: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                case .failure:
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.greywireSurface2)
                        .frame(width: 200, height: 100)
                        .overlay {
                            VStack(spacing: 4) {
                                Image(systemName: "photo")
                                    .font(.title2)
                                Text("Failed to load")
                                    .font(.greywireCaption)
                            }
                            .foregroundStyle(Color.greywireMuted)
                        }
                @unknown default:
                    EmptyView()
                }
            }
        }
        .buttonStyle(.plain)
        .fullScreenCover(isPresented: $showFullScreen) {
            FullScreenImageView(url: imageURL) {
                showFullScreen = false
            }
        }
    }
}

// MARK: - Full Screen Image View

private struct FullScreenImageView: View {
    let url: URL?
    let onDismiss: () -> Void

    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @GestureState private var magnification: CGFloat = 1.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .scaleEffect(scale * magnification)
                        .gesture(
                            MagnifyGesture()
                                .updating($magnification) { value, state, _ in
                                    state = value.magnification
                                }
                                .onEnded { value in
                                    scale = min(max(scale * value.magnification, 1.0), 4.0)
                                }
                        )
                        .onTapGesture(count: 2) {
                            withAnimation {
                                scale = scale > 1.0 ? 1.0 : 2.0
                            }
                        }
                case .failure:
                    VStack(spacing: 8) {
                        Image(systemName: "photo")
                            .font(.largeTitle)
                        Text("Failed to load image")
                            .font(.greywireBody)
                    }
                    .foregroundStyle(Color.greywireMuted)
                default:
                    ProgressView()
                        .tint(Color.greywireCopper)
                }
            }

            // Close button
            VStack {
                HStack {
                    Spacer()
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.title2)
                            .foregroundStyle(.white)
                            .padding(12)
                            .background(Color.black.opacity(0.5))
                            .clipShape(Circle())
                    }
                    .padding()
                }
                Spacer()
            }
        }
        .onTapGesture {
            onDismiss()
        }
    }
}

// MARK: - Chat Video View

private struct ChatVideoView: View {
    let path: String
    @State private var showFullScreen = false
    @State private var thumbnail: UIImage?

    private var videoURL: URL? {
        if path.hasPrefix("http") {
            return URL(string: path)
        } else {
            return URL(string: "\(Config.baseURL)\(path)")
        }
    }

    var body: some View {
        Button {
            showFullScreen = true
        } label: {
            ZStack {
                // Video thumbnail or placeholder
                if let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 200, height: 150)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.greywireSurface2)
                        .frame(width: 200, height: 150)
                }

                // Play button overlay
                Circle()
                    .fill(Color.black.opacity(0.6))
                    .frame(width: 50, height: 50)
                    .overlay {
                        Image(systemName: "play.fill")
                            .font(.title2)
                            .foregroundStyle(.white)
                            .offset(x: 2)
                    }
            }
        }
        .buttonStyle(.plain)
        .task {
            await generateThumbnail()
        }
        .fullScreenCover(isPresented: $showFullScreen) {
            if let url = videoURL {
                FullScreenVideoView(url: url) {
                    showFullScreen = false
                }
            }
        }
    }

    private func generateThumbnail() async {
        guard let url = videoURL else { return }

        // Create authenticated request for video
        guard let token = await KeychainManager.shared.getToken() else { return }

        let headers = [
            "Authorization": "Bearer \(token)",
            "Cookie": "jwtToken=\(token)"
        ]
        let asset = AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 400, height: 300)

        do {
            let cgImage = try await generator.image(at: .zero).image
            await MainActor.run {
                thumbnail = UIImage(cgImage: cgImage)
            }
        } catch {
            // Thumbnail generation failed, use placeholder
        }
    }
}

// MARK: - Full Screen Video View

private struct FullScreenVideoView: View {
    let url: URL
    let onDismiss: () -> Void

    @State private var player: AVPlayer?
    @State private var isPlaying = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
            } else {
                ProgressView()
                    .tint(Color.greywireCopper)
            }

            // Close button
            VStack {
                HStack {
                    Spacer()
                    Button(action: {
                        player?.pause()
                        onDismiss()
                    }) {
                        Image(systemName: "xmark")
                            .font(.title2)
                            .foregroundStyle(.white)
                            .padding(12)
                            .background(Color.black.opacity(0.5))
                            .clipShape(Circle())
                    }
                    .padding()
                }
                Spacer()
            }
        }
        .task {
            await setupPlayer()
        }
        .onDisappear {
            player?.pause()
        }
    }

    private func setupPlayer() async {
        guard let token = await KeychainManager.shared.getToken() else { return }

        let headers = [
            "Authorization": "Bearer \(token)",
            "Cookie": "jwtToken=\(token)"
        ]
        let asset = AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
        let playerItem = AVPlayerItem(asset: asset)

        await MainActor.run {
            player = AVPlayer(playerItem: playerItem)
            player?.play()
        }
    }
}

// MARK: - Message Input Bar

private struct MessageInputBar: View {
    @Binding var text: String
    let isSending: Bool
    let onSend: () -> Void
    let onMediaSelected: (Data, String, String) -> Void  // data, mimeType, filename

    @State private var selectedItem: PhotosPickerItem?
    @State private var isProcessingMedia = false

    private var canSend: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSending
    }

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.greywireLine)
                .frame(height: 1)

            HStack(spacing: 8) {
                // Media picker button
                PhotosPicker(selection: $selectedItem, matching: .any(of: [.images, .videos])) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 22))
                        .foregroundStyle(isSending || isProcessingMedia ? Color.greywireMuted : Color.greywireCopper)
                }
                .disabled(isSending || isProcessingMedia)
                .accessibilityIdentifier("media-picker-button")

                TextField("Message", text: $text, axis: .vertical)
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.greywireSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .lineLimit(1...5)

                Button(action: onSend) {
                    if isSending || isProcessingMedia {
                        ProgressView()
                            .tint(Color.greywireCopper)
                            .frame(width: 36, height: 36)
                    } else {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(canSend ? Color.greywireCopper : Color.greywireMuted)
                    }
                }
                .disabled(!canSend)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.greywireSurface)
        }
        .onChange(of: selectedItem) { _, item in
            guard let item else { return }
            Task {
                await processSelectedMedia(item)
            }
        }
    }

    @MainActor
    private func processSelectedMedia(_ item: PhotosPickerItem) async {
        isProcessingMedia = true

        // Try loading as image first
        if let data = try? await item.loadTransferable(type: Data.self) {
            // Check if it's an image
            if let image = UIImage(data: data),
               let jpegData = image.jpegData(compressionQuality: 0.85) {
                onMediaSelected(jpegData, "image/jpeg", "image.jpg")
                isProcessingMedia = false
                selectedItem = nil
                return
            }
        }

        // Try as video
        if let movie = try? await item.loadTransferable(type: VideoTransferable.self) {
            if let videoData = try? Data(contentsOf: movie.url) {
                onMediaSelected(videoData, "video/mp4", "video.mp4")
                // Clean up temp file
                try? FileManager.default.removeItem(at: movie.url)
                isProcessingMedia = false
                selectedItem = nil
                return
            }
        }

        isProcessingMedia = false
        selectedItem = nil
    }
}

// MARK: - Video Transferable

private struct VideoTransferable: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { video in
            SentTransferredFile(video.url)
        } importing: { received in
            let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
            try FileManager.default.copyItem(at: received.file, to: tempURL)
            return Self(url: tempURL)
        }
    }
}

// MARK: - Chat Room Form Sheet

private struct ChatRoomFormSheet: View {
    let room: ChatRoom?
    let onSave: (String, String?) -> Void
    let onCancel: () -> Void

    @State private var name: String = ""
    @State private var description: String = ""
    @State private var isSaving = false

    private var isEditing: Bool { room != nil }
    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSaving
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Spacer().frame(height: 8)

                    // Name field
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Room Name")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                        TextField("Enter room name", text: $name)
                            .textFieldStyle(GreywireTextFieldStyle())
                            .accessibilityIdentifier("room-name-input")
                    }

                    // Description field
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Description (optional)")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                        TextField("What's this room about?", text: $description, axis: .vertical)
                            .textFieldStyle(GreywireTextFieldStyle())
                            .lineLimit(3...6)
                            .accessibilityIdentifier("room-description-input")
                    }

                    Spacer().frame(height: 8)
                }
                .padding(.horizontal, 16)
            }
            .background(Color.greywireBg)
            .navigationTitle(isEditing ? "Edit Room" : "Create Room")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.greywireSurface, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        onCancel()
                    }
                    .foregroundStyle(Color.greywireMuted)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        isSaving = true
                        onSave(name, description.isEmpty ? nil : description)
                    } label: {
                        if isSaving {
                            ProgressView()
                                .tint(Color.greywireCopper)
                        } else {
                            Text(isEditing ? "Save" : "Create")
                                .foregroundStyle(canSave ? Color.greywireCopper : Color.greywireMuted)
                        }
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                if let room {
                    name = room.name ?? ""
                    description = room.description ?? ""
                }
            }
        }
        .presentationDetents([.medium])
    }
}
