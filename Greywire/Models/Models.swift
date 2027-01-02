import Foundation
import CryptoKit

// MARK: - Auth Models

struct LoginRequest: Encodable, Sendable {
    let handle: String
    let password: String
}

struct LoginResponse: Decodable, Sendable {
    let message: String?
    let token: String?
}

struct SignupRequest: Encodable, Sendable {
    let handle: String
    let first_name: String
    let last_name: String
    let email: String
    let hash: String
    let salt: String
}

struct ForgotPasswordRequest: Encodable, Sendable {
    let email: String
}

struct MeResponse: Decodable, Sendable {
    let username: String
    let userId: Int
    let isGuest: Bool?
    let greywireMember: Bool?
}

struct ErrorResponse: Decodable, Sendable {
    let message: String?
    /// Machine-readable error code, e.g. ALREADY_CLAIMED on a claim 409.
    let code: String?
}

// MARK: - Password Hashing

/// Password hashing matching the Prosaurus app and website (SignupForm.vue).
/// Generates a random salt, then hashes SHA-256(password + salt).
enum PasswordHasher {
    static func generateSalt() -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    static func hashPassword(_ password: String, salt: String) -> String {
        let data = Data((password + salt).utf8)
        let hash = SHA256.hash(data: data)
        return hash.map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Greywire Models

struct GreywirePedal: Decodable, Identifiable, Sendable {
    let id: Int
    let model: String
    let serial: String
    let buildDate: String?
    let claimedAt: String?
}

struct MembershipResponse: Decodable, Sendable {
    let member: Bool
    let grantedAt: String?
    let pedals: [GreywirePedal]
    /// Pedal transfers waiting for this user's answer.
    let transfersWaiting: Int

    init(member: Bool = false, grantedAt: String? = nil, pedals: [GreywirePedal] = [], transfersWaiting: Int = 0) {
        self.member = member
        self.grantedAt = grantedAt
        self.pedals = pedals
        self.transfersWaiting = transfersWaiting
    }
}

// MARK: - Pedal Transfer Models

/// A pedal in a transfer.
struct TransferPedal: Decodable, Sendable {
    let id: Int
    let model: String
    let serial: String
}

/// A pending pedal transfer. An "offer" is from the owner to a named recipient;
/// a "request" is from a buyer asking the owner to approve.
struct PedalTransfer: Decodable, Identifiable, Sendable {
    let id: Int
    /// "offer" or "request"
    let type: String
    /// Handle of the person starting the transfer.
    let fromHandle: String
    /// Handle of the recipient (for offers) or owner (for requests).
    let toHandle: String?
    let createdAt: String
    let pedal: TransferPedal

    /// True if this is a request the user (as owner) must approve.
    var isApproval: Bool {
        type == "request"
    }
}

struct TransfersResponse: Decodable, Sendable {
    let waitingForYou: [PedalTransfer]
    let waitingForOthers: [PedalTransfer]

    init(waitingForYou: [PedalTransfer] = [], waitingForOthers: [PedalTransfer] = []) {
        self.waitingForYou = waitingForYou
        self.waitingForOthers = waitingForOthers
    }
}

struct TransferOfferRequest: Encodable, Sendable {
    let handle: String
}

struct TransferRequestBody: Encodable, Sendable {
    let serial: String
}

struct TransferResult: Decodable, Sendable {
    let message: String?
    let membership: MembershipResponse?
    let transfers: TransfersResponse?
}

struct ClaimPedalRequest: Encodable, Sendable {
    let serial: String
}

// MARK: - Catalog Models

/// A pedal in the Linework catalog (GET /api/greywire/catalog).
/// The app bundles illustrations and picks one by slug.
struct CatalogPedal: Decodable, Identifiable, Sendable {
    let id: Int
    let slug: String
    let name: String
    let type: String
    let blurb: String
    let status: String
    /// "main" (shown as a full card) or "upcoming" (shown in "Next in the series" row)
    let tier: String

    var isMain: Bool { tier == "main" }

    init(id: Int, slug: String, name: String, type: String, blurb: String = "", status: String = "", tier: String = "upcoming") {
        self.id = id
        self.slug = slug
        self.name = name
        self.type = type
        self.blurb = blurb
        self.status = status
        self.tier = tier
    }
}

struct CatalogResponse: Decodable, Sendable {
    let pedals: [CatalogPedal]

    init(pedals: [CatalogPedal] = []) {
        self.pedals = pedals
    }
}

struct ClaimPedalResponse: Decodable, Sendable {
    let message: String?
    let membership: MembershipResponse?
}

// MARK: - EULA Models

struct EulaStatusResponse: Decodable, Sendable {
    let accepted: Bool
    let notificationId: Int?
    let acceptedAt: String?
}

struct EulaAcceptResponse: Decodable, Sendable {
    let accepted: Bool
}

// MARK: - Billing Models

struct BillingPlanResponse: Decodable, Sendable {
    let subscribed: Bool
    let platform: String?
    let status: String?
    let expiresAt: String?
    let feePercent: Int
    let greywire: MembershipResponse?

    enum CodingKeys: String, CodingKey {
        case subscribed, platform, status
        case expiresAt = "expires_at"
        case feePercent = "fee_percent"
        case greywire
    }
}

// MARK: - Analytics Models

struct AnalyticsVisitRequest: Encodable, Sendable {
    let visitorId: String
}

struct AnalyticsFeatureRequest: Encodable, Sendable {
    let visitorId: String
    let feature: String
}

// MARK: - Friends Models

/// A friend in the user's friends list.
struct Friend: Decodable, Identifiable, Sendable {
    let id: Int
    let handle: String
    let firstName: String?
    let lastName: String?
    let photoPath: String?
    let friendsSince: String?
    let isOnline: Bool?

    var displayName: String {
        if let first = firstName, let last = lastName, !first.isEmpty || !last.isEmpty {
            return "\(first) \(last)".trimmingCharacters(in: .whitespaces)
        }
        return handle
    }
}

/// An incoming friend request.
struct FriendRequest: Decodable, Identifiable, Sendable {
    let id: Int
    let handle: String
    let firstName: String?
    let lastName: String?
    let photoPath: String?
    let requestedAt: String?

    var displayName: String {
        if let first = firstName, let last = lastName, !first.isEmpty || !last.isEmpty {
            return "\(first) \(last)".trimmingCharacters(in: .whitespaces)
        }
        return handle
    }
}

/// An outgoing friend request the user has sent.
struct SentFriendRequest: Decodable, Identifiable, Sendable {
    let id: Int
    let handle: String
    let firstName: String?
    let lastName: String?
    let photoPath: String?
    let requestedAt: String?

    var displayName: String {
        if let first = firstName, let last = lastName, !first.isEmpty || !last.isEmpty {
            return "\(first) \(last)".trimmingCharacters(in: .whitespaces)
        }
        return handle
    }
}

struct FriendsListResponse: Decodable, Sendable {
    let friends: [Friend]
}

struct FriendRequestsResponse: Decodable, Sendable {
    let requests: [FriendRequest]
}

struct SentRequestsResponse: Decodable, Sendable {
    let sent: [SentFriendRequest]
}

struct FriendActionResponse: Decodable, Sendable {
    let message: String?
}

/// A user found in search or in the blocked list.
struct FoundUser: Decodable, Identifiable, Sendable {
    let id: Int
    let handle: String
    let firstName: String?
    let lastName: String?
    let photoPath: String?
    let blockedAt: String?

    var displayName: String {
        if let first = firstName, let last = lastName, !first.isEmpty || !last.isEmpty {
            return "\(first) \(last)".trimmingCharacters(in: .whitespaces)
        }
        return handle
    }
}

struct FindUsersResponse: Decodable, Sendable {
    let users: [FoundUser]
}

struct BlockedUsersResponse: Decodable, Sendable {
    let blocked: [FoundUser]
}

// MARK: - Chat Models

/// A chat room (group chat or DM).
struct ChatRoom: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let name: String?
    let description: String?
    let type: String?
    let isActive: Bool?
    let isDefault: Bool?
    let discoverable: Bool?
    let ownerId: Int?
    let ownerHandle: String?
    let createdAt: String?

    // For DMs
    let partnerId: Int?
    let partnerHandle: String?
    let unreadCount: Int?
    let lastMessage: String?
    let lastMessageAt: String?

    var displayName: String {
        if type == "dm", let partner = partnerHandle {
            return partner
        }
        return name ?? "Chat"
    }
}

/// A chat message.
struct ChatMessage: Decodable, Identifiable, Sendable {
    let id: Int
    let message: String?
    let imagePath: String?
    let videoPath: String?
    let createdAt: String?
    let isScheduled: Bool?
    let userId: Int?
    let handle: String?

