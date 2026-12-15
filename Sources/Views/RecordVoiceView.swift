import SwiftUI

/// Records a custom voice in-app and saves it to the voice library.
struct RecordVoiceView: View {

    @EnvironmentObject private var voices: VoiceLibrary
    @Environment(\.dismiss) private var dismiss
    @StateObject private var rec = VoiceRecorder()
    @State private var name = ""

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                VStack(spacing: 22) {
                    headline
                    Spacer()
                    if rec.permissionDenied { permissionDenied } else { recordingArea }
                    Spacer()
                    controls
                }
                .padding(20)
            }
            .navigationTitle("RECORD VOICE")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { rec.reset(); dismiss() }
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .onDisappear { rec.stopPlayback() }
    }

    private var headline: some View {
        VStack(spacing: 6) {
            Text("MAKE IT BRUTAL")
                .font(Theme.mono(16, weight: .black)).tracking(1)
                .foregroundStyle(Theme.textPrimary)
            Text("Record up to 30 seconds. Yell. Guilt-trip. Whatever gets you out of bed.")
                .font(Theme.display(13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
        }
    }

    private var recordingArea: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle().fill(Theme.surfaceHigh).frame(width: 190, height: 190)
                if rec.phase == .recording {
                    Circle()
                        .stroke(Theme.hazard, lineWidth: 6)
                        .frame(width: 190 + rec.level * 70, height: 190 + rec.level * 70)
                        .opacity(0.65)
                        .animation(.easeOut(duration: 0.08), value: rec.level)
                }
                Image(systemName: rec.phase == .recording ? "waveform"
                                 : (rec.phase == .recorded ? "checkmark" : "mic.fill"))
                    .font(.system(size: 58, weight: .black))
                    .foregroundStyle(rec.phase == .idle ? Theme.textPrimary : Theme.hazard)
            }
            Text(timeString(rec.phase == .recorded ? rec.recordedDuration : rec.elapsed))
                .font(Theme.clock(40))
                .foregroundStyle(rec.phase == .recording ? Theme.hazard : Theme.textPrimary)
            Text(statusText)
                .font(Theme.mono(11, weight: .heavy)).tracking(1.5)
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private var permissionDenied: some View {
        VStack(spacing: 14) {
            Image(systemName: "mic.slash.fill")
                .font(.system(size: 46, weight: .bold))
                .foregroundStyle(Theme.hazard)
            Text("MICROPHONE ACCESS NEEDED")
                .font(Theme.mono(15, weight: .heavy))
                .foregroundStyle(Theme.textPrimary)
            Text("Enable the microphone in Settings to record your own wake-up voice.")
                .font(Theme.display(13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(GhostButtonStyle())
            .padding(.horizontal, 40)
        }
    }

    @ViewBuilder
    private var controls: some View {
        switch rec.phase {
        case .idle:
            Button {
                rec.requestPermissionAndStart()
            } label: { Label("Start Recording", systemImage: "record.circle") }
            .buttonStyle(HazardButtonStyle())

        case .recording:
            Button {
                rec.stop()
            } label: { Label("Stop", systemImage: "stop.fill") }
            .buttonStyle(HazardButtonStyle())

        case .recorded:
            VStack(spacing: 12) {
                TextField("NAME THIS VOICE", text: $name)
                    .font(Theme.mono(15, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .textInputAutocapitalization(.characters)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Theme.surfaceHigh))

                HStack(spacing: 10) {
                    Button { rec.playPreview() } label: {
                        Label("Play", systemImage: "play.fill")
                    }
                    .buttonStyle(GhostButtonStyle())
                    Button { rec.reset(); name = "" } label: {
                        Label("Re-record", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(GhostButtonStyle())
                }

                Button { save() } label: { Text("Save Voice") }
                    .buttonStyle(HazardButtonStyle())
            }
        }
    }

    private func save() {
        guard let url = rec.recordedURL else { return }
        voices.addUserRecording(title: name, sourceURL: url, durationSeconds: rec.recordedDuration)
        rec.reset()
        Haptics.notify(.success)
        dismiss()
    }

    private var statusText: String {
        switch rec.phase {
        case .idle:      return "TAP START TO RECORD"
        case .recording: return "RECORDING · MAX 0:30"
        case .recorded:  return "TAP PLAY TO HEAR IT BACK"
        }
    }

    private func timeString(_ t: TimeInterval) -> String {
        let s = Int(t)
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
