import Foundation

struct Alarm: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var hour: Int = 7
    var minute: Int = 0
    var label: String = "WAKE UP"
    var repeatDays: Set<Weekday> = []
    var tone: AlarmTone = .siren
    /// When set and the clip is installed, a custom voice plays instead of `tone`.
    /// `tone` remains the guaranteed offline fallback.
    var voiceClipID: String? = nil
    var missions: [WakeMission] = [WakeMission(type: .math)]
    var isEnabled: Bool = true
    var nightstandMode: Bool = false

    /// Missions guaranteed non-empty (defensive: always at least basic math).
    var resolvedMissions: [WakeMission] {
        missions.isEmpty ? [WakeMission(type: .math)] : missions
    }

    // MARK: - Time helpers

    /// Today's `Date` at this alarm's hour/minute — handy for the picker + formatting.
    var time: Date {
        get {
            Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
        }
        set {
            let c = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            hour = c.hour ?? 0
            minute = c.minute ?? 0
        }
    }

    var timeText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "h:mm"
        return f.string(from: time)
    }

    var meridiem: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "a"
        return f.string(from: time)
    }

    var scheduleText: String { repeatDays.scheduleSummary }
}
