import SwiftUI
import PhotosUI

/// The Profile tab showing the user's profile.
struct ProfileView: View {
    @State private var viewModel = ProfileViewModel()
    @State private var showEditProfile = false
    @State private var showSettings = false
    @State private var showEditMusicBio = false
    @State private var editInstrumentId: Int?
    @State private var showAddInstrument = false
    @State private var editBandId: Int?
    @State private var showAddBand = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showRemovePhotoConfirm = false
    let onLogout: () -> Void
    let onSessionExpired: () -> Void

    var body: some View {
        NavigationStack {
        VStack(spacing: 0) {
            TabTopBar(title: "Profile")

            if viewModel.profile == nil && viewModel.isLoading {
                Spacer()
                ProgressView()
                    .tint(Color.greywireCopper)
                Spacer()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Spacer().frame(height: 24)

                        if let error = viewModel.errorMessage {
                            Text(error)
                                .font(.greywireBody)
                                .foregroundStyle(Color.red)
                                .accessibilityIdentifier("profile-error")
                            Spacer().frame(height: 16)
                        }

                        if let profile = viewModel.profile {
                            profileContent(profile)

                            // Edit profile button
                            GreywireGhostButton(
                                title: "Edit profile",
                                action: { showEditProfile = true }
                            )
                            .accessibilityIdentifier("edit-profile-button")

                            Spacer().frame(height: 12)

                            // Settings button
                            GreywireGhostButton(
                                title: "Settings",
                                action: { showSettings = true }
                            )
                            .accessibilityIdentifier("settings-button")
                        }

                        Spacer().frame(height: 32)

                        // Sign out button
                        GreywireGhostButton(title: "Sign out", action: onLogout)
                            .accessibilityIdentifier("logout-button")

                        Spacer().frame(height: 24)
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: 632, alignment: .center)
                    .frame(maxWidth: .infinity)
                }
                .refreshable {
                    await viewModel.load(refreshing: true)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .accessibilityIdentifier("profile-screen")
        .navigationDestination(isPresented: $showEditProfile) {
            ProfileEditView(
                onSaved: {
                    showEditProfile = false
                    Task { await viewModel.load() }
                },
                onSessionExpired: onSessionExpired
            )
        }
        .navigationDestination(item: $editInstrumentId) { instrumentId in
            ProfileInstrumentView(
                rowId: instrumentId,
                onDone: {
                    editInstrumentId = nil
                    Task { await viewModel.load() }
                },
                onSessionExpired: onSessionExpired
            )
        }
        .navigationDestination(isPresented: $showAddInstrument) {
            ProfileInstrumentView(
                rowId: nil,
                onDone: {
                    showAddInstrument = false
                    Task { await viewModel.load() }
                },
                onSessionExpired: onSessionExpired
            )
        }
        .navigationDestination(item: $editBandId) { bandId in
            ProfileBandView(
                rowId: bandId,
                onDone: {
                    editBandId = nil
                    Task { await viewModel.load() }
                },
                onSessionExpired: onSessionExpired
            )
        }
        .navigationDestination(isPresented: $showAddBand) {
            ProfileBandView(
                rowId: nil,
                onDone: {
                    showAddBand = false
                    Task { await viewModel.load() }
                },
                onSessionExpired: onSessionExpired
            )
        }
        .navigationDestination(isPresented: $showSettings) {
            SettingsView(
                handle: viewModel.profile?.handle,
                onSessionExpired: onSessionExpired
            )
        }
        .navigationDestination(isPresented: $showEditMusicBio) {
            MusicBioView(
                onSaved: {
                    showEditMusicBio = false
                    Task { await viewModel.load() }
                },
                onSessionExpired: onSessionExpired
            )
        }
        }
        .task {
            await viewModel.load()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired {
                onSessionExpired()
            }
        }
    }

    @ViewBuilder
    private func profileContent(_ profile: Profile) -> some View {
        // Header: photo, name, handle, member since, friends
        profileHeader(profile)
        Spacer().frame(height: 16)

        // Photo button
        photoButton(profile)
        Spacer().frame(height: 32)

        // About section
        aboutSection(profile)

        // Musician Profile section (Greywire only)
        if let musician = profile.musician {
            musicianSection(musician)
        }

        // Details section
        detailsSection(profile)
    }

    private func profileHeader(_ profile: Profile) -> some View {
        HStack(alignment: .center, spacing: 16) {
            ProfileAvatar(photoPath: profile.photoPath, name: profile.displayName, size: 80)

            VStack(alignment: .leading, spacing: 4) {
                Text(profile.displayName)
                    .font(.greywireHeadline)
                    .foregroundStyle(Color.greywireText)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("profile-name")

                Text("@\(profile.handle)")
                    .font(.greywireMonoSmall)
                    .foregroundStyle(Color.greywireMuted)
                    .accessibilityIdentifier("profile-handle")

                Spacer().frame(height: 2)

                // Member since and friend count
                let parts: [String] = [
                    profile.createdAt.flatMap { memberSince($0) }.map { "Member since \($0)" },
                    profile.friendCount.map { "\($0) \($0 == 1 ? "friend" : "friends")" }
                ].compactMap { $0 }

                if !parts.isEmpty {
                    Text(parts.joined(separator: " · "))
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                }
            }
        }
        .accessibilityIdentifier("profile-header")
    }

    @ViewBuilder
    private func photoButton(_ profile: Profile) -> some View {
        let hasPhoto = profile.photoPath != nil && !profile.photoPath!.isEmpty

        if viewModel.isSavingPhoto {
            // Loading state
            HStack(spacing: 8) {
                ProgressView()
                    .tint(Color.greywireCopper)
                    .scaleEffect(0.8)
                Text("Saving photo...")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
            }
            .accessibilityIdentifier("photo-saving")
        } else {
            Menu {
                // Choose a new photo
                PhotosPicker(
                    selection: $selectedPhotoItem,
                    matching: .images,
                    photoLibrary: .shared()
                ) {
                    Label("Choose a new photo", systemImage: "photo")
                }
                .accessibilityIdentifier("choose-photo-item")

                // Remove photo (only if one exists)
                if hasPhoto {
                    Button(role: .destructive) {
                        showRemovePhotoConfirm = true
                    } label: {
                        Label("Remove photo", systemImage: "trash")
                    }
                    .accessibilityIdentifier("remove-photo-item")
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: hasPhoto ? "arrow.triangle.2.circlepath" : "plus")
                        .font(.caption)
                    Text(hasPhoto ? "Change photo" : "Add photo")
                        .font(.spaceGrotesk(14, weight: .medium))
                }
                .foregroundStyle(Color.greywireCopper)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.greywireLine, lineWidth: 1)
                )
            }
            .accessibilityIdentifier("photo-button")
            .onChange(of: selectedPhotoItem) { _, newItem in
                if let newItem {
                    Task {
                        await viewModel.uploadPhoto(item: newItem)
                        selectedPhotoItem = nil
                    }
                }
            }
            .confirmationDialog("Remove your photo?", isPresented: $showRemovePhotoConfirm) {
                Button("Remove", role: .destructive) {
                    Task { await viewModel.removePhoto() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your profile will show your initial instead.")
            }
        }

        // Photo error
        if let error = viewModel.photoError {
            Text(error)
                .font(.greywireCaption)
                .foregroundStyle(Color.red)
                .padding(.top, 8)
                .accessibilityIdentifier("photo-error")
        }
    }

