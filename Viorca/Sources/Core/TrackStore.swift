import Foundation
import AVFoundation

/// On-demand GitHub Releases + bundled `.m4a` real-violin track manager.
/// Mirrors Android `TrackStore.java` byte-for-byte on `slugify` and `_synced.json` parsing.
final class TrackStore: ObservableObject {
    static let defaultBaseURL = "https://github.com/ahmetnezihkocak/viorca-tracks/releases/download/tracks-v1/"

    @Published var isDownloading = false
    @Published var downloadProgress: Double = 0
    @Published var statusMessage = ""
    @Published private(set) var isPlayingAudio = false

    private var player: AVAudioPlayer?
    private let fm = FileManager.default

    static func slugify(_ title: String) -> String {
        var pre = ""
        pre.reserveCapacity(title.count)
        for ch in title {
            switch ch {
            case "ı", "İ": pre.append("i")
            case "ğ", "Ğ": pre.append("g")
            case "ü", "Ü": pre.append("u")
            case "ş", "Ş": pre.append("s")
            case "ö", "Ö": pre.append("o")
            case "ç", "Ç": pre.append("c")
            default: pre.append(ch)
            }
        }
        let norm = pre.decomposedStringWithCompatibilityMapping
        var out = ""
        var pendingUnderscore = false
        for scalar in norm.unicodeScalars {
            guard scalar.value < 128 else { continue }
            let v = scalar.value
            if (v >= 97 && v <= 122) || (v >= 48 && v <= 57) {
                if pendingUnderscore && !out.isEmpty { out.append("_") }
                out.append(Character(scalar))
                pendingUnderscore = false
            } else if v >= 65 && v <= 90 {
                if pendingUnderscore && !out.isEmpty { out.append("_") }
                out.append(Character(UnicodeScalar(v + 32)!))
                pendingUnderscore = false
            } else {
                pendingUnderscore = true
            }
        }
        return out.isEmpty ? "score" : out
    }

