import SwiftUI
@preconcurrency import PhotosUI

private let presetBackgroundColors = [
    "#141619", "#1c1f23", "#1a1a2e", "#16213e",
    "#0f3460", "#533483", "#7d1e6a", "#000000"
]

struct BandPageSetupView: View {
    let bandId: Int
    @State private var viewModel: BandPageSetupViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPhoto: PhotosPickerItem?

    let onBack: () -> Void
    let onSessionExpired: () -> Void

    init(bandId: Int, onBack: @escaping () -> Void, onSessionExpired: @escaping () -> Void) {
        self.bandId = bandId
        self._viewModel = State(initialValue: BandPageSetupViewModel(bandId: bandId))
        self.onBack = onBack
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
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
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

                        // Title
                        Text("\(viewModel.bandName) — Band Page")
                            .font(.greywireHeadline)
                            .foregroundStyle(Color.greywireText)
                            .accessibilityAddTraits(.isHeader)

                        // Error message
                        if let error = viewModel.errorMessage {
                            Text(error)
                                .font(.greywireBody)
                                .foregroundStyle(Color.red)
                        }

                        // Save message
                        if let message = viewModel.saveMessage {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.greywireSignal)
                                Text(message)
                                    .font(.greywireBody)
                                    .foregroundStyle(Color.greywireSignal)
                            }
                        }

                        PublishCard(viewModel: viewModel)
                        PageSettingsCard(viewModel: viewModel)
                        BackgroundPhotoCard(viewModel: viewModel, selectedPhoto: $selectedPhoto)

                        // Members & Instruments
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Members & Instruments")
                                .font(.greywireTitle)
                                .foregroundStyle(Color.greywireText)
                            Text("Check the instruments each member plays. Changes save automatically.")
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)
                        }

                        ForEach(viewModel.members) { member in
                            MemberInstrumentsCard(viewModel: viewModel, member: member)
                        }

                        // Featured Songs
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Featured Songs")
                                .font(.greywireTitle)
                                .foregroundStyle(Color.greywireText)
                            Text("Check songs to feature on your band page. Use arrows to reorder.")
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)
                        }

                        if viewModel.songs.isEmpty {
                            Text("No band sessions uploaded yet.")
                                .font(.greywireBody)
                                .foregroundStyle(Color.greywireMuted)
                        } else {
                            ForEach(viewModel.sortedSongs) { song in
                                SongRow(viewModel: viewModel, song: song)
                            }
                        }

                        // View Public Page button
                        if let publicUrl = viewModel.publicUrl, let url = URL(string: publicUrl) {
                            Link(destination: url) {
                                HStack {
                                    Spacer()
                                    Text("View Public Page")
                                        .font(.spaceGrotesk(14, weight: .medium))
                                    Image(systemName: "arrow.up.right")
                                        .font(.caption)
                                    Spacer()
                                }
                                .foregroundStyle(Color.greywireOnCopper)
                                .frame(height: 48)
                                .background(Capsule().fill(Color.greywireCopper))
                            }
                            .accessibilityIdentifier("view-public-page-button")
                        }

                        Spacer().frame(height: 40)
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: 632, alignment: .center)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .accessibilityIdentifier("band-page-setup-screen")
        .task {
            await AnalyticsService.shared.recordFeature(.bandPages)
            await viewModel.load()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired { onSessionExpired() }
        }
        .onChange(of: selectedPhoto) {
            guard let item = selectedPhoto else { return }
            selectedPhoto = nil
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    await viewModel.uploadBackground(imageData: data)
                }
            }
        }
    }
}

// MARK: - Publish Card

private struct PublishCard: View {
    @Bindable var viewModel: BandPageSetupViewModel

    var body: some View {
        GreywireCard {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Publish Band Page")
                        .font(.greywireTitle)
                        .foregroundStyle(Color.greywireText)
                    Text(viewModel.bandUrl.isEmpty ? "Set a URL below to publish your page." : "/band/\(viewModel.bandUrl)")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { viewModel.isPublished },
                    set: { viewModel.updatePublished($0) }
                ))
                .labelsHidden()
                .tint(Color.greywireCopper)
            }
        }
        .accessibilityIdentifier("publish-toggle-card")
    }
}

// MARK: - Page Settings Card

private struct PageSettingsCard: View {
    @Bindable var viewModel: BandPageSetupViewModel

