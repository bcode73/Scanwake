import Foundation
import AVFoundation
import SwiftUI

/// Records a short voice-over in-app to a notification-compatible `.caf` (LPCM) file,
/// capped at 30s so it works both in-app and as a lock-screen sound.
@MainActor
final class VoiceRecorder: NSObject, ObservableObject {

    enum Phase { case idle, recording, recorded }

    @Published var phase: Phase = .idle
    @Published var elapsed: TimeInterval = 0
    @Published var level: CGFloat = 0            // 0...1 live meter
    @Published var permissionDenied = false

    let maxDuration: TimeInterval = 30
    private(set) var recordedURL: URL?
    private(set) var recordedDuration: TimeInterval = 0

    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    private var timer: Timer?
    private let tmpURL = VoicePaths.userVoices.appendingPathComponent("_recording_tmp.caf")

    override init() {
        super.init()
        VoicePaths.ensureDirs()
    }

    // MARK: Permission + record

    func requestPermissionAndStart() {
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            start()
        case .denied:
            permissionDenied = true
        case .undetermined:
            AVAudioApplication.requestRecordPermission { [weak self] granted in
                Task { @MainActor in
                    if granted { self?.start() } else { self?.permissionDenied = true }
                }
            }
        @unknown default:
            permissionDenied = true
        }
    }

    private func start() {
        stopPlayback()
        permissionDenied = false

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try? session.setActive(true)

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 22_050.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false
        ]
        try? FileManager.default.removeItem(at: tmpURL)
        do {
            let rec = try AVAudioRecorder(url: tmpURL, settings: settings)
            rec.isMeteringEnabled = true
            rec.prepareToRecord()
            rec.record()
            recorder = rec
            elapsed = 0
            phase = .recording
            Haptics.impact(.heavy)
            startTimer()
        } catch {
            phase = .idle
        }
    }

    func stop() {
        guard phase == .recording else { return }
        recorder?.stop()
        recordedDuration = max(0.3, elapsed)
        recordedURL = tmpURL
        recorder = nil
        timer?.invalidate(); timer = nil
        level = 0
        phase = .recorded
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        Haptics.notify(.success)
    }

    func reset() {
        stopPlayback()
        recorder?.stop(); recorder = nil
        timer?.invalidate(); timer = nil
        try? FileManager.default.removeItem(at: tmpURL)
        recordedURL = nil
        recordedDuration = 0
        elapsed = 0
        level = 0
        phase = .idle
    }

    // MARK: Preview

    func playPreview() {
        guard let url = recordedURL else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: [])
        try? session.setActive(true)
        do {
            let p = try AVAudioPlayer(contentsOf: url)
            p.volume = 1.0
            p.play()
            player = p
        } catch { }
    }

    func stopPlayback() {
        player?.stop()
        player = nil
    }

    // MARK: Timer

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func tick() {
        guard phase == .recording, let rec = recorder else { return }
        elapsed = rec.currentTime
        rec.updateMeters()
        let db = rec.averagePower(forChannel: 0)          // ~ -160...0 dB
        level = CGFloat(max(0, min(1, (db + 50) / 50)))
        if elapsed >= maxDuration { stop() }
    }
}
