import SwiftUI

@main
struct ScanWakeApp: App {

    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @StateObject private var alarms = AlarmManager()
    @StateObject private var store  = StoreManager()
    @StateObject private var app    = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(alarms)
                .environmentObject(store)
                .environmentObject(app)
                .tint(Theme.hazard)
                .preferredColorScheme(.dark)
                .task {
                    // Wire the notification bridge.
                    appDelegate.appState = app
                    appDelegate.alarmManager = alarms

                    AlarmScheduler.shared.registerCategories()
                    await AlarmScheduler.shared.requestAuthorization()
                    alarms.reschedule()
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var app: AppState
    @EnvironmentObject private var alarms: AlarmManager

    var body: some View {
        AlarmListView()
            .fullScreenCover(item: $app.activeAlarm) { alarm in
                ActiveAlarmView(alarm: alarm) {
                    alarms.reschedule()
                    app.dismissActive()
                }
            }
    }
}
