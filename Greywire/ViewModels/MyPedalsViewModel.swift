import Foundation

@MainActor
@Observable
final class MyPedalsViewModel {
    var membership: MembershipResponse?
    var isLoading = false
    var errorMessage: String?
    var sessionExpired = false

    var pedals: [GreywirePedal] {
        membership?.pedals ?? []
    }

    func load() async {
        isLoading = true
        errorMessage = nil

        let result = await APIClient.shared.getMembership()

        isLoading = false

        switch result {
        case .success(let data):
            membership = data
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
