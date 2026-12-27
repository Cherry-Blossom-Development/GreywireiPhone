import Foundation

@MainActor
@Observable
final class HomeViewModel {
    var username: String?
    var membership: MembershipResponse?
    var catalog: [CatalogPedal] = BuiltInCatalog
    var isLoading: Bool = false
    var errorMessage: String?
    var sessionExpired: Bool = false
    /// Guest accounts can never be Greywire members.
    var isGuest: Bool = false

    /// Main pedals shown as full cards.
    var mainPedals: [CatalogPedal] {
        catalog.filter { $0.isMain }
    }

    /// Upcoming pedals shown in a row.
    var upcomingPedals: [CatalogPedal] {
        catalog.filter { !$0.isMain }
    }

    init() {
        // Load stored username immediately
        Task {
            username = await AuthService.shared.getStoredUsername()
        }
    }

    func load() async {
        isLoading = true
        errorMessage = nil

        // First check /me to validate session and get username
        let meResult = await APIClient.shared.getMe()

        switch meResult {
        case .success(let me):
            username = me.username
            isGuest = me.isGuest ?? false
        case .error(_, let unauthorized, _, _):
            if unauthorized {
                isLoading = false
                sessionExpired = true
                return
            }
            // Keep existing username if /me fails but not 401
        }

        // Fetch membership and catalog in parallel
        async let membershipResult = APIClient.shared.getMembership()
        async let catalogResult = APIClient.shared.getCatalog()

        let (mr, cr) = await (membershipResult, catalogResult)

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

        // An empty catalog is valid (admin may have hidden every pedal)
        if case .success(let data) = cr {
            catalog = data.pedals
        }
        // If catalog fails, keep the built-in copy
    }

    func logout() async {
        await AuthService.shared.logout()
    }
}

// MARK: - Built-in Catalog

/// The catalog as it was when this version of the app was built.
/// Shown until GET /api/greywire/catalog loads, or if it fails.
private let BuiltInCatalog: [CatalogPedal] = [
    CatalogPedal(
        id: 1,
        slug: "flashover",
        name: "Flashover",
        type: "Analog distortion / overdrive",
        blurb: "A classic op-amp distortion with a tone control, soft or hard clipping, and knobs Switchyard can set for you.",
        status: "Prototyping",
        tier: "main"
    ),
    CatalogPedal(
        id: 2,
        slug: "switchyard",
        name: "Switchyard",
        type: "Control pedal",
        blurb: "Two footswitches, a song and part readout, and a direct connection to your phone. The brain of the board.",
        status: "Design",
        tier: "main"
    ),
    CatalogPedal(
        id: 3,
        slug: "tap-changer",
        name: "Tap Changer",
        type: "Clean boost",
        tier: "upcoming"
    ),
    CatalogPedal(
        id: 4,
        slug: "three-phase",
        name: "Three Phase",
        type: "Phaser",
        tier: "upcoming"
    ),
    CatalogPedal(
        id: 5,
        slug: "rolling-blackout",
        name: "Rolling Blackout",
        type: "Tremolo",
        tier: "upcoming"
    ),
    CatalogPedal(
        id: 6,
        slug: "double-circuit",
        name: "Double Circuit",
        type: "Chorus",
        tier: "upcoming"
    )
]
