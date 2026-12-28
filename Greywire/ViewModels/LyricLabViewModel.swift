import Foundation

@MainActor
@Observable
final class LyricLabViewModel {
    var songs: [Song] = []
    var ideas: [Lyric] = []
    var isLoading = true
    var errorMessage: String?
    var sessionExpired = false

    var mySongs: [Song] {
        songs.filter { !$0.isCollaboration }
    }

    var collaborations: [Song] {
        songs.filter { $0.isCollaboration }
    }

    func load() async {
        isLoading = true
        errorMessage = nil

        // Load songs
        let songsResult = await APIClient.shared.getSongs()
        switch songsResult {
        case .success(let response):
            songs = response.songs
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                isLoading = false
                return
            }
            errorMessage = message
        }

        // Load standalone lyrics (ideas)
        let ideasResult = await APIClient.shared.getStandaloneLyrics()
        switch ideasResult {
        case .success(let response):
            ideas = response.lyrics
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else if errorMessage == nil {
                errorMessage = message
            }
        }

        isLoading = false
    }

    func deleteSong(_ song: Song) async -> Bool {
        let result = await APIClient.shared.deleteSong(id: song.id)
        switch result {
        case .success:
            songs.removeAll { $0.id == song.id }
            return true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
            return false
        }
    }

    func deleteIdea(_ idea: Lyric) async -> Bool {
        let result = await APIClient.shared.deleteLyric(id: idea.id)
        switch result {
        case .success:
            ideas.removeAll { $0.id == idea.id }
            return true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
            return false
        }
    }

    func addSong(_ song: Song) {
        songs.insert(song, at: 0)
    }

    func updateSong(_ song: Song) {
        if let idx = songs.firstIndex(where: { $0.id == song.id }) {
            songs[idx] = song
        }
    }

    func addIdea(_ idea: Lyric) {
        ideas.insert(idea, at: 0)
    }

    func updateIdea(_ idea: Lyric) {
        if let idx = ideas.firstIndex(where: { $0.id == idea.id }) {
            ideas[idx] = idea
        }
    }

    func removeIdea(_ idea: Lyric) {
        ideas.removeAll { $0.id == idea.id }
    }
}

// MARK: - Song Detail ViewModel

@MainActor
@Observable
final class SongDetailViewModel {
    let songId: Int
    var song: Song?
    var lyrics: [Lyric] = []
    var collaborators: [SongCollaborator] = []
    var isLoading = true
    var errorMessage: String?
    var sessionExpired = false

    var canEdit: Bool {
        guard let song else { return false }
        if !song.isCollaboration { return true }
        return song.collaboratorRole == .editor
    }

    var groupedLyrics: [(LyricSectionType, [Lyric])] {
        let grouped = Dictionary(grouping: lyrics) { $0.lyricSectionType }
        let order: [LyricSectionType] = [.intro, .verse, .preChorus, .chorus, .bridge, .hook, .outro, .idea, .other]
        return order.compactMap { type in
            guard let items = grouped[type], !items.isEmpty else { return nil }
            let sorted = items.sorted { ($0.sectionOrder ?? 0) < ($1.sectionOrder ?? 0) }
            return (type, sorted)
        }
    }

    init(songId: Int) {
        self.songId = songId
    }

