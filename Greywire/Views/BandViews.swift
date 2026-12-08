import SwiftUI

// MARK: - Band Form View

/// Create or edit a band.
struct BandFormView: View {
    @State private var viewModel: BandFormViewModel
    @Environment(\.dismiss) private var dismiss

    let onSaved: (BandDetail) -> Void
    let onShowPaywall: (String) -> Void
    let onSessionExpired: () -> Void

    init(
        bandId: Int? = nil,
        name: String = "",
        description: String = "",
        onSaved: @escaping (BandDetail) -> Void,
        onShowPaywall: @escaping (String) -> Void,
        onSessionExpired: @escaping () -> Void
    ) {
        self._viewModel = State(initialValue: BandFormViewModel(
            bandId: bandId,
            name: name,
            description: description
        ))
        self.onSaved = onSaved
        self.onShowPaywall = onShowPaywall
        self.onSessionExpired = onSessionExpired
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 24)

                // Band name
                VStack(alignment: .leading, spacing: 8) {
                    Text("Band name")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)

                    TextField("", text: Binding(
                        get: { viewModel.name },
                        set: { viewModel.setName($0) }
                    ))
                    .textFieldStyle(GreywireTextFieldStyle())
                    .disabled(viewModel.isSaving)
                    .accessibilityIdentifier("band-form-name-input")
                }

                Spacer().frame(height: 16)

                // Description
                VStack(alignment: .leading, spacing: 8) {
                    Text("Description (optional)")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)

                    TextEditor(text: Binding(
                        get: { viewModel.description },
                        set: { viewModel.setDescription($0) }
                    ))
                    .scrollContentBackground(.hidden)
                    .background(Color.greywireSurface)
                    .foregroundStyle(Color.greywireText)
                    .font(.greywireBody)
                    .frame(minHeight: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(Color.greywireLine, lineWidth: 1)
                    )
                    .disabled(viewModel.isSaving)
                    .accessibilityIdentifier("band-form-description-input")
                }

                if !viewModel.isEditing {
                    Spacer().frame(height: 12)
                    Text("You'll be the band's owner: you invite and remove members. Bandmates hear each other's recordings.")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                }

                if let error = viewModel.errorMessage {
                    Spacer().frame(height: 16)
                    Text(error)
                        .font(.greywireBody)
                        .foregroundStyle(Color.red)
                        .accessibilityIdentifier("band-form-error")
                }

                Spacer().frame(height: 24)

                GreywireButton(
                    title: viewModel.isSaving ? "Saving..." : (viewModel.isEditing ? "Save" : "Create band"),
                    action: { Task { await viewModel.save() } },
                    isLoading: viewModel.isSaving,
                    isEnabled: !viewModel.isSaving
                )
                .accessibilityIdentifier("band-form-save-button")

                Spacer().frame(height: 40)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: 520, alignment: .center)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .navigationTitle(viewModel.isEditing ? "Edit band" : "Create a band")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireBg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationBarBackButtonHidden(viewModel.isSaving)
        .accessibilityIdentifier("band-form-screen")
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired { onSessionExpired() }
        }
        .onChange(of: viewModel.saved) { _, saved in
            if let saved { onSaved(saved) }
        }
        .onChange(of: viewModel.paywallMessage) { _, message in
            if let message {
                viewModel.paywallShown()
                onShowPaywall(message)
            }
        }
    }
}

// MARK: - Band Detail View

struct BandDetailView: View {
    @State private var viewModel: BandDetailViewModel
    @State private var showInvite = false
    @State private var showEdit = false
    @State private var showBandPage = false
    @State private var confirmAction: BandConfirmAction?
    @State private var showSetlistNameDialog = false
    @State private var openSetlist: Setlist?

    let onBack: () -> Void
    let onGone: () -> Void
    let onOpenSession: (Session) -> Void
    let onShowPaywall: (String) -> Void
    let onSessionExpired: () -> Void

    /// Recordings for this band (filtered from band sessions)
    var recordings: [Session]

    init(
        bandId: Int,
        recordings: [Session],
        onBack: @escaping () -> Void,
        onGone: @escaping () -> Void,
        onOpenSession: @escaping (Session) -> Void,
        onShowPaywall: @escaping (String) -> Void,
        onSessionExpired: @escaping () -> Void
    ) {
        self._viewModel = State(initialValue: BandDetailViewModel(bandId: bandId))
        self.recordings = recordings
        self.onBack = onBack
        self.onGone = onGone
        self.onOpenSession = onOpenSession
        self.onShowPaywall = onShowPaywall
        self.onSessionExpired = onSessionExpired
    }

