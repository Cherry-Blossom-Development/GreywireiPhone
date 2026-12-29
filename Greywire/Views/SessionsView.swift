import SwiftUI
import AVKit

/// The Sessions tab showing recordings.
struct SessionsView: View {
    @State private var viewModel = SessionsViewModel()
    @State private var selectedSession: Session?
    @State private var selectedSessionIsMine = false
    @State private var showUpload = false
    @State private var showRecord = false
    @State private var recordedURL: URL?
    @State private var showCreateBand = false
    @State private var selectedBand: Band?
    @State private var showLyricLab = false
    let onSessionExpired: () -> Void
    let onShowPaywall: (String) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Top bar
                SessionsTopBar(title: "Sessions")

                // Section picker
                SessionsSectionPicker(
                    selected: $viewModel.selectedSection,
                    myCount: viewModel.mySessions.count,
                    bandCount: viewModel.bandSessions.count,
                    bandsCount: viewModel.bands.count,
                    pendingInvites: viewModel.pendingInviteCount
                )

                // Content
                if viewModel.isLoading && viewModel.mySessions.isEmpty && viewModel.bandSessions.isEmpty {
                    Spacer()
                    ProgressView()
                        .tint(Color.greywireCopper)
                    Spacer()
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            Spacer().frame(height: 16)

                            switch viewModel.selectedSection {
                            case .mine:
                                mySessionsContent
                            case .band:
                                bandSessionsContent
                            case .bands:
                                bandsContent
                            }

                            Spacer().frame(height: 24)
                        }
                        .padding(.horizontal, 16)
                        .frame(maxWidth: 632, alignment: .center)
                        .frame(maxWidth: .infinity)
                    }
                    .refreshable {
                        await viewModel.load()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.greywireBg)
            .accessibilityIdentifier("sessions-screen")
            .navigationDestination(item: $selectedSession) { session in
                SessionDetailView(
                    session: session,
                    canDelete: selectedSessionIsMine,
                    onSessionExpired: onSessionExpired,
                    onDeleted: {
                        selectedSession = nil
                        Task { await viewModel.load() }
                    },
                    onUpdated: {
                        Task { await viewModel.load() }
                    }
                )
            }
            .navigationDestination(isPresented: $showUpload) {
                SessionUploadView(
                    recordedURL: recordedURL,
                    onUploaded: { _ in
                        showUpload = false
                        recordedURL = nil
                        viewModel.selectedSection = .mine
                        Task { await viewModel.load() }
                    },
                    onShowPaywall: onShowPaywall,
                    onSessionExpired: onSessionExpired
                )
            }
            .navigationDestination(isPresented: $showRecord) {
                RecordSessionView(
                    onRecorded: { url in
                        recordedURL = url
                        showRecord = false
                        showUpload = true
                    },
                    onSessionExpired: onSessionExpired
                )
            }
            .navigationDestination(isPresented: $showCreateBand) {
                BandFormView(
                    onSaved: { _ in
                        showCreateBand = false
                        Task { await viewModel.load() }
                    },
                    onShowPaywall: onShowPaywall,
                    onSessionExpired: onSessionExpired
                )
            }
            .navigationDestination(item: $selectedBand) { band in
                BandDetailView(
                    bandId: band.id,
                    recordings: viewModel.bandSessions.filter { $0.bandId == band.id },
                    onBack: { selectedBand = nil },
                    onGone: {
                        selectedBand = nil
                        Task { await viewModel.load() }
                    },
                    onOpenSession: { session in
                        selectedSession = session
                        selectedSessionIsMine = false
                    },
                    onShowPaywall: onShowPaywall,
                    onSessionExpired: onSessionExpired
                )
            }
            .navigationDestination(isPresented: $showLyricLab) {
                LyricLabView(onSessionExpired: onSessionExpired)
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

    // MARK: - My Sessions Content

    @ViewBuilder
    private var mySessionsContent: some View {
        // Upload button
        uploadButton
        Spacer().frame(height: 12)

        // Lyric Lab card
        lyricLabCard
        Spacer().frame(height: 16)

        if viewModel.mySessions.isEmpty {
            emptyMySessionsCard
        } else {
            Eyebrow("\(viewModel.mySessions.count) recording\(viewModel.mySessions.count == 1 ? "" : "s")")
            Spacer().frame(height: 12)

            ForEach(viewModel.mySessions) { session in
                SessionRow(session: session, showUploader: false) {
                    selectedSession = session
                    selectedSessionIsMine = true
                }
                .padding(.bottom, 8)
            }
        }
    }

    private var uploadButton: some View {
        HStack(spacing: 12) {
            // Record button
            Button {
                showRecord = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 16))
                    Text("Record")
                        .font(.spaceGrotesk(16, weight: .medium))
                }
                .foregroundStyle(Color.greywireOnCopper)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Capsule().fill(Color.greywireCopper))
            }
            .accessibilityIdentifier("record-button")

            // Upload button
            Button {
                showUpload = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 16))
                    Text("Upload")
                        .font(.spaceGrotesk(16, weight: .medium))
                }
                .foregroundStyle(Color.greywireCopper)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(
                    Capsule()
                        .strokeBorder(Color.greywireCopper, lineWidth: 1)
                )
            }
            .accessibilityIdentifier("upload-button")
        }
    }

    private var lyricLabCard: some View {
        Button {
            showLyricLab = true
        } label: {
            GreywireCard {
                HStack(spacing: 12) {
                    Circle()
                        .fill(Color.greywireSurface2)
                        .frame(width: 44, height: 44)
                        .overlay {
                            Image(systemName: "text.quote")
                                .font(.system(size: 16))
                                .foregroundStyle(Color.greywireCopper)
                        }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lyric Lab")
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)

                        Text("Write and organize your lyrics")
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
        .accessibilityIdentifier("lyric-lab-card")
    }

    private var emptyMySessionsCard: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("No recordings yet")
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)

                Text("Your band practices and solo takes will appear here. Upload one to get started.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
            }
        }
    }

    // MARK: - Band Sessions Content

    @ViewBuilder
    private var bandSessionsContent: some View {
        if viewModel.bandSessions.isEmpty {
            emptyBandSessionsCard
        } else {
            Eyebrow("\(viewModel.bandSessions.count) recording\(viewModel.bandSessions.count == 1 ? "" : "s") from bandmates")
            Spacer().frame(height: 12)

            ForEach(viewModel.bandSessions) { session in
                SessionRow(session: session, showUploader: true) {
                    selectedSession = session
                    selectedSessionIsMine = false
                }
                .padding(.bottom, 8)
            }
        }
    }

    private var emptyBandSessionsCard: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("No band recordings")
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)

                Text("Join a band to see recordings from your bandmates here.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
            }
        }
    }

    // MARK: - Bands Content

    @ViewBuilder
    private var bandsContent: some View {
        // Create band button
        Button {
            showCreateBand = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 16))
                Text("Create a band")
                    .font(.spaceGrotesk(16, weight: .medium))
            }
            .foregroundStyle(Color.greywireOnCopper)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(Capsule().fill(Color.greywireCopper))
        }
        .accessibilityIdentifier("create-band-button")

        Spacer().frame(height: 16)

        // Pending invites
        let invites = viewModel.bands.filter { $0.isInvite }
        if !invites.isEmpty {
            Eyebrow("\(invites.count) pending invite\(invites.count == 1 ? "" : "s")")
            Spacer().frame(height: 12)

            ForEach(invites) { band in
                BandInviteCard(
                    band: band,
                    isAnswering: viewModel.answeringInvites.contains(band.id),
                    onAccept: {
                        Task { await viewModel.answerInvite(band: band, accept: true) }
                    },
                    onDecline: {
                        Task { await viewModel.answerInvite(band: band, accept: false) }
                    }
                )
                .padding(.bottom, 8)
            }

            Spacer().frame(height: 16)
        }

        // Active bands
        let activeBands = viewModel.bands.filter { !$0.isInvite }
        if activeBands.isEmpty && invites.isEmpty {
            emptyBandsCard
        } else if !activeBands.isEmpty {
            Eyebrow("\(activeBands.count) band\(activeBands.count == 1 ? "" : "s")")
            Spacer().frame(height: 12)

            ForEach(activeBands) { band in
                BandRow(band: band) {
                    selectedBand = band
                }
                .padding(.bottom, 8)
            }
        }
    }

    private var emptyBandsCard: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("No bands yet")
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)

                Text("Create a band to collaborate with friends. Upload recordings together, rate each other's takes, and plan gigs with set lists.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
            }
        }
    }
}

