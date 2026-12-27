import Foundation

@MainActor
@Observable
final class SessionsViewModel {
    var mySessions: [Session] = []
    var bandSessions: [Session] = []
    var bands: [Band] = []
    var isLoading = false
    var errorMessage: String?
    var sessionExpired = false

    /// Currently selected section
    var selectedSection: SessionsSection = .mine

    /// Band invite IDs currently being answered
    var answeringInvites: Set<Int> = []

    var totalCount: Int {
        mySessions.count + bandSessions.count
    }

    /// Count of pending band invites (for badge)
    var pendingInviteCount: Int {
        bands.filter { $0.isInvite }.count
    }

    func load() async {
        isLoading = true
        errorMessage = nil

        // Load my sessions, band sessions, and bands in parallel
        async let myResult = APIClient.shared.getSessions()
        async let bandResult = APIClient.shared.getBandMemberSessions()
        async let bandsResult = APIClient.shared.getBands()

        let (mr, br, bsr) = await (myResult, bandResult, bandsResult)

        isLoading = false

        // Process my sessions
        switch mr {
        case .success(let response):
            mySessions = response.sessions
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            errorMessage = message
        }

        // Process band sessions
        switch br {
        case .success(let response):
            bandSessions = response.sessions
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            if errorMessage == nil { errorMessage = message }
        }

        // Process bands
        switch bsr {
        case .success(let response):
            bands = response.bands
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                return
            }
            if errorMessage == nil { errorMessage = message }
        }
    }

    func answerInvite(band: Band, accept: Bool) async {
        guard !answeringInvites.contains(band.id) else { return }

        answeringInvites.insert(band.id)

        let result = await APIClient.shared.answerBandInvite(bandId: band.id, accept: accept)

        answeringInvites.remove(band.id)

        switch result {
        case .success:
            // Reload to update the list
            await load()
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func clearError() {
        errorMessage = nil
    }
}

// MARK: - Session Detail ViewModel

@MainActor
@Observable
final class SessionDetailViewModel {
    let session: Session

    var currentRating: Int?
    var avgRating: Double?
    var ratingCount: Int?
    var isRating = false
    var errorMessage: String?
    var isDeleting = false
    var deleteError: String?
    var deleted = false
    var sessionExpired = false

    init(session: Session) {
        self.session = session
        self.currentRating = session.myRating
        self.avgRating = session.avgRating
        self.ratingCount = session.ratingCount
    }

    func rate(_ rating: Int?) async {
        guard !isRating else { return }

        isRating = true
        errorMessage = nil

        let result = await APIClient.shared.rateSession(id: session.id, rating: rating)

        isRating = false

        switch result {
        case .success(let response):
            currentRating = response.myRating
            avgRating = response.avgRating
            ratingCount = response.ratingCount
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func deleteSession() async {
        guard !isDeleting else { return }

        isDeleting = true
        deleteError = nil

        let result = await APIClient.shared.deleteSession(id: session.id)

        isDeleting = false

        switch result {
        case .success:
            deleted = true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                deleteError = message
            }
        }
    }

    func clearError() {
        errorMessage = nil
    }
}

// MARK: - Sessions Section

enum SessionsSection: String, CaseIterable {
    case mine
    case band
    case bands

    var label: String {
        switch self {
        case .mine: "My Sessions"
        case .band: "Band"
        case .bands: "Bands"
        }
    }
}
