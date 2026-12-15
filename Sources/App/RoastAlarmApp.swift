import SwiftUI

@main
struct RoastAlarmApp: App {

    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @StateObject private var alarms = AlarmManager()
    @StateObject private var store  = StoreManager()
    @StateObject private var app    = AppState()
    @StateObject private var voices = VoiceLibrary.shared

    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(alarms)
                .environmentObject(store)
                .environmentObject(app)
                .environmentObject(voices)
                .tint(Theme.hazard)
                .preferredColorScheme(.dark)
                .task {
                    // Wire the notification bridge.
                    appDelegate.appState = app
                    appDelegate.alarmManager = alarms

                    AlarmScheduler.shared.registerCategories()
                    await AlarmScheduler.shared.requestAuthorization()
                    alarms.reschedule()

                    // Pull any OTA voices the moment the app opens.
                    await voices.refreshFromOTA()
                }
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active else { return }
                    // Re-arm notifications (voices may have finished downloading) and
                    // check the OTA catalog again every time the app comes forward.
                    alarms.reschedule()
                    Task { await voices.refreshFromOTA() }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var app: AppState
    @EnvironmentObject private var alarms: AlarmManager
    @EnvironmentObject private var voices: VoiceLibrary

    var body: some View {
        AlarmListView()
            .fullScreenCover(item: $app.activeAlarm) { alarm in
                ActiveAlarmView(alarm: alarm,
                                voiceURL: voices.resolvedURL(forClipID: alarm.voiceClipID)) {
                    alarms.reschedule()
                    app.dismissActive()
                }
            }
    }
}
