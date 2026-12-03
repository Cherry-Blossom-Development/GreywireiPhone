import SwiftUI

/// Add or edit an instrument on the Musician Profile.
struct ProfileInstrumentView: View {
    @State private var viewModel: ProfileInstrumentViewModel
    @State private var showRemoveConfirm = false
    @Environment(\.dismiss) private var dismiss

    let onDone: () -> Void
    let onSessionExpired: () -> Void

    init(rowId: Int?, onDone: @escaping () -> Void, onSessionExpired: @escaping () -> Void) {
        self._viewModel = State(initialValue: ProfileInstrumentViewModel(rowId: rowId))
        self.onDone = onDone
        self.onSessionExpired = onSessionExpired
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 24)

                Eyebrow("Musician profile")
                Text(viewModel.existing?.name ?? "Add an instrument")
                    .font(.greywireHeadline)
                    .foregroundStyle(Color.greywireText)
                    .accessibilityAddTraits(.isHeader)

                Spacer().frame(height: 24)

                if !viewModel.isLoaded {
                    if viewModel.isLoading {
                        ProgressView()
                            .tint(Color.greywireCopper)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    if let error = viewModel.loadError {
                        Text(error)
                            .font(.greywireBody)
                            .foregroundStyle(Color.red)
                            .accessibilityIdentifier("instrument-edit-error")
                    }
                } else {
                    editForm
                }

                Spacer().frame(height: 40)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: 520, alignment: .center)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .navigationTitle(viewModel.isNew ? "Add instrument" : "Edit instrument")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireBg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationBarBackButtonHidden(viewModel.isSaving)
        .accessibilityIdentifier("instrument-edit-screen")
        .task {
            await viewModel.load()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired {
                onSessionExpired()
            }
        }
        .onChange(of: viewModel.done) { _, done in
            if done {
                onDone()
            }
        }
        .confirmationDialog(
            "Remove \(viewModel.existing?.name ?? "this instrument")?",
            isPresented: $showRemoveConfirm,
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                Task { await viewModel.remove() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It will no longer show on your Musician Profile.")
        }
    }

    @ViewBuilder
    private var editForm: some View {
        let enabled = !viewModel.isSaving

        // Instrument picker (when adding)
        if viewModel.isNew {
            if viewModel.choices.isEmpty {
                Text("Every instrument on the list is already on your profile.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
            } else {
                instrumentPicker(enabled: enabled)
                Spacer().frame(height: 16)
            }
        }

        // Skill level picker
        skillLevelPicker(enabled: enabled)
        Spacer().frame(height: 16)

        // Years playing
        VStack(alignment: .leading, spacing: 8) {
            Text("Years playing (optional)")
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireMuted)

            TextField("", text: Binding(
                get: { viewModel.yearsPlaying },
                set: { viewModel.setYearsPlaying($0) }
            ))
            .keyboardType(.numberPad)
            .textFieldStyle(GreywireTextFieldStyle())
            .disabled(!enabled)
            .accessibilityIdentifier("years-playing-input")
        }
        Spacer().frame(height: 16)

        // Main instrument toggle
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Main instrument")
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)

                Text("Shown first, marked Main.")
                    .font(.greywireCaption)
                    .foregroundStyle(Color.greywireMuted)
            }

            Spacer()

            Toggle("", isOn: $viewModel.isPrimary)
                .toggleStyle(SwitchToggleStyle(tint: Color.greywireCopper))
                .disabled(!enabled)
                .accessibilityIdentifier("primary-instrument-switch")
        }

        // Error message
        if let error = viewModel.errorMessage {
            Spacer().frame(height: 16)
            Text(error)
                .font(.greywireBody)
                .foregroundStyle(Color.red)
                .accessibilityIdentifier("instrument-edit-error")
        }

        Spacer().frame(height: 24)

        // Save button
        GreywireButton(
            title: viewModel.isSaving ? "Saving..." : (viewModel.isNew ? "Add instrument" : "Save"),
            action: { Task { await viewModel.save() } },
            isLoading: viewModel.isSaving,
            isEnabled: enabled && (viewModel.existing != nil || viewModel.instrumentId != nil)
        )
        .accessibilityIdentifier("instrument-save-button")

        // Remove button (when editing)
        if !viewModel.isNew {
            Spacer().frame(height: 12)

            Button {
                showRemoveConfirm = true
            } label: {
                Text("Remove instrument")
                    .font(.spaceGrotesk(14, weight: .medium))
                    .foregroundStyle(Color.red)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(
                        Capsule()
                            .strokeBorder(Color.greywireLine, lineWidth: 1)
                    )
            }
            .disabled(!enabled)
            .accessibilityIdentifier("remove-instrument-button")
        }
    }

    private func instrumentPicker(enabled: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Instrument")
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireMuted)

            Menu {
                ForEach(viewModel.choices) { instrument in
                    Button(instrument.name) {
                        viewModel.setInstrument(instrument.id)
                    }
                }
            } label: {
                HStack {
                    Text(viewModel.choices.first { $0.id == viewModel.instrumentId }?.name ?? "Choose an instrument")
                        .font(.greywireBody)
                        .foregroundStyle(viewModel.instrumentId == nil ? Color.greywireMuted : Color.greywireText)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundStyle(Color.greywireMuted)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Color.greywireSurface)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.greywireLine, lineWidth: 1)
                )
            }
            .disabled(!enabled)
            .accessibilityIdentifier("instrument-choice-picker")
        }
    }

    private func skillLevelPicker(enabled: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Skill level (optional)")
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireMuted)

            Menu {
                Button("Not set") {
                    viewModel.setSkillLevel(nil)
                }
                ForEach(skillLevels, id: \.value) { level in
                    Button(level.label) {
                        viewModel.setSkillLevel(level.value)
                    }
                }
            } label: {
                HStack {
                    let label = skillLevels.first { $0.value == viewModel.skillLevel }?.label ?? "Not set"
                    Text(label)
                        .font(.greywireBody)
                        .foregroundStyle(viewModel.skillLevel == nil ? Color.greywireMuted : Color.greywireText)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundStyle(Color.greywireMuted)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Color.greywireSurface)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.greywireLine, lineWidth: 1)
                )
            }
            .disabled(!enabled)
            .accessibilityIdentifier("skill-level-picker")
        }
    }
}
