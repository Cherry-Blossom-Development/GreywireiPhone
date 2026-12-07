import SwiftUI

/// Edit the music bio for the Musician Profile.
struct MusicBioView: View {
    @State private var viewModel = MusicBioViewModel()
    @Environment(\.dismiss) private var dismiss
    let onSaved: () -> Void
    let onSessionExpired: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 24)

                Eyebrow("Musician profile")
                Text("Your music bio")
                    .font(.greywireHeadline)
                    .foregroundStyle(Color.greywireText)
                    .accessibilityAddTraits(.isHeader)

                Spacer().frame(height: 8)

                Text("What you play, who you play with, what you're into. Shown on your Musician Profile.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)

                Spacer().frame(height: 24)

                if viewModel.musician == nil {
                    if viewModel.isLoading {
                        ProgressView()
                            .tint(Color.greywireCopper)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    if let error = viewModel.loadError {
                        Text(error)
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireError)
                            .accessibilityIdentifier("music-bio-error")
                    }
                } else {
                    bioEditor
                }

                Spacer().frame(height: 40)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: 520, alignment: .center)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .navigationTitle("Music bio")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireBg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationBarBackButtonHidden(viewModel.isSaving)
        .accessibilityIdentifier("music-bio-screen")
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
    private var bioEditor: some View {
        // Bio text editor
        TextEditor(text: $viewModel.bio)
            .scrollContentBackground(.hidden)
            .background(Color.greywireSurface)
            .foregroundStyle(Color.greywireText)
            .font(.greywireBody)
            .frame(minHeight: 160)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.greywireLine, lineWidth: 1)
            )
            .disabled(viewModel.isSaving)
            .accessibilityIdentifier("music-bio-input")

        // Error message
        if let error = viewModel.errorMessage {
            Spacer().frame(height: 16)
            Text(error)
                .font(.greywireBody)
                .foregroundStyle(Color.greywireError)
                .accessibilityIdentifier("music-bio-error")
        }

        Spacer().frame(height: 24)

        // Save button
        GreywireButton(
            title: viewModel.isSaving ? "Saving..." : "Save",
            action: { Task { await viewModel.save() } },
            isLoading: viewModel.isSaving,
            isEnabled: !viewModel.isSaving
        )
        .accessibilityIdentifier("music-bio-save-button")
    }
}