// MARK: - Top Bar

private struct SessionsTopBar: View {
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

// MARK: - Section Picker

private struct SessionsSectionPicker: View {
    @Binding var selected: SessionsSection
    let myCount: Int
    let bandCount: Int
    let bandsCount: Int
    let pendingInvites: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(SessionsSection.allCases, id: \.self) { section in
                Button {
                    selected = section
                } label: {
                    HStack(spacing: 6) {
                        Text(section.label)
                            .font(.greywireBody)

                        // Count badge
                        let (count, showInviteBadge) = badgeInfo(for: section)
                        if count > 0 || showInviteBadge {
                            Text("\(count)")
                                .font(.plexMono(11, weight: .medium))
                                .foregroundStyle(showInviteBadge ? Color.greywireOnCopper : Color.greywireBg)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(showInviteBadge ? Color.greywireCopper : (section == selected ? Color.greywireCopper : Color.greywireMuted))
                                .clipShape(Capsule())
                        }
                    }
                    .foregroundStyle(section == selected ? Color.greywireCopper : Color.greywireMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
            }
        }
        .background(Color.greywireSurface)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.greywireLine)
                .frame(height: 1)
        }
    }

    private func badgeInfo(for section: SessionsSection) -> (count: Int, isInvite: Bool) {
        switch section {
        case .mine:
            return (myCount, false)
        case .band:
            return (bandCount, false)
        case .bands:
            // Show pending invites count with copper highlight if there are any
            if pendingInvites > 0 {
                return (pendingInvites, true)
            }
            return (bandsCount, false)
        }
    }
}

