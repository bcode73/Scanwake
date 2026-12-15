import Foundation
import CryptoKit
import Combine

// MARK: - Paths & config

enum VoicePaths {
    private static let fm = FileManager.default

    /// Persistent, offline cache for downloaded (OTA) clips.
    static var downloads: URL {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Voices", isDirectory: true)
    }

    /// Persistent store for in-app user recordings.
    static var userVoices: URL {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("UserVoices", isDirectory: true)
    }

    /// iOS plays notification sounds from the app bundle or here (Library/Sounds), <= 30s.
    static var sounds: URL {
        let base = fm.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Sounds", isDirectory: true)
    }

    static func ensureDirs() {
        try? fm.createDirectory(at: downloads, withIntermediateDirectories: true)
        try? fm.createDirectory(at: userVoices, withIntermediateDirectories: true)
        try? fm.createDirectory(at: sounds, withIntermediateDirectories: true)
    }
}

enum VoiceConfig {
    /// OTA catalog endpoint. Set `SWVoiceCatalogURL` in Info.plist to override per build,
    /// otherwise this default is used. Must be HTTPS.
    static var catalogURL: URL? {
        if let s = Bundle.main.object(forInfoDictionaryKey: "SWVoiceCatalogURL") as? String,
           !s.isEmpty, let u = URL(string: s) {
            return u
        }
        return URL(string: "https://cdn.roastalarm.app/voices/v1/catalog.json")
    }
}

enum VoiceError: LocalizedError {
    case badResponse, checksumMismatch, noRemote
    var errorDescription: String? {
        switch self {
        case .badResponse:      return "Voice server returned an error."
        case .checksumMismatch: return "Downloaded voice failed its integrity check."
        case .noRemote:         return "This voice has no download source."
        }
    }
}

// MARK: - Library

/// Owns the voice catalog: bundled clips (offline day one) + OTA clips that auto-download
/// when the app opens. Playback always falls back to the synthesised siren if a clip is
/// somehow unavailable, so an alarm can never fail silently.
@MainActor
final class VoiceLibrary: ObservableObject {

    static let shared = VoiceLibrary()

    struct Entry: Identifiable, Equatable {
        var clip: VoiceClip
        var downloaded: Bool
        var downloading: Bool = false
        var failed: Bool = false
        var id: String { clip.id }
        var availableOffline: Bool { clip.bundled || clip.userRecorded || downloaded }
    }

    @Published private(set) var entries: [Entry] = []
    @Published private(set) var isRefreshing = false
    @Published private(set) var lastRefresh: Date?
    @Published var lastError: String?

    private let persistedCatalogURL = VoicePaths.downloads.appendingPathComponent("catalog.json")
    private let userCatalogURL = VoicePaths.userVoices.appendingPathComponent("user_catalog.json")
    private let session = URLSession(configuration: .default)

    private init() {
        VoicePaths.ensureDirs()
        bootstrap()
    }

    // MARK: Lookup

    func clip(withID id: String) -> VoiceClip? { entries.first { $0.clip.id == id }?.clip }
    func entry(withID id: String) -> Entry? { entries.first { $0.clip.id == id } }
    var hasVoices: Bool { !entries.isEmpty }

    /// On-disk URL to play: user recording, then downloaded copy, then bundled copy.
    func resolvedURL(forClipID id: String?) -> URL? {
        guard let id, let clip = clip(withID: id) else { return nil }
        if clip.userRecorded {
            let u = VoicePaths.userVoices.appendingPathComponent(clip.fileName)
            return FileManager.default.fileExists(atPath: u.path) ? u : nil
        }
        let dl = VoicePaths.downloads.appendingPathComponent(clip.fileName)
        if FileManager.default.fileExists(atPath: dl.path) { return dl }
        return bundleURL(for: clip)
    }

    /// Name to hand `UNNotificationSound` (file must live in Library/Sounds and be <= 30s).
    func notificationSoundName(forClipID id: String?) -> String? {
        guard let id, let clip = clip(withID: id), clip.notificationEligible else { return nil }
        let url = VoicePaths.sounds.appendingPathComponent(clip.fileName)
        return FileManager.default.fileExists(atPath: url.path) ? clip.fileName : nil
    }

