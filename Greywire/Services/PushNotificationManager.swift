import Foundation
import UIKit
import UserNotifications
import FirebaseMessaging

/// Manages push notifications via Firebase Cloud Messaging (FCM).
/// Handles permission requests, token registration, and notification display.
@MainActor
@Observable
final class PushNotificationManager: NSObject, Sendable {
    static let shared = PushNotificationManager()

    /// The current FCM token, if registered.
    private(set) var fcmToken: String?

    /// Whether the user has granted notification permissions.
    private(set) var isAuthorized = false

    private override init() {
        super.init()
    }

    /// Configure the notification manager. Call once at app launch.
    func configure() {
        UNUserNotificationCenter.current().delegate = self
        Messaging.messaging().delegate = self
    }

    /// Request notification permissions from the user.
    func requestPermissions() async {
        do {
            let options: UNAuthorizationOptions = [.alert, .badge, .sound]
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: options)
            isAuthorized = granted

            if granted {
                // Register for remote notifications (triggers didRegisterForRemoteNotificationsWithDeviceToken)
                UIApplication.shared.registerForRemoteNotifications()
                print("[Push] Notification permissions granted")
            } else {
                print("[Push] Notification permissions denied")
            }
        } catch {
            print("[Push] Failed to request notification permissions: \(error)")
        }
    }

    /// Check current authorization status without prompting.
    func checkAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        isAuthorized = settings.authorizationStatus == .authorized
    }

    /// Register the current FCM token with the backend.
    func registerTokenWithServer() async {
        guard let token = fcmToken else {
            print("[Push] No FCM token to register")
            return
        }

        let result = await APIClient.shared.registerFcmToken(token)
        switch result {
        case .success:
            print("[Push] FCM token registered with server")
        case .error(let message, _, _, _):
            print("[Push] Failed to register FCM token: \(message)")
        }
    }

    /// Unregister the FCM token from the backend (call on logout).
    func unregisterToken() async {
        guard let token = fcmToken else {
            print("[Push] No FCM token to unregister")
            return
        }

        let result = await APIClient.shared.unregisterFcmToken(token)
        switch result {
        case .success:
            print("[Push] FCM token unregistered from server")
        case .error(let message, _, _, _):
            print("[Push] Failed to unregister FCM token: \(message)")
        }
    }

    /// Clear all delivered notifications and reset the badge.
    func clearAllNotifications() {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        UIApplication.shared.applicationIconBadgeNumber = 0
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension PushNotificationManager: UNUserNotificationCenterDelegate {
    /// Handle notification when app is in foreground - show it as a banner.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show the notification even when the app is in foreground
        completionHandler([.banner, .sound, .badge])
    }

    /// Handle notification tap - navigate to appropriate screen.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        print("[Push] Notification tapped: \(userInfo)")

        // Handle navigation based on notification type
        // Types from backend: chat_message, chat_mention, friend_request, band_invite
        // Extract values we need before crossing isolation boundary
        if let type = userInfo["type"] as? String {
            let roomId = userInfo["room_id"] as? Int
            Task { @MainActor in
                handleNotificationTap(type: type, roomId: roomId)
            }
        }

        completionHandler()
    }

    /// Process a notification tap and navigate to the appropriate screen.
    private func handleNotificationTap(type: String, roomId: Int?) {
        // Deep linking can be implemented here in a follow-up.
        // For now, just log the notification type.
        print("[Push] Handling notification of type: \(type), roomId: \(roomId ?? -1)")

        // Example structure for future implementation:
        // switch type {
        // case "chat_message", "chat_mention":
        //     if let roomId {
        //         // Navigate to chat room
        //     }
        // case "friend_request":
        //     // Navigate to friends tab
        // case "band_invite":
        //     // Navigate to bands
        // default:
        //     break
        // }
    }
}

// MARK: - MessagingDelegate

extension PushNotificationManager: MessagingDelegate {
    /// Called when FCM token is generated or refreshed.
    nonisolated func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let token = fcmToken else {
            print("[Push] FCM token is nil")
            return
        }

        print("[Push] FCM token received: \(token.prefix(20))...")

        Task { @MainActor in
            self.fcmToken = token

            // If user is logged in, register the token with the server
            if await AuthService.shared.isLoggedIn() {
                await registerTokenWithServer()
            }
        }
    }
}
