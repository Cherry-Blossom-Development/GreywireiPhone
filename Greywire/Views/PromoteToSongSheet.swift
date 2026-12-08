import SwiftUI

/// Sheet for promoting a standalone idea to a full song.
struct PromoteToSongSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: PromoteToSongViewModel

    let onSave: (Song) -> Void
    let onSessionExpired: () -> Void

    init(idea: Lyric, onSave: @escaping (Song) -> Void, onSessionExpired: @escaping () -> Void) {
        self._viewModel = State(initialValue: PromoteToSongViewModel(idea: idea))
        self.onSave = onSave
        self.onSessionExpired = onSessionExpired
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Song Details")) {
                    TextField("Title", text: $viewModel.title)
                        .font(.greywireBody)

                    TextField("Description (optional)", text: $viewModel.description, axis: .vertical)
                        .font(.greywireBody)
                        .lineLimit(3...6)

                    TextField("Genre (optional)", text: $viewModel.genre)
                        .font(.greywireBody)
                }

                Section {
                    Picker("Status", selection: $viewModel.status) {
                        ForEach(SongStatus.allCases, id: \.self) { status in
                            Text(status.displayName).tag(status)
                        }
                    }

                    Picker("Visibility", selection: $viewModel.visibility) {
                        ForEach(SongVisibility.allCases, id: \.self) { vis in
                            Text(vis.displayName).tag(vis)
                        }
                    }

                    DatePicker("Song Date", selection: $viewModel.songDate, displayedComponents: .date)
                }

                Section(header: Text("Original Idea")) {
                    Text(viewModel.idea.content)
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireMuted)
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
            .navigationTitle("Promote to Song")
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
                    Button("Create") {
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
                if saved, let song = viewModel.savedSong {
                    onSave(song)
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
        .presentationDetents([.large])
        .accessibilityIdentifier("promote-to-song-sheet")
    }
}
