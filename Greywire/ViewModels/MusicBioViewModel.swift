import Foundation

@MainActor
@Observable
final class MusicBioViewModel {
    var musician: MusicianProfile?
    var bio: String = ""
    var isLoading = false
    var isSaving = false
    var saved = false
    var loadError: String?
    var errorMessage: String?
    var sessionExpired = false

    /// The original bio as loaded, to send back unchanged if the user didn't edit.
    private var originalBio: String?

    func load() async {
        guard musician == nil, !isLoading else { return }

        isLoading = true
        loadError = nil

        let result = await APIClient.shared.getProfile()

        isLoading = false

        switch result {
        case .success(let response):
            musician = response.user.musician
            originalBio = response.user.musician?.bio
            // Strip HTML for display in a plain text editor.
            // The backend accepts plain text and will handle it appropriately.
            bio = stripHtml(response.user.musician?.bio)
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                loadError = message
            }
        }
    }

    func save() async {
        guard let musician = musician else { return }
        guard !isSaving else { return }

        isSaving = true
        errorMessage = nil

        // If the bio hasn't changed (after stripping), send the original HTML back.
        // Otherwise, send the new plain text.
        let bioToSave: String
        if stripHtml(originalBio) == bio {
            bioToSave = originalBio ?? ""
        } else {
            bioToSave = bio.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let result = await APIClient.shared.updateMusicianProfile(
            bio: bioToSave,
            musicianOnly: musician.musicianOnly ?? false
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

    /// Strips HTML tags from a string for plain text display.
    private func stripHtml(_ html: String?) -> String {
        guard let html = html, !html.isEmpty else { return "" }

        // Try to use AttributedString for HTML parsing
        if let data = html.data(using: .utf8),
           let attributed = try? NSAttributedString(
               data: data,
               options: [
                   .documentType: NSAttributedString.DocumentType.html,
                   .characterEncoding: String.Encoding.utf8.rawValue
               ],
               documentAttributes: nil
           ) {
            return attributed.string.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // Fallback: simple regex-based tag stripping
        return html
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