    var tracksDirectory: URL {
        let docs = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("tracks", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    func bundledAudioURL(for song: ScoreItem) -> URL? {
        let stem = song.bundledAudioStem
        guard !stem.isEmpty else { return nil }
        return Bundle.main.url(forResource: stem, withExtension: "m4a", subdirectory: "tracks")
            ?? Bundle.main.url(forResource: stem, withExtension: "m4a", subdirectory: "Resources/tracks")
            ?? Bundle.main.url(forResource: stem, withExtension: "m4a")
    }

    func audioURL(for song: ScoreItem) -> URL {
        tracksDirectory.appendingPathComponent("\(Self.slugify(song.title)).m4a")
    }

    func syncURL(for song: ScoreItem) -> URL {
        tracksDirectory.appendingPathComponent("\(Self.slugify(song.title))_synced.json")
    }

    func isDownloaded(_ song: ScoreItem) -> Bool {
        if song.hasBundledAudio { return false }
        let m4a = audioURL(for: song)
        let sync = syncURL(for: song)
        return fm.fileExists(atPath: m4a.path) && fm.fileExists(atPath: sync.path)
    }

    func localAudioURL(for song: ScoreItem) -> URL? {
        let prefix = "local_\(Self.slugify(song.title))."
        guard let items = try? fm.contentsOfDirectory(at: tracksDirectory, includingPropertiesForKeys: nil) else {
            return nil
        }
        return items.first { $0.lastPathComponent.hasPrefix(prefix) }
    }

    func hasLocalAudio(_ song: ScoreItem) -> Bool {
        localAudioURL(for: song) != nil
    }

    func importLocalAudio(from sourceURL: URL, for song: ScoreItem) -> Result<URL, Error> {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessed { sourceURL.stopAccessingSecurityScopedResource() } }
        let ext = sourceURL.pathExtension.isEmpty ? "m4a" : sourceURL.pathExtension.lowercased()
        let dest = tracksDirectory.appendingPathComponent("local_\(Self.slugify(song.title)).\(ext)")
        do {
            removeLocalAudio(for: song)
            try fm.copyItem(at: sourceURL, to: dest)
            DispatchQueue.main.async { self.objectWillChange.send() }
            return .success(dest)
        } catch {
            return .failure(error)
        }
    }

    func removeLocalAudio(for song: ScoreItem) {
        let prefix = "local_\(Self.slugify(song.title))."
        guard let items = try? fm.contentsOfDirectory(at: tracksDirectory, includingPropertiesForKeys: nil) else { return }
        for u in items where u.lastPathComponent.hasPrefix(prefix) {
            try? fm.removeItem(at: u)
        }
        DispatchQueue.main.async { self.objectWillChange.send() }
    }

    func hasRealViolin(_ song: ScoreItem) -> Bool {
        if bundledAudioURL(for: song) != nil { return true }
        return isDownloaded(song)
    }

    func loadNoteTimes(for song: ScoreItem) -> [Double]? {
        if bundledAudioURL(for: song) != nil, let nt = song.noteTimes, nt.count == song.notes.count + 1 {
            return nt
        }
        guard isDownloaded(song),
              let data = try? Data(contentsOf: syncURL(for: song)),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let raw = obj["noteTimes"] as? [Any],
              raw.count == song.notes.count + 1 else {
            return nil
        }
        var times: [Double] = []
        times.reserveCapacity(raw.count)
        var prev = -1.0
        for item in raw {
            let v: Double
            if let n = item as? NSNumber { v = n.doubleValue }
            else if let s = item as? String, let d = Double(s) { v = d }
            else { return nil }
            if v.isNaN || v.isInfinite || v < 0 || v < prev { return nil }
            times.append(v)
            prev = v
        }
        return (times.last ?? 0) > 0 ? times : nil
    }

    func downloadedCount(in songs: [ScoreItem]) -> Int {
        songs.reduce(0) { $0 + (isDownloaded($1) ? 1 : 0) }
    }

    var totalDownloadedBytes: Int64 {
        guard let items = try? fm.contentsOfDirectory(at: tracksDirectory, includingPropertiesForKeys: [.fileSizeKey]) else {
            return 0
        }
        var total: Int64 = 0
        for u in items {
            if let size = (try? u.resourceValues(forKeys: [.fileSizeKey]))?.fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    var totalDownloadedMBString: String {
        String(format: "%.1f MB", Double(totalDownloadedBytes) / (1024.0 * 1024.0))
    }

    func delete(_ song: ScoreItem) {
        try? fm.removeItem(at: audioURL(for: song))
        try? fm.removeItem(at: syncURL(for: song))
        objectWillChange.send()
    }

    func deleteAll() {
        guard let items = try? fm.contentsOfDirectory(at: tracksDirectory, includingPropertiesForKeys: nil) else { return }
        for u in items {
            try? fm.removeItem(at: u)
        }
        objectWillChange.send()
    }

    func download(song: ScoreItem, completion: @escaping (Bool, String) -> Void) {
        let slug = Self.slugify(song.title)
        guard let syncRemote = URL(string: Self.defaultBaseURL + "\(slug)_synced.json"),
              let audioRemote = URL(string: Self.defaultBaseURL + "\(slug).m4a") else {
            completion(false, "Geçersiz indirme adresi")
            return
        }

        isDownloading = true
        downloadProgress = 0.1
        statusMessage = "Zamanlama verisi indiriliyor…"

        URLSession.shared.dataTask(with: syncRemote) { [weak self] syncData, syncResp, syncErr in
            guard let self else { return }
            let syncStatus = (syncResp as? HTTPURLResponse)?.statusCode ?? 0
            if let syncErr = syncErr {
                DispatchQueue.main.async {
                    self.isDownloading = false
                    self.statusMessage = syncErr.localizedDescription
                    completion(false, syncErr.localizedDescription)
                }
                return
            }
            guard syncStatus == 200, let syncData, syncData.count > 10 else {
                DispatchQueue.main.async {
                    self.isDownloading = false
                    self.statusMessage = "Bu eser için kayıt henüz GitHub'da yok (HTTP \(syncStatus))."
                    completion(false, self.statusMessage)
                }
                return
            }
            guard let syncObj = (try? JSONSerialization.jsonObject(with: syncData)) as? [String: Any],
                  let noteTimes = syncObj["noteTimes"] as? [Any],
                  noteTimes.count == song.notes.count + 1 else {
                DispatchQueue.main.async {
                    self.isDownloading = false
                    self.statusMessage = "Zamanlama verisi geçersiz veya eserle uyumsuz."
                    completion(false, self.statusMessage)
                }
                return
            }

            DispatchQueue.main.async {
                self.downloadProgress = 0.35
                self.statusMessage = "Gerçek keman kaydı (.m4a) indiriliyor…"
            }

            URLSession.shared.dataTask(with: audioRemote) { audioData, audioResp, audioErr in
                let audioStatus = (audioResp as? HTTPURLResponse)?.statusCode ?? 0
                DispatchQueue.main.async {
                    self.isDownloading = false
                    if let audioErr = audioErr {
                        self.statusMessage = audioErr.localizedDescription
                        completion(false, audioErr.localizedDescription)
                        return
                    }
                    guard audioStatus == 200, let audioData, audioData.count > 1024 else {
                        self.statusMessage = "iOS uyumlu .m4a kaydı bulunamadı (HTTP \(audioStatus))."
                        completion(false, self.statusMessage)
                        return
                    }
                    do {
                        try syncData.write(to: self.syncURL(for: song), options: .atomic)
                        try audioData.write(to: self.audioURL(for: song), options: .atomic)
                        self.downloadProgress = 1.0
                        self.statusMessage = "İndirildi"
                        self.objectWillChange.send()
                        completion(true, "Gerçek keman kaydı indirildi.")
                    } catch {
                        self.statusMessage = "Kaydedilemedi: \(error.localizedDescription)"
                        completion(false, self.statusMessage)
                    }
                }
            }.resume()
        }.resume()
    }

    func playAudio(for song: ScoreItem, startSec: Double = 0, rate: Float = 1.0, preferLocal: Bool = true) -> Bool {
        let url: URL?
        if preferLocal, let local = localAudioURL(for: song) {
            url = local
        } else {
            url = bundledAudioURL(for: song) ?? (isDownloaded(song) ? audioURL(for: song) : nil)
        }
        guard let url else { return false }
        do {
            ViorcaAudioSession.configureForPlayback()
            let p = try AVAudioPlayer(contentsOf: url)
            p.enableRate = true
            p.rate = max(0.5, min(2.0, rate))
            p.prepareToPlay()
            p.currentTime = max(0, min(p.duration, startSec))
            p.play()
            player = p
            isPlayingAudio = true
            return true
        } catch {
            isPlayingAudio = false
            return false
        }
    }

    func setRate(_ rate: Float) {
        player?.rate = max(0.5, min(2.0, rate))
    }

    func seek(to seconds: Double) {
        if let p = player {
            p.currentTime = max(0, min(p.duration, seconds))
        }
    }

    func durationSeconds() -> Double {
        player?.duration ?? 0
    }

    func currentTimeSeconds() -> Double {
        guard let p = player else { return 0 }
        if !p.isPlaying && isPlayingAudio && p.currentTime >= max(0, p.duration - 0.15) {
            return p.duration
        }
        return p.currentTime
    }

    func isAudioFinished() -> Bool {
        guard let p = player else { return false }
        return !p.isPlaying && p.duration > 0 && p.currentTime >= max(0, p.duration - 0.2)
    }

    func pausePlayback() {
        player?.pause()
        isPlayingAudio = false
    }

    func stopPlayback() {
        player?.stop()
        player = nil
        isPlayingAudio = false
    }
}
