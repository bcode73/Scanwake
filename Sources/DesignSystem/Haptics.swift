import UIKit

/// Aggressive haptic feedback helpers. Calls are safe from the main thread.
enum Haptics {

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .heavy, intensity: CGFloat = 1.0) {
        DispatchQueue.main.async {
            let gen = UIImpactFeedbackGenerator(style: style)
            gen.prepare()
            gen.impactOccurred(intensity: intensity)
        }
    }

    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        DispatchQueue.main.async {
            let gen = UINotificationFeedbackGenerator()
            gen.prepare()
            gen.notificationOccurred(type)
        }
    }

    static func selection() {
        DispatchQueue.main.async {
            let gen = UISelectionFeedbackGenerator()
            gen.prepare()
            gen.selectionChanged()
        }
    }
}
