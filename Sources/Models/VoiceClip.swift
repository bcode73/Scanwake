import Foundation

/// A single custom voice-over clip used as an alarm sound (e.g. a recorded "Get up!").
/// Bundled clips ship inside the app (offline on day one); OTA clips are downloaded from
/// the remote catalog and cached on disk so they also work offline afterwards.
struct VoiceClip: Identifiable, Codable, Equatable, Hashable {
    let id: String                 // stable id, e.g. "drill_sergeant"
    var title: String              // "Drill Sergeant"
    var subtitle: String           // short preview of what it says
    var fileName: String           // "drill_sergeant.wav" (bundle + on-disk name)
    var remoteURL: URL?            // OTA download source; nil for bundled-only clips
    var sha256: String?           // optional integrity check for OTA downloads
    var bytes: Int?
    var durationSeconds: Double?   // used to decide notification-sound eligibility (<= 30s)
    var version: Int               // bump to force a re-download when a clip is replaced
    var bundled: Bool              // true = shipped in the app binary
    var userRecorded: Bool         // true = recorded in-app by the user

    /// Lenient decoding so a hand-authored catalog can omit optional fields.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id       = try c.decode(String.self, forKey: .id)
        title    = try c.decodeIfPresent(String.self, forKey: .title) ?? id
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle) ?? ""
        fileName = try c.decodeIfPresent(String.self, forKey: .fileName) ?? "\(id).wav"
        remoteURL = try c.decodeIfPresent(URL.self, forKey: .remoteURL)
        sha256   = try c.decodeIfPresent(String.self, forKey: .sha256)
        bytes    = try c.decodeIfPresent(Int.self, forKey: .bytes)
        durationSeconds = try c.decodeIfPresent(Double.self, forKey: .durationSeconds)
        version  = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        bundled  = try c.decodeIfPresent(Bool.self, forKey: .bundled) ?? false
        userRecorded = try c.decodeIfPresent(Bool.self, forKey: .userRecorded) ?? false
    }

    init(id: String, title: String, subtitle: String, fileName: String,
         remoteURL: URL? = nil, sha256: String? = nil, bytes: Int? = nil,
         durationSeconds: Double? = nil, version: Int = 1,
         bundled: Bool = false, userRecorded: Bool = false) {
        self.id = id; self.title = title; self.subtitle = subtitle; self.fileName = fileName
        self.remoteURL = remoteURL; self.sha256 = sha256; self.bytes = bytes
        self.durationSeconds = durationSeconds; self.version = version
        self.bundled = bundled; self.userRecorded = userRecorded
    }

    /// Notification sounds must be <= 30s (iOS). Unknown duration is treated as eligible.
    var notificationEligible: Bool { (durationSeconds ?? 0) <= 30 }
}

/// The catalog file format, used for both the bundled manifest and the OTA endpoint.
struct VoiceCatalog: Codable {
    var version: Int
    var clips: [VoiceClip]
}