// MARK: - Band Invite Card

private struct BandInviteCard: View {
    let band: Band
    let isAnswering: Bool
    let onAccept: () -> Void
    let onDecline: () -> Void

    var body: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Circle()
                        .fill(Color.greywireSurface2)
                        .frame(width: 44, height: 44)
                        .overlay {
                            Image(systemName: "person.3.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(Color.greywireMuted)
                        }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(band.name)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)
                            .lineLimit(1)

                        if let memberCount = band.memberCount {
                            Text("\(memberCount) \(memberCount == 1 ? "member" : "members")")
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)
                        }
                    }

                    Spacer()

                    StatusPill(text: "Invite", dotColor: .greywireCopper)
                }

                if let desc = band.description, !desc.isEmpty {
                    Text(desc)
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireMuted)
                        .lineLimit(2)
                }

                HStack(spacing: 12) {
                    Button(action: onDecline) {
                        Text("Decline")
                            .font(.spaceGrotesk(14, weight: .medium))
                            .foregroundStyle(Color.greywireMuted)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(
                                Capsule()
                                    .strokeBorder(Color.greywireLine, lineWidth: 1)
                            )
                    }
                    .disabled(isAnswering)
                    .accessibilityIdentifier("decline-band-invite-\(band.id)")

                    Button(action: onAccept) {
                        HStack {
                            if isAnswering {
                                ProgressView()
                                    .tint(Color.greywireOnCopper)
                            } else {
                                Text("Accept")
                                    .font(.spaceGrotesk(14, weight: .medium))
                            }
                        }
                        .foregroundStyle(Color.greywireOnCopper)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(Capsule().fill(Color.greywireCopper))
                    }
                    .disabled(isAnswering)
                    .accessibilityIdentifier("accept-band-invite-\(band.id)")
                }
            }
        }
        .accessibilityIdentifier("band-invite-\(band.id)")
    }
}