    var hasMedia: Bool {
        imagePath != nil || videoPath != nil
    }
}

struct ChatRoomsResponse: Decodable, Sendable {
    let rooms: [ChatRoom]
}

struct ChatDMsResponse: Decodable, Sendable {
    let dms: [ChatRoom]
}

struct ChatMessagesResponse: Decodable, Sendable {
    let messages: [ChatMessage]
    let hasMore: Bool?
}

struct SendMessageRequest: Encodable, Sendable {
    let message: String
}

struct SendMessageResponse: Decodable, Sendable {
    let id: Int?
    let message: String?
    let createdAt: String?
}

struct ChatActionResponse: Decodable, Sendable {
    let message: String?
}

struct StartDmRequest: Encodable, Sendable {
    let userId: Int
}

struct StartDmResponse: Decodable, Sendable {
    let room: ChatRoom?
}

/// A pending room invite.
struct RoomInvite: Decodable, Identifiable, Sendable {
    var id: Int { roomId }
    let roomId: Int
    let roomName: String?
    let roomDescription: String?
    let invitedByHandle: String?
}

struct RoomInvitesResponse: Decodable, Sendable {
    let invites: [RoomInvite]
}

struct DiscoverableRoomsResponse: Decodable, Sendable {
    let rooms: [ChatRoom]
}

struct RoomInviteRequest: Encodable, Sendable {
    let userId: Int
}

struct CanCreateRoomResponse: Decodable, Sendable {
    let can: Bool
}

// MARK: - Sessions Models

/// A recording session.
struct Session: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let userId: Int?
    let name: String?
    let s3Key: String?
    let fileSize: Int?
    let mimeType: String?
    let uploadedAt: String?
    let recordedAt: String?
    let sessionType: String?
    let bandId: Int?
    let bandName: String?
    let instrumentId: Int?
    let instrumentName: String?
    let durationMs: Int?
    let avgRating: Double?
    let ratingCount: Int?
    let myRating: Int?
    let shortlistCount: Int?
    let uploaderHandle: String?