    var body: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 16) {
                Text("Page Settings")
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)

                // Band URL
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("/band/")
                            .font(.greywireMonoSmall)
                            .foregroundStyle(Color.greywireMuted)
                        TextField("my-band-name", text: Binding(
                            get: { viewModel.bandUrl },
                            set: { viewModel.updateBandUrl($0) }
                        ))
                        .textFieldStyle(GreywireTextFieldStyle())
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("band-url-input")
                    }
                    Text("Lowercase letters, numbers, and hyphens only.")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                }

                // Band Story
                VStack(alignment: .leading, spacing: 4) {
                    Text("Band Story")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                    TextEditor(text: Binding(
                        get: { viewModel.story },
                        set: { viewModel.updateStory($0) }
                    ))
                    .scrollContentBackground(.hidden)
                    .background(Color.greywireSurface2)
                    .foregroundStyle(Color.greywireText)
                    .font(.greywireBody)
                    .frame(minHeight: 100)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(Color.greywireLine, lineWidth: 1)
                    )
                    .accessibilityIdentifier("band-story-input")
                }

                // Background Color
                VStack(alignment: .leading, spacing: 8) {
                    Text("Background Color")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)

                    // Preset colors
                    HStack(spacing: 8) {
                        ForEach(presetBackgroundColors, id: \.self) { hex in
                            Circle()
                                .fill(Color(hex: hex) ?? .black)
                                .frame(width: 32, height: 32)
                                .overlay {
                                    if viewModel.backgroundColor == hex {
                                        Circle().stroke(Color.greywireCopper, lineWidth: 2)
                                    }
                                }
                                .onTapGesture {
                                    viewModel.updateBackgroundColor(hex)
                                }
                        }
                    }

                    HStack {
                        TextField("#141619", text: Binding(
                            get: { viewModel.backgroundColor },
                            set: { viewModel.updateBackgroundColor($0) }
                        ))
                        .textFieldStyle(GreywireTextFieldStyle())
                        .frame(width: 120)
                        .accessibilityIdentifier("background-color-input")

                        if !viewModel.backgroundColor.isEmpty {
                            Button("Reset") {
                                viewModel.updateBackgroundColor("")
                            }
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireCopper)
                        }
                    }

                    Text("Shown behind your page content.")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                }

                // Save button
                GreywireButton(
                    title: viewModel.isSavingSettings ? "Saving..." : "Save Settings",
                    action: { Task { await viewModel.saveSettings() } },
                    isLoading: viewModel.isSavingSettings,
                    isEnabled: !viewModel.isSavingSettings
                )
                .accessibilityIdentifier("save-settings-button")
            }
        }
    }
}

// MARK: - Background Photo Card

private struct BackgroundPhotoCard: View {
    @Bindable var viewModel: BandPageSetupViewModel
    @Binding var selectedPhoto: PhotosPickerItem?

    var body: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Background Photo")
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)

                if let photoUrl = viewModel.backgroundPhotoUrl {
                    // The URL may be a full S3 URL or a relative path
                    let fullUrl = photoUrl.hasPrefix("http") ? photoUrl : "\(Config.baseURL)\(photoUrl)"
                    AsyncImage(url: URL(string: fullUrl)) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Color.greywireSurface2
                    }
                    .frame(height: 160)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    Button {
                        Task { await viewModel.removeBackground() }
                    } label: {
                        Text("Remove")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.red)
                    }
                    .disabled(viewModel.isUploadingBackground)
                    .accessibilityIdentifier("remove-background-button")
                } else {
                    Text("No background photo set.")
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireMuted)
                }

                let isUploading = viewModel.isUploadingBackground
                let hasPhoto = viewModel.backgroundPhotoUrl != nil
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    HStack {
                        if isUploading {
                            ProgressView()
                                .tint(Color.greywireCopper)
                            Text("Uploading...")
                                .font(.greywireBody)
                                .foregroundStyle(Color.greywireText)
                        } else {
                            Text(hasPhoto ? "Replace Photo" : "Upload Photo")
                                .font(.greywireBody)
                                .foregroundStyle(Color.greywireCopper)
                        }
                    }
                }
                .disabled(isUploading)
                .accessibilityIdentifier("upload-background-button")
            }
        }
    }
}

// MARK: - Member Instruments Card

private struct MemberInstrumentsCard: View {
    @Bindable var viewModel: BandPageSetupViewModel
    let member: BandPageMember

