import Foundation

/// HTTP client for Greywire API calls.
/// Same backend as Prosaurus (Breakroom), using the same auth mechanism.
actor APIClient {
    static let shared = APIClient()

    private let session: URLSession
    private let decoder: JSONDecoder

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        self.session = URLSession(configuration: config)

        self.decoder = JSONDecoder()
        self.decoder.keyDecodingStrategy = .convertFromSnakeCase
    }

    // MARK: - Public Methods

    func login(handle: String, password: String) async -> AuthResult<LoginResponse> {
        let body = LoginRequest(handle: handle, password: password)
        return await post("/api/auth/login", body: body)
    }

    func signup(
        handle: String,
        firstName: String,
        lastName: String,
        email: String,
        password: String
    ) async -> AuthResult<LoginResponse> {
        let salt = PasswordHasher.generateSalt()
        let hash = PasswordHasher.hashPassword(password, salt: salt)
        let body = SignupRequest(
            handle: handle.trimmingCharacters(in: .whitespaces),
            first_name: firstName.trimmingCharacters(in: .whitespaces),
            last_name: lastName.trimmingCharacters(in: .whitespaces),
            email: email.trimmingCharacters(in: .whitespaces),
            hash: hash,
            salt: salt
        )
        return await post("/api/auth/signup", body: body)
    }

    func forgotPassword(email: String) async -> AuthResult<LoginResponse> {
        let body = ForgotPasswordRequest(email: email.trimmingCharacters(in: .whitespaces))
        return await post("/api/auth/forgot-password", body: body)
    }

    func getMe() async -> AuthResult<MeResponse> {
        await get("/api/auth/me", authenticated: true)
    }

    func getMembership() async -> AuthResult<MembershipResponse> {
        await get("/api/greywire/membership", authenticated: true)
    }

    func getCatalog() async -> AuthResult<CatalogResponse> {
        await get("/api/greywire/catalog", authenticated: true)
    }

    func claimPedal(serial: String) async -> AuthResult<ClaimPedalResponse> {
        let body = ClaimPedalRequest(serial: serial)
        return await post("/api/greywire/claim", body: body, authenticated: true)
    }

    // MARK: - Pedal Transfers

    /// Get pending pedal transfers.
    func getTransfers() async -> AuthResult<TransfersResponse> {
        await get("/api/greywire/transfers", authenticated: true)
    }

    /// Offer a pedal to another user.
    func offerTransfer(pedalId: Int, handle: String) async -> AuthResult<TransferResult> {
        let body = TransferOfferRequest(handle: handle)
        return await post("/api/greywire/pedals/\(pedalId)/transfer", body: body, authenticated: true)
    }

    /// Request a transfer for a pedal you tried to claim (after a 409 ALREADY_CLAIMED).
    func requestTransfer(serial: String) async -> AuthResult<TransferResult> {
        let body = TransferRequestBody(serial: serial)
        return await post("/api/greywire/transfers/request", body: body, authenticated: true)
    }

    /// Accept or decline a transfer offer, or approve/decline a transfer request.
    func answerTransfer(transferId: Int, action: String) async -> AuthResult<TransferResult> {
        await post("/api/greywire/transfers/\(transferId)/\(action)", body: EmptyBody(), authenticated: true)
    }

    /// Cancel a transfer you started.
    func cancelTransfer(transferId: Int) async -> AuthResult<TransferResult> {
        await post("/api/greywire/transfers/\(transferId)/cancel", body: EmptyBody(), authenticated: true)
    }

    func logout() async {
        let _: AuthResult<EmptyResponse> = await post("/api/auth/logout", body: EmptyBody(), authenticated: true)
    }

    func getEulaStatus() async -> AuthResult<EulaStatusResponse> {
        await get("/api/eula/status", authenticated: true)
    }

    func acceptEula() async -> AuthResult<EulaAcceptResponse> {
        await post("/api/eula/accept", body: EmptyBody(), authenticated: true)
    }

    func getBillingPlan() async -> AuthResult<BillingPlanResponse> {
        await get("/api/billing/plan", authenticated: true)
    }

    // MARK: - Friends

    func getFriends() async -> AuthResult<FriendsListResponse> {
        await get("/api/friends", authenticated: true)
    }

    func getFriendRequests() async -> AuthResult<FriendRequestsResponse> {
        await get("/api/friends/requests", authenticated: true)
    }

    func getSentRequests() async -> AuthResult<SentRequestsResponse> {
        await get("/api/friends/sent", authenticated: true)
    }

    func sendFriendRequest(userId: Int) async -> AuthResult<FriendActionResponse> {
        await post("/api/friends/request/\(userId)", body: EmptyBody(), authenticated: true)
    }

    func acceptFriendRequest(userId: Int) async -> AuthResult<FriendActionResponse> {
        await post("/api/friends/accept/\(userId)", body: EmptyBody(), authenticated: true)
    }

    func declineFriendRequest(userId: Int) async -> AuthResult<FriendActionResponse> {
        await post("/api/friends/decline/\(userId)", body: EmptyBody(), authenticated: true)
    }

    func cancelFriendRequest(userId: Int) async -> AuthResult<FriendActionResponse> {
        await delete("/api/friends/request/\(userId)", authenticated: true)
    }

    func removeFriend(userId: Int) async -> AuthResult<FriendActionResponse> {
        await delete("/api/friends/\(userId)", authenticated: true)
    }

    func markFriendRequestsSeen() async -> AuthResult<FriendActionResponse> {
        await post("/api/friends/mark-seen", body: EmptyBody(), authenticated: true)
    }

    func findUsers(query: String) async -> AuthResult<FindUsersResponse> {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        return await get("/api/friends/find?q=\(encoded)", authenticated: true)
    }

    func getBlockedUsers() async -> AuthResult<BlockedUsersResponse> {
        await get("/api/friends/blocked", authenticated: true)
    }

    func unblockUser(userId: Int) async -> AuthResult<FriendActionResponse> {
        await delete("/api/friends/block/\(userId)", authenticated: true)
    }

    func blockUser(userId: Int) async -> AuthResult<FriendActionResponse> {
        await post("/api/friends/block/\(userId)", body: EmptyBody(), authenticated: true)
    }

    func getUserProfile(handle: String) async -> AuthResult<ProfileResponse> {
        let encoded = handle.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? handle
        return await get("/api/profile/\(encoded)", authenticated: true)
    }

    // MARK: - Chat

    func getChatRooms() async -> AuthResult<ChatRoomsResponse> {
        await get("/api/chat/rooms", authenticated: true)
    }

    func getDirectMessages() async -> AuthResult<ChatDMsResponse> {
        await get("/api/chat/dms", authenticated: true)
    }

    func getChatMessages(roomId: Int, limit: Int = 50, before: String? = nil) async -> AuthResult<ChatMessagesResponse> {
        var path = "/api/chat/rooms/\(roomId)/messages?limit=\(limit)"
        if let before {
            path += "&before=\(before)"
        }
        return await get(path, authenticated: true)
    }

    func sendChatMessage(roomId: Int, message: String) async -> AuthResult<ChatMessage> {
        let body = SendMessageRequest(message: message)
        return await post("/api/chat/rooms/\(roomId)/messages", body: body, authenticated: true)
    }

    /// Send a chat message with media (image or video)
    func sendChatMessageWithMedia(roomId: Int, message: String?, mediaData: Data, mimeType: String, filename: String) async -> AuthResult<ChatMessage> {
        guard let token = await KeychainManager.shared.getToken() else {
            return .error("Not signed in", unauthorized: true)
        }

        guard let url = URL(string: "\(Config.baseURL)/api/chat/rooms/\(roomId)/messages") else {
            return .error("Invalid URL")
        }

        // Build multipart form data
        let boundary = UUID().uuidString
        var body = Data()

        // Message field (optional)
        if let message, !message.isEmpty {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"message\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(message)\r\n".data(using: .utf8)!)
        }

        // Media field
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"media\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        body.append(mediaData)
        body.append("\r\n".data(using: .utf8)!)
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("jwtToken=\(token)", forHTTPHeaderField: "Cookie")
        request.setValue("ios", forHTTPHeaderField: "X-Client-Platform")
        request.setValue("greywire", forHTTPHeaderField: "X-Site")
        request.httpBody = body
        request.timeoutInterval = 120  // 2 minutes for upload

        // Capture the token used for this request
        let requestToken = token

        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return .error("Invalid response")
            }

            // Handle new token - only save if original token is still current
            if let newToken = httpResponse.value(forHTTPHeaderField: "X-New-Token") {
                await KeychainManager.shared.replaceToken(newToken, onlyOver: requestToken)
            }

            if httpResponse.statusCode == 401 {
                return .error("Session expired", unauthorized: true)
            }

            if httpResponse.statusCode >= 400 {
                if let errorResponse = try? decoder.decode(ErrorResponse.self, from: data) {
                    return .error(errorResponse.message ?? "Upload failed")
                }
                return .error("Upload failed")
            }

            let chatMessage = try decoder.decode(ChatMessage.self, from: data)
            return .success(chatMessage)
        } catch {
            return .error("Couldn't send the message")
        }
    }

    func editChatMessage(roomId: Int, messageId: Int, message: String) async -> AuthResult<ChatMessage> {
        let body = SendMessageRequest(message: message)
        return await put("/api/chat/rooms/\(roomId)/messages/\(messageId)", body: body, authenticated: true)
    }

    func deleteChatMessage(roomId: Int, messageId: Int) async -> AuthResult<MessageResponse> {
        await delete("/api/chat/rooms/\(roomId)/messages/\(messageId)", authenticated: true)
    }

    func markChatRoomRead(roomId: Int) async -> AuthResult<ChatActionResponse> {
        await post("/api/chat/rooms/\(roomId)/mark-read", body: EmptyBody(), authenticated: true)
    }

    // MARK: - Chat Room Management

    func createChatRoom(name: String, description: String?) async -> AuthResult<ChatRoom> {
        struct CreateRoomRequest: Encodable {
            let name: String
            let description: String?
        }
        struct CreateRoomResponse: Decodable {
            let room: ChatRoom
        }

        let body = CreateRoomRequest(name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                                     description: description?.trimmingCharacters(in: .whitespacesAndNewlines))
        let result: AuthResult<CreateRoomResponse> = await post("/api/chat/rooms", body: body, authenticated: true)
        switch result {
        case .success(let response):
            return .success(response.room)
        case .error(let message, let unauthorized, let requiresSubscription, let code):
            return .error(message, unauthorized: unauthorized, requiresSubscription: requiresSubscription, code: code)
        }
    }

    func updateChatRoom(roomId: Int, name: String, description: String?) async -> AuthResult<ChatRoom> {
        struct UpdateRoomRequest: Encodable {
            let name: String
            let description: String?
        }
        struct UpdateRoomResponse: Decodable {
            let room: ChatRoom
        }

        let body = UpdateRoomRequest(name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                                     description: description?.trimmingCharacters(in: .whitespacesAndNewlines))
        let result: AuthResult<UpdateRoomResponse> = await put("/api/chat/rooms/\(roomId)", body: body, authenticated: true)
        switch result {
        case .success(let response):
            return .success(response.room)
        case .error(let message, let unauthorized, let requiresSubscription, let code):
            return .error(message, unauthorized: unauthorized, requiresSubscription: requiresSubscription, code: code)
        }
    }

    func deleteChatRoom(roomId: Int) async -> AuthResult<MessageResponse> {
        await delete("/api/chat/rooms/\(roomId)", authenticated: true)
    }

    // MARK: - Room Invites

    func getRoomInvites() async -> AuthResult<RoomInvitesResponse> {
        await get("/api/chat/invites", authenticated: true)
    }

    func acceptRoomInvite(roomId: Int) async -> AuthResult<MessageResponse> {
        await post("/api/chat/invites/\(roomId)/accept", body: EmptyBody(), authenticated: true)
    }

    func declineRoomInvite(roomId: Int) async -> AuthResult<MessageResponse> {
        await post("/api/chat/invites/\(roomId)/decline", body: EmptyBody(), authenticated: true)
    }

    func getDiscoverableRooms() async -> AuthResult<DiscoverableRoomsResponse> {
        await get("/api/chat/rooms/discoverable", authenticated: true)
    }

    func joinRoom(roomId: Int) async -> AuthResult<MessageResponse> {
        await post("/api/chat/rooms/\(roomId)/join", body: EmptyBody(), authenticated: true)
    }

    func canCreateRoom() async -> AuthResult<CanCreateRoomResponse> {
        await get("/api/auth/can/create_room", authenticated: true)
    }

    func inviteToRoom(roomId: Int, userId: Int) async -> AuthResult<MessageResponse> {
        let body = RoomInviteRequest(userId: userId)
        return await post("/api/chat/rooms/\(roomId)/invite", body: body, authenticated: true)
    }

    func startDm(userId: Int) async -> AuthResult<StartDmResponse> {
        let body = StartDmRequest(userId: userId)
        return await post("/api/chat/dm", body: body, authenticated: true)
    }

    func startDirectMessage(userId: Int) async -> AuthResult<ChatRoom> {
        struct StartDMRequest: Encodable { let userId: Int }
        let body = StartDMRequest(userId: userId)

        // The API returns { room: ChatRoom } but we decode the wrapper
        struct StartDMResponse: Decodable {
            let room: ChatRoom
        }

        let result: AuthResult<StartDMResponse> = await post("/api/chat/dm", body: body, authenticated: true)
        switch result {
        case .success(let response):
            return .success(response.room)
        case .error(let message, let unauthorized, let requiresSubscription, let code):
            return .error(message, unauthorized: unauthorized, requiresSubscription: requiresSubscription, code: code)
        }
    }

    // MARK: - Sessions

    func getSessions() async -> AuthResult<SessionsListResponse> {
        await get("/api/sessions", authenticated: true)
    }

    func getBandMemberSessions() async -> AuthResult<SessionsListResponse> {
        await get("/api/sessions/band-members", authenticated: true)
    }

    func getSession(id: Int) async -> AuthResult<Session> {
        // The API returns the session directly
        await get("/api/sessions/\(id)", authenticated: true)
    }

    func rateSession(id: Int, rating: Int?) async -> AuthResult<SessionRatingResponse> {
        let body = RateSessionRequest(rating: rating)
        return await post("/api/sessions/\(id)/rate", body: body, authenticated: true)
    }

    /// Get the stream URL for a session (requires auth headers when fetching)
    nonisolated func getSessionStreamURL(id: Int) -> URL? {
        URL(string: "\(Config.baseURL)/api/sessions/\(id)/stream")
    }

    func deleteSession(id: Int) async -> AuthResult<DeleteSessionResponse> {
        await delete("/api/sessions/\(id)", authenticated: true)
    }

    func updateSession(id: Int, name: String?, recordedAt: String?, bandId: Int?, instrumentId: Int?) async -> AuthResult<Session> {
        let request = UpdateSessionRequest(name: name, recordedAt: recordedAt, bandId: bandId, instrumentId: instrumentId)
        return await patch("/api/sessions/\(id)", body: request, authenticated: true)
    }

    func getSessionComments(id: Int) async -> AuthResult<SessionCommentsResponse> {
        await get("/api/sessions/\(id)/comments", authenticated: true)
    }

    func postSessionComment(sessionId: Int, content: String, parentId: Int?) async -> AuthResult<SessionComment> {
        let request = PostCommentRequest(content: content, parentId: parentId)
        return await post("/api/sessions/\(sessionId)/comments", body: request, authenticated: true)
    }

    func deleteSessionComment(commentId: Int) async -> AuthResult<MessageResponse> {
        await delete("/api/sessions/comments/\(commentId)", authenticated: true)
    }

    func getBands() async -> AuthResult<BandsListResponse> {
        await get("/api/bands", authenticated: true)
    }

    func getInstruments() async -> AuthResult<InstrumentsListResponse> {
        await get("/api/instruments", authenticated: true)
    }

    func getPracticeSuggestions(bandId: Int?) async -> AuthResult<PracticeSuggestions> {
        var path = "/api/sessions/practice-suggestions"
        if let bandId {
            path += "?bandId=\(bandId)"
        }
        return await get(path, authenticated: true)
    }

    // MARK: - Profile

    func getProfile() async -> AuthResult<ProfileResponse> {
        await get("/api/profile", authenticated: true)
    }

    func updateProfile(firstName: String, lastName: String, bio: String?, workBio: String?) async -> AuthResult<ProfileUpdateResponse> {
        let update = ProfileUpdate(firstName: firstName, lastName: lastName, bio: bio, workBio: workBio)
        return await put("/api/profile", body: update, authenticated: true)
    }

    func updateMusicianProfile(bio: String, musicianOnly: Bool) async -> AuthResult<MusicianUpdateResponse> {
        let update = MusicianUpdate(bio: bio, musicianOnly: musicianOnly)
        return await put("/api/profile/musician", body: update, authenticated: true)
    }

    func addInstrument(instrumentId: Int, skillLevel: String?, yearsPlaying: Int?, isPrimary: Bool) async -> AuthResult<MusicianUpdateResponse> {
        let update = InstrumentAdd(instrumentId: instrumentId, skillLevel: skillLevel, yearsPlaying: yearsPlaying, isPrimary: isPrimary)
        return await post("/api/profile/musician/instruments", body: update, authenticated: true)
    }

    func updateInstrument(id: Int, skillLevel: String?, yearsPlaying: Int?, isPrimary: Bool) async -> AuthResult<MusicianUpdateResponse> {
        let update = InstrumentUpdate(skillLevel: skillLevel, yearsPlaying: yearsPlaying, isPrimary: isPrimary)
        return await put("/api/profile/musician/instruments/\(id)", body: update, authenticated: true)
    }

    func removeInstrument(id: Int) async -> AuthResult<MusicianUpdateResponse> {
        await delete("/api/profile/musician/instruments/\(id)", authenticated: true)
    }

    func addBand(bandName: String, role: String?, startYear: Int?, endYear: Int?, isCurrent: Bool) async -> AuthResult<MusicianUpdateResponse> {
        let update = BandHistoryUpdate(bandName: bandName, role: role, startYear: startYear, endYear: endYear, isCurrent: isCurrent)
        return await post("/api/profile/musician/bands", body: update, authenticated: true)
    }

    func updateBand(id: Int, bandName: String, role: String?, startYear: Int?, endYear: Int?, isCurrent: Bool) async -> AuthResult<MusicianUpdateResponse> {
        let update = BandHistoryUpdate(bandName: bandName, role: role, startYear: startYear, endYear: endYear, isCurrent: isCurrent)
        return await put("/api/profile/musician/bands/\(id)", body: update, authenticated: true)
    }

    func removeBand(id: Int) async -> AuthResult<MusicianUpdateResponse> {
        await delete("/api/profile/musician/bands/\(id)", authenticated: true)
    }

    /// Upload a profile photo. The image should already be resized and JPEG-encoded.
    func uploadPhoto(jpeg: Data) async -> AuthResult<PhotoResponse> {
        guard let token = await KeychainManager.shared.getToken() else {
            return .error("Not signed in", unauthorized: true)
        }

        guard let url = URL(string: "\(Config.baseURL)/api/profile/photo") else {
            return .error("Invalid URL")
        }

        // Build multipart form data
        let boundary = UUID().uuidString
        var body = Data()

        // Photo field
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"photo\"; filename=\"profile.jpg\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
        body.append(jpeg)
        body.append("\r\n".data(using: .utf8)!)
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("jwtToken=\(token)", forHTTPHeaderField: "Cookie")
        request.setValue("ios", forHTTPHeaderField: "X-Client-Platform")
        request.setValue("greywire", forHTTPHeaderField: "X-Site")
        request.httpBody = body
        request.timeoutInterval = 120  // 2 minutes for upload

        // Capture the token used for this request
        let requestToken = token

        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return .error("Invalid response")
            }

            // Handle new token - only save if original token is still current
            if let newToken = httpResponse.value(forHTTPHeaderField: "X-New-Token") {
                await KeychainManager.shared.replaceToken(newToken, onlyOver: requestToken)
            }

            if httpResponse.statusCode == 401 {
                return .error("Session expired", unauthorized: true)
            }

            if httpResponse.statusCode >= 400 {
                if let errorResponse = try? decoder.decode(ErrorResponse.self, from: data) {
                    return .error(errorResponse.message ?? "Upload failed")
                }
                return .error("Upload failed")
            }

            let photoResponse = try decoder.decode(PhotoResponse.self, from: data)
            return .success(photoResponse)
        } catch {
            return .error("Couldn't upload the photo")
        }
    }

    func removePhoto() async -> AuthResult<MessageResponse> {
        await delete("/api/profile/photo", authenticated: true)
    }

    // MARK: - Bands

    func getBand(id: Int) async -> AuthResult<BandDetailResponse> {
        await get("/api/bands/\(id)", authenticated: true)
    }

    func createBand(name: String, description: String?) async -> AuthResult<BandDetailResponse> {
        let request = BandRequest(name: name, description: description)
        return await post("/api/bands", body: request, authenticated: true)
    }

    func updateBand(id: Int, name: String, description: String?) async -> AuthResult<BandDetailResponse> {
        let request = BandRequest(name: name, description: description)
        return await patch("/api/bands/\(id)", body: request, authenticated: true)
    }

    func deleteBand(id: Int) async -> AuthResult<MessageResponse> {
        await delete("/api/bands/\(id)", authenticated: true)
    }

    func inviteToBand(bandId: Int, handle: String) async -> AuthResult<MessageResponse> {
        let request = BandInviteRequest(handle: handle)
        return await post("/api/bands/\(bandId)/invites", body: request, authenticated: true)
    }

    func inviteToBandByEmail(bandId: Int, email: String) async -> AuthResult<MessageResponse> {
        let request = BandEmailInviteRequest(email: email)
        return await post("/api/bands/\(bandId)/email-invites", body: request, authenticated: true)
    }

    func answerBandInvite(bandId: Int, accept: Bool) async -> AuthResult<MessageResponse> {
        let request = BandInviteAnswer(action: accept ? "accept" : "decline")
        return await patch("/api/bands/\(bandId)/members/me", body: request, authenticated: true)
    }

    func removeBandMember(bandId: Int, userId: Int) async -> AuthResult<MessageResponse> {
        await delete("/api/bands/\(bandId)/members/\(userId)", authenticated: true)
    }

    // MARK: - Set Lists

    func getSetlists(bandId: Int) async -> AuthResult<SetlistsResponse> {
        await get("/api/bands/\(bandId)/setlists", authenticated: true)
    }

    func createSetlist(bandId: Int, name: String) async -> AuthResult<SetlistResponse> {
        let request = SetlistRequest(name: name)
        return await post("/api/bands/\(bandId)/setlists", body: request, authenticated: true)
    }

    func renameSetlist(bandId: Int, setlistId: Int, name: String) async -> AuthResult<SetlistResponse> {
        let request = SetlistRequest(name: name)
        return await patch("/api/bands/\(bandId)/setlists/\(setlistId)", body: request, authenticated: true)
    }

    func deleteSetlist(bandId: Int, setlistId: Int) async -> AuthResult<MessageResponse> {
        await delete("/api/bands/\(bandId)/setlists/\(setlistId)", authenticated: true)
    }

    func saveSetlistSongs(bandId: Int, setlistId: Int, songs: [String]) async -> AuthResult<SetlistSongsResponse> {
        let request = SetlistSongsRequest(songs: songs)
        return await put("/api/bands/\(bandId)/setlists/\(setlistId)/songs", body: request, authenticated: true)
    }

    // MARK: - Band Pages

    func getBandPage(bandId: Int) async -> AuthResult<BandPageData> {
        await get("/api/bands/\(bandId)/page", authenticated: true)
    }

    func updateBandPage(
        bandId: Int,
        bandUrl: String?,
        story: String?,
        backgroundColor: String?,
        isPublished: Bool
    ) async -> AuthResult<MessageResponse> {
        let request = UpdateBandPageRequest(
            bandUrl: bandUrl,
            story: story,
            backgroundColor: backgroundColor,
            isPublished: isPublished
        )
        return await put("/api/bands/\(bandId)/page", body: request, authenticated: true)
    }

    func uploadBandPageBackground(bandId: Int, imageData: Data) async -> AuthResult<BandPageBackgroundResponse> {
        await uploadMultipart(
            "/api/bands/\(bandId)/page/background",
            fileData: imageData,
            fieldName: "photo",
            filename: "background.jpg",
            mimeType: "image/jpeg"
        )
    }

    func deleteBandPageBackground(bandId: Int) async -> AuthResult<MessageResponse> {
        await delete("/api/bands/\(bandId)/page/background", authenticated: true)
    }

    func setBandPageMemberInstruments(bandId: Int, userId: Int, instrumentIds: [Int]) async -> AuthResult<MessageResponse> {
        let request = SetMemberInstrumentsRequest(instrumentIds: instrumentIds)
        return await put("/api/bands/\(bandId)/page/members/\(userId)/instruments", body: request, authenticated: true)
    }

    func setBandPageSongs(bandId: Int, sessionIds: [Int]) async -> AuthResult<MessageResponse> {
        let request = SetBandPageSongsRequest(sessionIds: sessionIds)
        return await put("/api/bands/\(bandId)/page/songs", body: request, authenticated: true)
    }

    // MARK: - Moderation

    func flagContent(contentType: String, contentId: Int?, reason: String?) async -> AuthResult<FlagResponse> {
        let request = FlagRequest(contentType: contentType, contentId: contentId, reason: reason)
        return await post("/api/moderation/flag", body: request, authenticated: true)
    }

    // MARK: - Analytics

    /// Record a visit. Can be authenticated or anonymous.
    func recordVisit(visitorId: String) async -> AuthResult<MessageResponse> {
        let request = AnalyticsVisitRequest(visitorId: visitorId)
        // Try authenticated first, fall back to unauthenticated
        let isLoggedIn = await KeychainManager.shared.isLoggedIn()
        return await post("/api/analytics/visit", body: request, authenticated: isLoggedIn)
    }

    /// Record a feature touch. Can be authenticated or anonymous.
    func recordFeature(visitorId: String, feature: String) async -> AuthResult<MessageResponse> {
        let request = AnalyticsFeatureRequest(visitorId: visitorId, feature: feature)
        let isLoggedIn = await KeychainManager.shared.isLoggedIn()
        return await post("/api/analytics/feature", body: request, authenticated: isLoggedIn)
    }

    // MARK: - Settings

    func getNotificationSettings() async -> AuthResult<NotificationSettings> {
        await get("/api/user/notification-settings", authenticated: true)
    }

    func updateNotificationSettings(_ settings: NotificationSettings) async -> AuthResult<MessageResponse> {
        await put("/api/user/notification-settings", body: settings, authenticated: true)
    }

    func getAlternateEmail() async -> AuthResult<AlternateEmail> {
        await get("/api/user/alternate-email", authenticated: true)
    }

    /// Sets the alternate email address (sends a confirmation email).
    /// Pass an empty string to remove the alternate email.
    func setAlternateEmail(_ address: String) async -> AuthResult<MessageResponse> {
        let request = AlternateEmailRequest(alternateEmail: address)
        return await put("/api/user/alternate-email", body: request, authenticated: true)
    }

    func resendAlternateEmailConfirmation() async -> AuthResult<MessageResponse> {
        await post("/api/user/alternate-email/resend", body: EmptyBody(), authenticated: true)
    }

    func setAlternateEmailNotify(_ enabled: Bool) async -> AuthResult<MessageResponse> {
        let request = AlternateEmailNotifyRequest(enabled: enabled)
        return await put("/api/user/alternate-email/notify", body: request, authenticated: true)
    }

    /// Request account deletion. An administrator processes the request.
    func requestAccountDeletion() async -> AuthResult<MessageResponse> {
        await post("/api/profile/deletion-request", body: EmptyBody(), authenticated: true)
    }

    // MARK: - Push Notifications

    /// Register an FCM token for push notifications.
    func registerFcmToken(_ token: String) async -> AuthResult<MessageResponse> {
        let request = FcmTokenRequest(token: token)
        return await post("/api/auth/fcm-token", body: request, authenticated: true)
    }

    /// Unregister the FCM token (on logout).
    func unregisterFcmToken(_ token: String) async -> AuthResult<MessageResponse> {
        let request = FcmTokenRequest(token: token)
        return await delete("/api/auth/fcm-token", body: request, authenticated: true)
    }

    // MARK: - Sounds

    /// Get all pedal definitions with their parameters.
    func getPedalDefinitions() async -> AuthResult<PedalDefinitionsResponse> {
        await get("/api/greywire/sounds/pedals", authenticated: true)
    }

    /// Get all sounds for the current user.
    func getSounds() async -> AuthResult<SoundsResponse> {
        await get("/api/greywire/sounds", authenticated: true)
    }

    /// Get a single sound with full settings.
    func getSound(id: Int) async -> AuthResult<SoundResponse> {
        await get("/api/greywire/sounds/\(id)", authenticated: true)
    }

    /// Create a new sound.
    func createSound(name: String, description: String?, pedalSettings: [PedalSettings]) async -> AuthResult<SoundResponse> {
        let request = CreateSoundRequest(name: name, description: description, pedalSettings: pedalSettings)
        return await post("/api/greywire/sounds", body: request, authenticated: true)
    }

    /// Update a sound.
    func updateSound(id: Int, name: String?, description: String?, pedalSettings: [PedalSettings]?) async -> AuthResult<SoundResponse> {
        let request = UpdateSoundRequest(name: name, description: description, pedalSettings: pedalSettings)
        return await put("/api/greywire/sounds/\(id)", body: request, authenticated: true)
    }

    /// Delete a sound.
    func deleteSound(id: Int) async -> AuthResult<MessageResponse> {
        await delete("/api/greywire/sounds/\(id)", authenticated: true)
    }

    // MARK: - Lyric Lab

    func getSongs() async -> AuthResult<SongsResponse> {
        await get("/api/lyrics/songs", authenticated: true)
    }

    func getSong(id: Int) async -> AuthResult<SongDetailResponse> {
        await get("/api/lyrics/songs/\(id)", authenticated: true)
    }

    func createSong(
        title: String,
        description: String?,
        genre: String?,
        status: String?,
        visibility: String?,
        songDate: String?
    ) async -> AuthResult<SongResponse> {
        let request = CreateSongRequest(
            title: title,
            description: description,
            genre: genre,
            status: status,
            visibility: visibility,
            songDate: songDate
        )
        return await post("/api/lyrics/songs", body: request, authenticated: true)
    }

    func updateSong(
        id: Int,
        title: String?,
        description: String?,
        genre: String?,
        status: String?,
        visibility: String?,
        songDate: String?
    ) async -> AuthResult<SongResponse> {
        let request = UpdateSongRequest(
            title: title,
            description: description,
            genre: genre,
            status: status,
            visibility: visibility,
            songDate: songDate
        )
        return await put("/api/lyrics/songs/\(id)", body: request, authenticated: true)
    }

    func deleteSong(id: Int) async -> AuthResult<MessageResponse> {
        await delete("/api/lyrics/songs/\(id)", authenticated: true)
    }

    func getStandaloneLyrics() async -> AuthResult<LyricsResponse> {
        await get("/api/lyrics/standalone", authenticated: true)
    }

    func createLyric(
        songId: Int?,
        title: String?,
        content: String,
        sectionType: String?,
        sectionOrder: Int?,
        mood: String?,
        notes: String?,
        status: String?
    ) async -> AuthResult<LyricResponse> {
        let request = CreateLyricRequest(
            songId: songId,
            title: title,
            content: content,
            sectionType: sectionType,
            sectionOrder: sectionOrder,
            mood: mood,
            notes: notes,
            status: status
        )
        return await post("/api/lyrics", body: request, authenticated: true)
    }

    func updateLyric(
        id: Int,
        songId: Int?,
        title: String?,
        content: String?,
        sectionType: String?,
        sectionOrder: Int?,
        mood: String?,
        notes: String?,
        status: String?
    ) async -> AuthResult<LyricResponse> {
        let request = UpdateLyricRequest(
            songId: songId,
            title: title,
            content: content,
            sectionType: sectionType,
            sectionOrder: sectionOrder,
            mood: mood,
            notes: notes,
            status: status
        )
        return await put("/api/lyrics/\(id)", body: request, authenticated: true)
    }

    func deleteLyric(id: Int) async -> AuthResult<MessageResponse> {
        await delete("/api/lyrics/\(id)", authenticated: true)
    }

    func addCollaborator(songId: Int, handle: String, role: String) async -> AuthResult<MessageResponse> {
        let request = AddCollaboratorRequest(handle: handle, role: role)
        return await post("/api/lyrics/songs/\(songId)/collaborators", body: request, authenticated: true)
    }

    func removeCollaborator(songId: Int, userId: Int) async -> AuthResult<MessageResponse> {
        await delete("/api/lyrics/songs/\(songId)/collaborators/\(userId)", authenticated: true)
    }

    /// Uploads a session recording. The server transcodes before answering, so this can take a while.
    func uploadSession(
        fileURL: URL,
        name: String,
        sessionType: String,
        recordedAt: String?,
        bandId: Int?,
        instrumentId: Int?
    ) async -> AuthResult<SessionUploadResponse> {
        guard let url = URL(string: Config.baseURL + "/api/sessions") else {
            return .error("Invalid URL")
        }

        guard let token = await KeychainManager.shared.getToken() else {
            return .error("Not authenticated", unauthorized: true)
        }

        // Read file data
        let fileData: Data
        do {
            fileData = try Data(contentsOf: fileURL)
        } catch {
            return .error("Couldn't read the file")
        }

        // Build multipart form data
        let boundary = UUID().uuidString
        var body = Data()

        // Audio file field
        let fileName = fileURL.lastPathComponent
        let mimeType = mimeTypeForPath(fileName)

        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"audio\"; filename=\"\(fileName)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        body.append(fileData)
        body.append("\r\n".data(using: .utf8)!)

        // Name field
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"name\"\r\n\r\n".data(using: .utf8)!)
        body.append("\(name)\r\n".data(using: .utf8)!)

        // Session type field
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"session_type\"\r\n\r\n".data(using: .utf8)!)
        body.append("\(sessionType)\r\n".data(using: .utf8)!)

        // Recorded at field (optional)
        if let recordedAt {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"recorded_at\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(recordedAt)\r\n".data(using: .utf8)!)
        }

        // Band ID field (optional)
        if let bandId {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"band_id\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(bandId)\r\n".data(using: .utf8)!)
        }

        // Instrument ID field (optional)
        if let instrumentId {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"instrument_id\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(instrumentId)\r\n".data(using: .utf8)!)
        }

        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("jwtToken=\(token)", forHTTPHeaderField: "Cookie")
        request.setValue("ios", forHTTPHeaderField: "X-Client-Platform")
        request.httpBody = body
        // Longer timeout for upload + server transcoding
        request.timeoutInterval = 300

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return .error("Invalid response")
            }

            if httpResponse.statusCode == 401 {
                return .error("Unauthorized", unauthorized: true)
            }

            if httpResponse.statusCode == 402 {
                if let errorResponse = try? decoder.decode(ErrorResponse.self, from: data),
                   let message = errorResponse.message {
                    return .error(message, requiresSubscription: true)
                }
                return .error("Subscription required", requiresSubscription: true)
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                if let errorResponse = try? decoder.decode(ErrorResponse.self, from: data),
                   let message = errorResponse.message {
                    return .error(message)
                }
                return .error("Upload failed with status \(httpResponse.statusCode)")
            }

            let decoded = try decoder.decode(SessionUploadResponse.self, from: data)
            return .success(decoded)
        } catch {
            return .error(error.localizedDescription)
        }
    }

    private func mimeTypeForPath(_ path: String) -> String {
        let ext = (path as NSString).pathExtension.lowercased()
        switch ext {
        case "mp3": return "audio/mpeg"
        case "m4a": return "audio/mp4"
        case "wav": return "audio/wav"
        case "flac": return "audio/flac"
        case "ogg": return "audio/ogg"
        case "aac": return "audio/aac"
        default: return "application/octet-stream"
        }
    }

    // MARK: - HTTP Methods

    private func get<T: Decodable>(_ path: String, authenticated: Bool = false) async -> AuthResult<T> {
        await request(path, method: "GET", body: nil as EmptyBody?, authenticated: authenticated)
    }

    private func post<T: Decodable, B: Encodable>(_ path: String, body: B, authenticated: Bool = false) async -> AuthResult<T> {
        await request(path, method: "POST", body: body, authenticated: authenticated)
    }

    private func delete<T: Decodable>(_ path: String, authenticated: Bool = false) async -> AuthResult<T> {
        await request(path, method: "DELETE", body: nil as EmptyBody?, authenticated: authenticated)
    }

    private func delete<T: Decodable, B: Encodable>(_ path: String, body: B, authenticated: Bool = false) async -> AuthResult<T> {
        await request(path, method: "DELETE", body: body, authenticated: authenticated)
    }

    private func put<T: Decodable, B: Encodable>(_ path: String, body: B, authenticated: Bool = false) async -> AuthResult<T> {
        await request(path, method: "PUT", body: body, authenticated: authenticated)
    }

    private func patch<T: Decodable, B: Encodable>(_ path: String, body: B, authenticated: Bool = false) async -> AuthResult<T> {
        await request(path, method: "PATCH", body: body, authenticated: authenticated)
    }

    func uploadMultipart<T: Decodable>(
        _ path: String,
        fileData: Data,
        fieldName: String,
        filename: String,
        mimeType: String
    ) async -> AuthResult<T> {
        guard let token = await KeychainManager.shared.getToken() else {
            return .error("Not signed in", unauthorized: true)
        }

        guard let url = URL(string: "\(Config.baseURL)\(path)") else {
            return .error("Invalid URL")
        }

        // Build multipart form data
        let boundary = UUID().uuidString
        var body = Data()

        // File field
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"\(fieldName)\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        body.append(fileData)
        body.append("\r\n".data(using: .utf8)!)
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("jwtToken=\(token)", forHTTPHeaderField: "Cookie")
        request.setValue("ios", forHTTPHeaderField: "X-Client-Platform")
        request.setValue("greywire", forHTTPHeaderField: "X-Site")
        request.httpBody = body
        request.timeoutInterval = 120

        // Capture the token used for this request
        let requestToken = token

        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return .error("Invalid response")
            }

            // Handle new token - only save if original token is still current
            if let newToken = httpResponse.value(forHTTPHeaderField: "X-New-Token") {
                await KeychainManager.shared.replaceToken(newToken, onlyOver: requestToken)
            }

            if httpResponse.statusCode == 401 {
                return .error("Session expired", unauthorized: true)
            }

            if httpResponse.statusCode == 402 {
                if let errorResponse = try? decoder.decode(ErrorResponse.self, from: data),
                   let message = errorResponse.message {
                    return .error(message, requiresSubscription: true)
                }
                return .error("Subscription required", requiresSubscription: true)
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                if let errorResponse = try? decoder.decode(ErrorResponse.self, from: data),
                   let message = errorResponse.message {
                    return .error(message)
                }
                return .error("Upload failed with status \(httpResponse.statusCode)")
            }

            let decoded = try decoder.decode(T.self, from: data)
            return .success(decoded)

        } catch {
            return .error(error.localizedDescription)
        }
    }

    private func request<T: Decodable, B: Encodable>(
        _ path: String,
        method: String,
        body: B?,
        authenticated: Bool
    ) async -> AuthResult<T> {
        guard let url = URL(string: Config.baseURL + path) else {
            return .error("Invalid URL")
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("ios", forHTTPHeaderField: "X-Client-Platform")
        request.setValue("greywire", forHTTPHeaderField: "X-Site")

        // Capture the token used for this request (for safe refresh later)
        var requestToken: String?

        // Add auth headers if needed
        if authenticated {
            if let bearerToken = await KeychainManager.shared.getBearerToken() {
                request.setValue(bearerToken, forHTTPHeaderField: "Authorization")
            }
            if let token = await KeychainManager.shared.getToken() {
                request.setValue("jwtToken=\(token)", forHTTPHeaderField: "Cookie")
                requestToken = token
            }
        }

        // Encode body if present
        if let body = body {
            do {
                request.httpBody = try JSONEncoder().encode(body)
            } catch {
                return .error("Failed to encode request body")
            }
        }

        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return .error("Invalid response")
            }

            // Check for token refresh - only save if the original token is still current
            // This prevents re-signing in after sign-out when a late response arrives
            if let newToken = httpResponse.value(forHTTPHeaderField: "X-New-Token"),
               let originalToken = requestToken {
                await KeychainManager.shared.replaceToken(newToken, onlyOver: originalToken)
            }

            // Check status code
            if httpResponse.statusCode == 401 {
                return .error("Unauthorized", unauthorized: true)
            }

            if httpResponse.statusCode == 402 {
                // Payment required - subscription needed
                if let errorResponse = try? decoder.decode(ErrorResponse.self, from: data),
                   let message = errorResponse.message {
                    return .error(message, requiresSubscription: true)
                }
                return .error("Subscription required", requiresSubscription: true)
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                // Try to parse error message and code
                if let errorResponse = try? decoder.decode(ErrorResponse.self, from: data),
                   let message = errorResponse.message {
                    return .error(message, code: errorResponse.code)
                }
                return .error("Request failed with status \(httpResponse.statusCode)")
            }

            // Decode response
            let decoded = try decoder.decode(T.self, from: data)
            return .success(decoded)

        } catch {
            return .error(error.localizedDescription)
        }
    }
}

// MARK: - Helper Types

private struct EmptyBody: Encodable {}
private struct EmptyResponse: Decodable {}