    var displayName: String {
        name ?? "Untitled Session"
    }

    var formattedDuration: String {
        guard let ms = durationMs, ms > 0 else { return "--:--" }
        let totalSeconds = ms / 1000
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    var typeLabel: String {
        switch sessionType {
        case "band": return "Band"
        case "individual": return "Solo"
        case "mashup": return "Mashup"
        default: return "Recording"
        }
    }
}

struct SessionsListResponse: Decodable, Sendable {
    let sessions: [Session]
}

struct SessionRatingResponse: Decodable, Sendable {
    let avgRating: Double?
    let ratingCount: Int?
    let myRating: Int?
}

struct RateSessionRequest: Encodable, Sendable {
    let rating: Int?
}

struct SessionUploadResponse: Decodable, Sendable {
    let session: Session?
}

struct DeleteSessionResponse: Decodable, Sendable {
    let message: String?
}

struct MessageResponse: Decodable, Sendable {
    let message: String?
}

// MARK: - Session Comments

/// A comment on a session, with optional nested replies.
struct SessionComment: Decodable, Identifiable, Sendable {
    let id: Int
    let sessionId: Int?
    let userId: Int?
    let parentId: Int?
    let content: String?
    let createdAt: String?
    let handle: String?
    let displayName: String?
    let photoUrl: String?
    let replies: [SessionComment]?

    var authorName: String {
        displayName ?? handle ?? "Unknown"
    }
}

struct SessionCommentsResponse: Decodable, Sendable {
    let comments: [SessionComment]
}

struct PostCommentRequest: Encodable, Sendable {
    let content: String
    let parentId: Int?

    enum CodingKeys: String, CodingKey {
        case content
        case parentId = "parent_id"
    }
}

struct UpdateSessionRequest: Encodable, Sendable {
    let name: String?
    let recordedAt: String?
    let bandId: Int?
    let instrumentId: Int?

    enum CodingKeys: String, CodingKey {
        case name
        case recordedAt = "recorded_at"
        case bandId = "band_id"
        case instrumentId = "instrument_id"
    }
}

// MARK: - Bands and Instruments for Upload

/// A band the user is in (for session upload picker).
struct Band: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let description: String?
    let status: String?
    let role: String?
    let memberCount: Int?

    var isInvite: Bool { status == "invited" }
}

struct BandsListResponse: Decodable, Sendable {
    let bands: [Band]
}

/// An instrument (for session upload picker).
struct Instrument: Decodable, Identifiable, Sendable {
    let id: Int
    let name: String
}

struct InstrumentsListResponse: Decodable, Sendable {
    let instruments: [Instrument]
}

/// Suggestions for the upload form: most used band and session names.
struct PracticeSuggestions: Decodable, Sendable {
    let defaultBandId: Int?
    let commonNames: [String]?
}

// MARK: - Profile Models

/// A user's profile.
struct Profile: Decodable, Sendable {
    let id: Int
    let handle: String
    let firstName: String?
    let lastName: String?
    let email: String?
    let bio: String?
    /// Prosaurus work bio (sent back unchanged on updates).
    let workBio: String?
    /// Photo path served at /api/uploads/<path>
    let photoPath: String?
    let createdAt: String?
    let friendCount: Int?
    /// Greywire musician profile (only on Greywire).
    let musician: MusicianProfile?

