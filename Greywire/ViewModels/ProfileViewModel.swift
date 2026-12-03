import Foundation

@MainActor
@Observable
final class ProfileViewModel {
    var profile: Profile?
    var isLoading = false
    var isRefreshing = false
    var errorMessage: String?
    var isSavingMusician = false
    var musicianError: String?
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

    /// "Show only my Musician Profile": hides the About section from others on Greywire.
    func setMusicianOnly(_ musicianOnly: Bool) async {
        guard let musician = profile?.musician else { return }
        guard !isSavingMusician else { return }

        isSavingMusician = true
        musicianError = nil

        let result = await APIClient.shared.updateMusicianProfile(
            bio: musician.bio ?? "",
            musicianOnly: musicianOnly
        )

        isSavingMusician = false

        switch result {
        case .success(let response):
            if let newMusician = response.musician {
                // Update the profile with the new musician data
                profile = Profile(
                    id: profile!.id,
                    handle: profile!.handle,
                    firstName: profile!.firstName,
                    lastName: profile!.lastName,
                    email: profile!.email,
                    bio: profile!.bio,
                    workBio: profile!.workBio,
                    photoPath: profile!.photoPath,
                    createdAt: profile!.createdAt,
                    friendCount: profile!.friendCount,
                    musician: newMusician
                )
            }
        case .error(let message, let unauthorized, _):
            if unauthorized {
                sessionExpired = true
            } else {
                musicianError = message
            }
        }
    }
}
