import SwiftUI

/// Sheet for editing an existing song.
struct EditSongSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = SongFormViewModel()

    let song: Song
    let onSave: (Song) -> Void
    let onSessionExpired: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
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
            .navigationTitle("Edit Song")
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
            .onAppear {
                viewModel.loadForEdit(song)
            }
            .onChange(of: viewModel.saved) { _, saved in
                if saved, let updatedSong = viewModel.savedSong {
                    onSave(updatedSong)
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
        .accessibilityIdentifier("edit-song-sheet")
    }
}
