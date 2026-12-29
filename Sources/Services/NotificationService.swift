import Foundation
import UserNotifications

@MainActor
final class NotificationService {
    static let shared = NotificationService()
    private let reminderIdentifier = "com.cleanslate.watchtracker.hydrationReminder"

    private init() {}

    func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    func updateHydrationReminder(enabled: Bool, intervalMinutes: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [reminderIdentifier])

        guard enabled else { return true }
        guard await requestAuthorization() else { return false }

        let content = UNMutableNotificationContent()
        content.title = "Hydration Check"
        content.body = "Take a quick sip of water."
        content.sound = .default

        let seconds = TimeInterval(max(15, intervalMinutes) * 60)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: true)
        let request = UNNotificationRequest(
            identifier: reminderIdentifier,
            content: content,
            trigger: trigger
        )

        do {
            try await center.add(request)
            return true
        } catch {
            return false
        }
    }
}
