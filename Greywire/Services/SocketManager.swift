import Foundation
import SocketIO

// MARK: - Socket State

enum SocketState: Equatable {
    case disconnected
    case connecting
    case connected
    case reconnecting
}

// MARK: - Socket Events

enum ChatSocketEvent {
    case newMessage(roomId: Int, message: ChatMessage)
    case messageEdited(roomId: Int, message: ChatMessage)
    case messageDeleted(roomId: Int, messageId: Int)
    case badgeUpdate(roomId: Int)
    case typing(roomId: Int, handle: String, isTyping: Bool)
}

// MARK: - Socket Manager

/// Manages the Socket.IO connection for real-time chat features.
@MainActor
final class ChatSocketManager: ObservableObject {
    static let shared = ChatSocketManager()

    @Published private(set) var state: SocketState = .disconnected
    @Published private(set) var events: [ChatSocketEvent] = []

    private var manager: SocketManager?
    private var socket: SocketIOClient?
    private var joinedRooms: Set<Int> = []
    private var eventId = 0

    private init() {}

    // MARK: - Connection

    func connect() async {
        guard state == .disconnected else { return }

        guard let token = await KeychainManager.shared.getToken() else {
            return
        }

        state = .connecting

        let urlString = Config.baseURL

        guard let url = URL(string: urlString) else {
            state = .disconnected
            return
        }

        let socketConfig: SocketIOClientConfiguration = [
            .log(false),
            .compress,
            .forceWebsockets(true),
            .reconnects(true),
            .reconnectWait(1),
            .reconnectWaitMax(10),
            .extraHeaders([
                "X-Site": "greywire",
                "X-Client-Platform": "ios"
            ]),
            .connectParams(["token": token])
        ]

        manager = SocketManager(socketURL: url, config: socketConfig)
        socket = manager?.defaultSocket

        setupEventHandlers()
        socket?.connect()
    }

    func disconnect() {
        socket?.disconnect()
        manager = nil
        socket = nil
        joinedRooms.removeAll()
        state = .disconnected
    }

    // MARK: - Room Management

    func joinRoom(_ roomId: Int) {
        guard state == .connected else { return }
        if joinedRooms.contains(roomId) { return }

        socket?.emit("join_room", roomId)
        joinedRooms.insert(roomId)
    }

    func leaveRoom(_ roomId: Int) {
        guard joinedRooms.contains(roomId) else { return }

        socket?.emit("leave_room", roomId)
        joinedRooms.remove(roomId)
    }

    // MARK: - Typing

    func setTyping(roomId: Int, isTyping: Bool) {
        guard state == .connected else { return }
        socket?.emit(isTyping ? "typing_start" : "typing_stop", roomId)
    }

    // MARK: - Event Handlers

    private func setupEventHandlers() {
        socket?.on(clientEvent: .connect) { [weak self] _, _ in
            Task { @MainActor in
                self?.handleConnect()
            }
        }

        socket?.on(clientEvent: .disconnect) { [weak self] _, _ in
            Task { @MainActor in
                self?.state = .reconnecting
            }
        }

        socket?.on(clientEvent: .error) { [weak self] data, _ in
            Task { @MainActor in
                print("Socket error: \(data)")
                self?.state = .reconnecting
            }
        }

        socket?.on(clientEvent: .reconnect) { [weak self] _, _ in
            Task { @MainActor in
                self?.handleConnect()
            }
        }

        // Chat events
        socket?.on("new_message") { [weak self] data, _ in
            self?.handleNewMessage(data)
        }

        socket?.on("message_edited") { [weak self] data, _ in
            self?.handleMessageEdited(data)
        }

        socket?.on("message_deleted") { [weak self] data, _ in
            self?.handleMessageDeleted(data)
        }

        socket?.on("chat_badge_update") { [weak self] data, _ in
            self?.handleBadgeUpdate(data)
        }

        socket?.on("user_typing") { [weak self] data, _ in
            self?.handleTyping(data, isTyping: true)
        }

        socket?.on("user_stopped_typing") { [weak self] data, _ in
            self?.handleTyping(data, isTyping: false)
        }
    }

    private func handleConnect() {
        state = .connected
        // Rejoin all previously joined rooms
        for roomId in joinedRooms {
            socket?.emit("join_room", roomId)
        }
    }

    private func handleNewMessage(_ data: [Any]) {
        guard let dict = data.first as? [String: Any],
              let roomId = dict["roomId"] as? Int,
              let messageDict = dict["message"] as? [String: Any],
              let message = parseMessage(messageDict) else { return }

        Task { @MainActor in
            self.emit(.newMessage(roomId: roomId, message: message))
        }
    }

    private func handleMessageEdited(_ data: [Any]) {
        guard let dict = data.first as? [String: Any],
              let roomId = dict["roomId"] as? Int,
              let messageDict = dict["message"] as? [String: Any],
              let message = parseMessage(messageDict) else { return }

        Task { @MainActor in
            self.emit(.messageEdited(roomId: roomId, message: message))
        }
    }

    private func handleMessageDeleted(_ data: [Any]) {
        guard let dict = data.first as? [String: Any],
              let roomId = dict["roomId"] as? Int,
              let messageId = dict["messageId"] as? Int else { return }

        Task { @MainActor in
            self.emit(.messageDeleted(roomId: roomId, messageId: messageId))
        }
    }

    private func handleBadgeUpdate(_ data: [Any]) {
        guard let dict = data.first as? [String: Any],
              let roomId = dict["roomId"] as? Int else { return }

        Task { @MainActor in
            self.emit(.badgeUpdate(roomId: roomId))
        }
    }

    private func handleTyping(_ data: [Any], isTyping: Bool) {
        guard let dict = data.first as? [String: Any],
              let roomId = dict["roomId"] as? Int,
              let user = dict["user"] as? String else { return }

        Task { @MainActor in
            self.emit(.typing(roomId: roomId, handle: user, isTyping: isTyping))
        }
    }

    private func emit(_ event: ChatSocketEvent) {
        eventId += 1
        events.append(event)
        // Keep only recent events to prevent memory growth
        if events.count > 100 {
            events.removeFirst(50)
        }
    }

    private func parseMessage(_ dict: [String: Any]) -> ChatMessage? {
        guard let id = dict["id"] as? Int else { return nil }

        return ChatMessage(
            id: id,
            message: dict["message"] as? String,
            imagePath: dict["imagePath"] as? String ?? dict["image_path"] as? String,
            videoPath: dict["videoPath"] as? String ?? dict["video_path"] as? String,
            createdAt: dict["createdAt"] as? String ?? dict["created_at"] as? String,
            isScheduled: dict["isScheduled"] as? Bool ?? dict["is_scheduled"] as? Bool,
            userId: dict["userId"] as? Int ?? dict["user_id"] as? Int,
            handle: dict["handle"] as? String
        )
    }
}
