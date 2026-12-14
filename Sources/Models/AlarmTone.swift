import Foundation

/// The three piercing tones synthesised programmatically by `AlarmAudioEngine`.
/// No external audio assets are required.
enum AlarmTone: String, Codable, CaseIterable, Identifiable {
    case siren          // sweeping two-tone siren
    case pulse          // gated square-wave blasts
    case airRaid        // rising sawtooth wail

    var id: String { rawValue }

    var title: String {
        switch self {
        case .siren:   return "SIREN SWEEP"
        case .pulse:   return "PULSE BLAST"
        case .airRaid: return "AIR RAID"
        }
    }

    var subtitle: String {
        switch self {
        case .siren:   return "Classic two-tone emergency wail"
        case .pulse:   return "Staccato square-wave hammering"
        case .airRaid: return "Rising sawtooth panic siren"
        }
    }

    var icon: String {
        switch self {
        case .siren:   return "waveform"
        case .pulse:   return "waveform.path"
        case .airRaid: return "waveform.path.ecg"
        }
    }
}