    var displayName: String {
        let name = [firstName, lastName].compactMap { $0 }.joined(separator: " ").trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? handle : name
    }
}

/// The Greywire musician profile.
struct MusicianProfile: Decodable, Sendable {
    let bio: String?
    let musicianOnly: Bool?
    let instruments: [ProfileInstrument]?
    let bands: [ProfileBand]?
}

/// An instrument on the user's profile.
struct ProfileInstrument: Decodable, Identifiable, Sendable {
    let id: Int
    let instrumentId: Int
    let name: String
    let skillLevel: String?
    let yearsPlaying: Int?
    let isPrimary: Bool?

    var details: String {
        var parts: [String] = []
        if let level = skillLevel {
            parts.append(level.capitalized)
        }
        if let years = yearsPlaying {
            parts.append("\(years) \(years == 1 ? "year" : "years")")
        }
        return parts.joined(separator: " · ")
    }
}

/// A band on the user's profile (band history, not Greywire bands).
struct ProfileBand: Decodable, Identifiable, Sendable {
    let id: Int
    let bandName: String
    let role: String?
    let startYear: Int?
    let endYear: Int?
    let isCurrent: Bool?

    var years: String {
        let current = isCurrent ?? false
        switch (current, startYear, endYear) {
        case (true, let start?, _): return "\(start) – Present"
        case (true, nil, _): return "Current"
        case (false, let start?, let end?) where start == end: return "\(start)"
        case (false, let start?, let end?): return "\(start) – \(end)"
        case (false, let start?, nil): return "From \(start)"
        case (false, nil, let end?): return "Until \(end)"
        default: return ""
        }
    }
}

struct ProfileResponse: Decodable, Sendable {
    let user: Profile
}

struct ProfileUpdate: Encodable, Sendable {
    let firstName: String
    let lastName: String
    let bio: String?
    let workBio: String?
}

struct ProfileUpdateResponse: Decodable, Sendable {
    let message: String?
}

struct MusicianUpdate: Encodable, Sendable {
    let bio: String
    let musicianOnly: Bool
}

struct MusicianUpdateResponse: Decodable, Sendable {
    let musician: MusicianProfile?
}

struct InstrumentAdd: Encodable, Sendable {
    let instrumentId: Int
    let skillLevel: String?
    let yearsPlaying: Int?
    let isPrimary: Bool
}

struct InstrumentUpdate: Encodable, Sendable {
    let skillLevel: String?
    let yearsPlaying: Int?
    let isPrimary: Bool
}

/// Response from uploading a profile photo.
struct PhotoResponse: Decodable, Sendable {
    let photoPath: String?
}

/// Request to add or update a band on the musician profile.
struct BandHistoryUpdate: Encodable, Sendable {
    let bandName: String
    let role: String?
    let startYear: Int?
    let endYear: Int?
    let isCurrent: Bool
}

// MARK: - Moderation Models

/// Request to flag/report content (user, message, etc).
struct FlagRequest: Encodable, Sendable {
    let contentType: String
    let contentId: Int?
    let reason: String?
}

/// Response from flagging content.
struct FlagResponse: Decodable, Sendable {
    let message: String?
}

// MARK: - Band Detail Models

/// A person in a band: active, or invited and not yet answered.
struct BandMember: Decodable, Identifiable, Equatable, Sendable {
    let id: Int
    let handle: String
    let firstName: String?
    let lastName: String?
    let photoPath: String?
    let role: String?
    let status: String?
    let joinedAt: String?

    var displayName: String {
        let name = [firstName, lastName].compactMap { $0 }.joined(separator: " ").trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? handle : name
    }
    var isOwner: Bool { role == "owner" }
    var isInvited: Bool { status == "invited" }
}

/// A band with its members.
struct BandDetail: Decodable, Equatable, Sendable {
    let id: Int
    let name: String
    let description: String?
    let createdBy: Int?
    let createdAt: String?
    let members: [BandMember]?
    let myRole: String?

    var isOwner: Bool { myRole == "owner" }
}

struct BandDetailResponse: Decodable, Sendable {
    let band: BandDetail?
}

struct BandRequest: Encodable, Sendable {
    let name: String
    let description: String?
}

struct BandInviteRequest: Encodable, Sendable {
    let handle: String
}

struct BandEmailInviteRequest: Encodable, Sendable {
    let email: String
}

struct BandInviteAnswer: Encodable, Sendable {
    let action: String
}

// MARK: - Set List Models

struct Setlist: Decodable, Identifiable, Sendable {
    let id: Int
    let bandId: Int?
    let name: String
    let songs: [String]?
    let createdAt: String?
    let updatedAt: String?
}

struct SetlistsResponse: Decodable, Sendable {
    let setlists: [Setlist]
}

