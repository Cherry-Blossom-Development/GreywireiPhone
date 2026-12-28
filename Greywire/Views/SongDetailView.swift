import SwiftUI

/// Full song detail view showing all lyrics organized by section.
struct SongDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: SongDetailViewModel

    // Sheets
    @State private var showAddLyricSheet = false
    @State private var editingLyric: Lyric?
    @State private var showEditSongSheet = false

    // Delete confirmation
    @State private var lyricToDelete: Lyric?
    @State private var showDeleteLyricConfirm = false

    let onUpdate: (Song) -> Void
    let onDelete: () -> Void
    let onSessionExpired: () -> Void

    init(songId: Int, onUpdate: @escaping (Song) -> Void, onDelete: @escaping () -> Void, onSessionExpired: @escaping () -> Void) {
        self._viewModel = State(initialValue: SongDetailViewModel(songId: songId))
        self.onUpdate = onUpdate
        self.onDelete = onDelete
        self.onSessionExpired = onSessionExpired
    }

    var body: some View {
        Group {
            if viewModel.isLoading {
                VStack {
                    Spacer()
                    ProgressView()
                        .tint(Color.greywireCopper)
                    Spacer()
                }
            } else if let song = viewModel.song {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Spacer().frame(height: 16)

                        if let error = viewModel.errorMessage {
                            Text(error)
                                .font(.greywireBody)
                                .foregroundStyle(Color.greywireError)
                                .padding(.horizontal, 16)
                            Spacer().frame(height: 16)
                        }

                        // Song header card
                        songHeaderCard(song)
                            .padding(.horizontal, 16)

                        Spacer().frame(height: 24)

                        // Lyrics by section
                        if viewModel.lyrics.isEmpty {
                            emptyLyricsState
                        } else {
                            lyricsContent
                        }

                        Spacer().frame(height: 24)
                    }
                    .frame(maxWidth: 632, alignment: .center)
                    .frame(maxWidth: .infinity)
                }
            } else {
                VStack {
                    Spacer()
                    Text("Song not found")
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireMuted)
                    Spacer()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .navigationTitle(viewModel.song?.title ?? "Song")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireSurface, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") {
                    dismiss()
                }
                .foregroundStyle(Color.greywireMuted)
            }
            if viewModel.canEdit {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            showAddLyricSheet = true
                        } label: {
                            Label("Add Lyric", systemImage: "plus")
                        }
                        Button {
                            showEditSongSheet = true
                        } label: {
                            Label("Edit Song", systemImage: "pencil")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .foregroundStyle(Color.greywireCopper)
                    }
                }
            }
        }
        .task {
            await viewModel.load()
        }
        .refreshable {
            await viewModel.load()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired {
                dismiss()
                onSessionExpired()
            }
        }
        .sheet(isPresented: $showAddLyricSheet) {
            AddLyricSheet(songId: viewModel.songId) { lyric in
                viewModel.addLyric(lyric)
            } onSessionExpired: {
                onSessionExpired()
            }
        }
        .sheet(item: $editingLyric) { lyric in
            EditLyricSheet(songId: viewModel.songId, lyric: lyric) { updated in
                viewModel.updateLyric(updated)
            } onSessionExpired: {
                onSessionExpired()
            }
        }
        .sheet(isPresented: $showEditSongSheet) {
            if let song = viewModel.song {
                EditSongSheet(song: song) { updated in
                    viewModel.updateSong(updated)
                    onUpdate(updated)
                } onSessionExpired: {
                    onSessionExpired()
                }
            }
        }
        .confirmationDialog("Delete Lyric", isPresented: $showDeleteLyricConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let lyric = lyricToDelete {
                    Task { await viewModel.deleteLyric(lyric) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Delete this lyric?")
        }
        .accessibilityIdentifier("song-detail-screen")
    }

    // MARK: - Song Header

    private func songHeaderCard(_ song: Song) -> some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 12) {
                // Status and visibility
                HStack {
                    songStatusBadge(song.songStatus)
                    visibilityBadge(song.songVisibility)
                    Spacer()
                }

                if let description = song.description, !description.isEmpty {
                    Text(description)
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireMuted)
                }

                HStack(spacing: 16) {
                    if let genre = song.genre, !genre.isEmpty {
                        HStack(spacing: 4) {
                            Image(systemName: "music.note")
                                .font(.caption2)
                            Text(genre)
                                .font(.greywireCaption)
                        }
                        .foregroundStyle(Color.greywireMuted)
                    }

                    if let date = song.songDate {
                        HStack(spacing: 4) {
                            Image(systemName: "calendar")
                                .font(.caption2)
                            Text(formatDate(date))
                                .font(.greywireCaption)
                        }
                        .foregroundStyle(Color.greywireMuted)
                    }
                }

                // Collaborators
                if !viewModel.collaborators.isEmpty || viewModel.isOwner {
                    Divider()
                        .background(Color.greywireSurface2)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Collaborators")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)

                        ForEach(viewModel.collaborators, id: \.userId) { collab in
                            HStack {
                                Text("@\(collab.handle)")
                                    .font(.greywireBody)
                                    .foregroundStyle(Color.greywireText)
                                Spacer()
                                Text(collab.collaboratorRole.displayName)
                                    .font(.greywireCaption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.greywireCopper.opacity(0.2))
                                    .foregroundStyle(Color.greywireCopper)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))

                                // Remove button (owner only)
                                if viewModel.isOwner, let userId = collab.userId {
                                    Button {
                                        Task { await viewModel.removeCollaborator(userId: userId) }
                                    } label: {
                                        if viewModel.removingCollaboratorId == userId {
                                            ProgressView()
                                                .tint(Color.red)
                                                .scaleEffect(0.7)
                                        } else {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundStyle(Color.greywireMuted)
                                        }
                                    }
                                    .disabled(viewModel.removingCollaboratorId != nil)
                                    .accessibilityIdentifier("remove-collaborator-\(userId)")
                                }
                            }
                        }

                        // Add collaborator (owner only)
                        if viewModel.isOwner {
                            Divider()
                                .background(Color.greywireSurface2)
                                .padding(.vertical, 4)

                            HStack(spacing: 8) {
                                TextField("@username", text: $viewModel.addCollaboratorHandle)
                                    .textFieldStyle(GreywireTextFieldStyle())
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .accessibilityIdentifier("add-collaborator-input")

                                Picker("", selection: $viewModel.addCollaboratorRole) {
                                    Text("Viewer").tag(CollaboratorRole.viewer)
                                    Text("Editor").tag(CollaboratorRole.editor)
                                }
                                .pickerStyle(.menu)
                                .tint(Color.greywireCopper)

                                Button {
                                    Task { await viewModel.addCollaborator() }
                                } label: {
                                    if viewModel.isAddingCollaborator {
                                        ProgressView()
                                            .tint(Color.greywireCopper)
                                    } else {
                                        Image(systemName: "plus.circle.fill")
                                            .font(.title2)
                                            .foregroundStyle(
                                                viewModel.addCollaboratorHandle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                                    ? Color.greywireMuted
                                                    : Color.greywireCopper
                                            )
                                    }
                                }
                                .disabled(viewModel.addCollaboratorHandle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isAddingCollaborator)
                                .accessibilityIdentifier("add-collaborator-button")
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Lyrics Content

    @ViewBuilder
    private var emptyLyricsState: some View {
        VStack(spacing: 16) {
            Image(systemName: "text.quote")
                .font(.system(size: 48))
                .foregroundStyle(Color.greywireMuted)
            Text("No Lyrics Yet")
                .font(.greywireHeadline)
                .foregroundStyle(Color.greywireText)
            Text("Add your first lyric to this song.")
                .font(.greywireBody)
                .foregroundStyle(Color.greywireMuted)

            if viewModel.canEdit {
                Button {
                    showAddLyricSheet = true
                } label: {
                    Text("Add Lyric")
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireCopper)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }

    @ViewBuilder
    private var lyricsContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(viewModel.groupedLyrics, id: \.0) { sectionType, lyrics in
                // Section header
                Eyebrow(sectionType.displayName)
                    .padding(.horizontal, 16)
                Spacer().frame(height: 8)

                // Lyrics in this section
                ForEach(lyrics) { lyric in
                    lyricRow(lyric)
                }

                Spacer().frame(height: 16)
            }
        }
    }

    private func lyricRow(_ lyric: Lyric) -> some View {
        Button {
            if viewModel.canEdit {
                editingLyric = lyric
            }
        } label: {
            GreywireCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text(lyric.content)
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireText)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 8) {
                        if let order = lyric.sectionOrder {
                            Text("#\(order)")
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)
                        }

                        if let mood = lyric.mood, !mood.isEmpty {
                            HStack(spacing: 4) {
                                Image(systemName: "face.smiling")
                                    .font(.caption2)
                                Text(mood)
                                    .font(.greywireCaption)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.purple.opacity(0.2))
                            .foregroundStyle(.purple)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                        }

                        lyricStatusBadge(lyric.lyricStatus)

                        Spacer()
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .contextMenu {
            if viewModel.canEdit {
                Button {
                    editingLyric = lyric
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                Divider()
                Button(role: .destructive) {
                    lyricToDelete = lyric
                    showDeleteLyricConfirm = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
        .accessibilityIdentifier("lyric-\(lyric.id)")
    }

    // MARK: - Badges

    private func songStatusBadge(_ status: SongStatus) -> some View {
        let color: Color = switch status {
        case .idea: .gray
        case .writing: .blue
        case .complete: .greywireSignal
        case .recorded: .purple
        case .released: .greywireCopper
        }

        return Text(status.displayName)
            .font(.greywireCaption)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.2))
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private func visibilityBadge(_ visibility: SongVisibility) -> some View {
        let (icon, label): (String, String) = switch visibility {
        case .private: ("lock.fill", "Private")
        case .collaborators: ("person.2.fill", "Collaborators")
        case .public: ("globe", "Public")
        }

        return HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
            Text(label)
                .font(.greywireCaption)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.greywireSurface2)
        .foregroundStyle(Color.greywireMuted)
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private func lyricStatusBadge(_ status: LyricStatus) -> some View {
        let color: Color = switch status {
        case .draft: .gray
        case .inProgress: .blue
        case .complete: .greywireSignal
        case .archived: .greywireMuted
        }

        return Text(status.displayName)
            .font(.greywireCaption)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.2))
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    // MARK: - Helpers

    private func formatDate(_ dateString: String) -> String {
        String(dateString.prefix(10))
    }
}
