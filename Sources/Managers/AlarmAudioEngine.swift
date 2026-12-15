import Foundation
import AVFoundation

/// Synthesises the three piercing alarm tones in real time with `AVAudioSourceNode`
/// (no `.mp3`/`.wav` assets). Uses the `.playback` audio-session category so the siren
/// blasts at full volume even when the hardware mute switch is on.
final class AlarmAudioEngine {

    static let shared = AlarmAudioEngine()
    private init() {}

    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private var sampleRate: Double = 44_100

    // Synthesis state (touched only on the audio render thread once playing).
    private var tone: AlarmTone = .siren
    private var elapsed: Double = 0          // seconds since playback started
    private var carrierPhase: Double = 0     // radians

    // Custom voice-over playback (looped AVAudioPlayer).
    private var voicePlayer: AVAudioPlayer?

    private(set) var isPlaying = false

    // MARK: Session

    private func activateSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.duckOthers])
        try? session.setActive(true, options: [])
    }

    private func deactivateSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }

    // MARK: Control

    /// Plays the alarm sound: a custom voice clip when one is resolved, otherwise the
    /// synthesised siren. The siren is also the fallback if the voice file won't load,
    /// so an alarm can never go silent.
    func playAlarm(voiceURL: URL?, tone: AlarmTone) {
        if let voiceURL {
            playVoice(url: voiceURL, fallback: tone)
        } else {
            play(tone: tone)
        }
    }

    /// Loops a recorded voice-over through the mute switch at full volume.
    func playVoice(url: URL, fallback: AlarmTone = .siren) {
        if isPlaying { stop() }
        activateSession()
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.numberOfLoops = -1        // loop until the mission is solved
            player.volume = 1.0
            player.prepareToPlay()
            player.play()
            voicePlayer = player
            isPlaying = true
        } catch {
            // The chosen voice won't load — never leave the user un-woken.
            play(tone: fallback)
        }
    }

    func previewVoice(url: URL, seconds: Double = 3.0) {
        playVoice(url: url)
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            self?.stop()
        }
    }

    func play(tone: AlarmTone) {
        if isPlaying { stop() }
        self.tone = tone
        elapsed = 0
        carrierPhase = 0
        activateSession()

        let hwFormat = engine.outputNode.inputFormat(forBus: 0)
        sampleRate = hwFormat.sampleRate > 0 ? hwFormat.sampleRate : 44_100
        // Deinterleaved Float32 stereo — matches the per-channel writes below.
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) ?? hwFormat

        let node = AVAudioSourceNode(format: format) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            for frame in 0..<Int(frameCount) {
                let value = self.renderSample()
                for buffer in ablPointer {
                    let buf = UnsafeMutableBufferPointer<Float>(buffer)
                    if frame < buf.count { buf[frame] = value }
                }
            }
            return noErr
        }
        sourceNode = node

        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 1.0

        do {
            try engine.start()
            isPlaying = true
        } catch {
            isPlaying = false
        }
    }

    func stop() {
        guard isPlaying || sourceNode != nil || voicePlayer != nil else { return }
        voicePlayer?.stop()
        voicePlayer = nil
        engine.stop()
        if let node = sourceNode {
            engine.detach(node)
        }
        sourceNode = nil
        isPlaying = false
        deactivateSession()
    }

    /// Brief preview used in the tone picker.
    func preview(tone: AlarmTone, seconds: Double = 1.4) {
        play(tone: tone)
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            self?.stop()
        }
    }

    // MARK: Synthesis

    private func renderSample() -> Float {
        let dt = 1.0 / sampleRate
        let amp = 0.9
        var sample = 0.0

        switch tone {
        case .siren:
            // Carrier sweeps 620 Hz ↔ 1180 Hz at 2.2 Hz; harsh square output.
            let freq = 900 + 280 * sin(2 * .pi * 2.2 * elapsed)
            carrierPhase += 2 * .pi * freq * dt
            sample = (sin(carrierPhase) >= 0 ? amp : -amp)

        case .pulse:
            // 1040 Hz square gated on/off at 9 Hz for machine-gun blasts.
            let gate = sin(2 * .pi * 9.0 * elapsed) >= 0 ? 1.0 : 0.0
            carrierPhase += 2 * .pi * 1040 * dt
            sample = (sin(carrierPhase) >= 0 ? amp : -amp) * gate

        case .airRaid:
            // Sawtooth whose pitch rises 420→1500 Hz over 1.6 s then snaps back.
            let cyclePos = elapsed.truncatingRemainder(dividingBy: 1.6) / 1.6
            let freq = 420 + 1080 * cyclePos
            carrierPhase += 2 * .pi * freq * dt
            let frac = (carrierPhase / (2 * .pi)).truncatingRemainder(dividingBy: 1.0)
            sample = (2 * frac - 1) * amp
        }

        elapsed += dt
        if carrierPhase > 2 * .pi { carrierPhase -= 2 * .pi }
        return Float(sample)
    }
}