struct SetlistResponse: Decodable, Sendable {
    let setlist: Setlist?
}

struct SetlistRequest: Encodable, Sendable {
    let name: String
}

struct SetlistSongsRequest: Encodable, Sendable {
    let songs: [String]
}

struct SetlistSongsResponse: Decodable, Sendable {
    let songs: [String]?
}

// MARK: - Settings Models

/// Notification preferences from user_settings.
struct NotificationSettings: Codable, Sendable, Equatable {
    var notificationsEnabled: Bool
    var notifyChatMessages: Bool
    var notifyFriendRequests: Bool
    /// "Comments on your content" on the web (notify_blog_comments in the backend).
    var notifyComments: Bool

    enum CodingKeys: String, CodingKey {
        case notificationsEnabled = "notifications_enabled"
        case notifyChatMessages = "notify_chat_messages"
        case notifyFriendRequests = "notify_friend_requests"
        case notifyComments = "notify_blog_comments"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // The backend sends booleans as true/false when there's no row yet,
        // but as 0/1 once a row exists. Decode both.
        notificationsEnabled = try Self.decodeLenientBool(container, key: .notificationsEnabled) ?? true
        notifyChatMessages = try Self.decodeLenientBool(container, key: .notifyChatMessages) ?? true
        notifyFriendRequests = try Self.decodeLenientBool(container, key: .notifyFriendRequests) ?? true
        notifyComments = try Self.decodeLenientBool(container, key: .notifyComments) ?? true
    }

    private static func decodeLenientBool(_ container: KeyedDecodingContainer<CodingKeys>, key: CodingKeys) throws -> Bool? {
        if let boolValue = try? container.decode(Bool.self, forKey: key) {
            return boolValue
        }
        if let intValue = try? container.decode(Int.self, forKey: key) {
            return intValue != 0
        }
        return nil
    }

    init(notificationsEnabled: Bool = true, notifyChatMessages: Bool = true, notifyFriendRequests: Bool = true, notifyComments: Bool = true) {
        self.notificationsEnabled = notificationsEnabled
        self.notifyChatMessages = notifyChatMessages
        self.notifyFriendRequests = notifyFriendRequests
        self.notifyComments = notifyComments
    }
}

/// Alternate email address for account notices.
struct AlternateEmail: Decodable, Sendable {
    let address: String?
    let verified: Bool
    let sendNotices: Bool

    enum CodingKeys: String, CodingKey {
        case address = "alternate_email"
        case verified = "alternate_email_verified"
        case sendNotices = "send_notices_to_alternate_email"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        address = try container.decodeIfPresent(String.self, forKey: .address)
        // Decode booleans that may come as 0/1
        verified = Self.decodeLenientBool(container, key: .verified) ?? false
        sendNotices = Self.decodeLenientBool(container, key: .sendNotices) ?? false
    }

    private static func decodeLenientBool(_ container: KeyedDecodingContainer<CodingKeys>, key: CodingKeys) -> Bool? {
        if let boolValue = try? container.decode(Bool.self, forKey: key) {
            return boolValue
        }
        if let intValue = try? container.decode(Int.self, forKey: key) {
            return intValue != 0
        }
        return nil
    }

    init(address: String? = nil, verified: Bool = false, sendNotices: Bool = false) {
        self.address = address
        self.verified = verified
        self.sendNotices = sendNotices
    }
}

struct AlternateEmailRequest: Encodable, Sendable {
    let alternateEmail: String

    enum CodingKeys: String, CodingKey {
        case alternateEmail = "alternate_email"
    }
}

struct AlternateEmailNotifyRequest: Encodable, Sendable {
    let enabled: Bool
}

// MARK: - Push Notification Models

struct FcmTokenRequest: Encodable, Sendable {
    let token: String
}

// MARK: - Lyric Lab Models

enum SongStatus: String, Codable, CaseIterable, Sendable {
    case idea
    case writing
    case complete
    case recorded
    case released

    var displayName: String {
        switch self {
        case .idea: return "Idea"
        case .writing: return "Writing"
        case .complete: return "Complete"
        case .recorded: return "Recorded"
        case .released: return "Released"
        }
    }
}

enum SongVisibility: String, Codable, CaseIterable, Sendable {
    case `private`
    case collaborators
    case `public`

    var displayName: String {
        switch self {
        case .private: return "Private"
        case .collaborators: return "Collaborators"
        case .public: return "Public"
        }
    }
}

enum LyricSectionType: String, Codable, CaseIterable, Sendable {
    case idea
    case verse
    case chorus
    case bridge
    case preChorus = "pre-chorus"
    case hook
    case intro
    case outro
    case other

