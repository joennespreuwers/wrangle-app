import Core
import UserNotifications

/// Shows announcements as macOS notifications, also while the app is in front.
final class NotificationAnnouncer: NSObject, Sendable, UNUserNotificationCenterDelegate {
    func announce(_ announcement: JobAnnouncement) async {
        // A process without a bundle, such as a test, has no notification center.
        guard Bundle.main.bundleIdentifier != nil else {
            return
        }

        let center = UNUserNotificationCenter.current()
        center.delegate = self
        guard await (try? center.requestAuthorization(options: [.alert, .sound])) == true else {
            return
        }

        let content = UNMutableNotificationContent()
        content.title = announcement.title
        content.body = announcement.message
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: announcement.jobID,
            content: content,
            trigger: nil
        )
        try? await center.add(request)
    }

    func userNotificationCenter(
        _: UNUserNotificationCenter,
        willPresent _: UNNotification,
        // The protocol asks for it.
        // swiftlint:disable:next unneeded_escaping
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
