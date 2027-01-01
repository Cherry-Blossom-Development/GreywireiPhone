# GreywireiPhone - Claude Context

## What this project is

A native mobile app for **Greywire Studio**, Cherry Blossom Development's guitar-effects brand (the Linework pedals). It is one of two sibling apps:

| Project | Platform | Repo |
|---------|----------|------|
| **GreywireAndroid** | Android (Kotlin, Jetpack Compose, Retrofit) | https://github.com/Cherry-Blossom-Development/GreywireAndroid |
| **GreywireiPhone** | iOS (Swift, SwiftUI, XcodeGen) | https://github.com/Cherry-Blossom-Development/GreywireiPhone |

Both apps should offer the same features; build a feature in one, then match it in the other.

### How it relates to the other projects

- **GreywireStudio** (`../GreywireStudio`): the hardware side, meaning the pedal designs (KiCad, LTspice). The apps are the mobile companion to these products.
- **GreywireStudio-Website** (`../GreywireStudio-Website`): the Greywire web front end. Like these apps, it talks to the Breakroom backend (for example, the surveys post to `/api/surveys/<name>`).
- **Breakroom** (`../Breakroom`): the backend for these apps. They use the **same Express backend, MariaDB database and user accounts** as Prosaurus (`https://www.prosaurus.com/api`). **Any new backend endpoints or tables these apps need go into the Breakroom backend.** Don't create a separate backend.
- **Android** / **iPhone** (`../Android`, `../iPhone`): the Prosaurus mobile apps. **These are not the same apps.** The Greywire apps use the same tech stack and backend, and can reuse patterns and code from them (auth, API client, environment switching, Socket.IO), but the interface and structure are very different. Some Prosaurus features will be carried over; many Greywire features won't exist in Prosaurus at all.

## Status

Foundation built 2026-11-10, feature parity with GreywireAndroid achieved 2026-11-21, polish pass 2026-11-22, profile features added 2026-12-04, bands added 2026-12-04, friends find/blocked added 2026-12-04, real-time chat added 2026-12-05, profile photo upload added 2026-12-05, profile bands added 2026-12-06, chat badge added 2026-12-06, block user added 2026-12-06, report user added 2026-12-07, My Pedals screen added 2026-12-07, Settings screen added 2026-12-07, music bio editor added 2026-12-07, Lyric Lab added 2026-12-08, Band Pages added 2026-12-08, room invites added 2026-12-29, pedal catalog added 2026-12-31, push notifications added 2027-01-01.