// MARK: - Band Row

private struct BandRow: View {
    let band: Band
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            GreywireCard {
                HStack(spacing: 12) {
                    Circle()
                        .fill(Color.greywireSurface2)
                        .frame(width: 44, height: 44)
                        .overlay {
                            Image(systemName: "person.3.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(Color.greywireMuted)
                        }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(band.name)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)
                            .lineLimit(1)

                        HStack(spacing: 8) {
                            if let memberCount = band.memberCount {
                                Text("\(memberCount) \(memberCount == 1 ? "member" : "members")")
                                    .font(.greywireCaption)
                                    .foregroundStyle(Color.greywireMuted)
                            }

                            if let role = band.role {
                                StatusPill(text: role.capitalized)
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
        .accessibilityIdentifier("band-row-\(band.id)")
    }
}

// MARK: - Session Row

private struct SessionRow: View {
    let session: Session
    let showUploader: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            GreywireCard {
                HStack(spacing: 12) {
                    // Session icon
                    Circle()
                        .fill(Color.greywireSurface2)
                        .frame(width: 44, height: 44)
                        .overlay {
                            Image(systemName: "waveform")
                                .font(.system(size: 16))
                                .foregroundStyle(Color.greywireMuted)
                        }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(session.displayName)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)
                            .lineLimit(1)

                        HStack(spacing: 8) {
                            // Duration
                            Text(session.formattedDuration)
                                .font(.greywireMonoSmall)
                                .foregroundStyle(Color.greywireMuted)

                            // Type
                            Text(session.typeLabel)
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)

                            // Uploader (for band sessions)
                            if showUploader, let handle = session.uploaderHandle {
                                Text("by @\(handle)")
                                    .font(.greywireCaption)
                                    .foregroundStyle(Color.greywireMuted)
                                    .lineLimit(1)
                            }
                        }
                    }

                    Spacer()

                    // Rating
                    if let avg = session.avgRating {
                        HStack(spacing: 4) {
                            Image(systemName: "star.fill")
                                .font(.caption)
                                .foregroundStyle(Color.greywireCopper)
                            Text(String(format: "%.1f", avg))
                                .font(.greywireMonoSmall)
                                .foregroundStyle(Color.greywireText)
                        }
                    }

                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(Color.greywireMuted)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Session Detail View

struct SessionDetailView: View {
    let session: Session
    let canDelete: Bool
    let onSessionExpired: () -> Void
    let onDeleted: () -> Void
    let onUpdated: () -> Void

    @State private var viewModel: SessionDetailViewModel
    @State private var player: AVPlayer?
    @State private var isPlaying = false
    @State private var showDeleteConfirm = false
    @State private var showEditSheet = false
    @Environment(\.dismiss) private var dismiss

    init(
        session: Session,
        canDelete: Bool = false,
        onSessionExpired: @escaping () -> Void,
        onDeleted: @escaping () -> Void = {},
        onUpdated: @escaping () -> Void = {}
    ) {
        self.session = session
        self.canDelete = canDelete
        self.onSessionExpired = onSessionExpired
        self.onDeleted = onDeleted
        self.onUpdated = onUpdated
        self._viewModel = State(initialValue: SessionDetailViewModel(session: session))
    }

    private var shareURL: URL? {
        URL(string: "https://community.greywirestudio.com/sessions/\(session.id)")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 24)

                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text(session.displayName)
                        .font(.greywireHeadline)
                        .foregroundStyle(Color.greywireText)

                    HStack(spacing: 12) {
                        StatusPill(text: session.typeLabel)

                        if let instrument = session.instrumentName {
                            StatusPill(text: instrument)
                        }

                        if let band = session.bandName {
                            StatusPill(text: band)
                        }
                    }
                }

                Spacer().frame(height: 24)

                // Player card
                GreywireCard {
                    VStack(spacing: 16) {
                        // Waveform placeholder
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.greywireSurface2)
                            .frame(height: 80)
                            .overlay {
                                Image(systemName: "waveform")
                                    .font(.system(size: 32))
                                    .foregroundStyle(Color.greywireMuted.opacity(0.5))
                            }

                        // Duration
                        Text(session.formattedDuration)
                            .font(.greywireMonoSmall)
                            .foregroundStyle(Color.greywireMuted)

                        // Play button
                        Button {
                            togglePlayback()
                        } label: {
                            Circle()
                                .fill(Color.greywireCopper)
                                .frame(width: 64, height: 64)
                                .overlay {
                                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                        .font(.system(size: 24))
                                        .foregroundStyle(Color.greywireBg)
                                        .offset(x: isPlaying ? 0 : 2)
                                }
                        }
                    }
                }

                Spacer().frame(height: 24)

                // Rating section
                SectionDivider()
                Eyebrow("Rating")
                Spacer().frame(height: 12)

                GreywireCard {
                    VStack(spacing: 16) {
                        // Current rating
                        if let avg = viewModel.avgRating {
                            HStack(spacing: 8) {
                                Image(systemName: "star.fill")
                                    .foregroundStyle(Color.greywireCopper)
                                Text(String(format: "%.1f", avg))
                                    .font(.greywireHeadline)
                                    .foregroundStyle(Color.greywireText)
                                Text("(\(viewModel.ratingCount ?? 0) rating\((viewModel.ratingCount ?? 0) == 1 ? "" : "s"))")
                                    .font(.greywireCaption)
                                    .foregroundStyle(Color.greywireMuted)
                            }
                        } else {
                            Text("No ratings yet")
                                .font(.greywireBody)
                                .foregroundStyle(Color.greywireMuted)
                        }

                        // Rating picker
                        VStack(spacing: 8) {
                            Text("Your rating")
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)

                            HStack(spacing: 4) {
                                ForEach(1...10, id: \.self) { rating in
                                    Button {
                                        Task {
                                            if viewModel.currentRating == rating {
                                                await viewModel.rate(nil) // Clear rating
                                            } else {
                                                await viewModel.rate(rating)
                                            }
                                        }
                                    } label: {
                                        Text("\(rating)")
                                            .font(.plexMono(12, weight: .medium))
                                            .foregroundStyle(
                                                viewModel.currentRating == rating
                                                    ? Color.greywireBg
                                                    : Color.greywireMuted
                                            )
                                            .frame(width: 28, height: 28)
                                            .background(
                                                viewModel.currentRating == rating
                                                    ? Color.greywireCopper
                                                    : Color.greywireSurface2
                                            )
                                            .clipShape(RoundedRectangle(cornerRadius: 4))
                                    }
                                    .disabled(viewModel.isRating)
                                }
                            }
                        }
                    }
                }

