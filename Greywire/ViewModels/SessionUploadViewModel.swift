import Foundation
import UniformTypeIdentifiers

/// Maximum upload size (100 MB, nginx's limit).
let maxUploadBytes: Int64 = 99 * 1024 * 1024

/// Session type for upload.
enum UploadType: String, CaseIterable {
    case band
    case individual

    var label: String {
        switch self {
        case .band: return "Band practice"
        case .individual: return "Solo take"
        }
    }
}

/// A picked audio file for upload.
struct PickedAudio {
    let url: URL
    let fileName: String
    let size: Int64
}

@MainActor
@Observable
final class SessionUploadViewModel {
    var picked: PickedAudio?
    var isPreparing = false
    var name = ""
    var nameTyped = false
    var nameSuggestions: [String] = []
    var uploadType: UploadType = .band
    var bands: [Band] = []
    var bandId: Int?
    var instruments: [Instrument] = []
    var instrumentId: Int?
    var recordedAt: Date = Date()
    var isUploading = false
    var errorMessage: String?
    var paywallMessage: String?
    var uploadedSession: Session?
    var sessionExpired = false

    private var fileName: String?
    private var commonName: String?
    private var suggestionsBandId: Int?

    var canUpload: Bool {
        picked != nil && !isPreparing && !isUploading
    }

    func load() async {
        // Load bands and instruments in parallel
        async let bandsResult = APIClient.shared.getBands()
        async let instrumentsResult = APIClient.shared.getInstruments()

        let (br, ir) = await (bandsResult, instrumentsResult)

        switch br {
        case .success(let response):
            // Filter to active bands only
            bands = response.bands.filter { $0.status != "invited" }
            if bandId == nil, bands.count == 1 {
                bandId = bands.first?.id
            }
        case .error(_, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
        }

        switch ir {
        case .success(let response):
            instruments = response.instruments
        case .error(_, _, _, _):
            break // Not critical
        }

        // Load suggestions for the selected band
        if let bandId {
            await loadSuggestions(for: bandId)
        } else if bands.count > 1 {
            // Start with the user's most used band
            let suggestionsResult = await APIClient.shared.getPracticeSuggestions(bandId: nil)
            if case .success(let suggestions) = suggestionsResult,
               let defaultBandId = suggestions.defaultBandId,
               bands.contains(where: { $0.id == defaultBandId }) {
                self.bandId = defaultBandId
                await loadSuggestions(for: defaultBandId)
            }
        }
    }

    private func loadSuggestions(for bandId: Int) async {
        guard bandId != suggestionsBandId else { return }
        suggestionsBandId = bandId

        let result = await APIClient.shared.getPracticeSuggestions(bandId: bandId)
        if case .success(let suggestions) = result {
            commonName = suggestions.commonNames?.first
            nameSuggestions = suggestions.commonNames ?? []
            fillName()
        }
    }

    private func fillName() {
        guard !nameTyped else { return }
        if uploadType == .band, let commonName {
            name = commonName
        } else if let fileName {
            name = fileName
        }
    }

    func pick(url: URL) async {
        isPreparing = true
        errorMessage = nil

        // Start accessing the security-scoped resource
        guard url.startAccessingSecurityScopedResource() else {
            isPreparing = false
            errorMessage = "Couldn't access that file"
            return
        }

        defer { url.stopAccessingSecurityScopedResource() }

        do {
            // Copy to temp directory
            let tempDir = FileManager.default.temporaryDirectory
            let tempURL = tempDir.appendingPathComponent(url.lastPathComponent)

            // Remove existing file if any
            try? FileManager.default.removeItem(at: tempURL)

            // Copy the file
            try FileManager.default.copyItem(at: url, to: tempURL)

            // Get file size
            let attrs = try FileManager.default.attributesOfItem(atPath: tempURL.path)
            let size = attrs[.size] as? Int64 ?? 0

            if size > maxUploadBytes {
                try? FileManager.default.removeItem(at: tempURL)
                let mb = Int(size / (1024 * 1024))
                isPreparing = false
                errorMessage = "This file is \(mb) MB, which is over the 100 MB upload limit. Try exporting it as an MP3 or another compressed format."
                return
            }

            let newFileName = url.deletingPathExtension().lastPathComponent
            self.fileName = newFileName
            picked = PickedAudio(url: tempURL, fileName: url.lastPathComponent, size: size)
            isPreparing = false
            fillName()
        } catch {
            isPreparing = false
            errorMessage = "Couldn't open that file"
        }
    }

    /// Set a recording file directly (from AudioRecorderService)
    func setRecording(url: URL) {
        isPreparing = true
        errorMessage = nil

        do {
            // Get file size
            let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
            let size = attrs[.size] as? Int64 ?? 0

            if size > maxUploadBytes {
                let mb = Int(size / (1024 * 1024))
                isPreparing = false
                errorMessage = "This recording is \(mb) MB, which is over the 100 MB limit."
                return
            }

            let newFileName = "Recording"
            self.fileName = newFileName
            picked = PickedAudio(url: url, fileName: url.lastPathComponent, size: size)
            isPreparing = false
            fillName()
        } catch {
            isPreparing = false
            errorMessage = "Couldn't access the recording"
        }
    }

    func setName(_ newName: String) {
        name = newName
        nameTyped = !newName.isEmpty
    }

    func setType(_ type: UploadType) {
        uploadType = type
        fillName()
    }

    func setBand(_ id: Int?) {
        bandId = id
        if let id {
            Task {
                await loadSuggestions(for: id)
            }
        }
    }

    func upload() async {
        guard let picked, canUpload else { return }

        isUploading = true
        errorMessage = nil

        // Format date as YYYY-MM-DD
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        dateFormatter.timeZone = TimeZone(identifier: "UTC")
        let recordedAtStr = dateFormatter.string(from: recordedAt)

        let result = await APIClient.shared.uploadSession(
            fileURL: picked.url,
            name: name.trimmingCharacters(in: .whitespaces),
            sessionType: uploadType.rawValue,
            recordedAt: recordedAtStr,
            bandId: uploadType == .band ? bandId : nil,
            instrumentId: uploadType == .individual ? instrumentId : nil
        )

        isUploading = false

        switch result {
        case .success(let response):
            uploadedSession = response.session
            discard()
        case .error(let message, let unauthorized, let requiresSubscription, _):
            if unauthorized {
                sessionExpired = true
            } else if requiresSubscription {
                paywallMessage = message
            } else {
                errorMessage = message
            }
        }
    }

    func discard() {
        if let picked {
            try? FileManager.default.removeItem(at: picked.url)
        }
        self.picked = nil
    }

    func paywallShown() {
        paywallMessage = nil
    }
}
