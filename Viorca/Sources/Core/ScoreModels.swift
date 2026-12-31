import Foundation

struct ScoreNote: Identifiable, Hashable {
    let id: Int
    let start: Double
    let beats: Double
    let midi: Int
    let step: Int
    let name: String
    let hand: String
    let position: String
    let stringName: String
    let finger: String
    let lyric: String
    let mark: String
    let grace: Int

    var isRest: Bool { midi <= 0 }

    init(
        id: Int,
        start: Double,
        beats: Double,
        midi: Int,
        step: Int,
        name: String,
        rawHand: String,
        lyric: String,
        mark: String,
        grace: Int = 0
    ) {
        self.id = id
        self.start = start
        self.beats = beats
        self.midi = midi
        self.step = step
        self.name = name

        // Match Android Score.Note parsing: "SOL  ·  1 Geri" -> hand="SOL  ·  1", position="Geri"
        let dotRange = rawHand.range(of: "·")
        let searchStart = dotRange.map {
            rawHand.index($0.upperBound, offsetBy: min(3, rawHand.distance(from: $0.upperBound, to: rawHand.endIndex)))
        } ?? rawHand.startIndex
        if let splitIdx = rawHand[searchStart...].firstIndex(of: " ") {
            self.hand = String(rawHand[..<splitIdx])
            self.position = String(rawHand[rawHand.index(after: splitIdx)...])
        } else {
            self.hand = rawHand
            self.position = ""
        }

        if let sep = self.hand.firstIndex(of: "·") {
            self.stringName = self.hand[..<sep].trimmingCharacters(in: .whitespaces)
            self.finger = self.hand[self.hand.index(after: sep)...].trimmingCharacters(in: .whitespaces)
        } else {
            self.stringName = ""
            self.finger = ""
        }

        self.lyric = lyric
        self.mark = mark
        self.grace = grace
    }
}

struct ScoreItem: Identifiable, Hashable {
    var id: String { title }
    let title: String
    let notes: [ScoreNote]
    let tempo: Int
    let tip: String
    let group: String
    let audioAsset: String
    let noteTimes: [Double]?
    let length: Double
    let slideDir: [Int]
    let bowMarks: [Character?]

    var isLesson: Bool {
        group.hasPrefix("1.") || group.hasPrefix("2.") || group.hasPrefix("3.")
            || group.hasPrefix("4.") || group.hasPrefix("5.") || group.hasPrefix("6")
    }

    var hasBundledAudio: Bool { !audioAsset.isEmpty }

    var bundledAudioStem: String {
        guard !audioAsset.isEmpty else { return "" }
        let file = (audioAsset as NSString).lastPathComponent
        return (file as NSString).deletingPathExtension
    }

    init(
        title: String,
        notes: [ScoreNote],
        tempo: Int = 60,
        tip: String = "",
        group: String = "",
        audioAsset: String = "",
        noteTimes: [Double]? = nil
    ) {
        self.title = title
        self.notes = notes
        self.tempo = max(30, tempo)
        self.tip = tip
        self.group = group
        self.audioAsset = audioAsset
        self.noteTimes = (noteTimes?.count == notes.count + 1) ? noteTimes : nil
        if let last = notes.last {
            self.length = last.start + last.beats
        } else {
            self.length = 0
        }

        // Exact slide/slur detection from Android Score.java#L50-L74
        var slides = [Int](repeating: 0, count: notes.count)
        let isDrill = title.contains("alıştırması") || title.contains("0–4 parmak")
            || title.contains("Noktalı") || group.hasPrefix("1.")
            || group.hasPrefix("2.") || group.hasPrefix("3.")
            || group.hasPrefix("4.") || group.hasPrefix("5.")
        if !isDrill && notes.count > 1 {
            for i in 1..<notes.count {
                let prev = notes[i - 1], cur = notes[i]
                if prev.midi <= 0 || cur.midi <= 0 || prev.midi == cur.midi { continue }
                if cur.grace != 0 { continue }
                if cur.stringName.isEmpty || cur.stringName != prev.stringName { continue }
                let diff = cur.midi - prev.midi
                if abs(diff) > 3 { continue }
                if cur.finger == "0" {
                    if prev.finger == "1" {
                        slides[i] = -1
                    }
                    continue
                }
                let longOrVib = cur.beats >= 1.5 || cur.mark == "Titret"
                if !longOrVib && cur.beats < 1.0 { continue }
                if i >= 2 && slides[i - 1] != 0 && !longOrVib { continue }
                slides[i] = diff > 0 ? 1 : -1
            }
        }
        self.slideDir = slides

        // Bow marks matching Android SheetView.syncMetrics()
        var bows = [Character?](repeating: nil, count: notes.count)
        var downBow = true
        for i in 0..<notes.count {
            if notes[i].midi == 0 {
                bows[i] = nil
                downBow = true
            } else if i > 0 && slides[i] != 0 {
                bows[i] = nil
            } else {
                bows[i] = downBow ? "Π" : "V"
                downBow.toggle()
            }
        }
        self.bowMarks = bows
    }

    func slideDirection(_ i: Int) -> Int {
        (i >= 0 && i < slideDir.count) ? slideDir[i] : 0
    }

    func bowMark(_ i: Int) -> Character? {
        (i >= 0 && i < bowMarks.count) ? bowMarks[i] : nil
    }

