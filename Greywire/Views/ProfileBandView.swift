import SwiftUI

/// Add or edit a band on the Musician Profile (band history).
struct ProfileBandView: View {
    @State private var viewModel: ProfileBandViewModel
    @State private var showRemoveConfirm = false
    @Environment(\.dismiss) private var dismiss

    let onDone: () -> Void
    let onSessionExpired: () -> Void

    init(rowId: Int?, onDone: @escaping () -> Void, onSessionExpired: @escaping () -> Void) {
        self._viewModel = State(initialValue: ProfileBandViewModel(rowId: rowId))
        self.onDone = onDone
        self.onSessionExpired = onSessionExpired
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 24)

                Eyebrow("Musician profile")
                Text(viewModel.existing?.bandName ?? "Add a band")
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
                            .accessibilityIdentifier("band-edit-error")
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
        .navigationTitle(viewModel.isNew ? "Add band" : "Edit band")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireBg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationBarBackButtonHidden(viewModel.isSaving)
        .accessibilityIdentifier("band-edit-screen")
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
            "Remove \(viewModel.existing?.bandName ?? "this band")?",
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

        // Band name
        VStack(alignment: .leading, spacing: 8) {
            Text("Band name")
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireMuted)

            TextField("", text: Binding(
                get: { viewModel.bandName },
                set: { viewModel.setBandName($0) }
            ))
            .textFieldStyle(GreywireTextFieldStyle())
            .textInputAutocapitalization(.words)
            .disabled(!enabled)
            .accessibilityIdentifier("band-name-input")
        }
        Spacer().frame(height: 16)

        // Role
        VStack(alignment: .leading, spacing: 8) {
            Text("Role (optional)")
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireMuted)

            TextField("", text: Binding(
                get: { viewModel.role },
                set: { viewModel.setRole($0) }
            ))
            .textFieldStyle(GreywireTextFieldStyle())
            .textInputAutocapitalization(.words)
            .disabled(!enabled)
            .accessibilityIdentifier("band-role-input")
        }
        Spacer().frame(height: 16)

        // Years (side by side)
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Start year")
                    .font(.greywireCaption)
                    .foregroundStyle(Color.greywireMuted)

                TextField("", text: Binding(
                    get: { viewModel.startYear },
                    set: { viewModel.setStartYear($0) }
                ))
                .keyboardType(.numberPad)
                .textFieldStyle(GreywireTextFieldStyle())
                .disabled(!enabled)
                .accessibilityIdentifier("band-start-year-input")
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("End year")
                    .font(.greywireCaption)
                    .foregroundStyle(Color.greywireMuted)

                TextField("", text: Binding(
                    get: { viewModel.endYear },
                    set: { viewModel.setEndYear($0) }
                ))
                .keyboardType(.numberPad)
                .textFieldStyle(GreywireTextFieldStyle())
                .disabled(!enabled || viewModel.isCurrent)
                .accessibilityIdentifier("band-end-year-input")
            }
        }
        Spacer().frame(height: 16)

        // "I'm in this band now" toggle
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("I'm in this band now")
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)

                Text("Shown as \"to Present\".")
                    .font(.greywireCaption)
                    .foregroundStyle(Color.greywireMuted)
            }

            Spacer()

            Toggle("", isOn: Binding(
                get: { viewModel.isCurrent },
                set: { viewModel.setCurrent($0) }
            ))
            .toggleStyle(SwitchToggleStyle(tint: Color.greywireCopper))
            .disabled(!enabled)
            .accessibilityIdentifier("band-current-switch")
        }

        // Error message
        if let error = viewModel.errorMessage {
            Spacer().frame(height: 16)
            Text(error)
                .font(.greywireBody)
                .foregroundStyle(Color.red)
                .accessibilityIdentifier("band-edit-error")
        }

        Spacer().frame(height: 24)

        // Save button
        GreywireButton(
            title: viewModel.isSaving ? "Saving..." : (viewModel.isNew ? "Add band" : "Save"),
            action: { Task { await viewModel.save() } },
            isLoading: viewModel.isSaving,
            isEnabled: enabled
        )
        .accessibilityIdentifier("band-save-button")

        // Remove button (when editing)
        if !viewModel.isNew {
            Spacer().frame(height: 12)

            Button {
                showRemoveConfirm = true
            } label: {
                Text("Remove band")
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
            .accessibilityIdentifier("remove-band-button")
        }
    }
}