- **Login**: Brand, eyebrow, sign in heading, username/password fields with show/hide, error message, copper sign in button, version number, "Forgot password?" and "Create an account" links. Validates session on app launch.
- **Sign up** (2026-11-21): Create account with username, name, email, password. Client-side password hashing (SHA-256 with salt) matching Android/web. Navigates to EULA gate on success.
- **Forgot password** (2026-11-21): Request password reset via email. Shows success confirmation with email and 1-hour expiry note.
- **EULA accept step** (2026-11-16): after login/signup, and on launch with a saved session, `EulaGateView` checks `GET /api/eula/status` before Home. If it isn't accepted, the EULA is shown with "Accept These Terms" and "Decline and sign out".
- **Navigation** (2026-11-21, badge 2026-12-06): Five bottom tabs matching Android: Home, Sessions, Chat, Friends, Profile. All tabs fully implemented. Full-screen modals for Claim Pedal and Legal Documents. **Chat badge** (2026-12-06): copper badge on Chat tab icon shows total unread count across rooms and DMs (shows "99+" when exceeding 99).
- **Friends** (2026-11-22, find/blocked 2026-12-04, message 2026-12-05, block 2026-12-06, report 2026-12-07): Full friends feature with four sections. **Friends**: list with online status indicators and message button that opens/creates a DM. **Requests**: incoming requests with accept/decline, sent requests with cancel. **Find**: search for users by username or name (debounced, 2-char minimum) with "Add" button to send friend request. **Blocked**: list of blocked users with "Unblock" button. **View profile** (2026-12-06): tap avatar/name to view user's profile with their bio, instruments, and bands. **Block** (2026-12-06): block button on user profile with confirmation dialog; blocked users can't message or send friend requests; unblock from profile or Blocked list. **Report** (2026-12-07): report button on user profile shows dialog with optional reason; sends report to moderators via `POST /api/moderation/flag`; shows success message and hides button after reporting. Uses `/api/friends`, `/api/friends/find`, `/api/friends/blocked`, `/api/friends/block/{userId}`, `/api/profile/{handle}`, `/api/chat/dm`, `/api/moderation/flag`, and action endpoints.
- **Chat** (2026-11-22, real-time 2026-12-05, room invites 2026-12-29): Chat rooms and direct messages. Room list with descriptions and unread badges, DM list with last message preview. Room detail view with messages, send message input, and load more pagination. **Real-time** (2026-12-05): Socket.IO connection with reconnect handling; live message updates (new, edited, deleted); typing indicators showing who's typing with 6-second auto-expiry; catch-up logic on reconnect; badge updates refresh unread counts. **Room invites** (2026-12-29): "Add a room" button toggles a section showing discoverable rooms that can be joined; room invites appear with accept/decline buttons; "Create a room" button (only if user has `create_room` permission); uses `/api/chat/invites`, `/api/chat/rooms/discoverable`, `/api/chat/rooms/:id/join`, and `/api/auth/can/create_room`. **Invite people** (2026-12-30): room owners see a person+ button in the toolbar to invite people; sheet shows friends list filtered by search, plus search results from all Greywire users (2+ chars); uses `POST /api/chat/rooms/:id/invite`. **Message a friend**: button on Friends list opens or creates a DM via `POST /api/chat/dm`. Uses `/api/chat/rooms`, `/api/chat/dms`, `/api/chat/rooms/:id/messages`, Socket.IO, and message endpoints.
- **Sessions** (2026-11-22, upload/delete 2026-12-04, suggestions 2026-12-29): Recording sessions with playback and rating. User's own sessions and band members' sessions in separate tabs. Session detail view with audio player, 1-10 rating picker, and metadata (recording dates shown in UTC, since the backend stores them as UTC midnight). **Upload** (2026-12-04): "Upload a recording" on My Sessions opens a form for audio files up to 100 MB with name, type (band practice/solo take), band/instrument picker, and recording date. Posts to `POST /api/sessions` with multipart/form-data; a 402 at the free-tier limit opens the paywall. **Name suggestions** (2026-12-29): dropdown showing most used names for the selected band (`GET /api/sessions/practice-suggestions`); auto-fills with the most common name. **Delete**: user's own sessions can be deleted after confirming (`DELETE /api/sessions/:id`). Uses `/api/sessions`, `/api/sessions/band-members`, `/api/bands`, `/api/instruments`, and rating endpoints.
- **Lyric Lab** (2026-12-08): Songwriting workspace accessible from the Sessions tab via a "Lyric Lab" card. **Songs tab**: list of user's songs and collaborations with status badges (Idea, Writing, Complete, Recorded, Released), genre tags, collaborator roles, and lyric counts. Create, edit, and delete songs with title, description, genre, status, visibility (private/collaborators/public), and date. **Ideas tab**: standalone lyric ideas with content preview, mood, status badges, and creation date. Quick idea capture, full editing, and "Promote to Song" to convert an idea into a new song with the idea as its first lyric. **Song detail**: view all lyrics organized by section type (Intro, Verse, Pre-Chorus, Chorus, Bridge, Hook, Outro, Idea, Other) with section order, mood, and status. Add and edit lyrics with section type, order, mood, notes, and status. Collaborators can be added by handle with viewer/editor roles. Context menus for quick actions. Uses `/api/lyriclab/songs`, `/api/lyriclab/songs/:id`, `/api/lyriclab/lyrics`, `/api/lyriclab/lyrics/standalone`, and collaborator endpoints.
- **Bands** (2026-12-04): Third section on Sessions tab for band management. Create bands with name and description. Accept or decline pending invites with copper badge indicator. View band details with members, set lists, and recordings. Invite members by username, email, or from friends list. Manage set lists: create, rename, add/remove/reorder songs, delete. Band owners can edit band info, remove members, and delete the band. Non-owners can leave. Uses `/api/bands`, `/api/bands/:id`, `/api/bands/:id/invite`, `/api/bands/:id/setlists`, and member endpoints.
- **Band Pages** (2026-12-08): Band owners can create a public band page accessible via a custom URL (e.g., `/band/my-band-name`). **Page settings**: set the band URL slug, write a band story, choose a background color (preset colors or custom hex), and toggle page publication. **Background photo**: upload a photo to display behind the page content. **Members & Instruments**: configure which instruments each band member plays; displayed on the public page with toggle chips for each instrument. **Featured songs**: select band sessions to feature on the public page and reorder them with up/down buttons. **View Public Page**: link opens the band's published page in browser. Uses `/api/bands/:id/page` endpoints for settings, background photo, member instruments, and featured songs.
- **Home**: Header with brand, hero section with username, membership card (member/not member states with claim pedal button). **Pedal catalog** (2026-12-31): main pedals shown as cards with illustrations; upcoming pedals shown in a "Next in the series" grid; loads from `GET /api/greywire/catalog` with built-in fallback; illustrations for Flashover, Switchyard, Tap Changer, Three Phase, Rolling Blackout, Double Circuit. **My Pedals card** (2026-12-07): members see a "My Pedals" card below the membership card showing their pedal count; tapping navigates to the My Pedals screen.
- **My Pedals** (2026-12-07): Full pedal management screen accessible from Home (members only). Shows all claimed pedals with model name, serial number (mono font), build date (month + year), and claim date (full date). "Claim another pedal" action card at bottom. Empty state for members with no pedals (hand-granted membership) with "Claim a pedal" button. Reuses existing `GET /api/greywire/membership` endpoint.
- **Claim a pedal** (2026-11-21): Full-screen flow to claim pedals by serial number (`POST /api/greywire/claim`) or QR code scan. Shows existing pedals if member, success/error states, and "Done" to return home. Guest accounts see a message explaining they can't claim pedals.
- **Paywall** (2026-11-21): When the backend returns 402 Payment Required, shows a paywall screen with current plan status, subscription benefits, and a note that in-app purchase is coming soon (currently directs to website).
- **Guest accounts** (2026-11-21): Guest accounts are detected and shown a message explaining they can't claim pedals or become members.
- **Profile** (2026-12-04, photo 2026-12-05, bands 2026-12-06, music bio 2026-12-07): The Profile tab shows the user's profile as the web community does: photo or initial, name, @handle, member since, friend count; About section (HTML bio rendered); Musician Profile section with music bio, "Show only my Musician Profile" toggle, instruments and bands; Details section with email, first/last name; and Sign out. **Edit profile** opens a form for first name, last name and About bio (`PUT /api/profile`). **Photo upload** (2026-12-05): "Add photo" / "Change photo" button opens PhotosPicker, resizes to 1024px max, compresses to JPEG 85%, uploads via `POST /api/profile/photo`; "Remove photo" deletes via `DELETE /api/profile/photo` with confirmation. **Musician-only switch** updates via `PUT /api/profile/musician`. **Edit music bio** (2026-12-07): "Edit music bio" button in the Musician Profile section opens a text editor for the music bio; HTML is stripped for display and the bio is saved as plain text via `PUT /api/profile/musician`; if unchanged, the original HTML is preserved. **Instruments** can be added, edited (skill level, years playing, main instrument toggle), and removed via the `/api/profile/musician/instruments` endpoints. **Bands** (2026-12-06): can be added, edited (band name, role, start year, end year, "I'm in this band now" toggle), and removed via the `/api/profile/musician/bands` endpoints.
- **Settings** (2026-12-07): Settings screen accessible from the Profile tab. **Notifications**: toggle switches for Allow notifications, New messages in chat, Friend requests, and Comments on your content (saved immediately via `PUT /api/user/notification-settings`). **Alternate email**: add a second email address for account notices (`PUT /api/user/alternate-email` sends confirmation); shows Pending/Confirmed status; resend confirmation, change, or remove; "Also send notices to this address" toggle for confirmed addresses (`PUT /api/user/alternate-email/notify`). **Account deletion**: "I understand" checkbox enables the deletion request button (`POST /api/profile/deletion-request`); shows confirmation after submission. Backend sends booleans as 0/1 in some cases, so lenient boolean decoding is used.
- **Legal**: Home > Legal Documents shows the EULA's acceptance status and the Privacy Policy.
- **Push Notifications** (2027-01-01): Firebase Cloud Messaging (FCM) integration for push notifications. **Permission request**: prompts on first launch; foreground notifications display as banners. **Token lifecycle**: FCM token registered with backend on login via `POST /api/auth/fcm-token`, unregistered on logout via `DELETE /api/auth/fcm-token`. **App lifecycle**: clears delivered notifications and badge when app becomes active. **Notification types** from backend: `chat_message`, `chat_mention`, `friend_request`, `band_invite`. Deep linking on tap is a follow-up task. **Prerequisites**: requires `GoogleService-Info.plist` from Firebase Console (bundle ID `com.cherryblossomdev.greywire`) and APNs key configured in Firebase.
- **Session**: Opens on Home if token saved and valid; otherwise Login. 401 responses clear the session. 402 responses can trigger the paywall.
- **Theme**: Dark only, Greywire color palette, Space Grotesk and IBM Plex Mono fonts.
- **Tablet/landscape** (2026-11-22): Content areas constrained to max 632pt width for readability on larger screens.

