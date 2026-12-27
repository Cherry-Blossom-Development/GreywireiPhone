import SwiftUI

/// The main tab-based navigation container. Shows the bottom tab bar
/// and manages navigation between tabs and to full-screen overlays.
struct MainTabView: View {
    @State private var selectedTab: GreywireTab = .home
    @State private var showClaimPedal = false
    @State private var showLegal = false
    @State private var showPaywall = false
    @State private var paywallMessage = ""
    @State private var homeViewModel = HomeViewModel()
    @State private var chatViewModel = ChatViewModel()

    let onLogout: () -> Void
    let onSessionExpired: () -> Void

    /// Show the paywall when a 402 response is received.
    func showSubscriptionRequired(message: String) {
        paywallMessage = message
        showPaywall = true
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeTabContent(
                viewModel: homeViewModel,
                onClaimPedal: { showClaimPedal = true },
                onOpenLegal: { showLegal = true },
                onSessionExpired: onSessionExpired
            )
            .tabItem {
                Image(systemName: "house.fill")
                Text("Home")
            }
            .tag(GreywireTab.home)

            SessionsView(
                onSessionExpired: onSessionExpired,
                onShowPaywall: { message in showSubscriptionRequired(message: message) }
            )
            .tabItem {
                Image(systemName: "music.note.list")
                Text("Sessions")
            }
            .tag(GreywireTab.sessions)

            ChatView(viewModel: chatViewModel, onSessionExpired: onSessionExpired)
                .tabItem {
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                    Text("Chat")
                }
                .tag(GreywireTab.chat)
                .badge(chatViewModel.totalUnreadCount > 0 ? chatViewModel.totalUnreadCount : 0)

            FriendsView(
                onSessionExpired: onSessionExpired,
                onOpenChat: { room in
                    chatViewModel.pendingDm = room
                    selectedTab = .chat
                }
            )
            .tabItem {
                Image(systemName: "person.2.fill")
                Text("Friends")
            }
            .tag(GreywireTab.friends)

            ProfileView(
                onLogout: {
                    Task {
                        await homeViewModel.logout()
                        onLogout()
                    }
                },
                onSessionExpired: onSessionExpired
            )
            .tabItem {
                Image(systemName: "person.fill")
                Text("Profile")
            }
            .tag(GreywireTab.profile)
        }
        .tint(Color.greywireCopper)
        .fullScreenCover(isPresented: $showClaimPedal) {
            ClaimPedalView(
                onBack: { showClaimPedal = false },
                onDone: {
                    showClaimPedal = false
                    // Refresh membership after claiming
                    Task { await homeViewModel.load() }
                },
                onSessionExpired: {
                    showClaimPedal = false
                    onSessionExpired()
                }
            )
        }
        .fullScreenCover(isPresented: $showLegal) {
            LegalNavigationView(onBack: { showLegal = false })
        }
        .fullScreenCover(isPresented: $showPaywall) {
            PaywallView(
                message: paywallMessage,
                onDismiss: { showPaywall = false }
            )
        }
        .task {
            // Record analytics visit once when tabs appear
            await AnalyticsService.shared.recordVisit()
        }
        .onChange(of: selectedTab) { _, newTab in
            // Track feature when tab is selected
            Task {
                switch newTab {
                case .sessions:
                    await AnalyticsService.shared.recordFeature(.sessions)
                case .chat:
                    await AnalyticsService.shared.recordFeature(.chat)
                case .friends:
                    await AnalyticsService.shared.recordFeature(.friends)
                default:
                    break
                }
            }
        }
    }
}

// MARK: - Home Tab Content

/// The Home tab content, which is a modified version of the original HomeView
/// that integrates with the tab navigation.
private struct HomeTabContent: View {
    let viewModel: HomeViewModel
    let onClaimPedal: () -> Void
    let onOpenLegal: () -> Void
    let onSessionExpired: () -> Void

    private var isMember: Bool {
        viewModel.membership?.member == true
    }

    private var pedalCount: Int {
        viewModel.membership?.pedals.count ?? 0
    }

