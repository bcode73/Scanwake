import UIKit
import UserNotifications

/// Bridges `UNUserNotificationCenter` into the SwiftUI world so a firing (or tapped)
/// alarm notification launches the full-screen `ActiveAlarmView`.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {

    weak var appState: AppState?
    weak var alarmManager: AlarmManager?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    // Foreground: still surface the banner + sound AND take over the screen.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        handle(userInfo: notification.request.content.userInfo)
        // While the app is foreground, the full-screen takeover + audio engine own the
        // ringing, so suppress the banner/sound/list — otherwise the 12-notification chain
        // stacks up in Notification Center behind the alarm screen.
        return []
    }

    // Background tap / dismiss: bring the mission screen up.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        handle(userInfo: response.notification.request.content.userInfo)
    }

    private func handle(userInfo: [AnyHashable: Any]) {
        guard
            let idString = userInfo[AlarmScheduler.alarmIDKey] as? String,
            let id = UUID(uuidString: idString)
        else { return }

        Task { @MainActor in
            guard let alarm = self.alarmManager?.alarm(with: id) else { return }
            self.appState?.fire(alarm)
        }
    }
}
