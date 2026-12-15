import UIKit
import AVFoundation
import MediaPlayer

/// Forces the device output volume to maximum while an alarm is ringing and snaps it
/// straight back up the instant the user tries to lower it with the hardware buttons —
/// so a "no-mercy" alarm can't be quietly turned down. The audio session's `.playback`
/// category already defeats the mute switch; this defeats the volume rocker too.
///
/// Call `start()` when the siren begins and `stop()` when it ends. Main-thread only.
final class VolumeEnforcer {

    static let shared = VolumeEnforcer()
    private init() {}

    private let target: Float = 1.0
    private var volumeView: MPVolumeView?
    private weak var slider: UISlider?
    private var observation: NSKeyValueObservation?
    private var active = false

    // MARK: Control

    func start() {
        guard !active else { return }
        active = true

        // Jump to full volume now, then re-assert a couple of times in case the hidden
        // slider / key window isn't laid out on the very first attempt.
        reassert()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.reassertIfActive() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in self?.reassertIfActive() }

        // Snap back whenever the user lowers the hardware volume.
        let session = AVAudioSession.sharedInstance()
        observation = session.observe(\.outputVolume, options: [.new]) { [weak self] session, change in
            guard let self, self.active else { return }
            let v = change.newValue ?? session.outputVolume
            if v < self.target - 0.005 {
                DispatchQueue.main.async { [weak self] in self?.reassertIfActive() }
            }
        }
    }

    func stop() {
        guard active else { return }
        active = false
        observation?.invalidate()
        observation = nil
    }

    // MARK: Internals

    private func reassertIfActive() {
        guard active else { return }
        reassert()
    }

    private func reassert() {
        installVolumeViewIfNeeded()
        slider?.value = target
    }

    private func installVolumeViewIfNeeded() {
        guard volumeView == nil, let window = Self.keyWindow else { return }
        // Must be in the window hierarchy and not hidden for the slider to drive system
        // volume, but kept off-screen and effectively invisible.
        let mpv = MPVolumeView(frame: CGRect(x: -3000, y: -3000, width: 1, height: 1))
        mpv.alpha = 0.001
        window.addSubview(mpv)
        slider = mpv.subviews.compactMap { $0 as? UISlider }.first
        volumeView = mpv
    }

    private static var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
    }
}