    // MARK: Bootstrap (offline, day one)

    private func bootstrap() {
        var merged: [String: VoiceClip] = [:]

        // Bundled clips win and are always available.
        for var c in loadBundledCatalog()?.clips ?? [] {
            c.bundled = true
            merged[c.id] = c
            installBundledSound(c)
        }
        // Previously-downloaded OTA catalog (so new clips appear before the next refresh).
        for c in loadPersistedCatalog()?.clips ?? [] where merged[c.id] == nil {
            merged[c.id] = c
        }
        // The user's own recordings.
        for var c in loadUserCatalog()?.clips ?? [] where merged[c.id] == nil {
            c.userRecorded = true
            merged[c.id] = c
        }
        rebuild(from: Array(merged.values))
    }

    private func rebuild(from clips: [VoiceClip]) {
        func rank(_ c: VoiceClip) -> Int { c.bundled ? 0 : (c.userRecorded ? 1 : 2) }
        let sorted = clips.sorted {
            (rank($0), $0.title.lowercased()) < (rank($1), $1.title.lowercased())
        }
        entries = sorted.map { Entry(clip: $0, downloaded: isDownloaded($0)) }
    }

    private func isDownloaded(_ c: VoiceClip) -> Bool {
        FileManager.default.fileExists(atPath: VoicePaths.downloads.appendingPathComponent(c.fileName).path)
    }

    private func bundleURL(for clip: VoiceClip) -> URL? {
        let base = (clip.fileName as NSString).deletingPathExtension
        let ext = (clip.fileName as NSString).pathExtension
        return Bundle.main.url(forResource: base, withExtension: ext)
    }

    // MARK: OTA refresh (auto-download on open)

