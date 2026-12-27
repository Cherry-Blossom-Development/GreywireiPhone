import Foundation

@MainActor
@Observable
final class ProfileEditViewModel {
    var profile: Profile?
    var firstName = ""
    var lastName = ""
    var bio = ""
    var isLoading = false
    var isSaving = false
    var saved = false
    var errorMessage: String?
    var sessionExpired = false

    func load() async {
        guard profile == nil else { return }

        isLoading = true
        errorMessage = nil

        let result = await APIClient.shared.getProfile()

        isLoading = false

        switch result {
        case .success(let response):
            profile = response.user
            firstName = response.user.firstName ?? ""
            lastName = response.user.lastName ?? ""
            bio = response.user.bio ?? ""
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func save() async {
        guard let profile, !isSaving else { return }

        isSaving = true
        errorMessage = nil

        let result = await APIClient.shared.updateProfile(
            firstName: firstName.trimmingCharacters(in: .whitespaces),
            lastName: lastName.trimmingCharacters(in: .whitespaces),
            bio: bio,
            workBio: profile.workBio
        )

        isSaving = false

        switch result {
        case .success:
            saved = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }
}
