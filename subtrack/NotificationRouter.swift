import Foundation
import Observation
import UserNotifications

/// Carries "the user tapped a reminder for this subscription" from the
/// notification delegate to the UI, which opens that subscription.
@Observable
final class NotificationRouter {
    static let shared = NotificationRouter()

    /// `NotificationManager` key of the subscription to open, if any.
    var pendingSubscriptionKey: String?

    /// Shown once per launch when the user picks reminders but notifications
    /// are off, so reminders never silently do nothing.
    var isRemindersOffAlertPresented = false
    @ObservationIgnored private var didShowRemindersOffAlert = false

    func showRemindersOffAlertIfNeeded() {
        guard !didShowRemindersOffAlert else { return }
        didShowRemindersOffAlert = true
        isRemindersOffAlertPresented = true
    }
}

/// Without a delegate iOS hides notifications while the app is in front, and
/// tapping one only opens the app instead of the subscription it is about.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier,
              let key = response.notification.request.content.userInfo["subscriptionKey"] as? String else {
            return
        }

        await MainActor.run {
            NotificationRouter.shared.pendingSubscriptionKey = key
        }
    }
}
