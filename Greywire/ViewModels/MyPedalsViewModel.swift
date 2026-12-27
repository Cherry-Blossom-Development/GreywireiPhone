import Foundation

@MainActor
@Observable
final class MyPedalsViewModel {
    var membership: MembershipResponse?
    var transfers: TransfersResponse?
    var isLoading = false
    var errorMessage: String?
    var sessionExpired = false

    // Transfer dialog state
    var transferringPedal: GreywirePedal?
    var transferHandle: String = ""
    var isTransferring = false
    var transferMessage: String?

    // Action loading states
    var processingTransferIds: Set<Int> = []

    var pedals: [GreywirePedal] {
        membership?.pedals ?? []
    }

    var waitingForYou: [PedalTransfer] {
        transfers?.waitingForYou ?? []
    }

    var waitingForOthers: [PedalTransfer] {
        transfers?.waitingForOthers ?? []
    }

    func load() async {
        isLoading = true
        errorMessage = nil

        // Load membership and transfers in parallel
        async let membershipResult = APIClient.shared.getMembership()
        async let transfersResult = APIClient.shared.getTransfers()

        let (mr, tr) = await (membershipResult, transfersResult)

        isLoading = false

        switch mr {
        case .success(let data):
            membership = data
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            errorMessage = message
        }

        switch tr {
        case .success(let data):
            transfers = data
        case .error(_, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            }
            // Not fatal if transfers fail to load
        }
    }

    // MARK: - Transfer Actions

    func showTransferDialog(for pedal: GreywirePedal) {
        transferringPedal = pedal
        transferHandle = ""
        transferMessage = nil
    }

    func hideTransferDialog() {
        transferringPedal = nil
        transferHandle = ""
        transferMessage = nil
    }

    func offerTransfer() async {
        guard let pedal = transferringPedal,
              !transferHandle.trimmingCharacters(in: .whitespaces).isEmpty,
              !isTransferring else { return }

        isTransferring = true
        transferMessage = nil

        let result = await APIClient.shared.offerTransfer(
            pedalId: pedal.id,
            handle: transferHandle.trimmingCharacters(in: .whitespaces)
        )

        isTransferring = false

        switch result {
        case .success(let response):
            if let newTransfers = response.transfers {
                transfers = newTransfers
            }
            transferMessage = response.message ?? "Transfer offered"
            // Clear dialog after short delay
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                hideTransferDialog()
            }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                transferMessage = message
            }
        }
    }

    /// Accept or decline an incoming transfer offer.
    func answerOffer(transfer: PedalTransfer, accept: Bool) async {
        guard !processingTransferIds.contains(transfer.id) else { return }

        processingTransferIds.insert(transfer.id)

        let action = accept ? "accept" : "decline"
        let result = await APIClient.shared.answerTransfer(transferId: transfer.id, action: action)

        processingTransferIds.remove(transfer.id)

        switch result {
        case .success(let response):
            if accept, let newMembership = response.membership {
                membership = newMembership
            }
            if let newTransfers = response.transfers {
                transfers = newTransfers
            } else {
                // Remove from local list if no updated list returned
                transfers = TransfersResponse(
                    waitingForYou: waitingForYou.filter { $0.id != transfer.id },
                    waitingForOthers: waitingForOthers
                )
            }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    /// Approve or decline a transfer request (someone asking for your pedal).
    func answerRequest(transfer: PedalTransfer, approve: Bool) async {
        guard !processingTransferIds.contains(transfer.id) else { return }

        processingTransferIds.insert(transfer.id)

        let action = approve ? "approve" : "decline"
        let result = await APIClient.shared.answerTransfer(transferId: transfer.id, action: action)

        processingTransferIds.remove(transfer.id)

        switch result {
        case .success(let response):
            if approve, let newMembership = response.membership {
                membership = newMembership
            }
            if let newTransfers = response.transfers {
                transfers = newTransfers
            } else {
                transfers = TransfersResponse(
                    waitingForYou: waitingForYou.filter { $0.id != transfer.id },
                    waitingForOthers: waitingForOthers
                )
            }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    /// Cancel a transfer you started.
    func cancelTransfer(_ transfer: PedalTransfer) async {
        guard !processingTransferIds.contains(transfer.id) else { return }

        processingTransferIds.insert(transfer.id)

        let result = await APIClient.shared.cancelTransfer(transferId: transfer.id)

        processingTransferIds.remove(transfer.id)

        switch result {
        case .success(let response):
            if let newTransfers = response.transfers {
                transfers = newTransfers
            } else {
                transfers = TransfersResponse(
                    waitingForYou: waitingForYou,
                    waitingForOthers: waitingForOthers.filter { $0.id != transfer.id }
                )
            }
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }
}

// MARK: - Date Formatting

/// Formats an ISO date string for pedal display.
/// - Parameter isoString: ISO 8601 date string (e.g., "2025-12-15T00:00:00.000Z")
/// - Parameter includeDay: If true, includes the day (e.g., "Nov 24, 2026"). If false, only month and year (e.g., "Dec 2025").
/// - Returns: Formatted date string, or nil if parsing fails.
func formatPedalDate(_ isoString: String?, includeDay: Bool = false) -> String? {
    guard let isoString else { return nil }

    // Parse ISO 8601 date
    let isoFormatter = ISO8601DateFormatter()
    isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

    var date = isoFormatter.date(from: isoString)

    // Try without fractional seconds if that fails
    if date == nil {
        isoFormatter.formatOptions = [.withInternetDateTime]
        date = isoFormatter.date(from: isoString)
    }

    // Try date-only format if that fails
    if date == nil {
        let dateOnlyFormatter = DateFormatter()
        dateOnlyFormatter.dateFormat = "yyyy-MM-dd"
        date = dateOnlyFormatter.date(from: isoString)
    }

    guard let parsedDate = date else { return nil }

    let outputFormatter = DateFormatter()
    if includeDay {
        outputFormatter.dateFormat = "MMM d, yyyy"  // e.g., "Nov 24, 2026"
    } else {
        outputFormatter.dateFormat = "MMM yyyy"      // e.g., "Dec 2025"
    }

    return outputFormatter.string(from: parsedDate)
}