**Future work is tracked in `TODO.md`.**

## Setting up on a new machine (the Mac)

This app is developed on the Mac; GreywireAndroid is developed on the Windows PC. The docs refer to sibling folders, so clone these repos **side by side in one folder** (as on the PC, where they all live in one `Repo` folder), and `git pull` each before starting:

| Folder | Why it's needed | Repo |
|--------|-----------------|------|
| `GreywireiPhone` | This app | https://github.com/Cherry-Blossom-Development/GreywireiPhone |
| `iPhone` | Prosaurus iOS app: the template for code structure, `APIClient`, `KeychainManager`, `switch-env.sh`, `project.yml` | https://github.com/Cherry-Blossom-Development/iPhone |
| `GreywireAndroid` | The sibling app: the spec for screens and behavior, plus the font files | https://github.com/Cherry-Blossom-Development/GreywireAndroid |
| `GreywireStudio-Website` | The visual design (`css/site.css`) and the logo and pedal SVGs (`img/`) | https://github.com/Cherry-Blossom-Development/GreywireStudio-Website |
| `Breakroom` | The backend, needed to run a local test backend | https://github.com/Cherry-Blossom-Development/Breakroom |

Tools: Xcode, XcodeGen (`brew install xcodegen`), and Docker Desktop for the local test backend.

