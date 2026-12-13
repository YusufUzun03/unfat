import Foundation
import UserNotifications

/// One local reminder to log the day's food. It is a one-shot for the next occurrence, re-planned every time the
/// app becomes active: when today already has entries and the time is still ahead, it moves to tomorrow.
/// shortcut: if the app is not opened for days the reminder fires once, then stops until the next launch.
enum MealReminder {
    static let identifier = "unfat.meal-reminder"
    static let enabledKey = "mealReminderEnabled"
    static let hourKey = "mealReminderHour"
    static let defaultHour = 20

    /// The next time to fire, as an absolute date.
    static func nextFire(hour: Int, hasLoggedToday: Bool, now: Date = .now, calendar: Calendar = .current) -> Date {
        let today = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) ?? now
        if today > now && !hasLoggedToday { return today }
        return calendar.date(byAdding: .day, value: 1, to: today) ?? today
    }

    static func reschedule(enabled: Bool, hour: Int, hasLoggedToday: Bool) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard enabled else { return }
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Bugünü kaydettin mi?")
        content.body = String(localized: "Öğünlerini eklemek bir dakika sürer.")
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: nextFire(hour: hour, hasLoggedToday: hasLoggedToday))
        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        )
        try? await center.add(request)
    }
}
