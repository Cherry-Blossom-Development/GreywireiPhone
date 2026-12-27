import SwiftUI

/// Lyric Lab: manage songs and standalone lyric ideas.
struct LyricLabView: View {
    enum Tab: String, CaseIterable {
        case songs = "Songs"
        case ideas = "Ideas"
    }

    @State private var viewModel = LyricLabViewModel()
    @State private var selectedTab: Tab = .songs

    // Sheets
    @State private var showNewSongSheet = false
    @State private var showQuickIdeaSheet = false
    @State private var selectedSong: Song?
    @State private var editingSong: Song?
    @State private var editingIdea: Lyric?
    @State private var promotingIdea: Lyric?

    // Delete confirmations
    @State private var songToDelete: Song?
    @State private var showDeleteSongConfirm = false
    @State private var ideaToDelete: Lyric?
    @State private var showDeleteIdeaConfirm = false

    let onSessionExpired: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Tab picker
            Picker("Tab", selection: $selectedTab) {
                ForEach(Tab.allCases, id: \.self) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            // Content
            if viewModel.isLoading {
                Spacer()
                ProgressView()
                    .tint(Color.greywireCopper)
                Spacer()
            } else {
                switch selectedTab {
                case .songs:
                    songsTab
                case .ideas:
                    ideasTab
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .navigationTitle("Lyric Lab")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireSurface, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        showQuickIdeaSheet = true
                    } label: {
                        Label("Quick Idea", systemImage: "lightbulb")
                    }
                    Button {
                        showNewSongSheet = true
                    } label: {
                        Label("New Song", systemImage: "music.note.list")
                    }
                } label: {
                    Image(systemName: "plus")
                        .foregroundStyle(Color.greywireCopper)
                }
                .accessibilityIdentifier("lyric-lab-add-button")
            }
        }
        .accessibilityIdentifier("lyric-lab-screen")
        .task {
            await AnalyticsService.shared.recordFeature(.lyrics)
            await viewModel.load()
        }
        .refreshable {
            await viewModel.load()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired {
                onSessionExpired()
            }
        }
        .sheet(isPresented: $showNewSongSheet) {
            NewSongSheet { song in
                viewModel.addSong(song)
            } onSessionExpired: {
                onSessionExpired()
            }
        }
        .sheet(isPresented: $showQuickIdeaSheet) {
            QuickIdeaSheet { idea in
                viewModel.addIdea(idea)
            } onSessionExpired: {
                onSessionExpired()
            }
        }
        .sheet(item: $selectedSong) { song in
            NavigationStack {
                SongDetailView(
                    songId: song.id,
                    onUpdate: { viewModel.updateSong($0) },
                    onDelete: { viewModel.songs.removeAll { $0.id == song.id } },
                    onSessionExpired: onSessionExpired
                )
            }
        }
        .sheet(item: $editingSong) { song in
            EditSongSheet(song: song) { updated in
                viewModel.updateSong(updated)
            } onSessionExpired: {
                onSessionExpired()
            }
        }
        .sheet(item: $editingIdea) { idea in
            EditIdeaSheet(idea: idea) { updated in
                viewModel.updateIdea(updated)
            } onSessionExpired: {
                onSessionExpired()
            }
        }
        .sheet(item: $promotingIdea) { idea in
            PromoteToSongSheet(idea: idea) { song in
                viewModel.addSong(song)
                viewModel.removeIdea(idea)
                selectedSong = song
            } onSessionExpired: {
                onSessionExpired()
            }
        }
        .confirmationDialog("Delete Song", isPresented: $showDeleteSongConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let song = songToDelete {
                    Task { await viewModel.deleteSong(song) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let song = songToDelete {
                Text("Delete \"\(song.title)\" and all its lyrics?")
            }
        }
        .confirmationDialog("Delete Idea", isPresented: $showDeleteIdeaConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let idea = ideaToDelete {
                    Task { await viewModel.deleteIdea(idea) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Delete this lyric idea?")
        }
    }

    // MARK: - Songs Tab

    @ViewBuilder
    private var songsTab: some View {
        if viewModel.mySongs.isEmpty && viewModel.collaborations.isEmpty {
            emptyStateView(
                icon: "music.note.list",
                title: "No Songs Yet",
                message: "Create your first song to start organizing your lyrics."
            )
        } else {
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

                    if !viewModel.mySongs.isEmpty {
                        Eyebrow("My Songs")
                            .padding(.horizontal, 16)
                        Spacer().frame(height: 8)
                        ForEach(viewModel.mySongs) { song in
                            songRow(song)
                        }
                        Spacer().frame(height: 24)
                    }

                    if !viewModel.collaborations.isEmpty {
                        Eyebrow("Collaborations")
                            .padding(.horizontal, 16)
                        Spacer().frame(height: 8)
                        ForEach(viewModel.collaborations) { song in
                            songRow(song)
                        }
                    }

                    Spacer().frame(height: 24)
                }
                .frame(maxWidth: 632, alignment: .center)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func songRow(_ song: Song) -> some View {
        Button {
            editingSong = song
        } label: {
            GreywireCard {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(song.title)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)
                            .lineLimit(1)
                        Spacer()
                        songStatusBadge(song.songStatus)
                    }

                    if let description = song.description, !description.isEmpty {
                        Text(description)
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                            .lineLimit(2)
                    }

                    HStack(spacing: 8) {
                        if let genre = song.genre, !genre.isEmpty {
                            Text(genre)
                                .font(.greywireCaption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.greywireSurface2)
                                .foregroundStyle(Color.greywireMuted)
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                        }

                        if let role = song.collaboratorRole {
                            Text(role.displayName)
                                .font(.greywireCaption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.greywireCopper.opacity(0.2))
                                .foregroundStyle(Color.greywireCopper)
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                        }

                        Spacer()

                        if let count = song.lyricCount, count > 0 {
                            HStack(spacing: 4) {
                                Image(systemName: "text.quote")
                                    .font(.caption2)
                                Text("\(count)")
                                    .font(.greywireCaption)
                            }
                            .foregroundStyle(Color.greywireMuted)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                editingSong = song
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            Button {
                selectedSong = song
            } label: {
                Label("View Lyrics", systemImage: "text.quote")
            }
            Divider()
            Button(role: .destructive) {
                songToDelete = song
                showDeleteSongConfirm = true
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .accessibilityIdentifier("song-\(song.id)")
    }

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

    // MARK: - Ideas Tab

    @ViewBuilder
    private var ideasTab: some View {
        if viewModel.ideas.isEmpty {
            emptyStateView(
                icon: "lightbulb",
                title: "No Ideas Yet",
                message: "Capture quick lyric ideas that you can later organize into songs."
            )
        } else {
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

                    ForEach(viewModel.ideas) { idea in
                        ideaRow(idea)
                    }

                    Spacer().frame(height: 24)
                }
                .frame(maxWidth: 632, alignment: .center)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func ideaRow(_ idea: Lyric) -> some View {
        Button {
            editingIdea = idea
        } label: {
            GreywireCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text(idea.contentPreview)
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireText)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 8) {
                        if let mood = idea.mood, !mood.isEmpty {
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

                        lyricStatusBadge(idea.lyricStatus)

                        Spacer()

                        if let date = idea.createdAt {
                            Text(formatDate(date))
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                editingIdea = idea
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            Button {
                promotingIdea = idea
            } label: {
                Label("Promote to Song", systemImage: "music.note.list")
            }
            Divider()
            Button(role: .destructive) {
                ideaToDelete = idea
                showDeleteIdeaConfirm = true
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .accessibilityIdentifier("idea-\(idea.id)")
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

    private func emptyStateView(icon: String, title: String, message: String) -> some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: icon)
                .font(.system(size: 48))
                .foregroundStyle(Color.greywireMuted)
            Text(title)
                .font(.greywireHeadline)
                .foregroundStyle(Color.greywireText)
            Text(message)
                .font(.greywireBody)
                .foregroundStyle(Color.greywireMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func formatDate(_ dateString: String) -> String {
        String(dateString.prefix(10))
    }
}