    var body: some View {
        Group {
            if showBandPage {
                BandPageSetupView(
                    bandId: viewModel.bandId,
                    onBack: { showBandPage = false },
                    onSessionExpired: onSessionExpired
                )
            } else if let setlist = openSetlist {
                SetlistView(
                    bandId: viewModel.bandId,
                    setlist: setlist,
                    bandName: viewModel.band?.name ?? "Band",
                    onBack: {
                        openSetlist = nil
                        Task { await viewModel.loadSetlists() }
                    },
                    onDeleted: {
                        openSetlist = nil
                        Task { await viewModel.loadSetlists() }
                    },
                    onSessionExpired: onSessionExpired
                )
            } else if showInvite, let band = viewModel.band {
                BandInviteView(
                    viewModel: viewModel,
                    band: band,
                    onBack: {
                        viewModel.closeInvite()
                        showInvite = false
                    }
                )
            } else if showEdit, let band = viewModel.band {
                BandFormView(
                    bandId: band.id,
                    name: band.name,
                    description: band.description ?? "",
                    onSaved: { _ in
                        showEdit = false
                        Task { await viewModel.load() }
                    },
                    onShowPaywall: { _ in },
                    onSessionExpired: onSessionExpired
                )
            } else {
                bandDetailContent
            }
        }
        .task {
            await viewModel.load()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired { onSessionExpired() }
        }
        .onChange(of: viewModel.isGone) { _, gone in
            if gone { onGone() }
        }
    }

