import SwiftUI

struct MyPedalsView: View {
    @State private var viewModel = MyPedalsViewModel()

    let onClaimPedal: () -> Void
    let onSessionExpired: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer().frame(height: 24)

                    if viewModel.isLoading && viewModel.membership == nil {
                        ProgressView()
                            .tint(Color.greywireCopper)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 40)
                    } else if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireError)
                            .padding(.top, 40)
                    } else if viewModel.pedals.isEmpty {
                        // Empty state
                        EmptyPedalsView(onClaimPedal: onClaimPedal)
                    } else {
                        // Pedal list
                        PedalsListView(
                            pedals: viewModel.pedals,
                            onClaimPedal: onClaimPedal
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
        .navigationTitle("My Pedals")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireSurface, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .accessibilityIdentifier("my-pedals-screen")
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

// MARK: - Empty State

private struct EmptyPedalsView: View {
    let onClaimPedal: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GreywireCard {
                Text("You haven't claimed any pedals yet.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
                    .accessibilityIdentifier("empty-state-message")

                Spacer().frame(height: 16)

                GreywireButton(title: "Claim a pedal") {
                    onClaimPedal()
                }
                .accessibilityIdentifier("claim-another-button")
            }
        }
    }
}

// MARK: - Pedals List

private struct PedalsListView: View {
    let pedals: [GreywirePedal]
    let onClaimPedal: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(pedals) { pedal in
                PedalDetailCard(pedal: pedal)
                    .accessibilityIdentifier("pedal-card-\(pedal.id)")
            }

            // Claim another pedal card
            Button(action: onClaimPedal) {
                GreywireCard {
                    HStack {
                        Image(systemName: "plus")
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireCopper)

                        Text("Claim another pedal")
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireText)

                        Spacer()
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("claim-another-button")
        }
    }
}

// MARK: - Pedal Detail Card

private struct PedalDetailCard: View {
    let pedal: GreywirePedal

    var body: some View {
        GreywireCard {
            // Model name as title
            Text(pedal.model)
                .font(.greywireTitle)
                .foregroundStyle(Color.greywireText)

            Spacer().frame(height: 12)

            // Serial number
            HStack {
                Text("Serial:")
                    .font(.greywireCaption)
                    .foregroundStyle(Color.greywireMuted)
                Text(pedal.serial)
                    .font(.greywireMonoSmall)
                    .foregroundStyle(Color.greywireText)
            }

            // Build date
            if let buildDate = formatPedalDate(pedal.buildDate, includeDay: false) {
                Spacer().frame(height: 6)
                HStack {
                    Text("Built")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                    Text(buildDate)
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireText)
                }
            }

            // Claim date
            if let claimedAt = formatPedalDate(pedal.claimedAt, includeDay: true) {
                Spacer().frame(height: 6)
                HStack {
                    Text("Claimed")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                    Text(claimedAt)
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireText)
                }
            }
        }
    }
}
