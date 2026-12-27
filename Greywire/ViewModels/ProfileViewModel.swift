import Foundation
import SwiftUI
import PhotosUI

@MainActor
@Observable
final class ProfileViewModel {
    var profile: Profile?
    var isLoading = false
    var isRefreshing = false
    var errorMessage: String?
    var isSavingMusician = false
    var musicianError: String?
    var isSavingPhoto = false
    var photoError: String?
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
        case .error(let message, let unauthorized, _, _):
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
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                musicianError = message
            }
        }
    }

    // MARK: - Photo Upload

    func uploadPhoto(item: PhotosPickerItem) async {
        guard !isSavingPhoto else { return }

        isSavingPhoto = true
        photoError = nil

        // Load the image data from the picker item
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            isSavingPhoto = false
            photoError = "Couldn't read the image"
            return
        }

        // Resize and compress the image
        guard let jpeg = resizeAndCompressImage(data: data) else {
            isSavingPhoto = false
            photoError = "That file isn't an image the app can read."
            return
        }

        let result = await APIClient.shared.uploadPhoto(jpeg: jpeg)

        isSavingPhoto = false

        switch result {
        case .success(let response):
            // Update the profile with the new photo path
            if let newPath = response.photoPath, let currentProfile = profile {
                profile = Profile(
                    id: currentProfile.id,
                    handle: currentProfile.handle,
                    firstName: currentProfile.firstName,
                    lastName: currentProfile.lastName,
                    email: currentProfile.email,
                    bio: currentProfile.bio,
                    workBio: currentProfile.workBio,
                    photoPath: newPath,
                    createdAt: currentProfile.createdAt,
                    friendCount: currentProfile.friendCount,
                    musician: currentProfile.musician
                )
            }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                photoError = message
            }
        }
    }

    func removePhoto() async {
        guard !isSavingPhoto else { return }

        isSavingPhoto = true
        photoError = nil

        let result = await APIClient.shared.removePhoto()

        isSavingPhoto = false

        switch result {
        case .success:
            // Update the profile to remove the photo path
            if let currentProfile = profile {
                profile = Profile(
                    id: currentProfile.id,
                    handle: currentProfile.handle,
                    firstName: currentProfile.firstName,
                    lastName: currentProfile.lastName,
                    email: currentProfile.email,
                    bio: currentProfile.bio,
                    workBio: currentProfile.workBio,
                    photoPath: nil,
                    createdAt: currentProfile.createdAt,
                    friendCount: currentProfile.friendCount,
                    musician: currentProfile.musician
                )
            }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                photoError = message
            }
        }
    }

    /// Resize image to max 1024px on longest side and compress to JPEG 85%.
    private func resizeAndCompressImage(data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return nil }

        let maxSize: CGFloat = 1024
        let size = image.size

        // Calculate scale to fit within maxSize
        let scale: CGFloat
        if size.width > maxSize || size.height > maxSize {
            scale = min(maxSize / size.width, maxSize / size.height)
        } else {
            scale = 1.0
        }

        let newSize = CGSize(width: size.width * scale, height: size.height * scale)

        // Resize the image
        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }

        // Compress to JPEG
        return resized.jpegData(compressionQuality: 0.85)
    }
}