    private var bandDetailContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Back button
                HStack {
                    Button(action: onBack) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                            Text("Back")
                        }
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireCopper)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                if let band = viewModel.band {
                    bandContent(band)
                } else if viewModel.isLoading {
                    Spacer().frame(height: 100)
                    ProgressView()
                        .tint(Color.greywireCopper)
                        .frame(maxWidth: .infinity)
                } else if let error = viewModel.errorMessage {
                    Spacer().frame(height: 24)
                    Text(error)
                        .font(.greywireBody)
                        .foregroundStyle(Color.red)
                        .padding(.horizontal, 16)
                        .accessibilityIdentifier("band-detail-error")
                }
            }
            .frame(maxWidth: 632, alignment: .center)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .accessibilityIdentifier("band-detail-screen")
        .confirmationDialog(
            confirmAction?.title ?? "",
            isPresented: Binding(
                get: { confirmAction != nil },
                set: { if !$0 { confirmAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let action = confirmAction {
                Button(action.confirmLabel, role: .destructive) {
                    Task {
                        switch action {
                        case .remove(let member):
                            await viewModel.remove(member: member)
                        case .leave:
                            await viewModel.leave()
                        case .delete:
                            await viewModel.deleteBand()
                        }
                        confirmAction = nil
                    }
                }
                Button("Cancel", role: .cancel) { confirmAction = nil }
            }
        } message: {
            if let action = confirmAction {
                Text(action.message)
            }
        }
        .alert("New set list", isPresented: $showSetlistNameDialog) {
            SetlistNameAlert(
                onConfirm: { name in
                    Task {
                        if let setlist = await viewModel.createSetlist(name: name) {
                            openSetlist = setlist
                        }
                    }
                }
            )
        }
    }

    @ViewBuilder
    private func bandContent(_ band: BandDetail) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer().frame(height: 24)

            Text(band.name)
                .font(.greywireHeadline)
                .foregroundStyle(Color.greywireText)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("band-name")

            if let desc = band.description, !desc.isEmpty {
                Spacer().frame(height: 8)
                Text(desc)
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
                    .accessibilityIdentifier("band-description")
            }

            Spacer().frame(height: 12)

            HStack(spacing: 8) {
                StatusPill(text: band.isOwner ? "Owner" : "Member")
                let activeCount = (band.members ?? []).filter { $0.status == "active" }.count
                StatusPill(text: "\(activeCount) \(activeCount == 1 ? "member" : "members")")
            }

            if let error = viewModel.actionError {
                Spacer().frame(height: 12)
                Text(error)
                    .font(.greywireCaption)
                    .foregroundStyle(Color.red)
                    .accessibilityIdentifier("band-action-error")
            }

            if band.isOwner {
                Spacer().frame(height: 24)
                GreywireButton(
                    title: "Invite members",
                    action: { showInvite = true }
                )
                .accessibilityIdentifier("band-invite-button")

                Spacer().frame(height: 12)
                GreywireGhostButton(
                    title: "Band Page",
                    action: { showBandPage = true }
                )
                .accessibilityIdentifier("band-page-button")
            }

            Spacer().frame(height: 24)

            // Members section
            SectionDivider()
            Eyebrow("Members")
            Spacer().frame(height: 8)

            ForEach(band.members?.filter { $0.status != "declined" } ?? [], id: \.id) { member in
                MemberCard(
                    member: member,
                    canRemove: band.isOwner && !member.isOwner,
                    isRemoving: viewModel.removing.contains(member.id),
                    onRemove: { confirmAction = .remove(member) }
                )
                Spacer().frame(height: 8)
            }

            Spacer().frame(height: 24)

            // Set lists section
            SectionDivider()
            HStack {
                Eyebrow("Set lists")
                Spacer()
                GreywireGhostButton(
                    title: viewModel.isCreatingSetlist ? "Creating..." : "New set list",
                    action: { showSetlistNameDialog = true },
                    isEnabled: !viewModel.isCreatingSetlist
                )
                .accessibilityIdentifier("new-setlist-button")
            }
            Spacer().frame(height: 8)

            if let error = viewModel.setlistsError {
                Text(error)
                    .font(.greywireCaption)
                    .foregroundStyle(Color.red)
                    .accessibilityIdentifier("setlists-error")
                Spacer().frame(height: 8)
            }

            if !viewModel.setlistsLoaded {
                ProgressView()
                    .tint(Color.greywireCopper)
                    .frame(maxWidth: .infinity)
            } else if viewModel.setlists.isEmpty {
                GreywireCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No set lists yet")
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)
                        Text("Plan a gig or a practice: make a set list and put the songs in order.")
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }
                .accessibilityIdentifier("setlists-empty")
            } else {
                ForEach(viewModel.setlists) { setlist in
                    SetlistRow(setlist: setlist) {
                        openSetlist = setlist
                    }
                    Spacer().frame(height: 8)
                }
            }

            Spacer().frame(height: 24)

            // Recordings section
            SectionDivider()
            Eyebrow("Recordings")
            Spacer().frame(height: 8)

            if recordings.isEmpty {
                GreywireCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No recordings yet")
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)
                        Text("Upload a band practice on My Sessions and choose \(band.name) as its band.")
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }
                .accessibilityIdentifier("band-recordings-empty")
            } else {
                ForEach(recordings) { session in
                    SessionRowCard(session: session, showUploader: true) {
                        onOpenSession(session)
                    }
                    Spacer().frame(height: 8)
                }
            }

            Spacer().frame(height: 24)

            // Actions
            if band.isOwner {
                GreywireGhostButton(title: "Edit band", action: { showEdit = true })
                    .accessibilityIdentifier("edit-band-button")
                Spacer().frame(height: 12)
                DangerButton(
                    title: "Delete band",
                    isLoading: viewModel.isDeleting,
                    action: { confirmAction = .delete }
                )
                .accessibilityIdentifier("delete-band-button")
            } else {
                DangerButton(
                    title: "Leave band",
                    isLoading: viewModel.isLeaving,
                    action: { confirmAction = .leave }
                )
                .accessibilityIdentifier("leave-band-button")
            }

            Spacer().frame(height: 40)
        }
        .padding(.horizontal, 16)
    }
}

// MARK: - Band Invite View

