import Foundation

/// Skill levels the backend accepts.
let skillLevels: [(value: String, label: String)] = [
    ("beginner", "Beginner"),
    ("intermediate", "Intermediate"),
    ("advanced", "Advanced"),
    ("professional", "Professional")
]

@MainActor
@Observable
final class ProfileInstrumentViewModel {
    /// The user_instruments row to edit, or nil to add.
    let rowId: Int?

    var existing: ProfileInstrument?
    var choices: [Instrument] = []
    var instrumentId: Int?
    var skillLevel: String?
    var yearsPlaying: String = ""
    var isPrimary = false

    var isLoaded = false
    var isLoading = false
    var isSaving = false
    var done = false
    var loadError: String?
    var errorMessage: String?
    var sessionExpired = false

    var isNew: Bool { existing == nil }

    init(rowId: Int?) {
        self.rowId = rowId
    }

    func load() async {
        guard !isLoaded, !isLoading else { return }

        isLoading = true
        loadError = nil

        // Load profile to get current instruments
        let profileResult = await APIClient.shared.getProfile()

        guard case .success(let profileResponse) = profileResult else {
            isLoading = false
            if case .error(let message, let unauthorized, _, _) = profileResult {
                if unauthorized {
                    sessionExpired = true
                } else {
                    loadError = message
                }
            }
            return
        }

        let currentInstruments = profileResponse.user.musician?.instruments ?? []

        if let rowId {
            // Editing an existing instrument
            if let existing = currentInstruments.first(where: { $0.id == rowId }) {
                self.existing = existing
                self.instrumentId = existing.instrumentId
                self.skillLevel = existing.skillLevel
                self.yearsPlaying = existing.yearsPlaying.map { String($0) } ?? ""
                self.isPrimary = existing.isPrimary ?? false
                isLoading = false
                isLoaded = true
            } else {
                isLoading = false
                loadError = "This instrument is no longer on your profile."
            }
            return
        }

        // Adding a new instrument - load instrument choices
        let instrumentsResult = await APIClient.shared.getInstruments()

        isLoading = false

        switch instrumentsResult {
        case .success(let response):
            let takenIds = Set(currentInstruments.map { $0.instrumentId })
            choices = response.instruments.filter { !takenIds.contains($0.id) }
            // First instrument added is the main one
            isPrimary = currentInstruments.isEmpty
            isLoaded = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                loadError = message
            }
        }
    }

    func setInstrument(_ id: Int?) {
        instrumentId = id
        errorMessage = nil
    }

    func setSkillLevel(_ level: String?) {
        skillLevel = level
    }

    func setYearsPlaying(_ value: String) {
        // Only allow digits, max 3
        yearsPlaying = String(value.filter { $0.isNumber }.prefix(3))
        errorMessage = nil
    }

    func save() async {
        guard !isSaving, isLoaded else { return }

        if isNew && instrumentId == nil {
            errorMessage = "Choose an instrument."
            return
        }

        let years = yearsPlaying.isEmpty ? nil : Int(yearsPlaying)
        if let years, years > 100 {
            errorMessage = "Years playing must be a whole number from 0 to 100."
            return
        }

        isSaving = true
        errorMessage = nil

        let result: AuthResult<MusicianUpdateResponse>

        if let existing {
            result = await APIClient.shared.updateInstrument(
                id: existing.id,
                skillLevel: skillLevel,
                yearsPlaying: years,
                isPrimary: isPrimary
            )
        } else {
            result = await APIClient.shared.addInstrument(
                instrumentId: instrumentId!,
                skillLevel: skillLevel,
                yearsPlaying: years,
                isPrimary: isPrimary
            )
        }

        isSaving = false

        switch result {
        case .success:
            done = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func remove() async {
        guard let existing, !isSaving else { return }

        isSaving = true
        errorMessage = nil

        let result = await APIClient.shared.removeInstrument(id: existing.id)

        isSaving = false

        switch result {
        case .success:
            done = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }
}