The local test backend needs `Breakroom/.env.test`, which is gitignored. If the Mac has already run the Prosaurus iPhone tests, the file is there; otherwise copy it from the PC. Without it, use the `dev-test` environment (`https://test.dev.prosaurus.com/`) instead.

## First task: match the GreywireAndroid foundation

Read these in `../GreywireAndroid` first: `CLAUDE.md`, `TODO.md`, and the Kotlin under `app/src/main/java/com/cherryblossomdev/greywire/` (mainly `ui/screens/LoginScreen.kt`, `ui/screens/HomeScreen.kt`, `ui/components/GreywireComponents.kt`, `ui/theme/`, `network/`, `data/`). Build the same screens and behavior in SwiftUI, structured like `../iPhone` (MVVM: Models, Views, ViewModels, Services, Components).

### Screens

- **Login**: the brand (logo and "Greywire"), a "LINEWORK SERIES" eyebrow, a "Sign in" heading, a line saying it's the same account as Prosaurus, "Username or email" and password fields (with show/hide), an error message, a copper "Sign in" button, and the version number below. Empty fields show "Enter your username and password". After a successful login, call `/api/auth/me`, then go to Home.
- **Home**: a header with the brand and a "Sign out" ghost button. A hero with the eyebrow "Signed in as <username>" and the heading "Your pedalboard, connected." (on two lines). A **Membership** card with three states: "Member" with a list of claimed pedals (model and serial), "Member" granted by the studio with no pedals yet, or "Not a member yet" with a short explanation. Then static cards for Flashover (Prototyping) and Switchyard (Design); copy their text from `HomeScreen.kt`.
- **Session**: if a token is saved, open on Home; otherwise open on Login. If `/me` or `/membership` returns 401, clear the session and go to Login. Sign out clears local data first, then calls the logout endpoint.

