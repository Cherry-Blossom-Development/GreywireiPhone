import Foundation

@MainActor
@Observable
final class ProfileBandViewModel {
    /// The user_band_history row to edit, or nil to add.
    let rowId: Int?

    var existing: ProfileBand?
    var bandName: String = ""
    var role: String = ""
    var startYear: String = ""
    var endYear: String = ""
    var isCurrent = false

    var isLoaded = false
    var isLoading = false
    var isSaving = false
    var done = false
    var loadError: String?
    var errorMessage: String?
    var sessionExpired = false

    var isNew: Bool { existing == nil }

    private let currentYear = Calendar.current.component(.year, from: Date())
    private var maxYear: Int { currentYear + 1 }

    init(rowId: Int?) {
        self.rowId = rowId
    }

    func load() async {
        guard !isLoaded, !isLoading else { return }

        isLoading = true
        loadError = nil

        let result = await APIClient.shared.getProfile()

        isLoading = false

        switch result {
        case .success(let response):
            let currentBands = response.user.musician?.bands ?? []

            if let rowId {
                // Editing an existing band
                if let existing = currentBands.first(where: { $0.id == rowId }) {
                    self.existing = existing
                    self.bandName = existing.bandName
                    self.role = existing.role ?? ""
                    self.startYear = existing.startYear.map { String($0) } ?? ""
                    self.endYear = existing.endYear.map { String($0) } ?? ""
                    self.isCurrent = existing.isCurrent ?? false
                    isLoaded = true
                } else {
                    loadError = "This band is no longer on your profile."
                }
            } else {
                // Adding a new band
                isLoaded = true
            }

        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                loadError = message
            }
        }
    }

    func setBandName(_ value: String) {
        // Max 100 characters
        bandName = String(value.prefix(100))
        errorMessage = nil
    }

    func setRole(_ value: String) {
        // Max 100 characters
        role = String(value.prefix(100))
    }

    func setStartYear(_ value: String) {
        // Only allow digits, max 4
        startYear = String(value.filter { $0.isNumber }.prefix(4))
        errorMessage = nil
    }

    func setEndYear(_ value: String) {
        // Only allow digits, max 4
        endYear = String(value.filter { $0.isNumber }.prefix(4))
        errorMessage = nil
    }

    func setCurrent(_ value: Bool) {
        isCurrent = value
        if value {
            endYear = ""
        }
    }

    func save() async {
        guard !isSaving, isLoaded else { return }

        let name = bandName.trimmingCharacters(in: .whitespaces)
        if name.isEmpty {
            errorMessage = "Enter the band's name."
            return
        }

        let start = startYear.isEmpty ? nil : Int(startYear)
        let end = endYear.isEmpty ? nil : Int(endYear)

        // Validate years
        let years = [start, end].compactMap { $0 }
        if years.contains(where: { $0 < 1900 || $0 > maxYear }) {
            errorMessage = "Years must be between 1900 and \(maxYear)."
            return
        }

        if let start, let end, end < start {
            errorMessage = "The end year must be after the start year."
            return
        }

        isSaving = true
        errorMessage = nil

        let roleValue = role.trimmingCharacters(in: .whitespaces)
        let result: AuthResult<MusicianUpdateResponse>

        if let existing {
            result = await APIClient.shared.updateBand(
                id: existing.id,
                bandName: name,
                role: roleValue.isEmpty ? nil : roleValue,
                startYear: start,
                endYear: isCurrent ? nil : end,
                isCurrent: isCurrent
            )
        } else {
            result = await APIClient.shared.addBand(
                bandName: name,
                role: roleValue.isEmpty ? nil : roleValue,
                startYear: start,
                endYear: isCurrent ? nil : end,
                isCurrent: isCurrent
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

        let result = await APIClient.shared.removeBand(id: existing.id)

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