    private var transfersWaiting: Int {
        viewModel.membership?.transfersWaiting ?? 0
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Hero
                    Spacer().frame(height: 24)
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
                    MembershipCardContent(
                        viewModel: viewModel,
                        onClaimPedal: onClaimPedal
                    )
                    .accessibilityIdentifier("membership-card")

                    // My Pedals card (only for members)
                    if isMember {
                        Spacer().frame(height: 16)
                        NavigationLink {
                            MyPedalsView(
                                onClaimPedal: onClaimPedal,
                                onSessionExpired: onSessionExpired
                            )
                        } label: {
                            GreywireCard {
                                HStack {
                                    Text("My Pedals")
                                        .font(.greywireTitle)
                                        .foregroundStyle(Color.greywireText)

                                    // Transfers badge
                                    if transfersWaiting > 0 {
                                        Text("\(transfersWaiting)")
                                            .font(.plexMono(11, weight: .medium))
                                            .foregroundStyle(Color.greywireOnCopper)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 2)
                                            .background(Color.greywireCopper)
                                            .clipShape(Capsule())
                                    }

                                    Spacer()
                                    Text("\(pedalCount)")
                                        .font(.greywireBody)
                                        .foregroundStyle(Color.greywireMuted)
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(Color.greywireMuted)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("my-pedals-card")
                    }

                    Spacer().frame(height: 40)

                    // Pedals
                    SectionDivider()
                    Eyebrow("The pedals")
                    SectionHeading(viewModel.mainPedals.count <= 2 ? "The first Linework pedals" : "The Linework series")
                    Spacer().frame(height: 16)

                    ForEach(viewModel.mainPedals) { pedal in
                        PedalInfoCard(pedal: pedal)
                        Spacer().frame(height: 16)
                    }

                    // Upcoming pedals row
                    if !viewModel.upcomingPedals.isEmpty {
                        Spacer().frame(height: 8)
                        Text("Next in the series")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                        Spacer().frame(height: 8)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(viewModel.upcomingPedals) { pedal in
                                    UpcomingPedalCard(pedal: pedal)
                                }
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

                    Button(action: onOpenLegal) {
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
                    .accessibilityIdentifier("legal-card")

                    Spacer().frame(height: 24)
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: 632, alignment: .center)
                .frame(maxWidth: .infinity)
            }
            .background(Color.greywireBg)
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) {
                    HStack {
                        GreywireBrand()
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                    Rectangle()
                        .fill(Color.greywireLine)
                        .frame(height: 1)
                }
                .background(Color.greywireBg)
            }
            .navigationBarHidden(true)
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
}

// MARK: - Membership Card Content

private struct MembershipCardContent: View {
    let viewModel: HomeViewModel
    let onClaimPedal: () -> Void

    var body: some View {
        GreywireCard {
            if viewModel.isLoading && viewModel.membership == nil {
                ProgressView()
                    .tint(Color.greywireCopper)
                    .frame(maxWidth: .infinity, alignment: .center)
            } else if viewModel.isGuest {
                // Guest accounts can never be members
                StatusPill(text: "Guest account")
                Spacer().frame(height: 12)
                Text("Guest accounts can't claim pedals or become Greywire members. Create a full account to unlock all features.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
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

                    Spacer().frame(height: 16)

                    GreywireGhostButton(title: "Claim another pedal") {
                        onClaimPedal()
                    }
                    .accessibilityIdentifier("claim-pedal-button")
                } else {
                    StatusPill(text: "Not a member yet")
                    Spacer().frame(height: 12)
                    Text("Greywire membership comes with a Greywire pedal. Once you own one, claim it with its serial number to join.")
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireMuted)

                    Spacer().frame(height: 16)

                    GreywireGhostButton(title: "Claim a pedal") {
                        onClaimPedal()
                    }
                    .accessibilityIdentifier("claim-pedal-button")
                }
            } else {
                Text(viewModel.errorMessage ?? "Couldn't load your membership.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
            }
        }
    }
}

// MARK: - Pedal Cards

private struct PedalInfoCard: View {
    let pedal: CatalogPedal

    var body: some View {
        GreywireCard {
            HStack(alignment: .top, spacing: 16) {
                // Pedal illustration (by slug)
                PedalImage(slug: pedal.slug)
                    .frame(width: 80, height: 120)

                // Text content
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

private struct UpcomingPedalCard: View {
    let pedal: CatalogPedal

    var body: some View {
        VStack(spacing: 8) {
            PedalImage(slug: pedal.slug)
                .frame(width: 60, height: 90)

            Text(pedal.name)
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireText)
                .lineLimit(1)
        }
        .frame(width: 80)
    }
}

/// Shows the pedal illustration by slug, or a placeholder for unknown slugs.
private struct PedalImage: View {
    let slug: String

    /// Known pedal slugs that have bundled illustrations.
    private static let knownSlugs = Set(["flashover", "switchyard", "tap-changer", "three-phase", "rolling-blackout", "double-circuit"])

    var body: some View {
        if Self.knownSlugs.contains(slug) {
            Image(slug)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else {
            // Placeholder for pedals added after this app version
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.greywireSurface2)
                .overlay(
                    Image(systemName: "questionmark")
                        .font(.title2)
                        .foregroundStyle(Color.greywireMuted)
                )
        }
    }
}

// MARK: - Legal Navigation View

/// Full-screen legal documents navigation with its own NavigationStack.
private struct LegalNavigationView: View {
    let onBack: () -> Void

    var body: some View {
        NavigationStack {
            LegalView()
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button(action: onBack) {
                            Image(systemName: "xmark")
                                .foregroundStyle(Color.greywireText)
                        }
                    }
                }
        }
    }
}

