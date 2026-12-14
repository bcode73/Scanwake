import Foundation
import CoreMotion

/// Counts vigorous shakes via the accelerometer. A shake is registered when total
/// acceleration crosses a high threshold, then re-arms once the phone settles.
/// Accelerometer updates are delivered on `OperationQueue.main`, so `@Published`
/// mutations happen on the main thread.
final class ShakeDetector: ObservableObject {

    @Published private(set) var count = 0
    var target = 40
    var onComplete: (() -> Void)?

    private let motion = CMMotionManager()
    private var armed = true
    private let hiThreshold = 2.3     // g (gravity is ~1.0)
    private let loThreshold = 1.25

    var progress: Double { target == 0 ? 1 : min(1, Double(count) / Double(target)) }

    func start() {
        count = 0
        armed = true
        guard motion.isAccelerometerAvailable else { return }
        motion.accelerometerUpdateInterval = 1.0 / 50.0
        motion.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self, let a = data?.acceleration else { return }
            let magnitude = (a.x * a.x + a.y * a.y + a.z * a.z).squareRoot()

            if magnitude > self.hiThreshold, self.armed {
                self.armed = false
                self.register()
            } else if magnitude < self.loThreshold {
                self.armed = true
            }
        }
    }

    private func register() {
        guard count < target else { return }
        count += 1
        Haptics.impact(.heavy)
        if count >= target {
            stop()
            onComplete?()
        }
    }

    func stop() {
        if motion.isAccelerometerActive { motion.stopAccelerometerUpdates() }
    }
}

/// Counts real steps via `CMPedometer`.
final class StepCounter: ObservableObject {

    @Published private(set) var steps = 0
    var target = 25
    var onComplete: (() -> Void)?

    private let pedometer = CMPedometer()
    private var completed = false

    var progress: Double { target == 0 ? 1 : min(1, Double(steps) / Double(target)) }

    static var isAvailable: Bool { CMPedometer.isStepCountingAvailable() }

    func start() {
        steps = 0
        completed = false
        guard CMPedometer.isStepCountingAvailable() else { return }
        pedometer.startUpdates(from: Date()) { [weak self] data, _ in
            guard let self, let value = data?.numberOfSteps.intValue else { return }
            DispatchQueue.main.async {
                self.steps = value
                if value % 5 == 0 { Haptics.impact(.rigid, intensity: 0.7) }
                if !self.completed, value >= self.target {
                    self.completed = true
                    self.stop()
                    self.onComplete?()
                }
            }
        }
    }

    func stop() {
        pedometer.stopUpdates()
    }
}