    var displayName: String {
        switch self {
        case .idea: return "Idea"
        case .verse: return "Verse"
        case .chorus: return "Chorus"
        case .bridge: return "Bridge"
        case .preChorus: return "Pre-Chorus"
        case .hook: return "Hook"
        case .intro: return "Intro"
        case .outro: return "Outro"
        case .other: return "Other"
        }
    }
}

enum LyricStatus: String, Codable, CaseIterable, Sendable {
    case draft
    case inProgress = "in-progress"
    case complete
    case archived

    var displayName: String {
        switch self {
        case .draft: return "Draft"
        case .inProgress: return "In Progress"
        case .complete: return "Complete"
        case .archived: return "Archived"
        }
    }
}

enum CollaboratorRole: String, Codable, CaseIterable, Sendable {
    case viewer
    case editor

    var displayName: String {
        rawValue.capitalized
    }
}

struct Song: Codable, Identifiable, Hashable, Sendable {
    let id: Int
    let userId: Int?
    let title: String
    let description: String?
    let genre: String?
    let status: String?
    let visibility: String?
    let songDate: String?
    let createdAt: String?
    let updatedAt: String?
    let lyricCount: Int?
    let role: String?

    enum CodingKeys: String, CodingKey {
        case id, title, description, genre, status, visibility, role
        case userId = "user_id"
        case songDate = "song_date"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case lyricCount = "lyric_count"
    }

    var songStatus: SongStatus {
        SongStatus(rawValue: status ?? "idea") ?? .idea
    }

    var songVisibility: SongVisibility {
        SongVisibility(rawValue: visibility ?? "private") ?? .private
    }

    var collaboratorRole: CollaboratorRole? {
        guard let role else { return nil }
        return CollaboratorRole(rawValue: role)
    }

    var isCollaboration: Bool {
        guard let role else { return false }
        return role != "owner"
    }
}

struct Lyric: Codable, Identifiable, Hashable, Sendable {
    let id: Int
    let userId: Int?
    let songId: Int?
    let title: String?
    let content: String
    let sectionType: String?
    let sectionOrder: Int?
    let mood: String?
    let notes: String?
    let status: String?
    let createdAt: String?
    let updatedAt: String?

    enum CodingKeys: String, CodingKey {
        case id, title, content, mood, notes, status
        case userId = "user_id"
        case songId = "song_id"
        case sectionType = "section_type"
        case sectionOrder = "section_order"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    var lyricSectionType: LyricSectionType {
        LyricSectionType(rawValue: sectionType ?? "idea") ?? .idea
    }

    var lyricStatus: LyricStatus {
        LyricStatus(rawValue: status ?? "draft") ?? .draft
    }

    var contentPreview: String {
        let lines = content.components(separatedBy: .newlines)
        let preview = lines.prefix(2).joined(separator: " ")
        return preview.count > 100 ? String(preview.prefix(100)) + "..." : preview
    }
}

struct SongCollaborator: Codable, Identifiable, Sendable {
    let id: Int
    let songId: Int?
    let userId: Int?
    let role: String?
    let invitedBy: Int?
    let createdAt: String?
    let handle: String?
    let firstName: String?
    let lastName: String?

    enum CodingKeys: String, CodingKey {
        case id, role, handle
        case songId = "song_id"
        case userId = "user_id"
        case invitedBy = "invited_by"
        case createdAt = "created_at"
        case firstName = "first_name"
        case lastName = "last_name"
    }

    var displayName: String {
        let parts = [firstName, lastName].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? (handle ?? "Unknown") : parts.joined(separator: " ")
    }

    var collaboratorRole: CollaboratorRole {
        CollaboratorRole(rawValue: role ?? "viewer") ?? .viewer
    }
}

// MARK: - Lyric Lab API Types

struct SongsResponse: Decodable, Sendable {
    let songs: [Song]
}

struct SongDetailResponse: Decodable, Sendable {
    let song: Song
    let lyrics: [Lyric]
    let collaborators: [SongCollaborator]
}

struct SongResponse: Decodable, Sendable {
    let song: Song
}

struct LyricsResponse: Decodable, Sendable {
    let lyrics: [Lyric]
}

struct LyricResponse: Decodable, Sendable {
    let lyric: Lyric
}

struct CreateSongRequest: Encodable, Sendable {
    let title: String
    let description: String?
    let genre: String?
    let status: String?
    let visibility: String?
    let songDate: String?

    enum CodingKeys: String, CodingKey {
        case title, description, genre, status, visibility
        case songDate = "song_date"
    }
}

struct UpdateSongRequest: Encodable, Sendable {
    let title: String?
    let description: String?
    let genre: String?
    let status: String?
    let visibility: String?
    let songDate: String?