struct BandInviteView: View {
    @Bindable var viewModel: BandDetailViewModel
    let band: BandDetail
    let onBack: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Back button
                HStack {
                    Button(action: onBack) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                            Text("Back")
                        }
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireCopper)
                    }
                    Spacer()
                }
                .padding(.top, 8)

                Spacer().frame(height: 24)

                Text("Invite to \(band.name)")
                    .font(.greywireHeadline)
                    .foregroundStyle(Color.greywireText)
                    .accessibilityAddTraits(.isHeader)

                Spacer().frame(height: 24)

                // Username or email field
                VStack(alignment: .leading, spacing: 8) {
                    Text("Username or email")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)

                    TextField("", text: Binding(
                        get: { viewModel.inviteText },
                        set: { viewModel.setInviteText($0) }
                    ))
                    .textFieldStyle(GreywireTextFieldStyle())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.emailAddress)
                    .disabled(viewModel.isInvitingText)
                    .accessibilityIdentifier("band-invite-input")
                }

                Spacer().frame(height: 8)

                Text("Someone without an account gets an email with a link to sign up and join.")
                    .font(.greywireCaption)
                    .foregroundStyle(Color.greywireMuted)

                Spacer().frame(height: 16)

                GreywireButton(
                    title: viewModel.isInvitingText ? "Sending..." : "Send invite",
                    action: { Task { await viewModel.inviteTyped() } },
                    isLoading: viewModel.isInvitingText,
                    isEnabled: !viewModel.isInvitingText && !viewModel.inviteText.trimmingCharacters(in: .whitespaces).isEmpty
                )
                .accessibilityIdentifier("band-invite-send-button")

                if let message = viewModel.inviteMessage {
                    Spacer().frame(height: 16)
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark")
                            .foregroundStyle(Color.greywireSignal)
                        Text(message)
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireText)
                    }
                    .accessibilityIdentifier("band-invite-message")
                }

                if let error = viewModel.inviteError {
                    Spacer().frame(height: 16)
                    Text(error)
                        .font(.greywireBody)
                        .foregroundStyle(Color.red)
                        .accessibilityIdentifier("band-invite-error")
                }

                Spacer().frame(height: 32)

                // Friends section
                SectionDivider()
                Eyebrow("Friends")
                Spacer().frame(height: 8)

                let inBand = Set((band.members ?? []).filter { $0.status == "active" || $0.isInvited }.map { $0.id })
                let candidates = viewModel.friends.filter { !inBand.contains($0.id) }

                if !viewModel.friendsLoaded {
                    ProgressView()
                        .tint(Color.greywireCopper)
                        .frame(maxWidth: .infinity)
                } else if viewModel.friends.isEmpty {
                    GreywireCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("No friends yet")
                                .font(.greywireTitle)
                                .foregroundStyle(Color.greywireText)
                            Text("Invite people by username or email above, or add friends on the Friends tab.")
                                .font(.greywireBody)
                                .foregroundStyle(Color.greywireMuted)
                        }
                    }
                } else if candidates.isEmpty {
                    GreywireCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Everyone's invited")
                                .font(.greywireTitle)
                                .foregroundStyle(Color.greywireText)
                            Text("All your friends are in \(band.name) or have an invite.")
                                .font(.greywireBody)
                                .foregroundStyle(Color.greywireMuted)
                        }
                    }
                } else {
                    ForEach(candidates) { friend in
                        let isSending = viewModel.invitingFriends.contains(friend.id)
                        GreywireCard {
                            HStack(spacing: 12) {
                                ProfileAvatar(photoPath: friend.photoPath, name: friend.displayName, size: 44)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(friend.displayName)
                                        .font(.greywireTitle)
                                        .foregroundStyle(Color.greywireText)
                                        .lineLimit(1)
                                    Text("@\(friend.handle)")
                                        .font(.greywireMonoSmall)
                                        .foregroundStyle(Color.greywireMuted)
                                }

                                Spacer()

                                GreywireGhostButton(
                                    title: isSending ? "Sending" : "Invite",
                                    action: { Task { await viewModel.inviteFriend(friend) } },
                                    isEnabled: !isSending
                                )
                                .accessibilityIdentifier("invite-friend-\(friend.id)")
                            }
                        }
                        .accessibilityIdentifier("invite-candidate-\(friend.id)")
                        Spacer().frame(height: 8)
                    }
                }

                Spacer().frame(height: 40)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: 520, alignment: .center)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .accessibilityIdentifier("band-invite-screen")
        .task {
            await viewModel.loadFriends()
        }
    }
}

// MARK: - Setlist View

struct SetlistView: View {
    @State private var viewModel: SetlistViewModel
    @State private var showRenameDialog = false
    @State private var showDeleteConfirm = false

    let bandName: String
    let onBack: () -> Void
    let onDeleted: () -> Void
    let onSessionExpired: () -> Void

    init(
        bandId: Int,
        setlist: Setlist,
        bandName: String,
        onBack: @escaping () -> Void,
        onDeleted: @escaping () -> Void,
        onSessionExpired: @escaping () -> Void
    ) {
        self._viewModel = State(initialValue: SetlistViewModel(bandId: bandId, setlist: setlist))
        self.bandName = bandName
        self.onBack = onBack
        self.onDeleted = onDeleted
        self.onSessionExpired = onSessionExpired
    }

