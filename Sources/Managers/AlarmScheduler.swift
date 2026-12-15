import Foundation
import UserNotifications

/// Schedules a chain of staggered Time-Sensitive local notifications per alarm so the
/// phone keeps blasting even when locked. iOS caps pending notifications at 64, so we
/// schedule the chain for each alarm's *next* occurrence and re-arm on every launch /
/// after an alarm is handled.
final class AlarmScheduler {

    static let shared = AlarmScheduler()
    private init() {}

    static let categoryID = "SCANWAKE_ALARM"
    static let alarmIDKey = "alarmID"

    /// Number of staggered notifications per alarm.
    let chainLength = 12
    /// Spacing between notifications in the chain.
    let spacing: TimeInterval = 5

    private let center = UNUserNotificationCenter.current()

    // MARK: Authorization

    @discardableResult
    func requestAuthorization() async -> Bool {
        let options: UNAuthorizationOptions = [.alert, .sound, .badge, .timeSensitive]
        do {
            return try await center.requestAuthorization(options: options)
        } catch {
            return false
        }
    }

    func registerCategories() {
        let category = UNNotificationCategory(
            identifier: Self.categoryID,
            actions: [],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        center.setNotificationCategories([category])
    }

    // MARK: Scheduling

    @MainActor
    func reschedule(alarms: [Alarm]) {
        center.removeAllPendingNotificationRequests()
        for alarm in alarms where alarm.isEnabled {
            scheduleChain(for: alarm)
        }
    }

    func cancel(alarm: Alarm) {
        let ids = (0..<chainLength).map { "\(alarm.id.uuidString)-\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    /// The in-app alarm screen has taken over, so the siren is now handled by the audio
    /// engine. Stop the rest of the staggered chain from firing AND clear any that already
    /// landed in Notification Center — otherwise the 12 alerts pile up while the user is
    /// solving the mission.
    func silenceChain(for alarm: Alarm) {
        let ids = (0..<chainLength).map { "\(alarm.id.uuidString)-\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    @MainActor
    private func scheduleChain(for alarm: Alarm) {
        guard let base = Self.nextFireDate(hour: alarm.hour, minute: alarm.minute, days: alarm.repeatDays) else {
            return
        }

        let firstMission = alarm.resolvedMissions.first
        let cal = Calendar.current

        // Use the custom voice as the lock-screen sound when it's installed in Library/Sounds
        // (iOS requirement), otherwise the default chime. The in-app engine plays the full
        // voice regardless once the alarm screen opens.
        let sound: UNNotificationSound
        if let name = VoiceLibrary.shared.notificationSoundName(forClipID: alarm.voiceClipID) {
            sound = UNNotificationSound(named: UNNotificationSoundName(rawValue: name))
        } else {
            sound = .default
        }

        for i in 0..<chainLength {
            let fire = base.addingTimeInterval(Double(i) * spacing)
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)

            let content = UNMutableNotificationContent()
            content.title = alarm.label.isEmpty ? "⏰ WAKE UP" : "⏰ \(alarm.label.uppercased())"
            if let m = firstMission {
                content.body = "Complete \(m.type.title) to kill the siren. Get up — now."
            } else {
                content.body = "Get up. The siren won't stop on its own."
            }
            content.interruptionLevel = .timeSensitive
            content.sound = sound
            content.relevanceScore = 1.0
            content.categoryIdentifier = Self.categoryID
            content.threadIdentifier = alarm.id.uuidString
            content.userInfo = [Self.alarmIDKey: alarm.id.uuidString]

            let request = UNNotificationRequest(
                identifier: "\(alarm.id.uuidString)-\(i)",
                content: content,
                trigger: trigger
            )
            center.add(request)
        }
    }

    // MARK: Fire-date math

    /// The soonest upcoming fire date for the given time-of-day and repeat set.
    /// An empty day set means a one-shot alarm (today if still ahead, else tomorrow).
    static func nextFireDate(hour: Int, minute: Int, days: Set<Weekday>) -> Date? {
        let cal = Calendar.current
        let now = Date()

        var base = DateComponents()
        base.hour = hour
        base.minute = minute
        base.second = 0

        if days.isEmpty {
            return cal.nextDate(after: now, matching: base, matchingPolicy: .nextTime)
        }

        var best: Date?
        for day in days {
            var comps = base
            comps.weekday = day.rawValue
            if let candidate = cal.nextDate(after: now, matching: comps, matchingPolicy: .nextTime) {
                if best == nil || candidate < best! { best = candidate }
            }
        }
        return best
    }
}
