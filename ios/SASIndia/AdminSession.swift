import FirebaseCore
import FirebaseMessaging
import UIKit
import UserNotifications

/// Remembers that an admin is signed in and turns new case alerts on and off.
/// Passwords are never seen or stored here; the website's own cookie holds the login.
@MainActor
enum AdminSession {
    static let topic = "new-cases"
    static let openPanel = Notification.Name("SASOpenAdminPanel")

    /// Set when an alert is tapped, in case the main screen does not exist yet.
    static var openPanelRequested = false

    static var isLoggedIn: Bool {
        get { UserDefaults.standard.bool(forKey: "adminLoggedIn") }
        set { UserDefaults.standard.set(newValue, forKey: "adminLoggedIn") }
    }

    /// False until GoogleService-Info.plist has been added to the project.
    static var alertsAvailable: Bool { FirebaseApp.app() != nil }

    static func startAlerts() {
        guard alertsAvailable else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { allowed, _ in
            guard allowed else { return }
            DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() }
        }
    }

    static func phoneRegistered(_ token: Data) {
        guard alertsAvailable, isLoggedIn else { return }
        Messaging.messaging().apnsToken = token
        Messaging.messaging().isAutoInitEnabled = true
        Messaging.messaging().subscribe(toTopic: topic)
    }

    static func stopAlerts() {
        // Stops delivery to this phone even if the unsubscribe request can't get through.
        UIApplication.shared.unregisterForRemoteNotifications()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        guard alertsAvailable else { return }
        Messaging.messaging().unsubscribe(fromTopic: topic)
        Messaging.messaging().isAutoInitEnabled = false
    }
}