    var body: some View {
        VStack(spacing: 0) {
            // Back button
            HStack {
                Button(action: onBack) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireCopper)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            List {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(viewModel.name)
                            .font(.greywireHeadline)
                            .foregroundStyle(Color.greywireText)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("setlist-name")

                        Text("\(bandName) · \(viewModel.songs.count) \(viewModel.songs.count == 1 ? "song" : "songs")")
                            .font(.greywireMonoSmall)
                            .foregroundStyle(Color.greywireMuted)

                        Spacer().frame(height: 12)

                        GreywireGhostButton(
                            title: viewModel.isRenaming ? "Renaming..." : "Rename",
                            action: { showRenameDialog = true },
                            isEnabled: !viewModel.isRenaming
                        )
                        .accessibilityIdentifier("rename-setlist-button")

                        if let error = viewModel.errorMessage {
                            Spacer().frame(height: 8)
                            Text(error)
                                .font(.greywireCaption)
                                .foregroundStyle(Color.red)
                                .accessibilityIdentifier("setlist-error")
                        }
                    }
                    .listRowBackground(Color.greywireBg)
                    .listRowInsets(EdgeInsets(top: 24, leading: 16, bottom: 16, trailing: 16))
                }

                Section {
                    if viewModel.songs.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("No songs yet")
                                .font(.greywireTitle)
                                .foregroundStyle(Color.greywireText)
                            Text("Add the songs below, in the order you'll play them.")
                                .font(.greywireBody)
                                .foregroundStyle(Color.greywireMuted)
                        }
                        .padding(.vertical, 8)
                        .listRowBackground(Color.greywireSurface)
                        .accessibilityIdentifier("setlist-empty")
                    } else {
                        ForEach(Array(viewModel.songs.enumerated()), id: \.element.key) { index, song in
                            HStack(spacing: 12) {
                                Text("\(index + 1)")
                                    .font(.greywireMonoSmall)
                                    .foregroundStyle(Color.greywireMuted)
                                    .frame(width: 24)

                                Text(song.title)
                                    .font(.greywireBody)
                                    .foregroundStyle(Color.greywireText)

                                Spacer()

                                Button {
                                    viewModel.removeSong(song)
                                } label: {
                                    Image(systemName: "xmark")
                                        .foregroundStyle(Color.greywireMuted)
                                }
                                .accessibilityIdentifier("remove-song-\(index + 1)")
                            }
                            .listRowBackground(Color.greywireSurface)
                            .accessibilityIdentifier("setlist-song-\(index + 1)")
                        }
                        .onMove { from, to in
                            viewModel.moveSong(from: from, to: to)
                        }
                    }
                } header: {
                    Text("Songs")
                        .font(.greywireMonoSmall)
                        .foregroundStyle(Color.greywireCopperSoft)
                        .textCase(.uppercase)
                }

                Section {
                    HStack(spacing: 8) {
                        TextField("Add a song", text: Binding(
                            get: { viewModel.newSong },
                            set: { viewModel.setNewSong($0) }
                        ))
                        .textFieldStyle(GreywireTextFieldStyle())
                        .accessibilityIdentifier("add-song-input")

                        GreywireButton(
                            title: "Add",
                            action: { _ = viewModel.addSong() },
                            isEnabled: !viewModel.newSong.trimmingCharacters(in: .whitespaces).isEmpty
                        )
                        .frame(width: 80)
                        .accessibilityIdentifier("add-song-button")
                    }
                    .listRowBackground(Color.greywireBg)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 24, trailing: 16))
                }

                Section {
                    DangerButton(
                        title: "Delete set list",
                        isLoading: viewModel.isDeleting,
                        action: { showDeleteConfirm = true }
                    )
                    .accessibilityIdentifier("delete-setlist-button")
                    .listRowBackground(Color.greywireBg)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.greywireBg)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .accessibilityIdentifier("setlist-screen")
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired { onSessionExpired() }
        }
        .onChange(of: viewModel.isDeleted) { _, deleted in
            if deleted { onDeleted() }
        }
        .alert("Rename set list", isPresented: $showRenameDialog) {
            SetlistNameAlert(
                initialName: viewModel.name,
                confirmLabel: "Save",
                onConfirm: { name in
                    Task { await viewModel.rename(name) }
                }
            )
        }
        .confirmationDialog(
            "Delete \(viewModel.name)?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                Task { await viewModel.deleteSetlist() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The set list will be deleted for everyone in \(bandName). This can't be undone.")
        }
    }
}

// MARK: - Helper Views

private enum BandConfirmAction {
    case remove(BandMember)
    case leave
    case delete

