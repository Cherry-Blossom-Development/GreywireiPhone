import SwiftUI

/// Edit the user's first name, last name and About bio.
struct ProfileEditView: View {
    @State private var viewModel = ProfileEditViewModel()
    @Environment(\.dismiss) private var dismiss
    let onSaved: () -> Void
    let onSessionExpired: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 24)

                Eyebrow("Profile")
                Text("Your name and bio")
                    .font(.greywireHeadline)
                    .foregroundStyle(Color.greywireText)
                    .accessibilityAddTraits(.isHeader)

                Spacer().frame(height: 8)

                Text("Shown on your profile, in Friends and in Chat. Leave both blank to show your @handle instead.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)

                Spacer().frame(height: 24)

                if viewModel.profile == nil {
                    if viewModel.isLoading {
                        ProgressView()
                            .tint(Color.greywireCopper)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.greywireBody)
                            .foregroundStyle(Color.red)
                            .accessibilityIdentifier("profile-edit-error")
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
        .navigationTitle("Edit profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireBg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationBarBackButtonHidden(viewModel.isSaving)
        .accessibilityIdentifier("profile-edit-screen")
        .task {
            await viewModel.load()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired {
                onSessionExpired()
            }
        }
        .onChange(of: viewModel.saved) { _, saved in
            if saved {
                onSaved()
            }
        }
    }

    @ViewBuilder
    private var editForm: some View {
        // First name
        VStack(alignment: .leading, spacing: 8) {
            Text("First name")
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireMuted)

            TextField("", text: $viewModel.firstName)
                .textFieldStyle(GreywireTextFieldStyle())
                .disabled(viewModel.isSaving)
                .accessibilityIdentifier("edit-first-name-input")
        }

        Spacer().frame(height: 16)

        // Last name
        VStack(alignment: .leading, spacing: 8) {
            Text("Last name")
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireMuted)

            TextField("", text: $viewModel.lastName)
                .textFieldStyle(GreywireTextFieldStyle())
                .disabled(viewModel.isSaving)
                .accessibilityIdentifier("edit-last-name-input")
        }

        Spacer().frame(height: 32)

        // About bio
        Eyebrow("About")
        Text("Your bio, shown in the About section of your profile.")
            .font(.greywireBody)
            .foregroundStyle(Color.greywireMuted)

        Spacer().frame(height: 16)

        TextEditor(text: $viewModel.bio)
            .scrollContentBackground(.hidden)
            .background(Color.greywireSurface)
            .foregroundStyle(Color.greywireText)
            .font(.greywireBody)
            .frame(minHeight: 120)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.greywireLine, lineWidth: 1)
            )
            .disabled(viewModel.isSaving)
            .accessibilityIdentifier("edit-bio-input")

        // Error message
        if let error = viewModel.errorMessage {
            Spacer().frame(height: 16)
            Text(error)
                .font(.greywireBody)
                .foregroundStyle(Color.red)
                .accessibilityIdentifier("profile-edit-error")
        }

        Spacer().frame(height: 24)

        // Save button
        GreywireButton(
            title: viewModel.isSaving ? "Saving..." : "Save",
            action: { Task { await viewModel.save() } },
            isLoading: viewModel.isSaving,
            isEnabled: !viewModel.isSaving
        )
        .accessibilityIdentifier("profile-save-button")
    }
}

// MARK: - Greywire Text Field Style

struct GreywireTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color.greywireSurface)
            .foregroundStyle(Color.greywireText)
            .font(.greywireBody)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.greywireLine, lineWidth: 1)
            )
    }
}