    func noteIndex(at beat: Double) -> Int {
        guard !notes.isEmpty else { return 0 }
        var lo = 0
        var hi = notes.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if notes[mid].start <= beat {
                lo = mid + 1
            } else {
                hi = mid
            }
        }
        return max(0, min(notes.count - 1, lo - 1))
    }

    // Exact binary-search interpolation from Score.java#L78-L108
    func beatAtSeconds(_ sec: Double, times: [Double]?) -> Double {
        guard let times, times.count == notes.count + 1, !notes.isEmpty else { return 0 }
        if sec <= times[0] { return 0 }
        let last = notes.count
        if sec >= times[last] { return length }
        var lo = 0
        var hi = last
        while lo + 1 < hi {
            let m = (lo + hi) / 2
            if times[m] <= sec { lo = m } else { hi = m }
        }
        let span = max(1e-4, times[lo + 1] - times[lo])
        let frac = max(0.0, min(1.0, (sec - times[lo]) / span))
        return notes[lo].start + frac * notes[lo].beats
    }

    func secondsAtBeat(_ beat: Double, times: [Double]?) -> Double {
        guard let times, times.count == notes.count + 1, !notes.isEmpty else { return 0 }
        if beat <= 0 { return times[0] }
        if beat >= length { return times[notes.count] }
        let i = max(0, min(notes.count - 1, noteIndex(at: beat)))
        let frac = max(0.0, min(1.0, (beat - notes[i].start) / max(1e-4, notes[i].beats)))
        return times[i] + frac * (times[i + 1] - times[i])
    }

    /// Exact port of Android Score.rowStarts(maxCols) — avoids splitting a slide pair across rows.
    func rowStarts(maxCols: Int) -> [Int] {
        let n = notes.count
        let cap = max(2, maxCols)
        var starts: [Int] = []
        var pos = 0
        while pos < n {
            starts.append(pos)
            var end = min(n, pos + cap)
            if end < n && slideDirection(end) != 0 {
                var cut = end - 1
                while cut > pos && slideDirection(cut) != 0 { cut -= 1 }
                if cut > pos { end = cut }
            }
            pos = end
        }
        starts.append(n)
        return starts
    }

    static func rowOf(rows: [Int], idx: Int) -> Int {
        let lastRow = max(0, rows.count - 2)
        if idx <= 0 { return 0 }
        var lo = 0
        var hi = lastRow
        while lo < hi {
            let m = (lo + hi + 1) >> 1
            if rows[m] <= idx { lo = m } else { hi = m - 1 }
        }
        return lo
    }

    static func formatBeats(_ beats: Double) -> String {
        let r100 = Int((beats * 100.0).rounded())
        if r100 % 100 == 0 { return "\(r100 / 100)" }
        if r100 % 10 == 0 { return "\(r100 / 100),\((r100 / 10) % 10)" }
        return String(format: "%d,%02d", r100 / 100, r100 % 100)
    }
}

enum ScoreLibrary {
    static func loadBundled() -> [ScoreItem] {
        let url = Bundle.main.url(forResource: "eserler", withExtension: "json")
            ?? Bundle.main.url(forResource: "eserler", withExtension: "json", subdirectory: "Resources")
        guard let url,
              let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [[Any]] else {
            return []
        }
        var items: [ScoreItem] = []
        items.reserveCapacity(root.count)

        for song in root {
            guard song.count >= 2,
                  let title = song[0] as? String,
                  let rawEvents = song[1] as? [[Any]] else { continue }

            var notes: [ScoreNote] = []
            notes.reserveCapacity(rawEvents.count)
            var start = 0.0

            for (idx, e) in rawEvents.enumerated() {
                guard e.count >= 7 else { continue }
                let beats = asDouble(e[0])
                let midi = asInt(e[1])
                let step = asInt(e[2])
                let name = (e[3] as? String) ?? ""
                let hand = (e[4] as? String) ?? ""
                let lyric = (e[5] as? String) ?? ""
                let mark = (e[6] as? String) ?? ""
                let grace = e.count >= 8 ? asInt(e[7]) : 0

                notes.append(ScoreNote(
                    id: idx,
                    start: start,
                    beats: max(0.05, beats),
                    midi: midi,
                    step: step,
                    name: name,
                    rawHand: hand,
                    lyric: lyric,
                    mark: mark,
                    grace: grace
                ))
                start += max(0.05, beats)
            }

            let tempo = song.count >= 3 ? asInt(song[2], defaultValue: 60) : 60
            let tip = song.count >= 4 ? ((song[3] as? String) ?? "") : ""
            let group = song.count >= 5 ? ((song[4] as? String) ?? "") : ""
            let audioAsset = song.count >= 6 ? ((song[5] as? String) ?? "") : ""
            var noteTimes: [Double]?
            if song.count >= 7, let arr = song[6] as? [Any], arr.count == notes.count + 1 {
                noteTimes = arr.map { asDouble($0) }
            }

            items.append(ScoreItem(
                title: title,
                notes: notes,
                tempo: tempo,
                tip: tip,
                group: group,
                audioAsset: audioAsset,
                noteTimes: noteTimes
            ))
        }
        return items
    }

    private static func asDouble(_ value: Any) -> Double {
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String, let d = Double(s) { return d }
        return 0
    }

    private static func asInt(_ value: Any, defaultValue: Int = 0) -> Int {
        if let n = value as? NSNumber { return n.intValue }
        if let s = value as? String, let i = Int(s) { return i }
        return defaultValue
    }
}