                Spacer().frame(height: 24)

                // Comments section
                SectionDivider()
                Eyebrow("Comments")
                Spacer().frame(height: 12)

                SessionCommentsSection(viewModel: viewModel)

                Spacer().frame(height: 24)

                // Metadata section
                SectionDivider()
                Eyebrow("Details")
                Spacer().frame(height: 12)

                GreywireCard {
                    VStack(spacing: 12) {
                        if let recordedAt = session.recordedAt {
                            // Recording date is stored as UTC midnight, so show in UTC
                            metadataRow(label: "Recorded", value: formatDate(recordedAt, useUTC: true))
                        }

                        if let uploadedAt = session.uploadedAt {
                            metadataRow(label: "Uploaded", value: formatDate(uploadedAt))
                        }

                        if let uploaderHandle = session.uploaderHandle {
                            metadataRow(label: "By", value: "@\(uploaderHandle)")
                        }

                        // Edit button for own sessions
                        if canDelete {
                            Spacer().frame(height: 4)
                            Button {
                                showEditSheet = true
                            } label: {
                                HStack {
                                    Image(systemName: "pencil")
                                        .font(.caption)
                                    Text("Edit details")
                                        .font(.greywireCaption)
                                }
                                .foregroundStyle(Color.greywireCopper)
                            }
                            .accessibilityIdentifier("edit-details-button")
                        }
                    }
                }

