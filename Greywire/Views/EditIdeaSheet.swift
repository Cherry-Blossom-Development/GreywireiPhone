import SwiftUI

/// Sheet for editing a standalone lyric idea.
struct EditIdeaSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: EditIdeaViewModel

    let onSave: (Lyric) -> Void
    let onSessionExpired: () -> Void

    init(idea: Lyric, onSave: @escaping (Lyric) -> Void, onSessionExpired: @escaping () -> Void) {
        self._viewModel = State(initialValue: EditIdeaViewModel(idea: idea))
        self.onSave = onSave
        self.onSessionExpired = onSessionExpired
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title (optional)", text: $viewModel.title)
                        .font(.greywireBody)

                    TextField("Your lyric idea...", text: $viewModel.content, axis: .vertical)
                        .font(.greywireBody)
                        .lineLimit(5...10)
                }

                Section {
                    TextField("Mood (optional)", text: $viewModel.mood)
                        .font(.greywireBody)

                    TextField("Notes (optional)", text: $viewModel.notes, axis: .vertical)
                        .font(.greywireBody)
                        .lineLimit(2...4)

                    Picker("Status", selection: $viewModel.status) {
                        ForEach(LyricStatus.allCases, id: \.self) { status in
                            Text(status.displayName).tag(status)
                        }
                    }
                }

                if let error = viewModel.errorMessage {
                    Section {
                        Text(error)
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireError)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.greywireBg)
            .navigationTitle("Edit Idea")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.greywireSurface, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Color.greywireMuted)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            await viewModel.save()
                        }
                    }
                    .disabled(!viewModel.canSave)
                    .foregroundStyle(viewModel.canSave ? Color.greywireCopper : Color.greywireMuted)
                }
            }
            .disabled(viewModel.isSaving)
            .overlay {
                if viewModel.isSaving {
                    ProgressView()
                        .tint(Color.greywireCopper)
                }
            }
            .onChange(of: viewModel.saved) { _, saved in
                if saved, let lyric = viewModel.savedLyric {
                    onSave(lyric)
                    dismiss()
                }
            }
            .onChange(of: viewModel.sessionExpired) { _, expired in
                if expired {
                    dismiss()
                    onSessionExpired()
                }
            }
        }
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("edit-idea-sheet")
    }
}
