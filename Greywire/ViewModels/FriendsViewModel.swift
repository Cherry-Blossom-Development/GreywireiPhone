import Foundation

@MainActor
@Observable
final class FriendsViewModel {
    var friends: [Friend] = []
    var requests: [FriendRequest] = []
    var sentRequests: [SentFriendRequest] = []
    var blocked: [FoundUser] = []

    // Find state
    var findQuery = ""
    var foundQuery: String?
    var found: [FoundUser] = []
    var isSearching = false
    var sending: Set<Int> = []

    var isLoading = false
    var errorMessage: String?
    var sessionExpired = false

    /// Currently selected section
    var selectedSection: FriendsSection = .friends

    /// Count of pending incoming requests (for badge)
    var requestCount: Int { requests.count }

    // Message a friend state
    var openingDmFor: Int?
    var dmReady: ChatRoom?

    /// Debounce task for search
    private var searchTask: Task<Void, Never>?

    func load() async {
        isLoading = true
        errorMessage = nil

        // Load all data in parallel
        async let friendsResult = APIClient.shared.getFriends()
        async let requestsResult = APIClient.shared.getFriendRequests()
        async let sentResult = APIClient.shared.getSentRequests()
        async let blockedResult = APIClient.shared.getBlockedUsers()

        let (fr, rr, sr, br) = await (friendsResult, requestsResult, sentResult, blockedResult)

        isLoading = false

        // Process friends
        switch fr {
        case .success(let response):
            friends = response.friends
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            errorMessage = message
        }

        // Process incoming requests
        switch rr {
        case .success(let response):
            requests = response.requests
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            if errorMessage == nil { errorMessage = message }
        }

        // Process sent requests
        switch sr {
        case .success(let response):
            sentRequests = response.sent
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            if errorMessage == nil { errorMessage = message }
        }

        // Process blocked users
        switch br {
        case .success(let response):
            blocked = response.blocked
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            if errorMessage == nil { errorMessage = message }
        }

        // Mark requests as seen
        let _ = await APIClient.shared.markFriendRequestsSeen()
    }

    func acceptRequest(_ request: FriendRequest) async {
        let result = await APIClient.shared.acceptFriendRequest(userId: request.id)

        switch result {
        case .success:
            // Move from requests to friends
            requests.removeAll { $0.id == request.id }
            let newFriend = Friend(
                id: request.id,
                handle: request.handle,
                firstName: request.firstName,
                lastName: request.lastName,
                photoPath: request.photoPath,
                friendsSince: ISO8601DateFormatter().string(from: Date()),
                isOnline: nil
            )
            friends.insert(newFriend, at: 0)
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func declineRequest(_ request: FriendRequest) async {
        let result = await APIClient.shared.declineFriendRequest(userId: request.id)

        switch result {
        case .success:
            requests.removeAll { $0.id == request.id }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func cancelSentRequest(_ request: SentFriendRequest) async {
        let result = await APIClient.shared.cancelFriendRequest(userId: request.id)

        switch result {
        case .success:
            sentRequests.removeAll { $0.id == request.id }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func removeFriend(_ friend: Friend) async {
        let result = await APIClient.shared.removeFriend(userId: friend.id)

        switch result {
        case .success:
            friends.removeAll { $0.id == friend.id }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func clearError() {
        errorMessage = nil
    }

    // MARK: - Find

    func setFindQuery(_ query: String) {
        findQuery = query
        errorMessage = nil

        // Cancel any pending search
        searchTask?.cancel()

        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if trimmed.count < 2 {
            found = []
            foundQuery = nil
            isSearching = false
            return
        }

        // Debounce: wait 400ms after typing stops
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            await search(trimmed)
        }
    }

    private func search(_ query: String) async {
        isSearching = true
        errorMessage = nil

        let result = await APIClient.shared.findUsers(query: query)

        guard !Task.isCancelled else { return }
        isSearching = false

        switch result {
        case .success(let response):
            found = response.users
            foundQuery = query
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func sendRequest(to person: FoundUser) async {
        guard !sending.contains(person.id) else { return }

        sending.insert(person.id)
        errorMessage = nil

        let result = await APIClient.shared.sendFriendRequest(userId: person.id)

        sending.remove(person.id)

        switch result {
        case .success:
            // Remove from search results
            found.removeAll { $0.id == person.id }
            // Add to sent requests
            let sent = SentFriendRequest(
                id: person.id,
                handle: person.handle,
                firstName: person.firstName,
                lastName: person.lastName,
                photoPath: person.photoPath,
                requestedAt: ISO8601DateFormatter().string(from: Date())
            )
            sentRequests.insert(sent, at: 0)
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    // MARK: - Message a Friend

    func messageFriend(_ friend: Friend) async {
        guard openingDmFor == nil else { return }

        openingDmFor = friend.id
        errorMessage = nil

        let result = await APIClient.shared.startDm(userId: friend.id)

        openingDmFor = nil

        switch result {
        case .success(let response):
            if let room = response.room {
                dmReady = room
            } else {
                errorMessage = "Couldn't open the conversation"
            }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func clearDmReady() {
        dmReady = nil
    }

    // MARK: - Blocked

    func unblock(_ person: FoundUser) async {
        let result = await APIClient.shared.unblockUser(userId: person.id)

        switch result {
        case .success:
            blocked.removeAll { $0.id == person.id }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }
}

// MARK: - Friends Section

enum FriendsSection: String, CaseIterable {
    case friends
    case requests
    case find
    case blocked

    var label: String {
        switch self {
        case .friends: "Friends"
        case .requests: "Requests"
        case .find: "Find"
        case .blocked: "Blocked"
        }
    }
}
