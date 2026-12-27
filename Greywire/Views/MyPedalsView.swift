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
                    } else {
                        // Waiting for you section (offers to accept, or requests to approve)
                        if !viewModel.waitingForYou.isEmpty {
                            TransfersWaitingForYouView(viewModel: viewModel)
                            Spacer().frame(height: 24)
                        }

                        // Pedals list
                        if viewModel.pedals.isEmpty {
                            EmptyPedalsView(onClaimPedal: onClaimPedal)
                        } else {
                            PedalsListView(
                                viewModel: viewModel,
                                onClaimPedal: onClaimPedal
                            )
                        }

                        // Waiting for others section (offers and requests you started)
                        if !viewModel.waitingForOthers.isEmpty {
                            Spacer().frame(height: 24)
                            TransfersWaitingForOthersView(viewModel: viewModel)
                        }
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
        .sheet(item: Binding(
            get: { viewModel.transferringPedal },
            set: { _ in viewModel.hideTransferDialog() }
        )) { pedal in
            TransferPedalSheet(viewModel: viewModel, pedal: pedal)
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
    let viewModel: MyPedalsViewModel
    let onClaimPedal: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(viewModel.pedals) { pedal in
                PedalDetailCard(pedal: pedal) {
                    viewModel.showTransferDialog(for: pedal)
                }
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
    let onTransfer: () -> Void

    var body: some View {
        GreywireCard {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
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

                Spacer()

                // Transfer button
                Button(action: onTransfer) {
                    Image(systemName: "arrow.right.arrow.left")
                        .font(.body)
                        .foregroundStyle(Color.greywireMuted)
                }
                .accessibilityLabel("Transfer pedal")
            }
        }
    }
}

// MARK: - Transfers Waiting For You

private struct TransfersWaitingForYouView: View {
    let viewModel: MyPedalsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Waiting for you")
                .font(.greywireTitle)
                .foregroundStyle(Color.greywireText)

            ForEach(viewModel.waitingForYou) { transfer in
                TransferWaitingCard(
                    transfer: transfer,
                    isProcessing: viewModel.processingTransferIds.contains(transfer.id),
                    onAccept: {
                        Task {
                            if transfer.isApproval {
                                await viewModel.answerRequest(transfer: transfer, approve: true)
                            } else {
                                await viewModel.answerOffer(transfer: transfer, accept: true)
                            }
                        }
                    },
                    onDecline: {
                        Task {
                            if transfer.isApproval {
                                await viewModel.answerRequest(transfer: transfer, approve: false)
                            } else {
                                await viewModel.answerOffer(transfer: transfer, accept: false)
                            }
                        }
                    }
                )
            }
        }
    }
}

private struct TransferWaitingCard: View {
    let transfer: PedalTransfer
    let isProcessing: Bool
    let onAccept: () -> Void
    let onDecline: () -> Void

    var body: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 8) {
                // Pedal info
                Text(transfer.pedal.model)
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireText)

                Text(transfer.pedal.serial)
                    .font(.greywireMonoSmall)
                    .foregroundStyle(Color.greywireMuted)

                Spacer().frame(height: 4)

                // Description
                if transfer.isApproval {
                    Text("@\(transfer.fromHandle) wants to claim this pedal")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                } else {
                    Text("@\(transfer.fromHandle) wants to send this to you")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                }

                Spacer().frame(height: 12)

                // Action buttons
                HStack(spacing: 12) {
                    if isProcessing {
                        ProgressView()
                            .tint(Color.greywireCopper)
                    } else {
                        Button(action: onAccept) {
                            Text(transfer.isApproval ? "Approve" : "Accept")
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireOnCopper)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(Color.greywireCopper)
                                .clipShape(Capsule())
                        }

                        Button(action: onDecline) {
                            Text("Decline")
                                .font(.greywireCaption)
                                .foregroundStyle(Color.greywireText)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .overlay(
                                    Capsule()
                                        .strokeBorder(Color.greywireLine, lineWidth: 1)
                                )
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Transfers Waiting For Others

private struct TransfersWaitingForOthersView: View {
    let viewModel: MyPedalsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Waiting for others")
                .font(.greywireTitle)
                .foregroundStyle(Color.greywireText)

            ForEach(viewModel.waitingForOthers) { transfer in
                TransferPendingCard(
                    transfer: transfer,
                    isProcessing: viewModel.processingTransferIds.contains(transfer.id),
                    onCancel: {
                        Task { await viewModel.cancelTransfer(transfer) }
                    }
                )
            }
        }
    }
}

private struct TransferPendingCard: View {
    let transfer: PedalTransfer
    let isProcessing: Bool
    let onCancel: () -> Void

    var body: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 8) {
                // Pedal info
                Text(transfer.pedal.model)
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireText)

                Text(transfer.pedal.serial)
                    .font(.greywireMonoSmall)
                    .foregroundStyle(Color.greywireMuted)

                Spacer().frame(height: 4)

                // Description
                if transfer.type == "request" {
                    Text("You requested this from the owner")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                } else if let to = transfer.toHandle {
                    Text("Offered to @\(to)")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                }

                Spacer().frame(height: 12)

                // Cancel button
                if isProcessing {
                    ProgressView()
                        .tint(Color.greywireCopper)
                } else {
                    Button(action: onCancel) {
                        Text("Cancel")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireText)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.greywireLine, lineWidth: 1)
                            )
                    }
                }
            }
        }
    }
}

// MARK: - Transfer Pedal Sheet

private struct TransferPedalSheet: View {
    let viewModel: MyPedalsViewModel
    let pedal: GreywirePedal
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 24)

                Text("Transfer \(pedal.model)")
                    .font(.greywireHeadline)
                    .foregroundStyle(Color.greywireText)
                    .padding(.horizontal, 16)

                Spacer().frame(height: 8)

                Text("Enter the username of the person you're transferring this pedal to. They'll need to accept the transfer.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
                    .padding(.horizontal, 16)

                Spacer().frame(height: 24)

                GreywireTextField(
                    label: "Username",
                    text: Binding(
                        get: { viewModel.transferHandle },
                        set: { viewModel.transferHandle = $0 }
                    ),
                    isEnabled: !viewModel.isTransferring,
                    placeholder: "e.g. guitarist123"
                )
                .padding(.horizontal, 16)

                if let message = viewModel.transferMessage {
                    Spacer().frame(height: 12)
                    Text(message)
                        .font(.greywireCaption)
                        .foregroundStyle(message.contains("sent") || message.contains("offered") ? Color.greywireSignal : Color.greywireError)
                        .padding(.horizontal, 16)
                }

                Spacer().frame(height: 24)

                GreywireButton(
                    title: "Transfer pedal",
                    action: {
                        Task { await viewModel.offerTransfer() }
                    },
                    isLoading: viewModel.isTransferring,
                    isEnabled: !viewModel.transferHandle.trimmingCharacters(in: .whitespaces).isEmpty && !viewModel.isTransferring
                )
                .padding(.horizontal, 16)

                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.greywireBg)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Color.greywireText)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

