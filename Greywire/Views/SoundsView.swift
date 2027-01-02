import SwiftUI

struct SoundsView: View {
    @State private var viewModel = SoundsViewModel()
    @State private var showNewSound = false
    @State private var selectedSound: Sound?
    @State private var soundToDelete: Sound?

    let onSessionExpired: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer().frame(height: 24)

                    if viewModel.isLoading && viewModel.sounds.isEmpty {
                        ProgressView()
                            .tint(Color.greywireCopper)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 40)
                    } else if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireError)
                            .padding(.top, 40)
                    } else if viewModel.sounds.isEmpty {
                        EmptySoundsView(onCreateSound: { showNewSound = true })
                    } else {
                        SoundsListView(
                            sounds: viewModel.sounds,
                            deletingId: viewModel.deletingId,
                            onSelect: { selectedSound = $0 },
                            onDelete: { soundToDelete = $0 },
                            onCreateSound: { showNewSound = true }
                        )
                    }

                    Spacer().frame(height: 24)
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: 632, alignment: .center)
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .navigationTitle("My Sounds")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireSurface, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: { showNewSound = true }) {
                    Image(systemName: "plus")
                        .foregroundStyle(Color.greywireCopper)
                }
                .accessibilityIdentifier("create-sound-button")
            }
        }
        .accessibilityIdentifier("sounds-screen")
        .task {
            await viewModel.load()
        }
        .refreshable {
            await viewModel.load()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired { onSessionExpired() }
        }
        .sheet(isPresented: $showNewSound) {
            SoundFormSheet(
                pedalDefinitions: viewModel.pedalDefinitions,
                onSave: { name, description in
                    Task {
                        if let sound = await viewModel.createSound(name: name, description: description) {
                            showNewSound = false
                            selectedSound = sound
                        }
                    }
                }
            )
        }
        .navigationDestination(item: $selectedSound) { sound in
            SoundDetailView(soundId: sound.id, onSessionExpired: onSessionExpired) {
                // Refresh sounds list when returning
                Task { await viewModel.load() }
            }
        }
        .alert("Delete Sound", isPresented: Binding(
            get: { soundToDelete != nil },
            set: { if !$0 { soundToDelete = nil } }
        )) {
            Button("Delete", role: .destructive) {
                if let sound = soundToDelete {
                    Task { await viewModel.deleteSound(id: sound.id) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let sound = soundToDelete {
                Text("Are you sure you want to delete \"\(sound.name)\"?")
            }
        }
    }
}

// MARK: - Empty State

private struct EmptySoundsView: View {
    let onCreateSound: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GreywireCard {
                Text("No sounds yet")
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)

                Spacer().frame(height: 8)

                Text("Create a sound to save your pedal settings. When Switchyard arrives, you'll be able to switch sounds with one tap.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)

                Spacer().frame(height: 16)

                GreywireButton(title: "Create a sound") {
                    onCreateSound()
                }
                .accessibilityIdentifier("create-sound-button")
            }
        }
    }
}

// MARK: - Sounds List

private struct SoundsListView: View {
    let sounds: [Sound]
    let deletingId: Int?
    let onSelect: (Sound) -> Void
    let onDelete: (Sound) -> Void
    let onCreateSound: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(sounds) { sound in
                SoundCard(
                    sound: sound,
                    isDeleting: deletingId == sound.id,
                    onSelect: { onSelect(sound) },
                    onDelete: { onDelete(sound) }
                )
                .accessibilityIdentifier("sound-\(sound.id)")
            }

            // Create another sound card
            Button(action: onCreateSound) {
                GreywireCard {
                    HStack {
                        Image(systemName: "plus")
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireCopper)

                        Text("Create another sound")
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireText)

                        Spacer()
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Sound Card

private struct SoundCard: View {
    let sound: Sound
    let isDeleting: Bool
    let onSelect: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Button(action: onSelect) {
            GreywireCard {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(sound.name)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)
                            .lineLimit(1)

                        if let description = sound.description, !description.isEmpty {
                            Spacer().frame(height: 4)
                            Text(description)
                                .font(.greywireBody)
                                .foregroundStyle(Color.greywireMuted)
                                .lineLimit(2)
                        }

                        Spacer().frame(height: 12)

                        // Active pedals
                        if !sound.activePedals.isEmpty {
                            HStack(spacing: 8) {
                                ForEach(sound.activePedals, id: \.self) { model in
                                    PedalChip(model: model)
                                }
                            }
                        } else {
                            Text("No pedals enabled")
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireMuted)
                        }

                        Spacer().frame(height: 8)

                        Text(sound.formattedDate)
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                    }

                    Spacer()

                    if isDeleting {
                        ProgressView()
                            .tint(Color.greywireCopper)
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive, action: onDelete) {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}

// MARK: - Pedal Chip

private struct PedalChip: View {
    let model: String

    var displayName: String {
        // Convert model slug to display name
        model.split(separator: "-").map { $0.capitalized }.joined(separator: " ")
    }

    var body: some View {
        Text(displayName)
            .font(.greywireMonoSmall)
            .foregroundStyle(Color.greywireCopper)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.greywireCopper.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}