    var body: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    // Avatar
                    if let photoUrl = member.photoUrl {
                        // The URL may be a full S3 URL or a relative path
                        let fullUrl = photoUrl.hasPrefix("http") ? photoUrl : "\(Config.baseURL)\(photoUrl)"
                        AsyncImage(url: URL(string: fullUrl)) { image in
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } placeholder: {
                            Circle()
                                .fill(Color.greywireCopper)
                        }
                        .frame(width: 40, height: 40)
                        .clipShape(Circle())
                    } else {
                        Circle()
                            .fill(Color.greywireCopper)
                            .frame(width: 40, height: 40)
                            .overlay {
                                Text(String(member.handle.prefix(1)).uppercased())
                                    .foregroundStyle(Color.greywireOnCopper)
                                    .font(.greywireTitle)
                            }
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(member.displayName)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)
                        HStack(spacing: 4) {
                            Text("@\(member.handle)")
                                .font(.greywireMonoSmall)
                                .foregroundStyle(Color.greywireMuted)
                            if member.role == "owner" {
                                Text("· owner")
                                    .font(.greywireCaption)
                                    .foregroundStyle(Color.greywireMuted)
                            }
                        }
                    }

                    Spacer()

                    if viewModel.savingMemberIds.contains(member.id) {
                        ProgressView()
                            .tint(Color.greywireCopper)
                    }
                }

                // Instrument chips
                FlowLayout(spacing: 6) {
                    ForEach(viewModel.instruments) { instrument in
                        let isSelected = member.instrumentIds.contains(instrument.id)
                        Button {
                            viewModel.toggleInstrument(for: member, instrumentId: instrument.id)
                        } label: {
                            Text(instrument.name)
                                .font(.greywireCaption)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(isSelected ? Color.greywireCopper : Color.greywireSurface2)
                                .foregroundStyle(isSelected ? Color.greywireOnCopper : Color.greywireText)
                                .clipShape(Capsule())
                        }
                    }
                }
            }
        }
        .accessibilityIdentifier("member-instruments-\(member.id)")
    }
}

// MARK: - Song Row

private struct SongRow: View {
    @Bindable var viewModel: BandPageSetupViewModel
    let song: BandPageSession

    var body: some View {
        GreywireCard {
            HStack(spacing: 12) {
                Button {
                    viewModel.toggleSong(song)
                } label: {
                    Image(systemName: song.onPage ? "checkmark.square.fill" : "square")
                        .font(.title2)
                        .foregroundStyle(song.onPage ? Color.greywireCopper : Color.greywireMuted)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(song.name?.isEmpty == false ? song.name! : "Untitled")
                        .font(.greywireTitle)
                        .foregroundStyle(Color.greywireText)

                    let meta = [song.uploaderHandle, song.instrumentName]
                        .compactMap { $0 }
                        .joined(separator: " · ")
                    if !meta.isEmpty {
                        Text(meta)
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }

                Spacer()

                if song.onPage {
                    VStack(spacing: 0) {
                        Button {
                            viewModel.moveSong(song, direction: -1)
                        } label: {
                            Image(systemName: "chevron.up")
                                .font(.caption)
                                .frame(width: 28, height: 28)
                        }
                        Button {
                            viewModel.moveSong(song, direction: 1)
                        } label: {
                            Image(systemName: "chevron.down")
                                .font(.caption)
                                .frame(width: 28, height: 28)
                        }
                    }
                    .foregroundStyle(Color.greywireMuted)
                }
            }
        }
        .accessibilityIdentifier("band-page-song-\(song.id)")
    }
}

// MARK: - Flow Layout

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = layout(in: proposal.width ?? 0, subviews: subviews)
        return CGSize(width: proposal.width ?? 0, height: result.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = layout(in: bounds.width, subviews: subviews)
        for (index, subview) in subviews.enumerated() {
            subview.place(at: CGPoint(x: bounds.minX + result.positions[index].x, y: bounds.minY + result.positions[index].y), proposal: .unspecified)
        }
    }

    private func layout(in width: CGFloat, subviews: Subviews) -> (positions: [CGPoint], height: CGFloat) {
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)

            if x + size.width > width && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }

            positions.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        return (positions, y + rowHeight)
    }
}

// MARK: - Color Extension

extension Color {
    init?(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")

        var rgb: UInt64 = 0
        guard Scanner(string: hexSanitized).scanHexInt64(&rgb) else { return nil }

        let r = Double((rgb >> 16) & 0xFF) / 255.0
        let g = Double((rgb >> 8) & 0xFF) / 255.0
        let b = Double(rgb & 0xFF) / 255.0

        self.init(red: r, green: g, blue: b)
    }
}
