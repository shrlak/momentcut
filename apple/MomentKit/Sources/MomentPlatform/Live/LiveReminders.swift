#if canImport(UserNotifications) && canImport(EventKit) && (os(iOS) || os(macOS))
import EventKit
import Foundation
import MomentFeatures
import MomentServices
import UserNotifications

@MainActor public final class LiveReminders: ReminderDevice {
    private lazy var calendar = EKEventStore()
    public init() {}

    public func allowNotifications() async -> Bool {
        let center = UNUserNotificationCenter.current()
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        case .denied: return false
        default: return true
        }
    }

    public func schedule(_ reminders: [Reminder]) async {
        let center = UNUserNotificationCenter.current()
        // The app has no other notifications than these.
        center.removeAllPendingNotificationRequests()
        for reminder in reminders {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            content.userInfo = ["url": reminder.url.absoluteString]
            var when = Day.calendar.dateComponents([.year, .month, .day], from: reminder.day.start)
            when.hour = 10
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
        }
    }

    public func addToCalendar(_ event: MomentServices.CalendarEvent) async -> CalendarResult {
        guard (try? await calendar.requestWriteOnlyAccessToEvents()) == true else { return .denied }
        guard let target = calendar.defaultCalendarForNewEvents else { return .failed }
        let entry = EKEvent(eventStore: calendar)
        entry.calendar = target
        entry.title = event.title
        entry.notes = event.notes
        entry.url = event.url
        entry.isAllDay = true
        entry.startDate = event.day.start
        entry.endDate = event.day.start
        entry.availability = .free
        entry.addAlarm(EKAlarm(relativeOffset: Double(event.alarmHour) * 3600))
        do { try calendar.save(entry, span: .thisEvent, commit: true); return .added } catch { return .failed }
    }
}
#endif