    /// Fetch the remote catalog and download anything new or changed. Safe to call on every
    /// launch / foreground; silently no-ops when offline (installed clips keep working).
    func refreshFromOTA() async {
        guard !isRefreshing, let url = VoiceConfig.catalogURL else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        do {
            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalCacheData
            req.timeoutInterval = 20
            let (data, resp) = try await session.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw VoiceError.badResponse }

            let remote = try JSONDecoder().decode(VoiceCatalog.self, from: data)
            try? data.write(to: persistedCatalogURL, options: .atomic)
            merge(remote: remote)
            await downloadOutstanding(remote: remote)

            lastRefresh = Date()
            lastError = nil
        } catch {
            // Offline or server down: keep whatever is already installed.
            lastError = (error as? URLError)?.code == .notConnectedToInternet ? nil : error.localizedDescription
        }
    }

    private func merge(remote: VoiceCatalog) {
        var map: [String: VoiceClip] = [:]
        // Bundled and user recordings always survive an OTA refresh.
        for e in entries where e.clip.bundled || e.clip.userRecorded { map[e.clip.id] = e.clip }
        for var c in remote.clips where map[c.id] == nil {
            c.bundled = false
            map[c.id] = c
        }
        rebuild(from: Array(map.values))
    }

    /// Download clips that are missing, or whose catalog version increased (replaced file).
    private func downloadOutstanding(remote: VoiceCatalog) async {
        for c in remote.clips {
            guard !(clip(withID: c.id)?.bundled ?? false) else { continue }
            let needs = !isDownloaded(c) || (clip(withID: c.id)?.version ?? 0) < c.version
            if needs { await download(clipID: c.id) }
        }
    }

    // MARK: Download one clip

    func download(clipID: String) async {
        guard let idx = entries.firstIndex(where: { $0.id == clipID }) else { return }
        let clip = entries[idx].clip
        guard let remote = clip.remoteURL else { entries[idx].failed = true; return }

        entries[idx].downloading = true
        entries[idx].failed = false
        defer { if let i = entries.firstIndex(where: { $0.id == clipID }) { entries[i].downloading = false } }

        do {
            var req = URLRequest(url: remote)
            req.timeoutInterval = 60
            let (tmp, resp) = try await session.download(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw VoiceError.badResponse }

            let data = try Data(contentsOf: tmp)
            if let sha = clip.sha256, sha.lowercased() != Self.sha256Hex(data) {
                throw VoiceError.checksumMismatch
            }

            let dest = VoicePaths.downloads.appendingPathComponent(clip.fileName)
            try? FileManager.default.removeItem(at: dest)
            try data.write(to: dest, options: .atomic)
            if clip.notificationEligible { writeSound(data: data, fileName: clip.fileName) }

            if let i = entries.firstIndex(where: { $0.id == clipID }) {
                entries[i].downloaded = true
                entries[i].failed = false
            }
        } catch {
            if let i = entries.firstIndex(where: { $0.id == clipID }) { entries[i].failed = true }
            lastError = error.localizedDescription
        }
    }

    // MARK: User recordings

    /// Imports a finished recording (a local file) as a selectable, offline voice clip.
    @discardableResult
    func addUserRecording(title: String, sourceURL: URL, durationSeconds: Double) -> VoiceClip? {
        let id = "user_\(UUID().uuidString.prefix(8))"
        let ext = sourceURL.pathExtension.isEmpty ? "caf" : sourceURL.pathExtension
        let fileName = "\(id).\(ext)"
        let dest = VoicePaths.userVoices.appendingPathComponent(fileName)
        do {
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.copyItem(at: sourceURL, to: dest)
        } catch {
            lastError = "Couldn't save the recording."
            return nil
        }

        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let clip = VoiceClip(
            id: id,
            title: clean.isEmpty ? "My Voice" : clean,
            subtitle: "Your recording",
            fileName: fileName,
            durationSeconds: durationSeconds,
            userRecorded: true
        )
        if clip.notificationEligible, let data = try? Data(contentsOf: dest) {
            writeSound(data: data, fileName: fileName)
        }

        var clips = entries.map(\.clip)
        clips.append(clip)
        rebuild(from: clips)
        persistUserCatalog()
        return clip
    }

    func renameUserRecording(id: String, title: String) {
        guard let i = entries.firstIndex(where: { $0.id == id && $0.clip.userRecorded }) else { return }
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        entries[i].clip.title = clean.isEmpty ? "My Voice" : clean
        persistUserCatalog()
    }

    func deleteUserRecording(id: String) {
        guard let clip = clip(withID: id), clip.userRecorded else { return }
        try? FileManager.default.removeItem(at: VoicePaths.userVoices.appendingPathComponent(clip.fileName))
        try? FileManager.default.removeItem(at: VoicePaths.sounds.appendingPathComponent(clip.fileName))
        entries.removeAll { $0.id == id }
        persistUserCatalog()
    }

    private func persistUserCatalog() {
        let userClips = entries.map(\.clip).filter(\.userRecorded)
        let catalog = VoiceCatalog(version: 1, clips: userClips)
        if let data = try? JSONEncoder().encode(catalog) {
            try? data.write(to: userCatalogURL, options: .atomic)
        }
    }

    private func loadUserCatalog() -> VoiceCatalog? {
        guard let data = try? Data(contentsOf: userCatalogURL) else { return nil }
        return try? JSONDecoder().decode(VoiceCatalog.self, from: data)
    }

    // MARK: Disk helpers

    private func installBundledSound(_ clip: VoiceClip) {
        guard clip.notificationEligible else { return }
        let dest = VoicePaths.sounds.appendingPathComponent(clip.fileName)
        guard !FileManager.default.fileExists(atPath: dest.path), let src = bundleURL(for: clip) else { return }
        try? FileManager.default.copyItem(at: src, to: dest)
    }

    private func writeSound(data: Data, fileName: String) {
        let dest = VoicePaths.sounds.appendingPathComponent(fileName)
        try? FileManager.default.removeItem(at: dest)
        try? data.write(to: dest, options: .atomic)
    }

    private func loadBundledCatalog() -> VoiceCatalog? {
        guard let url = Bundle.main.url(forResource: "bundled_catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(VoiceCatalog.self, from: data)
    }

    private func loadPersistedCatalog() -> VoiceCatalog? {
        guard let data = try? Data(contentsOf: persistedCatalogURL) else { return nil }
        return try? JSONDecoder().decode(VoiceCatalog.self, from: data)
    }

    static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
