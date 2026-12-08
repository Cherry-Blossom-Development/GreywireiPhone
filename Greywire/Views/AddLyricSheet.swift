import SwiftUI

/// Sheet for adding a new lyric to a song.
struct AddLyricSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: LyricFormViewModel

    let onSave: (Lyric) -> Void
    let onSessionExpired: () -> Void

    init(songId: Int, onSave: @escaping (Lyric) -> Void, onSessionExpired: @escaping () -> Void) {
        self._viewModel = State(initialValue: LyricFormViewModel(songId: songId))
        self.onSave = onSave
        self.onSessionExpired = onSessionExpired
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Lyric content...", text: $viewModel.content, axis: .vertical)
                        .font(.greywireBody)
                        .lineLimit(5...15)
                }

                Section {
                    Picker("Section", selection: $viewModel.sectionType) {
                        ForEach(LyricSectionType.allCases, id: \.self) { type in
                            Text(type.displayName).tag(type)
                        }
                    }

                    TextField("Order (optional)", text: $viewModel.sectionOrder)
                        .font(.greywireBody)
                        .keyboardType(.numberPad)
                }

                Section {
                    TextField("Mood (optional)", text: $viewModel.mood)
                        .font(.greywireBody)

                    TextField("Notes (optional)", text: $viewModel.notes, axis: .vertical)
                        .font(.greywireBody)
                        .lineLimit(2...4)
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
            .navigationTitle("Add Lyric")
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
        .accessibilityIdentifier("add-lyric-sheet")
    }
}