    func load() async {
        isLoading = true
        errorMessage = nil

        let result = await APIClient.shared.getSong(id: songId)

        isLoading = false

        switch result {
        case .success(let response):
            song = response.song
            lyrics = response.lyrics
            collaborators = response.collaborators
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func deleteLyric(_ lyric: Lyric) async -> Bool {
        let result = await APIClient.shared.deleteLyric(id: lyric.id)
        switch result {
        case .success:
            lyrics.removeAll { $0.id == lyric.id }
            return true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
            return false
        }
    }

    func addLyric(_ lyric: Lyric) {
        lyrics.append(lyric)
    }

    func updateLyric(_ lyric: Lyric) {
        if let idx = lyrics.firstIndex(where: { $0.id == lyric.id }) {
            lyrics[idx] = lyric
        }
    }

    func updateSong(_ song: Song) {
        self.song = song
    }

    // MARK: - Collaborators

    var isAddingCollaborator = false
    var addCollaboratorHandle = ""
    var addCollaboratorRole: CollaboratorRole = .viewer
    var removingCollaboratorId: Int?

    var isOwner: Bool {
        // The owner is the person who created the song (not a collaborator)
        guard let song else { return false }
        return !song.isCollaboration
    }

    func addCollaborator() async {
        let handle = addCollaboratorHandle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !handle.isEmpty, !isAddingCollaborator else { return }

        isAddingCollaborator = true
        errorMessage = nil

        let result = await APIClient.shared.addCollaborator(
            songId: songId,
            handle: handle,
            role: addCollaboratorRole.rawValue
        )

        isAddingCollaborator = false

        switch result {
        case .success:
            addCollaboratorHandle = ""
            addCollaboratorRole = .viewer
            await load() // Reload to get updated collaborator list
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func removeCollaborator(userId: Int) async {
        guard removingCollaboratorId == nil else { return }

        removingCollaboratorId = userId
        errorMessage = nil

        let result = await APIClient.shared.removeCollaborator(songId: songId, userId: userId)

        removingCollaboratorId = nil

        switch result {
        case .success:
            collaborators.removeAll { $0.userId == userId }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }
}

// MARK: - Create/Edit Song ViewModel

@MainActor
@Observable
final class SongFormViewModel {
    var title = ""
    var description = ""
    var genre = ""
    var songDate = Date()
    var status: SongStatus = .idea
    var visibility: SongVisibility = .private

    var isSaving = false
    var errorMessage: String?
    var sessionExpired = false
    var saved = false
    var savedSong: Song?

    /// For editing an existing song
    var existingSongId: Int?

    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty && !isSaving
    }

    func loadForEdit(_ song: Song) {
        existingSongId = song.id
        title = song.title
        description = song.description ?? ""
        genre = song.genre ?? ""
        status = song.songStatus
        visibility = song.songVisibility

        if let dateStr = song.songDate?.prefix(10),
           let parsed = dateFormatter.date(from: String(dateStr)) {
            songDate = parsed
        }
    }

    func save() async {
        guard canSave else { return }

        isSaving = true
        errorMessage = nil

        let desc = description.trimmingCharacters(in: .whitespaces)
        let g = genre.trimmingCharacters(in: .whitespaces)
        let dateStr = dateFormatter.string(from: songDate)

        let result: AuthResult<SongResponse>

        if let songId = existingSongId {
            result = await APIClient.shared.updateSong(
                id: songId,
                title: title.trimmingCharacters(in: .whitespaces),
                description: desc.isEmpty ? nil : desc,
                genre: g.isEmpty ? nil : g,
                status: status.rawValue,
                visibility: visibility.rawValue,
                songDate: dateStr
            )
        } else {
            result = await APIClient.shared.createSong(
                title: title.trimmingCharacters(in: .whitespaces),
                description: desc.isEmpty ? nil : desc,
                genre: g.isEmpty ? nil : g,
                status: status.rawValue,
                visibility: visibility.rawValue,
                songDate: dateStr
            )
        }

        isSaving = false

        switch result {
        case .success(let response):
            savedSong = response.song
            saved = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }
}

// MARK: - Quick Idea ViewModel

@MainActor
@Observable
final class QuickIdeaViewModel {
    var content = ""
    var mood = ""
    var notes = ""

    var isSaving = false
    var errorMessage: String?
    var sessionExpired = false
    var saved = false
    var savedLyric: Lyric?

    var canSave: Bool {
        !content.trimmingCharacters(in: .whitespaces).isEmpty && !isSaving
    }

    func save() async {
        guard canSave else { return }

        isSaving = true
        errorMessage = nil

        let m = mood.trimmingCharacters(in: .whitespaces)
        let n = notes.trimmingCharacters(in: .whitespaces)

        let result = await APIClient.shared.createLyric(
            songId: nil,
            title: nil,
            content: content.trimmingCharacters(in: .whitespaces),
            sectionType: "idea",
            sectionOrder: nil,
            mood: m.isEmpty ? nil : m,
            notes: n.isEmpty ? nil : n,
            status: "draft"
        )

        isSaving = false

        switch result {
        case .success(let response):
            savedLyric = response.lyric
            saved = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }
}

// MARK: - Edit Idea ViewModel

@MainActor
@Observable
final class EditIdeaViewModel {
    let idea: Lyric
    var title = ""
    var content = ""
    var mood = ""
    var notes = ""
    var status: LyricStatus = .draft

    var isSaving = false
    var errorMessage: String?
    var sessionExpired = false
    var saved = false
    var savedLyric: Lyric?

    var canSave: Bool {
        !content.trimmingCharacters(in: .whitespaces).isEmpty && !isSaving
    }

    init(idea: Lyric) {
        self.idea = idea
        self.title = idea.title ?? ""
        self.content = idea.content
        self.mood = idea.mood ?? ""
        self.notes = idea.notes ?? ""
        self.status = idea.lyricStatus
    }

    func save() async {
        guard canSave else { return }

        isSaving = true
        errorMessage = nil

        let t = title.trimmingCharacters(in: .whitespaces)
        let m = mood.trimmingCharacters(in: .whitespaces)
        let n = notes.trimmingCharacters(in: .whitespaces)

        let result = await APIClient.shared.updateLyric(
            id: idea.id,
            songId: nil,
            title: t.isEmpty ? nil : t,
            content: content.trimmingCharacters(in: .whitespaces),
            sectionType: "idea",
            sectionOrder: nil,
            mood: m.isEmpty ? nil : m,
            notes: n.isEmpty ? nil : n,
            status: status.rawValue
        )

        isSaving = false

        switch result {
        case .success(let response):
            savedLyric = response.lyric
            saved = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }
}

// MARK: - Add/Edit Lyric ViewModel

@MainActor
@Observable
final class LyricFormViewModel {
    let songId: Int
    var existingLyricId: Int?

    var content = ""
    var sectionType: LyricSectionType = .verse
    var sectionOrder = ""
    var mood = ""
    var notes = ""
    var status: LyricStatus = .draft

    var isSaving = false
    var errorMessage: String?
    var sessionExpired = false
    var saved = false
    var savedLyric: Lyric?

    var canSave: Bool {
        !content.trimmingCharacters(in: .whitespaces).isEmpty && !isSaving
    }

    init(songId: Int) {
        self.songId = songId
    }

    func loadForEdit(_ lyric: Lyric) {
        existingLyricId = lyric.id
        content = lyric.content
        sectionType = lyric.lyricSectionType
        sectionOrder = lyric.sectionOrder.map { String($0) } ?? ""
        mood = lyric.mood ?? ""
        notes = lyric.notes ?? ""
        status = lyric.lyricStatus
    }

    func save() async {
        guard canSave else { return }

        isSaving = true
        errorMessage = nil

        let m = mood.trimmingCharacters(in: .whitespaces)
        let n = notes.trimmingCharacters(in: .whitespaces)
        let order = Int(sectionOrder)

        let result: AuthResult<LyricResponse>

        if let lyricId = existingLyricId {
            result = await APIClient.shared.updateLyric(
                id: lyricId,
                songId: songId,
                title: nil,
                content: content.trimmingCharacters(in: .whitespaces),
                sectionType: sectionType.rawValue,
                sectionOrder: order,
                mood: m.isEmpty ? nil : m,
                notes: n.isEmpty ? nil : n,
                status: status.rawValue
            )
        } else {
            result = await APIClient.shared.createLyric(
                songId: songId,
                title: nil,
                content: content.trimmingCharacters(in: .whitespaces),
                sectionType: sectionType.rawValue,
                sectionOrder: order,
                mood: m.isEmpty ? nil : m,
                notes: n.isEmpty ? nil : n,
                status: "draft"
            )
        }

        isSaving = false

        switch result {
        case .success(let response):
            savedLyric = response.lyric
            saved = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }
}

// MARK: - Promote to Song ViewModel

@MainActor
@Observable
final class PromoteToSongViewModel {
    let idea: Lyric

    var title = ""
    var description = ""
    var genre = ""
    var songDate = Date()
    var status: SongStatus = .writing
    var visibility: SongVisibility = .private

    var isSaving = false
    var errorMessage: String?
    var sessionExpired = false
    var saved = false
    var savedSong: Song?

    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty && !isSaving
    }

    init(idea: Lyric) {
        self.idea = idea
        // Pre-fill title from idea
        self.title = idea.title ?? idea.content.components(separatedBy: .newlines).first ?? ""
    }

    func save() async {
        guard canSave else { return }

        isSaving = true
        errorMessage = nil

        let desc = description.trimmingCharacters(in: .whitespaces)
        let g = genre.trimmingCharacters(in: .whitespaces)
        let dateStr = dateFormatter.string(from: songDate)

        // Step 1: Create the song
        let createResult = await APIClient.shared.createSong(
            title: title.trimmingCharacters(in: .whitespaces),
            description: desc.isEmpty ? nil : desc,
            genre: g.isEmpty ? nil : g,
            status: status.rawValue,
            visibility: visibility.rawValue,
            songDate: dateStr
        )

        switch createResult {
        case .success(let response):
            let song = response.song

            // Step 2: Update the idea to assign it to the new song
            let updateResult = await APIClient.shared.updateLyric(
                id: idea.id,
                songId: song.id,
                title: idea.title,
                content: idea.content,
                sectionType: idea.sectionType ?? "idea",
                sectionOrder: idea.sectionOrder,
                mood: idea.mood,
                notes: idea.notes,
                status: idea.status ?? "draft"
            )

            isSaving = false

            switch updateResult {
            case .success:
                savedSong = song
                saved = true
            case .error(let message, let unauthorized, _, _):
                if unauthorized {
                    sessionExpired = true
                } else {
                    errorMessage = message
                }
            }

        case .error(let message, let unauthorized, _, _):
            isSaving = false
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }
}
