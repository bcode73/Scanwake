import Foundation

enum MissionType: String, Codable, CaseIterable, Identifiable {
    case math       // free
    case barcode    // premium (hero feature)
    case shake      // premium
    case steps      // premium

    var id: String { rawValue }

    var title: String {
        switch self {
        case .math:    return "Brutal Math"
        case .barcode: return "Barcode / QR Scan"
        case .shake:   return "Shake-to-Wake"
        case .steps:   return "Walk Steps"
        }
    }

    var icon: String {
        switch self {
        case .math:    return "function"
        case .barcode: return "barcode.viewfinder"
        case .shake:   return "iphone.radiowaves.left.and.right"
        case .steps:   return "figure.walk.motion"
        }
    }

    var blurb: String {
        switch self {
        case .math:    return "Solve multi-step equations before the siren stops."
        case .barcode: return "Scan a saved household item to prove you left bed."
        case .shake:   return "Shake the phone hard until the meter fills."
        case .steps:   return "Take real steps away from your bed."
        }
    }

    /// Everything except basic math requires the Lifetime Unlock.
    var isPremium: Bool { self != .math }
}

/// A single wake-up mission with its configuration. Chains are arrays of these.
struct WakeMission: Identifiable, Codable, Equatable, Hashable {
    var id: UUID = UUID()
    var type: MissionType

    // Barcode
    var barcodePayload: String = ""
    var barcodeLabel: String = ""        // e.g. "COFFEE JAR"

    // Math
    var mathProblemCount: Int = 3

    // Shake
    var shakeTarget: Int = 40

    // Steps
    var stepTarget: Int = 25

    var isConfigured: Bool {
        switch type {
        case .barcode: return !barcodePayload.isEmpty
        default:       return true
        }
    }

    var summary: String {
        switch type {
        case .math:    return "\(mathProblemCount) equations"
        case .barcode: return barcodeLabel.isEmpty ? "Scan saved item" : "Scan \(barcodeLabel)"
        case .shake:   return "\(shakeTarget) shakes"
        case .steps:   return "\(stepTarget) steps"
        }
    }

    static func make(_ type: MissionType) -> WakeMission {
        WakeMission(type: type)
    }
}
