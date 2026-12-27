import Foundation

/// Tracks analytics events for Greywire.
/// Records one visit per app launch and each feature once per session.
actor AnalyticsService {
    static let shared = AnalyticsService()

    private let visitorIdKey = "greywire_visitor_id"
    private var visitRecorded = false
    private var recordedFeatures: Set<String> = []

    private init() {}

    // MARK: - Visitor ID

    /// Get or create a persistent visitor ID.
    var visitorId: String {
        if let existing = UserDefaults.standard.string(forKey: visitorIdKey) {
            return existing
        }
        let newId = UUID().uuidString.lowercased()
        UserDefaults.standard.set(newId, forKey: visitorIdKey)
        return newId
    }

    // MARK: - Visit

    /// Record a visit (once per app launch).
    func recordVisit() async {
        guard !visitRecorded else { return }
        visitRecorded = true

        let _ = await APIClient.shared.recordVisit(visitorId: visitorId)
    }

    // MARK: - Features

    /// Record a feature touch (once per session per feature).
    func recordFeature(_ feature: AnalyticsFeature) async {
        guard !recordedFeatures.contains(feature.rawValue) else { return }
        recordedFeatures.insert(feature.rawValue)

        let _ = await APIClient.shared.recordFeature(visitorId: visitorId, feature: feature.rawValue)
    }

    /// Reset session state (for testing or sign out).
    func resetSession() {
        visitRecorded = false
        recordedFeatures.removeAll()
    }
}

/// Features tracked by analytics.
enum AnalyticsFeature: String {
    case sessions
    case chat
    case friends
    case lyrics
    case bandPages = "band_pages"
}