    var title: String {
        switch self {
        case .remove(let member):
            return member.isInvited ? "Cancel the invite?" : "Remove @\(member.handle)?"
        case .leave:
            return "Leave this band?"
        case .delete:
            return "Delete this band?"
        }
    }

    var message: String {
        switch self {
        case .remove(let member):
            return member.isInvited
                ? "They won't be able to join unless you invite them again."
                : "They'll leave the band and stop hearing its recordings."
        case .leave:
            return "You'll stop hearing the band's recordings. The owner can invite you again."
        case .delete:
            return "The band and its member list will be deleted for everyone. This can't be undone."
        }
    }

    var confirmLabel: String {
        switch self {
        case .remove(let member):
            return member.isInvited ? "Cancel invite" : "Remove"
        case .leave:
            return "Leave"
        case .delete:
            return "Delete"
        }
    }
}

private struct MemberCard: View {
    let member: BandMember
    let canRemove: Bool
    let isRemoving: Bool
    let onRemove: () -> Void

    var body: some View {
        GreywireCard {
            HStack(spacing: 12) {
                ProfileAvatar(photoPath: member.photoPath, name: member.displayName, size: 44)

                VStack(alignment: .leading, spacing: 2) {
                    Text(member.displayName)
                        .font(.greywireTitle)
                        .foregroundStyle(Color.greywireText)
                        .lineLimit(1)

                    Text("@\(member.handle)")
                        .font(.greywireMonoSmall)
                        .foregroundStyle(Color.greywireMuted)

                    if member.isOwner || member.isInvited {
                        Spacer().frame(height: 4)
                        if member.isOwner {
                            StatusPill(text: "Owner")
                        } else {
                            StatusPill(text: "Invited", dotColor: .greywireMuted)
                        }
                    }
                }

                Spacer()

                if canRemove {
                    GreywireGhostButton(
                        title: member.isInvited ? "Cancel" : "Remove",
                        action: onRemove,
                        isEnabled: !isRemoving
                    )
                    .accessibilityIdentifier("remove-member-\(member.id)")
                }
            }
        }
        .accessibilityIdentifier("band-member-\(member.id)")
    }
}

private struct SetlistRow: View {
    let setlist: Setlist
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            GreywireCard {
                HStack(spacing: 12) {
                    Image(systemName: "music.note.list")
                        .foregroundStyle(Color.greywireMuted)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(setlist.name)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)
                            .lineLimit(1)

                        let count = setlist.songs?.count ?? 0
                        Text("\(count) \(count == 1 ? "song" : "songs")")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(Color.greywireMuted)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("setlist-\(setlist.id)")
    }
}

private struct SessionRowCard: View {
    let session: Session
    let showUploader: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            GreywireCard {
                HStack(spacing: 12) {
                    Image(systemName: "waveform")
                        .font(.system(size: 16))
                        .foregroundStyle(Color.greywireMuted)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(session.displayName)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)
                            .lineLimit(1)

                        HStack(spacing: 8) {
                            Text(session.formattedDuration)
                                .font(.greywireMonoSmall)
                                .foregroundStyle(Color.greywireMuted)

                            if showUploader, let handle = session.uploaderHandle {
                                Text("by @\(handle)")
                                    .font(.greywireCaption)
                                    .foregroundStyle(Color.greywireMuted)
                            }
                        }
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(Color.greywireMuted)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

private struct DangerButton: View {
    let title: String
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                if isLoading {
                    ProgressView()
                        .tint(Color.red)
                } else {
                    Text(title)
                        .font(.spaceGrotesk(14, weight: .medium))
                }
            }
            .foregroundStyle(Color.red)
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(
                Capsule()
                    .strokeBorder(Color.greywireLine, lineWidth: 1)
            )
        }
        .disabled(isLoading)
    }
}

private struct SetlistNameAlert: View {
    var initialName: String = ""
    var confirmLabel: String = "Create"
    let onConfirm: (String) -> Void

    @State private var name: String = ""

    init(initialName: String = "", confirmLabel: String = "Create", onConfirm: @escaping (String) -> Void) {
        self.initialName = initialName
        self.confirmLabel = confirmLabel
        self.onConfirm = onConfirm
        self._name = State(initialValue: initialName.isEmpty ? Self.todayDate() : initialName)
    }

    var body: some View {
        TextField("Name", text: $name)
            .accessibilityIdentifier("setlist-name-input")
        Button(confirmLabel) {
            onConfirm(name)
        }
        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        .accessibilityIdentifier("setlist-name-confirm-button")
        Button("Cancel", role: .cancel) {}
    }

    private static func todayDate() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
}

