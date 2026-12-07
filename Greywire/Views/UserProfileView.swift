import SwiftUI

/// View another user's profile with block/unblock functionality.
struct UserProfileView: View {
    @State private var viewModel: UserProfileViewModel
    @State private var showBlockConfirm = false
    @State private var showFlagDialog = false
    @State private var flagReason = ""
    @Environment(\.dismiss) private var dismiss

    let onSessionExpired: () -> Void
    let onOpenChat: ((ChatRoom) -> Void)?

    init(handle: String, onSessionExpired: @escaping () -> Void, onOpenChat: ((ChatRoom) -> Void)? = nil) {
        self._viewModel = State(initialValue: UserProfileViewModel(handle: handle))
        self.onSessionExpired = onSessionExpired
        self.onOpenChat = onOpenChat
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 24)

                if viewModel.isLoading && viewModel.profile == nil {
                    ProgressView()
                        .tint(Color.greywireCopper)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 40)
                } else if let error = viewModel.errorMessage {
                    Text(error)
                        .font(.greywireBody)
                        .foregroundStyle(Color.red)
                        .accessibilityIdentifier("user-profile-error")
                } else if let profile = viewModel.profile {
                    profileContent(profile)
                }

                Spacer().frame(height: 24)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: 632, alignment: .center)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .navigationTitle("@\(viewModel.handle)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireBg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .accessibilityIdentifier("user-profile-screen")
        .task {
            await viewModel.load()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired {
                onSessionExpired()
            }
        }
        .confirmationDialog(
            "Block @\(viewModel.handle)?",
            isPresented: $showBlockConfirm,
            titleVisibility: .visible
        ) {
            Button("Block", role: .destructive) {
                Task { await viewModel.block() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This also removes them from your friends and cancels any friend requests. They won't be able to message you. You can unblock them from the Friends tab.")
        }
        .alert("Report @\(viewModel.handle)", isPresented: $showFlagDialog) {
            TextField("Reason (optional)", text: $flagReason)
            Button("Cancel", role: .cancel) {
                flagReason = ""
            }
            Button("Report") {
                Task {
                    await viewModel.flag(reason: flagReason)
                    flagReason = ""
                }
            }
        } message: {
            Text("Let our moderators know about this user.")
        }
    }

    @ViewBuilder
    private func profileContent(_ profile: Profile) -> some View {
        // Header
        profileHeader(profile)
        Spacer().frame(height: 24)

        // About section
        if !isBlankHtml(profile.bio) {
            aboutSection(profile)
        }

        // Musician Profile section
        if let musician = profile.musician {
            musicianSection(musician)
        }

        // Block status message
        if viewModel.isBlocked == true {
            Spacer().frame(height: 16)
            Text("You've blocked @\(viewModel.handle). They can't message you or send you friend requests.")
                .font(.greywireBody)
                .foregroundStyle(Color.greywireMuted)
                .accessibilityIdentifier("blocked-message")
        }

        // Block error
        if let error = viewModel.blockError {
            Spacer().frame(height: 16)
            Text(error)
                .font(.greywireBody)
                .foregroundStyle(Color.red)
                .accessibilityIdentifier("block-error")
        }

        // Flag success message
        if viewModel.flagSent {
            Spacer().frame(height: 16)
            Text("Thanks. Your report has gone to the moderators.")
                .font(.greywireBody)
                .foregroundStyle(Color.greywireSignal)
                .accessibilityIdentifier("flag-success")
        }

        // Flag error
        if let error = viewModel.flagError {
            Spacer().frame(height: 16)
            Text(error)
                .font(.greywireBody)
                .foregroundStyle(Color.red)
                .accessibilityIdentifier("flag-error")
        }

        Spacer().frame(height: 24)

        // Action buttons
        actionButtons(profile)
    }

    private func profileHeader(_ profile: Profile) -> some View {
        HStack(alignment: .center, spacing: 16) {
            ProfileAvatar(photoPath: profile.photoPath, name: profile.displayName, size: 80)

            VStack(alignment: .leading, spacing: 4) {
                Text(profile.displayName)
                    .font(.greywireHeadline)
                    .foregroundStyle(Color.greywireText)
                    .accessibilityAddTraits(.isHeader)

                Text("@\(profile.handle)")
                    .font(.greywireMonoSmall)
                    .foregroundStyle(Color.greywireMuted)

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
    }

    private func aboutSection(_ profile: Profile) -> some View {
        Group {
            Eyebrow("About")
            GreywireCard {
                HtmlText(html: profile.bio!)
            }
            Spacer().frame(height: 24)
        }
    }

    @ViewBuilder
    private func musicianSection(_ musician: MusicianProfile) -> some View {
        // Music bio
        if !isBlankHtml(musician.bio) {
            Eyebrow("Musician profile")
            GreywireCard {
                HtmlText(html: musician.bio!)
            }
            Spacer().frame(height: 24)
        }

        // Instruments
        if let instruments = musician.instruments, !instruments.isEmpty {
            Eyebrow("Instruments")
            GreywireCard {
                ForEach(Array(instruments.enumerated()), id: \.element.id) { index, instrument in
                    if index > 0 {
                        Divider()
                            .background(Color.greywireLine)
                            .padding(.vertical, 12)
                    }
                    instrumentRow(instrument)
                }
            }
            Spacer().frame(height: 24)
        }

        // Bands
        if let bands = musician.bands, !bands.isEmpty {
            Eyebrow("Bands")
            GreywireCard {
                ForEach(Array(bands.enumerated()), id: \.element.id) { index, band in
                    if index > 0 {
                        Divider()
                            .background(Color.greywireLine)
                            .padding(.vertical, 12)
                    }
                    bandRow(band)
                }
            }
            Spacer().frame(height: 24)
        }
    }

    private func instrumentRow(_ instrument: ProfileInstrument) -> some View {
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
    }

    private func bandRow(_ band: ProfileBand) -> some View {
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
    }

    @ViewBuilder
    private func actionButtons(_ profile: Profile) -> some View {
        let enabled = viewModel.isBlocked != nil && !viewModel.blockBusy

        VStack(spacing: 12) {
            if viewModel.isBlocked == true {
                // Unblock button
                GreywireGhostButton(
                    title: viewModel.blockBusy ? "Unblocking..." : "Unblock",
                    action: { Task { await viewModel.unblock() } }
                )
                .disabled(!enabled)
                .accessibilityIdentifier("unblock-user-button")
            } else {
                // Block button
                Button {
                    showBlockConfirm = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "nosign")
                            .font(.caption)
                        Text(viewModel.blockBusy ? "Blocking..." : "Block")
                            .font(.spaceGrotesk(14, weight: .medium))
                    }
                    .foregroundStyle(Color.greywireMuted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(
                        Capsule()
                            .strokeBorder(Color.greywireLine, lineWidth: 1)
                    )
                }
                .disabled(!enabled)
                .accessibilityIdentifier("block-user-button")
            }

            // Flag/Report button (only show if not already reported)
            if !viewModel.flagSent {
                Button {
                    showFlagDialog = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "flag")
                            .font(.caption)
                        Text(viewModel.flagBusy ? "Reporting..." : "Report")
                            .font(.spaceGrotesk(14, weight: .medium))
                    }
                    .foregroundStyle(Color.greywireMuted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(
                        Capsule()
                            .strokeBorder(Color.greywireLine, lineWidth: 1)
                    )
                }
                .disabled(viewModel.flagBusy)
                .accessibilityIdentifier("flag-user-button")
            }
        }
    }
}
