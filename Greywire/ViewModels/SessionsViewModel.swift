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

    // Comments
    var comments: [SessionComment] = []
    var isLoadingComments = false
    var commentText = ""
    var replyingTo: SessionComment?
    var isPostingComment = false
    var deletingCommentId: Int?
    var currentUserHandle: String?

    // Edit details
    var isEditing = false
    var editName: String = ""
    var editRecordedAt: Date = Date()
    var editBandId: Int?
    var editInstrumentId: Int?
    var isSaving = false
    var bands: [Band] = []
    var instruments: [Instrument] = []

    init(session: Session) {
        self.session = session
        self.currentRating = session.myRating
        self.avgRating = session.avgRating
        self.ratingCount = session.ratingCount
        self.editName = session.name ?? ""
        self.editBandId = session.bandId
        self.editInstrumentId = session.instrumentId

        // Parse recorded date
        if let recordedAt = session.recordedAt {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: recordedAt) {
                self.editRecordedAt = date
            } else {
                formatter.formatOptions = [.withInternetDateTime]
                if let date = formatter.date(from: recordedAt) {
                    self.editRecordedAt = date
                }
            }
        }

        // Load current user handle for comment ownership
        Task {
            currentUserHandle = await AuthService.shared.getStoredUsername()
        }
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

    // MARK: - Comments

    func loadComments() async {
        guard !isLoadingComments else { return }

        isLoadingComments = true

        let result = await APIClient.shared.getSessionComments(id: session.id)

        isLoadingComments = false

        switch result {
        case .success(let response):
            comments = response.comments
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func postComment() async {
        let content = commentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty, !isPostingComment else { return }

        isPostingComment = true
        errorMessage = nil

        let parentId = replyingTo?.id
        let result = await APIClient.shared.postSessionComment(
            sessionId: session.id,
            content: content,
            parentId: parentId
        )

        isPostingComment = false

        switch result {
        case .success:
            commentText = ""
            replyingTo = nil
            await loadComments()
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func deleteComment(id: Int) async {
        guard deletingCommentId == nil else { return }

        deletingCommentId = id

        let result = await APIClient.shared.deleteSessionComment(commentId: id)

        deletingCommentId = nil

        switch result {
        case .success:
            await loadComments()
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                errorMessage = message
            }
        }
    }

    func isOwnComment(_ comment: SessionComment) -> Bool {
        guard let handle = currentUserHandle, let commentHandle = comment.handle else { return false }
        return handle.lowercased() == commentHandle.lowercased()
    }

    func cancelReply() {
        replyingTo = nil
        commentText = ""
    }

    // MARK: - Edit Details

    func loadEditData() async {
        async let bandsResult = APIClient.shared.getBands()
        async let instrumentsResult = APIClient.shared.getInstruments()

        let (br, ir) = await (bandsResult, instrumentsResult)

        if case .success(let response) = br {
            bands = response.bands.filter { !$0.isInvite }
        }

        if case .success(let response) = ir {
            instruments = response.instruments
        }
    }

    func saveDetails() async {
        guard !isSaving else { return }

        isSaving = true
        errorMessage = nil

        // Format date as ISO8601 date only
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        let recordedAtStr = formatter.string(from: editRecordedAt)

        let name = editName.trimmingCharacters(in: .whitespacesAndNewlines)

        let result = await APIClient.shared.updateSession(
            id: session.id,
            name: name.isEmpty ? nil : name,
            recordedAt: recordedAtStr,
            bandId: editBandId,
            instrumentId: editInstrumentId
        )

        isSaving = false

        switch result {
        case .success:
            isEditing = false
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
