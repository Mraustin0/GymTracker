import Foundation
import UserNotifications

/// Thin wrapper over `UNUserNotificationCenter` for daily workout reminders.
/// Schedules one repeating notification per selected weekday so each day fires
/// at the chosen hour / minute until the user turns it off.
enum NotificationService {
    private static let identifierPrefix = "gymtracker.workout-reminder."

    @discardableResult
    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func reschedule(hour: Int, minute: Int, weekdays: Set<Int>) async {
        let center = UNUserNotificationCenter.current()
        await cancel()
        guard !weekdays.isEmpty else { return }

        let content = UNMutableNotificationContent()
        content.title = "Time to lift"
        content.body = "Open GymTracker and log today's workout."
        content.sound = .default

        for weekday in weekdays {
            var components = DateComponents()
            components.hour = hour
            components.minute = minute
            components.weekday = weekday

            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            let request = UNNotificationRequest(
                identifier: identifierPrefix + "\(weekday)",
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }
    }

    static func cancel() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }
}
