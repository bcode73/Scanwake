import SwiftUI

/// The locked, full-screen takeover shown while an alarm is ringing. Blasts the siren,
/// flashes hazard-red, and runs the alarm's mission chain. Only mission completion exits.
struct ActiveAlarmView: View {

    let alarm: Alarm
    /// Resolved on-disk URL of the alarm's custom voice, or nil to use the synth tone.
    var voiceURL: URL? = nil
    /// Called when every mission is done and the user taps Done.
    let onClose: () -> Void

    @State private var missionIndex = 0
    @State private var flash = false
    @State private var started = Date()
    @State private var elapsed: TimeInterval = 0
    @State private var finished = false

    private var missions: [WakeMission] { alarm.resolvedMissions }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            Theme.hazardWash.opacity(flash ? 0.22 : 0.0)
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.42).repeatForever(autoreverses: true), value: flash)

            if finished {
                WakeReceiptView(alarm: alarm, secondsToWake: elapsed) {
                    onClose()
                }
                .transition(.opacity)
            } else {
                ringingContent
            }
        }
        .interactiveDismissDisabled(true)
        .statusBarHidden(true)
        .onAppear(perform: begin)
        .onDisappear(perform: teardown)
    }

    // MARK: Ringing

    private var ringingContent: some View {
        VStack(spacing: 18) {
            clockHeader

            // Barcode fills the screen; other missions sit in a padded column.
            if missions[missionIndex].type == .barcode {
                missionBody
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    missionBody.padding(.horizontal, 20)
                }
            }

            missionDots
        }
        .padding(.top, 10)
        .padding(.bottom, 16)
    }

    private var clockHeader: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 2) {
                Text(clockString(context.date))
                    .font(Theme.clock(44))
                    .foregroundStyle(Theme.hazard)
                Text(alarm.label.isEmpty ? "WAKE UP" : alarm.label.uppercased())
                    .font(Theme.mono(14, weight: .black))
                    .tracking(3)
                    .foregroundStyle(Theme.textPrimary)
            }
        }
    }

    @ViewBuilder private var missionBody: some View {
        let mission = missions[missionIndex]
        switch mission.type {
        case .math:    MathMissionView(mission: mission, onComplete: advance)
        case .shake:   ShakeMissionView(mission: mission, onComplete: advance)
        case .steps:   StepMissionView(mission: mission, onComplete: advance)
        case .barcode: BarcodeMissionView(mission: mission, onComplete: advance)
        }
    }

    private var missionDots: some View {
        HStack(spacing: 8) {
            ForEach(Array(missions.enumerated()), id: \.offset) { pair in
                Capsule()
                    .fill(pair.offset <= missionIndex ? Theme.hazard : Theme.surfaceHigh)
                    .frame(width: pair.offset == missionIndex ? 26 : 12, height: 6)
            }
        }
    }

    // MARK: Lifecycle

    private func begin() {
        started = Date()
        // The in-app siren now owns the ringing: kill the remaining notification chain and
        // clear any that already piled into Notification Center.
        AlarmScheduler.shared.silenceChain(for: alarm)
        AlarmAudioEngine.shared.playAlarm(voiceURL: voiceURL, tone: alarm.tone)
        // Force the device to full volume and fight the volume buttons until it's solved.
        VolumeEnforcer.shared.start()
        UIApplication.shared.isIdleTimerDisabled = true
        flash = true
        Haptics.notify(.warning)
    }

    private func teardown() {
        AlarmAudioEngine.shared.stop()
        VolumeEnforcer.shared.stop()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func advance() {
        Haptics.notify(.success)
        if missionIndex + 1 < missions.count {
            withAnimation { missionIndex += 1 }
        } else {
            elapsed = Date().timeIntervalSince(started)
            AlarmAudioEngine.shared.stop()
            VolumeEnforcer.shared.stop()
            withAnimation { finished = true }
        }
    }

    private func clockString(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "h:mm:ss"
        return f.string(from: date)
    }
}
