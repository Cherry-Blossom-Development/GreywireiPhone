import Foundation

// MARK: - Band Form ViewModel

@MainActor
@Observable
final class BandFormViewModel {
    let bandId: Int?
    var name: String
    var description: String
    var isSaving = false
    var errorMessage: String?
    var paywallMessage: String?
    var saved: BandDetail?
    var sessionExpired = false

    var isEditing: Bool { bandId != nil }

    init(bandId: Int? = nil, name: String = "", description: String = "") {
        self.bandId = bandId
        self.name = name
        self.description = description
    }

    func setName(_ value: String) {
        name = String(value.prefix(255))
        errorMessage = nil
    }

    func setDescription(_ value: String) {
        description = value
        errorMessage = nil
    }

    func paywallShown() {
        paywallMessage = nil
    }

    func save() async {
        guard !isSaving else { return }

        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        if trimmedName.isEmpty {
            errorMessage = "Give the band a name."
            return
        }

        isSaving = true
        errorMessage = nil

        let trimmedDesc = description.trimmingCharacters(in: .whitespaces)
        let desc: String? = trimmedDesc.isEmpty ? nil : trimmedDesc

        let result: AuthResult<BandDetailResponse>
        if let bandId {
            result = await APIClient.shared.updateBand(id: bandId, name: trimmedName, description: desc)
        } else {
            result = await APIClient.shared.createBand(name: trimmedName, description: desc)
        }

        isSaving = false

        switch result {
        case .success(let response):
            saved = response.band
        case .error(let message, let unauthorized, let requiresSubscription, _):
            if unauthorized {
                sessionExpired = true
            } else if requiresSubscription {
                paywallMessage = message
            } else {
                errorMessage = message
            }
        }
    }
}

// MARK: - Band Detail ViewModel

@MainActor
@Observable
final class BandDetailViewModel {
    let bandId: Int

    var band: BandDetail?
    var isLoading = false
    var errorMessage: String?
    var actionError: String?
    var removing: Set<Int> = []
    var isDeleting = false
    var isLeaving = false
    var isGone = false
    var sessionExpired = false

    // Inviting
    var friends: [Friend] = []
    var friendsLoaded = false
    var inviteText = ""
    var isInvitingText = false
    var invitingFriends: Set<Int> = []
    var inviteMessage: String?
    var inviteError: String?

    // Set lists
    var setlists: [Setlist] = []
    var setlistsLoaded = false
    var setlistsError: String?
    var isCreatingSetlist = false

    init(bandId: Int) {
        self.bandId = bandId
    }

    func isMe(_ member: BandMember) -> Bool {
        // We'd need to know the current user's handle to check this properly
        // For now, we can't remove ourselves (Leave band instead)
        false
    }

    func load() async {
        isLoading = true
        errorMessage = nil

        async let bandResult = APIClient.shared.getBand(id: bandId)
        async let setlistsResult = APIClient.shared.getSetlists(bandId: bandId)

        let (br, sr) = await (bandResult, setlistsResult)

        isLoading = false

        switch br {
        case .success(let response):
            band = response.band
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            errorMessage = message
        }

        switch sr {
        case .success(let response):
            setlists = response.setlists
            setlistsLoaded = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            setlistsError = message
            setlistsLoaded = true
        }
    }