                // Delete button (for user's own sessions)
                if canDelete {
                    Spacer().frame(height: 24)

                    Button {
                        showDeleteConfirm = true
                    } label: {
                        HStack {
                            if viewModel.isDeleting {
                                ProgressView()
                                    .tint(Color.red)
                            } else {
                                Text("Delete session")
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
                    .disabled(viewModel.isDeleting)
                    .accessibilityIdentifier("delete-session-button")

                    if let error = viewModel.deleteError {
                        Spacer().frame(height: 12)
                        Text(error)
                            .font(.greywireCaption)
                            .foregroundStyle(Color.red)
                            .accessibilityIdentifier("delete-error")
                    }
                }

                Spacer().frame(height: 40)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: 632, alignment: .center)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .navigationTitle("Session")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireBg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if let url = shareURL {
                    ShareLink(item: url) {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundStyle(Color.greywireCopper)
                    }
                    .accessibilityIdentifier("share-button")
                }
            }
        }
        .task {
            await viewModel.loadComments()
        }
        .onDisappear {
            player?.pause()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired {
                onSessionExpired()
            }
        }
        .onChange(of: viewModel.deleted) { _, deleted in
            if deleted {
                onDeleted()
            }
        }
        .onChange(of: viewModel.isEditing) { _, editing in
            if !editing {
                onUpdated()
            }
        }
        .sheet(isPresented: $showEditSheet) {
            SessionEditSheet(viewModel: viewModel, session: session)
        }
        .confirmationDialog(
            "Delete this session?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                Task { await viewModel.deleteSession() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("\"\(session.displayName)\" and its ratings will be deleted for everyone. This can't be undone.")
        }
    }

    private func metadataRow(label: String, value: String) -> some View {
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

    private func togglePlayback() {
        if isPlaying {
            player?.pause()
            isPlaying = false
        } else {
            if player == nil {
                setupPlayer()
            }
            player?.play()
            isPlaying = true
        }
    }

    private func setupPlayer() {
        guard let url = APIClient.shared.getSessionStreamURL(id: session.id) else { return }

        // Create request with auth headers
        Task {
            if let token = await KeychainManager.shared.getToken() {
                // For authenticated streaming, we need to use AVURLAsset with headers
                let headers = [
                    "Authorization": "Bearer \(token)",
                    "Cookie": "jwtToken=\(token)"
                ]
                let asset = AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
                let item = AVPlayerItem(asset: asset)
                await MainActor.run {
                    player = AVPlayer(playerItem: item)
                }
            }
        }
    }

    /// Format a backend timestamp for display. Backend dates come as UTC.
    private func formatDate(_ dateStr: String, useUTC: Bool = false) -> String {
        // Try ISO8601 with time
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        var date = isoFormatter.date(from: dateStr)
        if date == nil {
            isoFormatter.formatOptions = [.withInternetDateTime]
            date = isoFormatter.date(from: dateStr)
        }

        // Try date-only format (YYYY-MM-DD)
        if date == nil {
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "yyyy-MM-dd"
            dateFormatter.timeZone = TimeZone(identifier: "UTC")
            date = dateFormatter.date(from: dateStr)
        }

        guard let date else { return dateStr }

        let outputFormatter = DateFormatter()
        outputFormatter.dateFormat = "MMM d, yyyy"
        // For calendar dates (like recorded_at), show in UTC since the backend
        // stores them as midnight UTC. Otherwise local time would show the wrong day
        // for users west of UTC.
        if useUTC {
            outputFormatter.timeZone = TimeZone(identifier: "UTC")
        }
        return outputFormatter.string(from: date)
    }
}

// MARK: - Session Comments Section

