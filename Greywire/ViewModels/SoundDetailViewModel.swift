import Foundation

@MainActor
@Observable
final class SoundDetailViewModel {
    let soundId: Int
    var sound: Sound?
    var pedalDefinitions: [PedalDefinition] = []
    var isLoading = false
    var isSaving = false
    var isDeleting = false
    var errorMessage: String?
    var sessionExpired = false
    var deleted = false

    /// Track original state to detect changes
    private var originalSound: Sound?

    /// Whether there are unsaved changes
    var hasChanges: Bool {
        guard let sound, let original = originalSound else { return false }
        return sound.name != original.name ||
               sound.description != original.description ||
               sound.pedalSettings != original.pedalSettings
    }

    init(soundId: Int) {
        self.soundId = soundId
    }

    func load() async {
        isLoading = true
        errorMessage = nil

        // Load sound and pedal definitions in parallel
        async let soundResult = APIClient.shared.getSound(id: soundId)
        async let pedalsResult = APIClient.shared.getPedalDefinitions()

        let (sr, pr) = await (soundResult, pedalsResult)

        isLoading = false

        switch sr {
        case .success(let response):
            sound = response.sound
            originalSound = response.sound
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

    func save() async {
        guard let sound, hasChanges, !isSaving else { return }

        isSaving = true
        errorMessage = nil

        let result = await APIClient.shared.updateSound(
            id: soundId,
            name: sound.name,
            description: sound.description,
            pedalSettings: sound.pedalSettings
        )

        isSaving = false

        switch result {
        case .success(let response):
            self.sound = response.sound
            originalSound = response.sound
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func deleteSound() async {
        guard !isDeleting else { return }

        isDeleting = true
        errorMessage = nil

        let result = await APIClient.shared.deleteSound(id: soundId)

        isDeleting = false

        switch result {
        case .success:
            deleted = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    // MARK: - Sound Editing

    func updateName(_ name: String) {
        sound?.name = name
    }

    func updateDescription(_ description: String?) {
        sound?.description = description
    }

    func togglePedal(_ model: String, enabled: Bool) {
        guard let index = sound?.pedalSettings.firstIndex(where: { $0.pedalModel == model }) else { return }
        sound?.pedalSettings[index].enabled = enabled
    }

    func updateParameter(_ model: String, key: String, value: ParameterValue) {
        guard let index = sound?.pedalSettings.firstIndex(where: { $0.pedalModel == model }) else { return }
        sound?.pedalSettings[index].parameters[key] = value
    }

    /// Get the pedal definition for a model.
    func definition(for model: String) -> PedalDefinition? {
        pedalDefinitions.first { $0.model == model }
    }

    /// Get or create pedal settings for a model.
    func settings(for model: String) -> PedalSettings? {
        sound?.pedalSettings.first { $0.pedalModel == model }
    }

    /// Ensure all pedals have settings (add missing ones with defaults).
    func ensureAllPedalsHaveSettings() {
        guard var sound else { return }

        let existingModels = Set(sound.pedalSettings.map { $0.pedalModel })

        for pedal in pedalDefinitions {
            if !existingModels.contains(pedal.model) {
                let settings = PedalSettings(
                    pedalModel: pedal.model,
                    enabled: false,
                    parameters: defaultParameters(for: pedal)
                )
                sound.pedalSettings.append(settings)
            }
        }

        self.sound = sound
    }

    private func defaultParameters(for pedal: PedalDefinition) -> [String: ParameterValue] {
        var params: [String: ParameterValue] = [:]
        for param in pedal.parameters {
            switch param.type {
            case .knob:
                let mid = ((param.maxValue ?? 10) + (param.minValue ?? 0)) / 2
                params[param.key] = .number(mid)
            case .toggle:
                params[param.key] = .boolean(false)
            case .selector:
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
