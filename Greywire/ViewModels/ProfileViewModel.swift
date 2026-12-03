import Foundation

@MainActor
@Observable
final class ProfileViewModel {
    var profile: Profile?
    var isLoading = false
    var isRefreshing = false
    var errorMessage: String?
    var sessionExpired = false

    func load(refreshing: Bool = false) async {
        isLoading = true
        isRefreshing = refreshing
        errorMessage = nil

        let result = await APIClient.shared.getProfile()

        isLoading = false
        isRefreshing = false

        switch result {
        case .success(let response):
            profile = response.user
        case .error(let message, let unauthorized, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }
}