    func remove(member: BandMember) async {
        guard !removing.contains(member.id) else { return }

        removing.insert(member.id)
        actionError = nil

        let result = await APIClient.shared.removeBandMember(bandId: bandId, userId: member.id)

        removing.remove(member.id)

        switch result {
        case .success:
            // Remove from local list
            if let band {
                self.band = BandDetail(
                    id: band.id,
                    name: band.name,
                    description: band.description,
                    createdBy: band.createdBy,
                    createdAt: band.createdAt,
                    members: band.members?.filter { $0.id != member.id },
                    myRole: band.myRole
                )
            }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                actionError = message
            }
        }
    }

    func leave() async {
        guard !isLeaving else { return }

        // Find myself in members - need to get my user ID somehow
        // For now, we'll need the user ID from somewhere
        guard let members = band?.members,
              let me = members.first(where: { !$0.isOwner && $0.status == "active" }) else {
            actionError = "Couldn't find you in the member list."
            return
        }

        isLeaving = true
        actionError = nil

        let result = await APIClient.shared.removeBandMember(bandId: bandId, userId: me.id)

        isLeaving = false

        switch result {
        case .success:
            isGone = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                actionError = message
            }
        }
    }

    func deleteBand() async {
        guard !isDeleting else { return }

        isDeleting = true
        actionError = nil

        let result = await APIClient.shared.deleteBand(id: bandId)

        isDeleting = false

        switch result {
        case .success:
            isGone = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                actionError = message
            }
        }
    }

    // MARK: - Set Lists

    func loadSetlists() async {
        let result = await APIClient.shared.getSetlists(bandId: bandId)

        switch result {
        case .success(let response):
            setlists = response.setlists
            setlistsLoaded = true
            setlistsError = nil
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                setlistsError = message
            }
            setlistsLoaded = true
        }
    }

    func createSetlist(name: String) async -> Setlist? {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !isCreatingSetlist else { return nil }

        isCreatingSetlist = true
        setlistsError = nil

        let result = await APIClient.shared.createSetlist(bandId: bandId, name: trimmed)

        isCreatingSetlist = false

        switch result {
        case .success(let response):
            if let created = response.setlist {
                setlists.insert(created, at: 0)
                return created
            }
            return nil
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                setlistsError = message
            }
            return nil
        }
    }

    // MARK: - Inviting

    func loadFriends() async {
        guard !friendsLoaded else { return }

        let result = await APIClient.shared.getFriends()

        switch result {
        case .success(let response):
            friends = response.friends
            friendsLoaded = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                inviteError = message
            }
            friendsLoaded = true
        }
    }

    func setInviteText(_ value: String) {
        inviteText = value
        inviteError = nil
        inviteMessage = nil
    }

    func inviteTyped() async {
        let text = inviteText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, !isInvitingText else { return }

        let isEmail = text.contains("@") && text.contains(".")

        isInvitingText = true
        inviteError = nil
        inviteMessage = nil

        let result: AuthResult<MessageResponse>
        if isEmail {
            result = await APIClient.shared.inviteToBandByEmail(bandId: bandId, email: text)
        } else {
            let handle = text.hasPrefix("@") ? String(text.dropFirst()) : text
            result = await APIClient.shared.inviteToBand(bandId: bandId, handle: handle)
        }

        isInvitingText = false

        switch result {
        case .success(let response):
            inviteText = ""
            inviteMessage = response.message ?? "Invite sent"
            await load()
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                inviteError = message
            }
        }
    }

    func inviteFriend(_ friend: Friend) async {
        guard !invitingFriends.contains(friend.id) else { return }

        invitingFriends.insert(friend.id)
        inviteError = nil
        inviteMessage = nil

        let result = await APIClient.shared.inviteToBand(bandId: bandId, handle: friend.handle)

        invitingFriends.remove(friend.id)

        switch result {
        case .success(let response):
            inviteMessage = response.message ?? "Invite sent"
            await load()
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                inviteError = message
            }
        }
    }

    func closeInvite() {
        inviteText = ""
        inviteMessage = nil
        inviteError = nil
    }
}

// MARK: - Setlist ViewModel

/// A song in the list with a stable key for reordering.
struct SetlistSong: Identifiable {
    let key: Int
    let title: String
    var id: Int { key }
}

@MainActor
@Observable
final class SetlistViewModel {
    let bandId: Int
    let setlistId: Int

    var name: String
    var songs: [SetlistSong]
    var newSong = ""
    var isRenaming = false
    var isDeleting = false
    var errorMessage: String?
    var isDeleted = false
    var sessionExpired = false

    private var nextKey = 0
    private var savedSongs: [String]

    init(bandId: Int, setlist: Setlist) {
        self.bandId = bandId
        self.setlistId = setlist.id
        self.name = setlist.name
        self.savedSongs = setlist.songs ?? []
        self.songs = (setlist.songs ?? []).enumerated().map { i, title in
            SetlistSong(key: i, title: title)
        }
        self.nextKey = songs.count
    }

    func setNewSong(_ value: String) {
        newSong = String(value.prefix(255))
        errorMessage = nil
    }

    func addSong() -> Bool {
        let title = newSong.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return false }

        songs.append(SetlistSong(key: nextKey, title: title))
        nextKey += 1
        newSong = ""
        Task { await saveSongs() }
        return true
    }

    func removeSong(_ song: SetlistSong) {
        songs.removeAll { $0.key == song.key }
        Task { await saveSongs() }
    }

    func moveSong(from: IndexSet, to: Int) {
        songs.move(fromOffsets: from, toOffset: to)
        Task { await saveSongs() }
    }

    func saveSongs() async {
        let titles = songs.map { $0.title }
        guard titles != savedSongs else { return }

        let result = await APIClient.shared.saveSetlistSongs(
            bandId: bandId,
            setlistId: setlistId,
            songs: titles
        )

        switch result {
        case .success(let response):
            savedSongs = response.songs ?? titles
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
                // Revert to saved state
                songs = savedSongs.enumerated().map { i, title in
                    SetlistSong(key: i, title: title)
                }
                nextKey = songs.count
            }
        }
    }

    func rename(_ newName: String) async {
        let trimmed = newName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed != name, !isRenaming else { return }

        isRenaming = true
        errorMessage = nil

        let result = await APIClient.shared.renameSetlist(
            bandId: bandId,
            setlistId: setlistId,
            name: trimmed
        )

        isRenaming = false

        switch result {
        case .success(let response):
            name = response.setlist?.name ?? trimmed
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func deleteSetlist() async {
        guard !isDeleting else { return }

        isDeleting = true
        errorMessage = nil

        let result = await APIClient.shared.deleteSetlist(bandId: bandId, setlistId: setlistId)

        isDeleting = false

        switch result {
        case .success:
            isDeleted = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }
}