    enum CodingKeys: String, CodingKey {
        case title, description, genre, status, visibility
        case songDate = "song_date"
    }
}

struct CreateLyricRequest: Encodable, Sendable {
    let songId: Int?
    let title: String?
    let content: String
    let sectionType: String?
    let sectionOrder: Int?
    let mood: String?
    let notes: String?
    let status: String?

    enum CodingKeys: String, CodingKey {
        case title, content, mood, notes, status
        case songId = "song_id"
        case sectionType = "section_type"
        case sectionOrder = "section_order"
    }
}

struct UpdateLyricRequest: Encodable, Sendable {
    let songId: Int?
    let title: String?
    let content: String?
    let sectionType: String?
    let sectionOrder: Int?
    let mood: String?
    let notes: String?
    let status: String?

    enum CodingKeys: String, CodingKey {
        case title, content, mood, notes, status
        case songId = "song_id"
        case sectionType = "section_type"
        case sectionOrder = "section_order"
    }
}

struct AddCollaboratorRequest: Encodable, Sendable {
    let handle: String
    let role: String
}

// MARK: - Band Page Models

struct BandPageMember: Decodable, Identifiable, Sendable {
    let id: Int
    let handle: String
    let firstName: String?
    let lastName: String?
    let photoUrl: String?
    let role: String
    var instrumentIds: [Int]

    enum CodingKeys: String, CodingKey {
        case id, handle, role
        case firstName = "first_name"
        case lastName = "last_name"
        case photoUrl = "photo_url"
        case instrumentIds = "instrument_ids"
    }

    var displayName: String {
        if let first = firstName, !first.isEmpty {
            if let last = lastName, !last.isEmpty {
                return "\(first) \(last)"
            }
            return first
        }
        return "@\(handle)"
    }
}

struct BandPageSession: Decodable, Identifiable, Sendable {
    let id: Int
    let name: String?
    let recordedAt: String?
    let uploaderHandle: String
    let instrumentName: String?
    var onPage: Bool
    var displayOrder: Int

    enum CodingKeys: String, CodingKey {
        case id, name
        case recordedAt = "recorded_at"
        case uploaderHandle = "uploader_handle"
        case instrumentName = "instrument_name"
        case onPage = "on_page"
        case displayOrder = "display_order"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        recordedAt = try container.decodeIfPresent(String.self, forKey: .recordedAt)
        uploaderHandle = try container.decode(String.self, forKey: .uploaderHandle)
        instrumentName = try container.decodeIfPresent(String.self, forKey: .instrumentName)
        displayOrder = try container.decodeIfPresent(Int.self, forKey: .displayOrder) ?? 999

        // Handle boolean/int for on_page
        if let boolValue = try? container.decode(Bool.self, forKey: .onPage) {
            onPage = boolValue
        } else if let intValue = try? container.decode(Int.self, forKey: .onPage) {
            onPage = intValue != 0
        } else {
            onPage = false
        }
    }
}

struct BandPageData: Decodable, Sendable {
    let bandName: String
    var bandUrl: String?
    var story: String?
    var backgroundPhotoUrl: String?
    var backgroundColor: String?
    var isPublished: Bool
    let members: [BandPageMember]
    let instruments: [Instrument]
    let sessions: [BandPageSession]

    enum CodingKeys: String, CodingKey {
        case bandName = "band_name"
        case bandUrl = "band_url"
        case story
        case backgroundPhotoUrl = "background_photo_url"
        case backgroundColor = "background_color"
        case isPublished = "is_published"
        case members, instruments, sessions
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        bandName = try container.decode(String.self, forKey: .bandName)
        bandUrl = try container.decodeIfPresent(String.self, forKey: .bandUrl)
        story = try container.decodeIfPresent(String.self, forKey: .story)
        backgroundPhotoUrl = try container.decodeIfPresent(String.self, forKey: .backgroundPhotoUrl)
        backgroundColor = try container.decodeIfPresent(String.self, forKey: .backgroundColor)
        members = try container.decodeIfPresent([BandPageMember].self, forKey: .members) ?? []
        instruments = try container.decodeIfPresent([Instrument].self, forKey: .instruments) ?? []
        sessions = try container.decodeIfPresent([BandPageSession].self, forKey: .sessions) ?? []

        // Handle boolean/int for is_published
        if let boolValue = try? container.decode(Bool.self, forKey: .isPublished) {
            isPublished = boolValue
        } else if let intValue = try? container.decode(Int.self, forKey: .isPublished) {
            isPublished = intValue != 0
        } else {
            isPublished = false
        }
    }
}

struct UpdateBandPageRequest: Encodable, Sendable {
    let bandUrl: String?
    let story: String?
    let backgroundColor: String?
    let isPublished: Bool

