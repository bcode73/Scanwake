import Foundation
import Combine

/// Global UI coordination: which alarm (if any) is currently ringing full-screen.
@MainActor
final class AppState: ObservableObject {
    @Published var activeAlarm: Alarm?
    @Published var showNightstand = false

    func fire(_ alarm: Alarm) {
        // Nightstand mode owns its own ringing presentation; don't double up.
        // Also don't stack another takeover on an alarm that's already ringing.
        guard !showNightstand, activeAlarm == nil else { return }
        activeAlarm = alarm
    }

    func dismissActive() {
        activeAlarm = nil
    }
}
