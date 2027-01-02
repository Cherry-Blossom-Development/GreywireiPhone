import SwiftUI

struct SoundDetailView: View {
    @State private var viewModel: SoundDetailViewModel
    @State private var showEditName = false
    @State private var showDeleteConfirm = false
    @Environment(\.dismiss) private var dismiss

    let onSessionExpired: () -> Void
    let onDismiss: () -> Void

    init(soundId: Int, onSessionExpired: @escaping () -> Void, onDismiss: @escaping () -> Void) {
        _viewModel = State(initialValue: SoundDetailViewModel(soundId: soundId))
        self.onSessionExpired = onSessionExpired
        self.onDismiss = onDismiss
    }

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.isLoading && viewModel.sound == nil {
                ProgressView()
                    .tint(Color.greywireCopper)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = viewModel.errorMessage, viewModel.sound == nil {
                VStack {
                    Text(error)
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireError)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let sound = viewModel.sound {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Spacer().frame(height: 24)

                        // Sound name and description
                        SoundInfoSection(
                            sound: sound,
                            onEditName: { showEditName = true }
                        )

                        Spacer().frame(height: 24)
                        SectionDivider()

                        // Pedal settings
                        Eyebrow("Pedal settings")
                        SectionHeading("Configure your sound")
                        Spacer().frame(height: 16)

                        ForEach(viewModel.pedalDefinitions) { pedal in
                            PedalSettingsCard(
                                pedal: pedal,
                                settings: viewModel.settings(for: pedal.model),
                                onToggle: { enabled in
                                    viewModel.togglePedal(pedal.model, enabled: enabled)
                                },
                                onParameterChange: { key, value in
                                    viewModel.updateParameter(pedal.model, key: key, value: value)
                                }
                            )
                            .accessibilityIdentifier("pedal-card-\(pedal.model)")

                            Spacer().frame(height: 16)
                        }

                        // Error message
                        if let error = viewModel.errorMessage {
                            Text(error)
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireError)
                            Spacer().frame(height: 16)
                        }

                        Spacer().frame(height: 24)
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: 632, alignment: .center)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .navigationTitle(viewModel.sound?.name ?? "Sound")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireSurface, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                HStack(spacing: 16) {
                    // Delete button
                    Button(action: { showDeleteConfirm = true }) {
                        Image(systemName: "trash")
                            .foregroundStyle(Color.greywireError)
                    }
                    .accessibilityIdentifier("delete-sound-button")

                    // Save button (only shown when changes exist)
                    if viewModel.hasChanges {
                        Button(action: {
                            Task { await viewModel.save() }
                        }) {
                            if viewModel.isSaving {
                                ProgressView()
                                    .tint(Color.greywireCopper)
                            } else {
                                Text("Save")
                                    .foregroundStyle(Color.greywireCopper)
                            }
                        }
                        .disabled(viewModel.isSaving)
                        .accessibilityIdentifier("save-sound-button")
                    }
                }
            }
        }
        .accessibilityIdentifier("sound-detail-screen")
        .task {
            await viewModel.load()
            viewModel.ensureAllPedalsHaveSettings()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired { onSessionExpired() }
        }
        .onChange(of: viewModel.deleted) { _, deleted in
            if deleted {
                onDismiss()
                dismiss()
            }
        }
        .sheet(isPresented: $showEditName) {
            SoundFormSheet(
                pedalDefinitions: viewModel.pedalDefinitions,
                existingName: viewModel.sound?.name,
                existingDescription: viewModel.sound?.description,
                onSave: { name, description in
                    viewModel.updateName(name)
                    viewModel.updateDescription(description)
                    showEditName = false
                }
            )
        }
        .alert("Delete Sound", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) {
                Task { await viewModel.deleteSound() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to delete this sound?")
        }
    }
}

// MARK: - Sound Info Section

private struct SoundInfoSection: View {
    let sound: Sound
    let onEditName: () -> Void

