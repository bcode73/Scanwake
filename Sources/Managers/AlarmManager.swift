import Foundation
import Combine

/// Owns the alarm list, persists it to `UserDefaults`, and keeps notifications armed.
@MainActor
final class AlarmManager: ObservableObject {

    @Published var alarms: [Alarm] = [] {
        didSet { persist(); reschedule() }
    }

    private let defaultsKey = "scanwake.alarms.v1"

    init() {
        load()
    }

    // MARK: Free-tier limit

    /// Free users get exactly one alarm; the Lifetime Unlock grants unlimited.
    func canAddAlarm(isUnlocked: Bool) -> Bool {
        isUnlocked || alarms.isEmpty
    }

    // MARK: CRUD

    func addOrUpdate(_ alarm: Alarm) {
        if let idx = alarms.firstIndex(where: { $0.id == alarm.id }) {
            alarms[idx] = alarm
        } else {
            alarms.append(alarm)
        }
        alarms.sort { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
    }

    func delete(_ alarm: Alarm) {
        AlarmScheduler.shared.cancel(alarm: alarm)
        alarms.removeAll { $0.id == alarm.id }
    }

    func delete(at offsets: IndexSet) {
        offsets.map { alarms[$0] }.forEach { AlarmScheduler.shared.cancel(alarm: $0) }
        alarms.remove(atOffsets: offsets)
    }

    func toggle(_ alarm: Alarm) {
        guard let idx = alarms.firstIndex(where: { $0.id == alarm.id }) else { return }
        alarms[idx].isEnabled.toggle()
        Haptics.selection()
    }

    func alarm(with id: UUID) -> Alarm? {
        alarms.first { $0.id == id }
    }

    // MARK: Scheduling

    func reschedule() {
        AlarmScheduler.shared.reschedule(alarms: alarms)
    }

    // MARK: Persistence

    private func persist() {
        guard let data = try? JSONEncoder().encode(alarms) else { return }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }

    private func load() {
        guard
            let data = UserDefaults.standard.data(forKey: defaultsKey),
            let decoded = try? JSONDecoder().decode([Alarm].self, from: data)
        else { return }
        alarms = decoded
    }
}