private struct SessionCommentsSection: View {
    @Bindable var viewModel: SessionDetailViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Comment input
            VStack(alignment: .leading, spacing: 8) {
                if let replyingTo = viewModel.replyingTo {
                    HStack {
                        Text("Replying to @\(replyingTo.handle ?? "unknown")")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                        Spacer()
                        Button {
                            viewModel.cancelReply()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption)
                                .foregroundStyle(Color.greywireMuted)
                        }
                    }
                }

                HStack(spacing: 8) {
                    TextField("Add a comment...", text: $viewModel.commentText, axis: .vertical)
                        .textFieldStyle(GreywireTextFieldStyle())
                        .lineLimit(1...4)
                        .accessibilityIdentifier("comment-input")

                    Button {
                        Task { await viewModel.postComment() }
                    } label: {
                        if viewModel.isPostingComment {
                            ProgressView()
                                .tint(Color.greywireCopper)
                        } else {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.title2)
                                .foregroundStyle(
                                    viewModel.commentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                        ? Color.greywireMuted
                                        : Color.greywireCopper
                                )
                        }
                    }
                    .disabled(viewModel.commentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isPostingComment)
                    .accessibilityIdentifier("post-comment-button")
                }
            }

            // Comments list
            if viewModel.isLoadingComments {
                HStack {
                    Spacer()
                    ProgressView()
                        .tint(Color.greywireCopper)
                    Spacer()
                }
                .padding(.vertical, 16)
            } else if viewModel.comments.isEmpty {
                Text("No comments yet. Be the first!")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
                    .padding(.vertical, 8)
            } else {
                ForEach(viewModel.comments) { comment in
                    SessionCommentRow(
                        comment: comment,
                        isOwn: viewModel.isOwnComment(comment),
                        isDeleting: viewModel.deletingCommentId == comment.id,
                        onReply: {
                            viewModel.replyingTo = comment
                        },
                        onDelete: {
                            Task { await viewModel.deleteComment(id: comment.id) }
                        }
                    )

                    // Replies (one level deep)
                    if let replies = comment.replies, !replies.isEmpty {
                        ForEach(replies) { reply in
                            SessionCommentRow(
                                comment: reply,
                                isOwn: viewModel.isOwnComment(reply),
                                isDeleting: viewModel.deletingCommentId == reply.id,
                                isReply: true,
                                onReply: nil,
                                onDelete: {
                                    Task { await viewModel.deleteComment(id: reply.id) }
                                }
                            )
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Session Comment Row

private struct SessionCommentRow: View {
    let comment: SessionComment
    let isOwn: Bool
    let isDeleting: Bool
    var isReply: Bool = false
    let onReply: (() -> Void)?
    let onDelete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            // Indent replies
            if isReply {
                Spacer().frame(width: 24)
            }

            // Avatar
            if let photoUrl = comment.photoUrl {
                let fullUrl = photoUrl.hasPrefix("http") ? photoUrl : "\(Config.baseURL)\(photoUrl)"
                AsyncImage(url: URL(string: fullUrl)) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Circle().fill(Color.greywireCopper)
                }
                .frame(width: isReply ? 28 : 32, height: isReply ? 28 : 32)
                .clipShape(Circle())
            } else {
                Circle()
                    .fill(Color.greywireCopper)
                    .frame(width: isReply ? 28 : 32, height: isReply ? 28 : 32)
                    .overlay {
                        Text(String(comment.authorName.prefix(1)).uppercased())
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireOnCopper)
                    }
            }

            VStack(alignment: .leading, spacing: 4) {
                // Header
                HStack(spacing: 6) {
                    Text(comment.authorName)
                        .font(.greywireCaption)
                        .fontWeight(.medium)
                        .foregroundStyle(Color.greywireText)

                    if let handle = comment.handle {
                        Text("@\(handle)")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                    }

                    if let createdAt = comment.createdAt {
                        Text("·")
                            .foregroundStyle(Color.greywireMuted)
                        Text(formatRelativeDate(createdAt))
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }

                // Content
                Text(comment.content ?? "")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireText)

                // Actions
                HStack(spacing: 16) {
                    if let onReply {
                        Button {
                            onReply()
                        } label: {
                            Text("Reply")
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)
                        }
                    }

                    if isOwn {
                        Button {
                            onDelete()
                        } label: {
                            if isDeleting {
                                ProgressView()
                                    .tint(Color.red)
                                    .scaleEffect(0.7)
                            } else {
                                Text("Delete")
                                    .font(.greywireCaption)
                                    .foregroundStyle(Color.red.opacity(0.8))
                            }
                        }
                        .disabled(isDeleting)
                    }
                }
                .padding(.top, 2)
            }

            Spacer()
        }
        .padding(.vertical, 8)
    }

    private func formatRelativeDate(_ dateStr: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        var date = formatter.date(from: dateStr)
        if date == nil {
            formatter.formatOptions = [.withInternetDateTime]
            date = formatter.date(from: dateStr)
        }

        guard let date else { return "" }

        let now = Date()
        let interval = now.timeIntervalSince(date)

        if interval < 60 {
            return "now"
        } else if interval < 3600 {
            let mins = Int(interval / 60)
            return "\(mins)m"
        } else if interval < 86400 {
            let hours = Int(interval / 3600)
            return "\(hours)h"
        } else if interval < 604800 {
            let days = Int(interval / 86400)
            return "\(days)d"
        } else {
            let outputFormatter = DateFormatter()
            outputFormatter.dateFormat = "MMM d"
            return outputFormatter.string(from: date)
        }
    }
}

