import Foundation

@MainActor
@Observable
final class UserProfileViewModel {
    let handle: String

    var profile: Profile?
    var isLoading = false
    var errorMessage: String?
    var sessionExpired = false

    /// Whether you've blocked this user; nil until known.
    var isBlocked: Bool?
    var blockBusy = false
    var blockError: String?

    /// Flag/report state.
    var flagBusy = false
    var flagError: String?
    var flagSent = false

    init(handle: String) {
        self.handle = handle
    }

    func load() async {
        guard !isLoading else { return }

        isLoading = true
        errorMessage = nil

        // Load profile and blocked list in parallel
        async let profileResult = APIClient.shared.getUserProfile(handle: handle)
        async let blockedResult = APIClient.shared.getBlockedUsers()

        let (pr, br) = await (profileResult, blockedResult)

        isLoading = false

        switch pr {
        case .success(let response):
            profile = response.user

            // Check if this user is blocked
            if case .success(let blockedResponse) = br {
                isBlocked = blockedResponse.blocked.contains { $0.id == response.user.id }
            } else {
                isBlocked = false
            }

        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func block() async {
        guard let profile, !blockBusy else { return }

        blockBusy = true
        blockError = nil

        let result = await APIClient.shared.blockUser(userId: profile.id)

        blockBusy = false

        switch result {
        case .success:
            isBlocked = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                blockError = message
            }
        }
    }

    func unblock() async {
        guard let profile, !blockBusy else { return }

        blockBusy = true
        blockError = nil

        let result = await APIClient.shared.unblockUser(userId: profile.id)

        blockBusy = false

        switch result {
        case .success:
            isBlocked = false
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                blockError = message
            }
        }
    }

    func flag(reason: String?) async {
        guard let profile, !flagBusy, !flagSent else { return }

        flagBusy = true
        flagError = nil

        let result = await APIClient.shared.flagContent(
            contentType: "user",
            contentId: profile.id,
            reason: reason?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true ? nil : reason?.trimmingCharacters(in: .whitespacesAndNewlines)
        )

        flagBusy = false

        switch result {
        case .success:
            flagSent = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                flagError = message
            }
        }
    }
}
