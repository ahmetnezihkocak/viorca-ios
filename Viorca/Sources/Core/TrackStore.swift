import Foundation
import AVFoundation

/// On-demand GitHub Releases track manager — Swift port of Android `TrackStore.java`.
/// Uses `.m4a` (AAC) assets for native iOS `AVAudioPlayer` compatibility alongside `_synced.json`.
final class TrackStore: ObservableObject {
    static let defaultBaseURL = "https://github.com/ahmetnezihkocak/viorca-tracks/releases/download/tracks-v1/"

    @Published var isDownloading = false
    @Published var downloadProgress: Double = 0
    @Published var statusMessage = ""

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

    func audioURL(for song: ScoreItem) -> URL {
        tracksDirectory.appendingPathComponent("\(Self.slugify(song.title)).m4a")
    }

    func syncURL(for song: ScoreItem) -> URL {
        tracksDirectory.appendingPathComponent("\(Self.slugify(song.title))_synced.json")
    }

    func isDownloaded(_ song: ScoreItem) -> Bool {
        let m4a = audioURL(for: song)
        let sync = syncURL(for: song)
        return fm.fileExists(atPath: m4a.path) && fm.fileExists(atPath: sync.path)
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

            DispatchQueue.main.async {
                self.downloadProgress = 0.35
                self.statusMessage = "Keman kaydı (.m4a) indiriliyor…"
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
                        self.statusMessage = "iOS uyumlu .m4a kaydı bulunamadı (HTTP \(audioStatus)). Android .ogg dosyaları iOS tarafından doğrudan çalınamaz."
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

    func playDownloaded(song: ScoreItem) -> Bool {
        let url = audioURL(for: song)
        guard fm.fileExists(atPath: url.path) else { return false }
        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.prepareToPlay()
            player?.play()
            return true
        } catch {
            return false
        }
    }

    func stopPlayback() {
        player?.stop()
    }
}
