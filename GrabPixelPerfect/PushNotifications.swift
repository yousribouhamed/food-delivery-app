import Foundation
import UserNotifications

/// Local notification manager for order-status updates.
/// Schedules notifications on every stage transition driven by `OrderTrackingStore`,
/// so the user sees an alert on the lock screen / banner even when the app is in
/// the background — same pattern as Uber Eats / Talabat / DoorDash.
@MainActor
enum PushNotifications {

    /// Requests permission once at first launch (silent on subsequent runs).
    /// Call this from the App init or first View `.task`.
    static func requestAuthorization() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in }
        }
    }

    /// Fire a local notification immediately for an order-status change.
    ///
    /// - Parameters:
    ///   - identifier: unique id (so re-firing the same stage replaces the
    ///     previous notification rather than stacking).
    ///   - title: short title (e.g. "Driver on the way")
    ///   - body: descriptive body
    ///   - sound: optional sound (default), pass nil for silent
    static func post(
        identifier: String,
        title: String,
        body: String,
        sound: UNNotificationSound? = .default
    ) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if let sound { content.sound = sound }

        // 0.5s trigger ensures the system delivers it as a banner even if the
        // app is foreground — the OS otherwise drops `nil`-trigger immediate
        // notifications when foregrounded.
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.5, repeats: false)

        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: trigger
        )

        let center = UNUserNotificationCenter.current()
        // Replace any previous notification with the same identifier so the
        // status bar doesn't stack duplicates for the same stage.
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
        center.add(request)
    }

    /// Clear all notifications tied to a given order (called on order finish/cancel).
    static func clearOrder(_ orderID: UUID) {
        let prefix = "order-\(orderID.uuidString)"
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
        center.getDeliveredNotifications { delivered in
            let ids = delivered.map(\.request.identifier).filter { $0.hasPrefix(prefix) }
            center.removeDeliveredNotifications(withIdentifiers: ids)
        }
    }
}

/// Delegate that lets banners appear while the app is in the foreground.
/// Without this, iOS suppresses banners when the app is active.
final class PushDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = PushDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound, .badge])
    }
}