    enum CodingKeys: String, CodingKey {
        case bandUrl = "band_url"
        case story
        case backgroundColor = "background_color"
        case isPublished = "is_published"
    }
}

struct BandPageBackgroundResponse: Decodable, Sendable {
    let backgroundPhotoUrl: String?

    enum CodingKeys: String, CodingKey {
        case backgroundPhotoUrl = "background_photo_url"
    }
}

struct SetMemberInstrumentsRequest: Encodable, Sendable {
    let instrumentIds: [Int]

    enum CodingKeys: String, CodingKey {
        case instrumentIds = "instrument_ids"
    }
}

struct SetBandPageSongsRequest: Encodable, Sendable {
    let sessionIds: [Int]

    enum CodingKeys: String, CodingKey {
        case sessionIds = "session_ids"
    }
}

// MARK: - Sounds Models

/// Parameter type for pedal controls.
enum ParameterType: String, Codable, Sendable {
    case knob       // Continuous 0-10 value
    case toggle     // On/off boolean
    case selector   // Multi-position switch
}

/// A single parameter definition for a pedal.
struct ParameterDefinition: Codable, Sendable {
    let key: String             // "gain", "tone", "mix", etc.
    let displayName: String     // "Gain", "Tone", "Mix"
    let type: ParameterType     // knob, toggle, selector
    let minValue: Double?       // For knobs: 0.0
    let maxValue: Double?       // For knobs: 10.0
    let options: [String]?      // For selectors: ["clean", "crunch", "high"]
}

/// A pedal definition with its parameter definitions.
struct PedalDefinition: Codable, Identifiable, Sendable {
    let id: Int
    let model: String           // "flashover", "tap_changer", etc.
    let displayName: String     // "Flashover", "Tap Changer", etc.
    let parameters: [ParameterDefinition]
}

struct PedalDefinitionsResponse: Decodable, Sendable {
    let pedals: [PedalDefinition]
}

/// A parameter value that can be a number, boolean, or string.
enum ParameterValue: Codable, Sendable, Hashable {
    case number(Double)
    case boolean(Bool)
    case string(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let boolValue = try? container.decode(Bool.self) {
            self = .boolean(boolValue)
        } else if let doubleValue = try? container.decode(Double.self) {
            self = .number(doubleValue)
        } else if let stringValue = try? container.decode(String.self) {
            self = .string(stringValue)
        } else {
            throw DecodingError.typeMismatch(
                ParameterValue.self,
                DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Expected number, boolean, or string")
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .number(let value):
            try container.encode(value)
        case .boolean(let value):
            try container.encode(value)
        case .string(let value):
            try container.encode(value)
        }
    }

    /// Get the value as a Double (for knobs).
    var doubleValue: Double? {
        if case .number(let value) = self { return value }
        return nil
    }

    /// Get the value as a Bool (for toggles).
    var boolValue: Bool? {
        if case .boolean(let value) = self { return value }
        return nil
    }

    /// Get the value as a String (for selectors).
    var stringValue: String? {
        if case .string(let value) = self { return value }
        return nil
    }
}

/// Settings for a single pedal within a sound.
struct PedalSettings: Codable, Sendable, Hashable {
    let pedalModel: String      // "flashover", "switchyard", etc.
    var enabled: Bool           // Whether this pedal is active in the sound
    var parameters: [String: ParameterValue]  // key -> value
}

/// A user's saved sound preset.
struct Sound: Codable, Identifiable, Hashable, Sendable {
    let id: Int
    var name: String
    var description: String?
    var pedalSettings: [PedalSettings]
    let createdAt: String?
    let updatedAt: String?

    var formattedDate: String {
        guard let dateStr = updatedAt ?? createdAt else { return "" }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: dateStr) {
            let displayFormatter = DateFormatter()
            displayFormatter.dateStyle = .medium
            displayFormatter.timeStyle = .none
            return displayFormatter.string(from: date)
        }
        return ""
    }

    /// Get the active pedal models for display.
    var activePedals: [String] {
        pedalSettings.filter { $0.enabled }.map { $0.pedalModel }
    }
}

struct SoundsResponse: Decodable, Sendable {
    let sounds: [Sound]
}

struct SoundResponse: Decodable, Sendable {
    let sound: Sound
}

struct CreateSoundRequest: Encodable, Sendable {
    let name: String
    let description: String?
    let pedalSettings: [PedalSettings]
}

struct UpdateSoundRequest: Encodable, Sendable {
    let name: String?
    let description: String?
    let pedalSettings: [PedalSettings]?
}

// MARK: - Auth Result

enum AuthResult<T: Sendable>: Sendable {
    case success(T)
    case error(String, unauthorized: Bool = false, requiresSubscription: Bool = false, code: String? = nil)
}