    var body: some View {
        Button(action: onEditName) {
            GreywireCard {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(sound.name)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)

                        if let description = sound.description, !description.isEmpty {
                            Text(description)
                                .font(.greywireBody)
                                .foregroundStyle(Color.greywireMuted)
                        } else {
                            Text("Tap to add a description")
                                .font(.greywireBody)
                                .foregroundStyle(Color.greywireMuted)
                                .italic()
                        }
                    }

                    Spacer()

                    Image(systemName: "pencil")
                        .font(.caption)
                        .foregroundStyle(Color.greywireMuted)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Pedal Settings Card

struct PedalSettingsCard: View {
    let pedal: PedalDefinition
    let settings: PedalSettings?
    let onToggle: (Bool) -> Void
    let onParameterChange: (String, ParameterValue) -> Void

    private var isEnabled: Bool {
        settings?.enabled ?? false
    }

    var body: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 0) {
                // Header with toggle
                HStack {
                    // Pedal illustration
                    Image(pedal.model)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 48, height: 48)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(pedal.displayName)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)

                        Text(isEnabled ? "Enabled" : "Disabled")
                            .font(.greywireCaption)
                            .foregroundStyle(isEnabled ? Color.greywireSignal : Color.greywireMuted)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { isEnabled },
                        set: { onToggle($0) }
                    ))
                    .tint(Color.greywireCopper)
                    .labelsHidden()
                }

                // Parameter controls (only shown when enabled)
                if isEnabled {
                    Spacer().frame(height: 16)

                    ForEach(pedal.parameters, id: \.key) { param in
                        ParameterControl(
                            parameter: param,
                            value: settings?.parameters[param.key],
                            onChange: { value in
                                onParameterChange(param.key, value)
                            }
                        )
                        .accessibilityIdentifier("param-\(pedal.model)-\(param.key)")
                    }
                }
            }
        }
    }
}

// MARK: - Parameter Control

struct ParameterControl: View {
    let parameter: ParameterDefinition
    let value: ParameterValue?
    let onChange: (ParameterValue) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch parameter.type {
            case .knob:
                KnobControl(
                    name: parameter.displayName,
                    value: value?.doubleValue ?? 5.0,
                    minValue: parameter.minValue ?? 0,
                    maxValue: parameter.maxValue ?? 10,
                    onChange: { onChange(.number($0)) }
                )

            case .toggle:
                ToggleControl(
                    name: parameter.displayName,
                    isOn: value?.boolValue ?? false,
                    onChange: { onChange(.boolean($0)) }
                )

            case .selector:
                SelectorControl(
                    name: parameter.displayName,
                    options: parameter.options ?? [],
                    selected: value?.stringValue ?? parameter.options?.first ?? "",
                    onChange: { onChange(.string($0)) }
                )
            }
        }
        .padding(.bottom, 12)
    }
}

// MARK: - Knob Control

private struct KnobControl: View {
    let name: String
    let value: Double
    let minValue: Double
    let maxValue: Double
    let onChange: (Double) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(name)
                    .font(.greywireCaption)
                    .foregroundStyle(Color.greywireMuted)

                Spacer()

                Text(String(format: "%.1f", value))
                    .font(.greywireMonoSmall)
                    .foregroundStyle(Color.greywireText)
            }

            Slider(
                value: Binding(
                    get: { value },
                    set: { onChange($0) }
                ),
                in: minValue...maxValue,
                step: 0.1
            )
            .tint(Color.greywireCopper)
        }
    }
}

// MARK: - Toggle Control

private struct ToggleControl: View {
    let name: String
    let isOn: Bool
    let onChange: (Bool) -> Void

    var body: some View {
        HStack {
            Text(name)
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireMuted)

            Spacer()

            Toggle("", isOn: Binding(
                get: { isOn },
                set: { onChange($0) }
            ))
            .tint(Color.greywireCopper)
            .labelsHidden()
        }
    }
}

// MARK: - Selector Control

private struct SelectorControl: View {
    let name: String
    let options: [String]
    let selected: String
    let onChange: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name)
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireMuted)

            HStack(spacing: 8) {
                ForEach(options, id: \.self) { option in
                    Button(action: { onChange(option) }) {
                        Text(option.capitalized)
                            .font(.greywireCaption)
                            .foregroundStyle(selected == option ? Color.greywireOnCopper : Color.greywireText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(selected == option ? Color.greywireCopper : Color.clear)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .strokeBorder(selected == option ? Color.clear : Color.greywireLine, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