// MARK: - Session Edit Sheet

private struct SessionEditSheet: View {
    @Bindable var viewModel: SessionDetailViewModel
    let session: Session
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Spacer().frame(height: 8)

                    // Name
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Name")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                        TextField("Session name", text: $viewModel.editName)
                            .textFieldStyle(GreywireTextFieldStyle())
                            .accessibilityIdentifier("edit-name-input")
                    }

                    // Recording date
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Recording Date")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                        DatePicker(
                            "",
                            selection: $viewModel.editRecordedAt,
                            in: ...Date(),
                            displayedComponents: .date
                        )
                        .datePickerStyle(.compact)
                        .labelsHidden()
                        .tint(Color.greywireCopper)
                        .accessibilityIdentifier("edit-date-picker")
                    }

                    // Band (only for band sessions)
                    if session.sessionType == "band" {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Band")
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)
                            Picker("Band", selection: $viewModel.editBandId) {
                                Text("None").tag(nil as Int?)
                                ForEach(viewModel.bands) { band in
                                    Text(band.name).tag(band.id as Int?)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(Color.greywireCopper)
                            .accessibilityIdentifier("edit-band-picker")
                        }
                    }

                    // Instrument (only for solo sessions)
                    if session.sessionType == "individual" {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Instrument")
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)
                            Picker("Instrument", selection: $viewModel.editInstrumentId) {
                                Text("None").tag(nil as Int?)
                                ForEach(viewModel.instruments) { instrument in
                                    Text(instrument.name).tag(instrument.id as Int?)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(Color.greywireCopper)
                            .accessibilityIdentifier("edit-instrument-picker")
                        }
                    }

                    // Error
                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.greywireCaption)
                            .foregroundStyle(Color.red)
                    }

                    Spacer().frame(height: 8)
                }
                .padding(.horizontal, 16)
            }
            .background(Color.greywireBg)
            .navigationTitle("Edit Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.greywireBg, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Color.greywireMuted)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task {
                            await viewModel.saveDetails()
                            dismiss()
                        }
                    } label: {
                        if viewModel.isSaving {
                            ProgressView()
                                .tint(Color.greywireCopper)
                        } else {
                            Text("Save")
                                .foregroundStyle(Color.greywireCopper)
                        }
                    }
                    .disabled(viewModel.isSaving)
                }
            }
            .task {
                await viewModel.loadEditData()
            }
        }
    }
}
