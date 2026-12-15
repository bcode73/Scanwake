import SwiftUI

/// Bedside mode: a dimmed full-screen clock that stays awake and fires the alarm at
/// full volume on the exact second (foreground fallback to notification delivery).
struct NightstandView: View {

    @EnvironmentObject private var alarms: AlarmManager
    @EnvironmentObject private var app: AppState
    @EnvironmentObject private var voices: VoiceLibrary
    @Environment(\.dismiss) private var dismiss

    @State private var ringing: Alarm?
    @State private var dim = false
    @State private var previousBrightness: CGFloat = UIScreen.main.brightness
    @State private var lastFiredMinuteKey = ""

    private let tick = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: 10) {
                    Text(timeString(context.date))
                        .font(Theme.clock(dim ? 76 : 84))
                        .foregroundStyle(dim ? Theme.hazard.opacity(0.65) : Theme.hazard)
                        .contentTransition(.numericText())
                    Text(dateString(context.date))
                        .font(Theme.mono(15, weight: .heavy))
                        .tracking(3)
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            VStack {
                HStack {
                    Label("ARMED", systemImage: "dot.radiowaves.left.and.right")
                        .font(Theme.mono(12, weight: .heavy))
                        .tracking(2)
                        .foregroundStyle(Theme.success)
                    Spacer()
                    Button {
                        exitMode()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .black))
                            .foregroundStyle(Theme.textSecondary)
                            .padding(10)
                            .background(Circle().fill(Theme.surfaceHigh))
                    }
                }
                Spacer()
                nextAlarmBar
            }
            .padding(20)
        }
        .opacity(dim ? 0.82 : 1)
        .contentShape(Rectangle())
        .onTapGesture { wake() }
        .statusBarHidden(true)
        .onAppear(perform: enterMode)
        .onDisappear(perform: restore)
        .onReceive(tick) { _ in checkFire() }
        .fullScreenCover(item: $ringing) { alarm in
            ActiveAlarmView(alarm: alarm,
                            voiceURL: voices.resolvedURL(forClipID: alarm.voiceClipID)) {
                ringing = nil
                alarms.reschedule()
                scheduleDim()
            }
        }
    }

    // MARK: Next alarm

    private var nextAlarmBar: some View {
        let next = alarms.alarms
            .filter(\.isEnabled)
            .compactMap { a -> (Alarm, Date)? in
                guard let d = AlarmScheduler.nextFireDate(hour: a.hour, minute: a.minute, days: a.repeatDays) else { return nil }
                return (a, d)
            }
            .min { $0.1 < $1.1 }

        return Group {
            if let next {
                HStack(spacing: 10) {
                    Image(systemName: "alarm.fill").foregroundStyle(Theme.hazard)
                    Text("NEXT · \(next.0.timeText) \(next.0.meridiem) · \(next.0.scheduleText)")
                        .font(Theme.mono(13, weight: .heavy))
                        .foregroundStyle(Theme.textPrimary)
                }
                .frame(maxWidth: .infinity)
                .panel()
            } else {
                Text("NO ALARMS ARMED")
                    .font(Theme.mono(13, weight: .heavy))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .panel()
            }
        }
    }

    // MARK: Fire detection

    private func checkFire() {
        guard ringing == nil else { return }
        let now = Date()
        let comps = Calendar.current.dateComponents([.hour, .minute, .second, .weekday], from: now)
        guard let hour = comps.hour, let minute = comps.minute, let second = comps.second,
              let weekday = comps.weekday else { return }

        // Only fire in the first second of the target minute, once per minute.
        guard second <= 1 else { return }
        let minuteKey = "\(hour):\(minute)"
        guard minuteKey != lastFiredMinuteKey else { return }

        for alarm in alarms.alarms where alarm.isEnabled {
            let dayMatch = alarm.repeatDays.isEmpty || alarm.repeatDays.contains(where: { $0.rawValue == weekday })
            if alarm.hour == hour, alarm.minute == minute, dayMatch {
                lastFiredMinuteKey = minuteKey
                ringing = alarm
                return
            }
        }
    }

    // MARK: Lifecycle

    private func enterMode() {
        app.showNightstand = true
        UIApplication.shared.isIdleTimerDisabled = true
        previousBrightness = UIScreen.main.brightness
        scheduleDim()
    }

    private func exitMode() {
        Haptics.selection()
        dismiss()
    }

    private func restore() {
        app.showNightstand = false
        UIApplication.shared.isIdleTimerDisabled = false
        UIScreen.main.brightness = previousBrightness
    }

    private func wake() {
        withAnimation { dim = false }
        UIScreen.main.brightness = previousBrightness
        scheduleDim()
    }

    /// Dim the screen after a few idle seconds to save the panel through the night.
    private func scheduleDim() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
            guard ringing == nil else { return }
            withAnimation(.easeInOut(duration: 1.5)) { dim = true }
            UIScreen.main.brightness = max(0.02, previousBrightness * 0.15)
        }
    }

    // MARK: Formatting

    private func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "h:mm"
        return f.string(from: date)
    }

    private func dateString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEEE d MMMM"
        return f.string(from: date).uppercased()
    }
}
