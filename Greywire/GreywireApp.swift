import SwiftUI
import FirebaseCore
import FirebaseMessaging

// MARK: - App Delegate

/// UIApplicationDelegate for handling Firebase and push notification setup.
class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // Initialize Firebase
        FirebaseApp.configure()

        // Configure push notification manager
        Task { @MainActor in
            PushNotificationManager.shared.configure()
        }

        return true
    }

    /// Called when APNs registration succeeds.
    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        // Pass the APNs token to Firebase
        Messaging.messaging().apnsToken = deviceToken

        let tokenString = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        print("[Push] APNs device token: \(tokenString.prefix(20))...")
    }

    /// Called when APNs registration fails.
    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        print("[Push] Failed to register for remote notifications: \(error)")
    }
}

// MARK: - App

@main
struct GreywireApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .task {
                    // Request notification permissions on launch
                    await PushNotificationManager.shared.requestPermissions()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        // Clear notifications and badge when app becomes active
                        Task { @MainActor in
                            PushNotificationManager.shared.clearAllNotifications()
                        }
                    }
                }
        }
    }
}

/// Root navigation state machine for the app.
enum AuthScreen {
    case login
    case signup
    case forgotPassword
}

struct ContentView: View {
    @State private var isLoggedIn = false
    @State private var isCheckingSession = true
    /// Set once the EULA gate has confirmed acceptance for this sign-in.
    @State private var eulaAccepted = false
    /// Current auth screen when not logged in.
    @State private var authScreen: AuthScreen = .login

    private func signOut() {
        isLoggedIn = false
        eulaAccepted = false
        authScreen = .login
    }

    var body: some View {
        ZStack {
            // Background that fills entire screen including safe areas
            Color.greywireBg
                .ignoresSafeArea()

            if isCheckingSession {
                // Loading state while checking saved session
                ProgressView()
                    .tint(Color.greywireCopper)
            } else if isLoggedIn && !eulaAccepted {
                // Signed-in launches go through the EULA check before Home
                EulaGateView(
                    onAccepted: {
                        eulaAccepted = true
                    },
                    onDecline: {
                        Task { await AuthService.shared.logout() }
                        signOut()
                    },
                    onSessionExpired: {
                        Task { await AuthService.shared.logout() }
                        signOut()
                    }
                )
            } else if isLoggedIn {
                // Main app with tab navigation
                MainTabView(
                    onLogout: {
                        signOut()
                    },
                    onSessionExpired: {
                        signOut()
                    }
                )
            } else {
                // Auth screens
                authScreens
            }
        }
        .task {
            // Check if user has a saved session
            let hasSession = await AuthService.shared.isLoggedIn()
            if hasSession {
                // Validate the session is still good
                let isValid = await AuthService.shared.validateSession()
                isLoggedIn = isValid
            }
            isCheckingSession = false
        }
    }

    @ViewBuilder
    private var authScreens: some View {
        switch authScreen {
        case .login:
            LoginView(
                onLoginSuccess: { userId in
                    isLoggedIn = true
                },
                onCreateAccount: {
                    authScreen = .signup
                },
                onForgotPassword: {
                    authScreen = .forgotPassword
                }
            )
        case .signup:
            SignupView(
                onSignupSuccess: { userId in
                    isLoggedIn = true
                },
                onBack: {
                    authScreen = .login
                }
            )
        case .forgotPassword:
            ForgotPasswordView(
                onBack: {
                    authScreen = .login
                }
            )
        }
    }
}