### Backend API (same backend as Prosaurus; see `../iPhone/Breakroom/Services/APIClient.swift`)

- `POST /api/auth/login` with `{ "handle", "password" }` returns `{ message, token }`. Save the token in the Keychain under a Greywire-specific service name, not the Prosaurus one.
- `POST /api/auth/signup` with `{ "handle", "first_name", "last_name", "email", "hash", "salt" }` creates an account. Password is hashed client-side: SHA-256(password + salt).
- `POST /api/auth/forgot-password` with `{ "email" }` sends a reset link. Always returns 200 (doesn't leak email registration status).
- Send the token as `Authorization: Bearer <token>` and as a `jwtToken` cookie. If a response has an `X-New-Token` header, save the new token.
- Send `X-Client-Platform: ios`. The backend accepts only `web`, `android` and `ios`, so this traffic is counted with Prosaurus for now (see `TODO.md` in GreywireAndroid).
- `GET /api/auth/me` returns `{ username, userId, isGuest, greywireMember }`.
- `GET /api/greywire/membership` returns `{ member, grantedAt, pedals: [{ id, model, serial, buildDate, claimedAt }] }`.
- `POST /api/greywire/claim` with `{ "serial" }` claims a pedal and makes the user a member. Rate-limited to 10 failed attempts per hour.
- `GET /api/eula/status` returns `{ accepted, notificationId, acceptedAt }`.
- `POST /api/eula/accept` accepts the EULA.
- `GET /api/billing/plan` returns `{ subscribed, platform, status, expires_at, fee_percent, greywire }`. Used in the paywall to show current subscription status.
- `POST /api/auth/logout` signs out.

### Visual design: match GreywireStudio-Website

Dark only. The colors are the site's `:root` variables:

| Token | Hex | Use |
|-------|-----|-----|
| bg | `#141619` | Screen background |
| surface | `#1c1f23` | Cards, text fields |
| surface-2 | `#24282d` | Raised surfaces, app icon background |
| line | `#33383e` | Borders, dividers |
| text | `#e8e6e1` | Main text |
| muted | `#9ba0a6` | Secondary text |
| copper | `#d07a3e` | Accent, primary button, focus |
| copper-soft | `#e9a46f` | Eyebrows |
| signal | `#5fd38a` | "Member" status dot |

- **Fonts**: Space Grotesk (text) and IBM Plex Mono (eyebrows and labels). Copy the `.ttf` files from `../GreywireAndroid/app/src/main/res/font/` and the license files from `../GreywireAndroid/licenses/`, and register them in `Info.plist` (`UIAppFonts`). There's no SemiBold Space Grotesk, so use Medium for weight 600.
- **Components**: make SwiftUI versions of the ones in `GreywireComponents.kt`: brand, header, eyebrow (uppercase mono, copper-soft, letter-spaced), section heading, card (surface, 1px line border, rounded), status pill, copper pill button, and ghost button (transparent with a line border).
- **Logo and app icon**: from `../GreywireStudio-Website/img/logo.svg`. The Android launcher icon is the wire and spark on surface-2.

### iOS specifics

- Bundle ID `com.cherryblossomdev.greywire` (matching the Android applicationId), display name "Greywire", iOS 17+, and the same `DEVELOPMENT_TEAM` as `../iPhone/project.yml`.
- Environments: copy `switch-env.sh` and `environments/` from `../iPhone`, writing `Config.swift`. The Simulator reaches a local backend at `http://localhost:3001` (the test backend). Production is `https://www.prosaurus.com`.
- Allow plain HTTP only to localhost, and only in Debug.
- Accessibility identifiers should match the Android test tags: `username-input`, `password-input`, `login-button`, `error-message`, `logout-button`, `home-title`, `membership-card`, `claim-pedal-button`, `legal-card`, `forgot-password-link`, `create-account-link`, `signup-username-input`, `first-name-input`, `last-name-input`, `email-input`, `confirm-password-input`, `create-account-button`, `go-to-login-button`, `forgot-password-screen`, `send-reset-button`, `back-to-login-button`, `reset-sent-message`, `claim-screen`, `serial-input`, `claim-button`, `claim-error`, `claim-success`, `claim-done-button`, `eula-accept-button`, `eula-decline-button`, `eula-error`, `tab-home`, `tab-sessions`, `tab-chat`, `tab-friends`, `tab-profile`, `sessions-screen`, `chat-screen`, `friends-screen`, `profile-screen`, `my-pedals-screen`, `my-pedals-card`, `pedal-card-{id}`, `claim-another-button`, `empty-state-message`, `settings-button`, `settings-screen`, `settings-error`, `notification-settings`, `notifications-enabled-switch`, `notify-chat-switch`, `notify-friend-requests-switch`, `notify-comments-switch`, `notifications-error`, `alternate-email`, `alt-email-input`, `alt-email-save-button`, `alt-email-cancel-button`, `alt-email-address`, `alt-email-notify-switch`, `alt-email-resend-button`, `alt-email-change-button`, `alt-email-remove-button`, `alt-email-message`, `alt-email-error`, `account-deletion`, `deletion-confirm-checkbox`, `request-deletion-button`, `deletion-requested-message`, `deletion-error`, `edit-music-bio-button`, `music-bio-screen`, `music-bio-input`, `music-bio-save-button`, `music-bio-error`, `lyric-lab-card`, `lyric-lab-screen`, `lyric-lab-add-button`, `song-{id}`, `idea-{id}`, `new-song-sheet`, `edit-song-sheet`, `quick-idea-sheet`, `edit-idea-sheet`, `promote-to-song-sheet`, `song-detail-screen`, `lyric-{id}`, `add-lyric-sheet`, `edit-lyric-sheet`, `band-page-button`, `band-page-setup-screen`, `publish-toggle-card`, `band-url-input`, `band-story-input`, `background-color-input`, `save-settings-button`, `upload-background-button`, `remove-background-button`, `member-instruments-{id}`, `band-page-song-{id}`, `view-public-page-button`, `add-room-button`, `create-room-button`, `room-invite-{id}`, `accept-room-invite-{id}`, `decline-room-invite-{id}`, `join-room-{id}`, `name-suggestions-menu`, `invite-people-button`, `invite-people-sheet`, `invite-search-input`, `invite-user-{id}`.
- Test users on the test backend: `testuser` / `TestPass123` and `testadmin` / `TestPass123`. Neither is a Greywire member, so "Not a member yet" is the state you'll see.

When this is done, update this Status section, add a `TODO.md` like GreywireAndroid's, and keep the two apps feature-matched from then on.

## Tech stack (same as ../iPhone)

- Swift, SwiftUI, iOS 17+, XcodeGen (`project.yml`)
- Backend: Breakroom API. Production is `https://www.prosaurus.com/api`; the Simulator reaches a local backend at `localhost`
- Look at `../iPhone/CLAUDE.md` for the environment switching (`switch-env.sh`), project generation and build conventions already worked out there, and reuse them here.
