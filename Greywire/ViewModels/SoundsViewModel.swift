import Foundation

@MainActor
@Observable
final class SoundsViewModel {
    var sounds: [Sound] = []
    var pedalDefinitions: [PedalDefinition] = []
    var isLoading = false
    var errorMessage: String?
    var sessionExpired = false

    /// Sound currently being deleted
    var deletingId: Int?

    /// Sound count for display
    var soundCount: Int { sounds.count }

    func load() async {
        isLoading = true
        errorMessage = nil

        // Load sounds and pedal definitions in parallel
        async let soundsResult = APIClient.shared.getSounds()
        async let pedalsResult = APIClient.shared.getPedalDefinitions()

        let (sr, pr) = await (soundsResult, pedalsResult)

        isLoading = false

        switch sr {
        case .success(let response):
            sounds = response.sounds
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            errorMessage = message
        }

        switch pr {
        case .success(let response):
            pedalDefinitions = response.pedals
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            if errorMessage == nil { errorMessage = message }
        }
    }

    func createSound(name: String, description: String?) async -> Sound? {
        // Create a sound with all pedals at default settings
        let defaultSettings = pedalDefinitions.map { pedal in
            PedalSettings(
                pedalModel: pedal.model,
                enabled: false,
                parameters: defaultParameters(for: pedal)
            )
        }

        let result = await APIClient.shared.createSound(
            name: name,
            description: description,
            pedalSettings: defaultSettings
        )

        switch result {
        case .success(let response):
            sounds.insert(response.sound, at: 0)
            return response.sound
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
            return nil
        }
    }

    func deleteSound(id: Int) async {
        guard deletingId == nil else { return }

        deletingId = id
        let result = await APIClient.shared.deleteSound(id: id)
        deletingId = nil

        switch result {
        case .success:
            sounds.removeAll { $0.id == id }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    /// Create default parameter values for a pedal.
    private func defaultParameters(for pedal: PedalDefinition) -> [String: ParameterValue] {
        var params: [String: ParameterValue] = [:]
        for param in pedal.parameters {
            switch param.type {
            case .knob:
                // Default to middle value
                let mid = ((param.maxValue ?? 10) + (param.minValue ?? 0)) / 2
                params[param.key] = .number(mid)
            case .toggle:
                params[param.key] = .boolean(false)
            case .selector:
                // Default to first option
                if let first = param.options?.first {
                    params[param.key] = .string(first)
                }
            }
        }
        return params
    }

    func clearError() {
        errorMessage = nil
    }
}
