import SwiftUI

struct HomeView: View {
    @State private var viewModel = HomeViewModel()
    @State private var showLegal = false

    let onLogout: () -> Void
    let onSessionExpired: () -> Void

    var body: some View {
        NavigationStack {
        VStack(spacing: 0) {
            // Header
            GreywireHeader {
                GreywireGhostButton(title: "Sign out") {
                    Task {
                        await viewModel.logout()
                        onLogout()
                    }
                }
                .accessibilityIdentifier("logout-button")
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Hero
                    Spacer().frame(height: 40)
                    Eyebrow(viewModel.username.map { "Signed in as \($0)" } ?? "Linework series")
                    Text("Your pedalboard,\nconnected.")
                        .font(.greywireDisplay)
                        .foregroundStyle(Color.greywireText)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("home-title")

                    Spacer().frame(height: 12)

                    Text("Set up sounds and setlists here, and Switchyard changes every Linework pedal on your board with one tap.")
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireMuted)

                    Spacer().frame(height: 40)

                    // Membership
                    SectionDivider()
                    Eyebrow("Membership")
                    SectionHeading("Your Greywire account")
                    Spacer().frame(height: 16)
                    MembershipCard(viewModel: viewModel)
                        .accessibilityIdentifier("membership-card")

                    // My Sounds card (members only)
                    if viewModel.membership?.member == true {
                        Spacer().frame(height: 16)
                        NavigationLink {
                            SoundsView(onSessionExpired: onSessionExpired)
                        } label: {
                            GreywireCard {
                                HStack {
                                    Image(systemName: "waveform")
                                        .font(.title2)
                                        .foregroundStyle(Color.greywireCopper)
                                        .frame(width: 40)

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("My Sounds")
                                            .font(.greywireTitle)
                                            .foregroundStyle(Color.greywireText)
                                        Text("Save and manage your pedal presets")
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
                        .accessibilityIdentifier("sounds-card")
                    }

                    Spacer().frame(height: 40)

                    // Main Pedals
                    if !viewModel.mainPedals.isEmpty {
                        SectionDivider()
                        Eyebrow("The pedals")
                        SectionHeading("The first Linework pedals")
                        Spacer().frame(height: 16)

                        ForEach(viewModel.mainPedals) { pedal in
                            PedalCard(pedal: pedal)
                            Spacer().frame(height: 16)
                        }
                    }

                    // Upcoming Pedals
                    if !viewModel.upcomingPedals.isEmpty {
                        SectionDivider()
                        Eyebrow("Coming soon")
                        SectionHeading("Next in the series")
                        Spacer().frame(height: 16)

                        LazyVGrid(columns: [
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)
                        ], spacing: 12) {
                            ForEach(viewModel.upcomingPedals) { pedal in
                                UpcomingPedalCard(pedal: pedal)
                            }
                        }
                        Spacer().frame(height: 16)
                    }

                    Spacer().frame(height: 40)

                    // Legal
                    SectionDivider()
                    Eyebrow("Legal")
                    SectionHeading("Terms and policies")
                    Spacer().frame(height: 16)

                    NavigationLink {
                        LegalView()
                    } label: {
                        GreywireCard {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Legal Documents")
                                        .font(.greywireTitle)
                                        .foregroundStyle(Color.greywireText)
                                    Text("EULA, Privacy Policy")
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

                    Spacer().frame(height: 24)
                }
                .padding(.horizontal, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .task {
            await viewModel.load()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired {
                onSessionExpired()
            }
        }
        }
    }
}

// MARK: - Membership Card

private struct MembershipCard: View {
    let viewModel: HomeViewModel

    var body: some View {
        GreywireCard {
            if viewModel.isLoading && viewModel.membership == nil {
                ProgressView()
                    .tint(Color.greywireCopper)
                    .frame(maxWidth: .infinity, alignment: .center)
            } else if let membership = viewModel.membership {
                if membership.member {
                    StatusPill(text: "Member", dotColor: .greywireSignal)
                    Spacer().frame(height: 12)

                    if membership.pedals.isEmpty {
                        Text("Your membership was granted by Greywire Studio. Pedals you claim will show up here.")
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireMuted)
                    } else {
                        Text("Your pedals")
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)
                        Spacer().frame(height: 8)

                        ForEach(membership.pedals) { pedal in
                            HStack {
                                Text(pedal.model)
                                    .font(.greywireBody)
                                    .foregroundStyle(Color.greywireText)
                                Spacer()
                                Text(pedal.serial)
                                    .font(.greywireMonoSmall)
                                    .foregroundStyle(Color.greywireMuted)
                            }
                            .padding(.vertical, 6)
                        }
                    }
                } else {
                    StatusPill(text: "Not a member yet")
                    Spacer().frame(height: 12)
                    Text("Greywire membership comes with a Greywire pedal. Once you own one, claim it with its serial number to join.")
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireMuted)
                }
            } else {
                Text(viewModel.errorMessage ?? "Couldn't load your membership.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
            }
        }
    }
}

// MARK: - Pedal Card

private struct PedalCard: View {
    let pedal: CatalogPedal

    var body: some View {
        GreywireCard {
            HStack(alignment: .top, spacing: 16) {
                // Illustration
                Image(pedal.slug)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 80, height: 80)

                VStack(alignment: .leading, spacing: 0) {
                    Text(pedal.name)
                        .font(.greywireTitle)
                        .foregroundStyle(Color.greywireText)
                    Spacer().frame(height: 2)
                    Text(pedal.type)
                        .font(.greywireMonoSmall)
                        .foregroundStyle(Color.greywireMuted)
                    if !pedal.blurb.isEmpty {
                        Spacer().frame(height: 10)
                        Text(pedal.blurb)
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireMuted)
                    }
                    if !pedal.status.isEmpty {
                        Spacer().frame(height: 14)
                        StatusPill(text: pedal.status)
                    }
                }
            }
        }
    }
}

// MARK: - Upcoming Pedal Card

private struct UpcomingPedalCard: View {
    let pedal: CatalogPedal

    var body: some View {
        GreywireCard {
            VStack(spacing: 8) {
                Image(pedal.slug)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 60)

                Text(pedal.name)
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)
                    .lineLimit(1)

                Text(pedal.type)
                    .font(.greywireMonoSmall)
                    .foregroundStyle(Color.greywireMuted)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