    private func aboutSection(_ profile: Profile) -> some View {
        Group {
            Eyebrow("About")
            GreywireCard {
                // Show musician-only note if applicable
                if profile.musician?.musicianOnly == true {
                    Text("Hidden from others on Greywire while you show only your Musician Profile.")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                    Spacer().frame(height: 12)
                }

                if isBlankHtml(profile.bio) {
                    Text("No bio yet.")
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireMuted)
                } else {
                    HtmlText(html: profile.bio!)
                }
            }
            .accessibilityIdentifier("profile-about")
            Spacer().frame(height: 32)
        }
    }

    @ViewBuilder
    private func musicianSection(_ musician: MusicianProfile) -> some View {
        Eyebrow("Musician profile")
        GreywireCard {
            if musician.musicianOnly == true {
                StatusPill(text: "Musician profile only", dotColor: .greywireSignal)
                Spacer().frame(height: 12)
            }

            if isBlankHtml(musician.bio) {
                Text("No music bio yet.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
            } else {
                HtmlText(html: musician.bio!)
            }

            Spacer().frame(height: 16)

            GreywireGhostButton(
                title: "Edit music bio",
                action: { showEditMusicBio = true }
            )
            .accessibilityIdentifier("edit-music-bio-button")

            Divider()
                .background(Color.greywireLine)
                .padding(.vertical, 12)

            // Musician-only toggle
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Show only my Musician Profile")
                        .font(.greywireTitle)
                        .foregroundStyle(Color.greywireText)

                    Text("Others on Greywire see your music bio, instruments and bands, but not your About section.")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                }

                Spacer()

                Toggle("", isOn: Binding(
                    get: { musician.musicianOnly ?? false },
                    set: { newValue in
                        Task { await viewModel.setMusicianOnly(newValue) }
                    }
                ))
                .toggleStyle(SwitchToggleStyle(tint: Color.greywireCopper))
                .disabled(viewModel.isSavingMusician)
                .accessibilityIdentifier("musician-only-switch")
            }

            if let error = viewModel.musicianError {
                Spacer().frame(height: 12)
                Text(error)
                    .font(.greywireCaption)
                    .foregroundStyle(Color.red)
                    .accessibilityIdentifier("musician-error")
            }
        }
        .accessibilityIdentifier("musician-profile")
        Spacer().frame(height: 24)

        // Instruments
        Eyebrow("Instruments")
        GreywireCard {
            if let instruments = musician.instruments, !instruments.isEmpty {
                ForEach(Array(instruments.enumerated()), id: \.element.id) { index, instrument in
                    if index > 0 {
                        Divider()
                            .background(Color.greywireLine)
                            .padding(.vertical, 12)
                    }
                    instrumentRow(instrument)
                        .onTapGesture {
                            editInstrumentId = instrument.id
                        }
                }
            } else {
                Text("No instruments yet.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
            }

            Spacer().frame(height: 16)

            GreywireGhostButton(
                title: "Add instrument",
                action: { showAddInstrument = true }
            )
            .accessibilityIdentifier("add-instrument-button")
        }
        .accessibilityIdentifier("profile-instruments")
        Spacer().frame(height: 24)

        // Bands
        Eyebrow("Bands")
        GreywireCard {
            if let bands = musician.bands, !bands.isEmpty {
                ForEach(Array(bands.enumerated()), id: \.element.id) { index, band in
                    if index > 0 {
                        Divider()
                            .background(Color.greywireLine)
                            .padding(.vertical, 12)
                    }
                    bandRow(band)
                        .onTapGesture {
                            editBandId = band.id
                        }
                }
            } else {
                Text("No bands yet.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
            }

            Spacer().frame(height: 16)

            GreywireGhostButton(
                title: "Add band",
                action: { showAddBand = true }
            )
            .accessibilityIdentifier("add-band-button")
        }
        .accessibilityIdentifier("profile-bands")
        Spacer().frame(height: 32)
    }

    private func instrumentRow(_ instrument: ProfileInstrument) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(instrument.name)
                        .font(.greywireTitle)
                        .foregroundStyle(Color.greywireText)

                    if instrument.isPrimary == true {
                        StatusPill(text: "Main")
                    }
                }

                if !instrument.details.isEmpty {
                    Text(instrument.details)
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                }
            }

            Spacer()

            Image(systemName: "pencil")
                .font(.caption)
                .foregroundStyle(Color.greywireMuted)
        }
        .contentShape(Rectangle())
        .accessibilityIdentifier("profile-instrument-\(instrument.id)")
    }

    private func bandRow(_ band: ProfileBand) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(band.bandName)
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)

                let details = [band.role, band.years.isEmpty ? nil : band.years]
                    .compactMap { $0 }
                    .joined(separator: " · ")

                if !details.isEmpty {
                    Text(details)
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                }
            }

            Spacer()

            Image(systemName: "pencil")
                .font(.caption)
                .foregroundStyle(Color.greywireMuted)
        }
        .contentShape(Rectangle())
        .accessibilityIdentifier("profile-band-\(band.id)")
    }

    private func detailsSection(_ profile: Profile) -> some View {
        Group {
            Eyebrow("Details")
            GreywireCard {
                VStack(spacing: 12) {
                    if let email = profile.email {
                        detailRow(label: "Email", value: email)
                    }

                    detailRow(
                        label: "First name",
                        value: profile.firstName?.isEmpty == false ? profile.firstName! : "Not set"
                    )

                    detailRow(
                        label: "Last name",
                        value: profile.lastName?.isEmpty == false ? profile.lastName! : "Not set"
                    )
                }
            }
            .accessibilityIdentifier("profile-details")
        }
    }

    private func detailRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.greywireBody)
                .foregroundStyle(Color.greywireMuted)
            Spacer()
            Text(value)
                .font(.greywireMonoSmall)
                .foregroundStyle(Color.greywireText)
        }
    }
}

// MARK: - Tab Top Bar

private struct TabTopBar: View {
    let title: String

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.greywireTitle)
                .foregroundStyle(Color.greywireText)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 12)

            Rectangle()
                .fill(Color.greywireLine)
                .frame(height: 1)
        }
    }
}
