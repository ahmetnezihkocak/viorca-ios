import AVFoundation
import Foundation

/// Warm wooden-hall reverb — exact port of Android `SongPlayer.RoomReverb` (24 kHz mono).
final class RoomReverb {
    private static let erLen = 960
    private static let combLens = [907, 1091, 1301, 1559]
    private static let allpassLens = [191, 277]

    private var erBuf = [Float](repeating: 0, count: RoomReverb.erLen)
    private var erIdx = 0
    private var hpPrevX: Float = 0
    private var hpPrevY: Float = 0
    private var cBuf: [[Float]]
    private var cIdx: [Int]
    private var cLp: [Float]
    private var aBuf: [[Float]]
    private var aIdx: [Int]
    private let wet: Float

    init(wet: Float) {
        self.wet = wet
        self.cBuf = Self.combLens.map { [Float](repeating: 0, count: $0) }
        self.cIdx = [Int](repeating: 0, count: Self.combLens.count)
        self.cLp = [Float](repeating: 0, count: Self.combLens.count)
        self.aBuf = Self.allpassLens.map { [Float](repeating: 0, count: $0) }
        self.aIdx = [Int](repeating: 0, count: Self.allpassLens.count)
    }

    func reset() {
        for i in 0..<erBuf.count { erBuf[i] = 0 }
        erIdx = 0
        hpPrevX = 0
        hpPrevY = 0
        for i in 0..<cBuf.count {
            for j in 0..<cBuf[i].count { cBuf[i][j] = 0 }
            cIdx[i] = 0
            cLp[i] = 0
        }
        for i in 0..<aBuf.count {
            for j in 0..<aBuf[i].count { aBuf[i][j] = 0 }
            aIdx[i] = 0
        }
    }

    @inline(__always)
    func processSample(_ x: Float) -> Float {
        let dry: Float = 1.0 - wet * 0.35
        let hp = x - hpPrevX + 0.88 * hpPrevY
        hpPrevX = x
        hpPrevY = hp
        let rvIn = hp * 0.94
        erBuf[erIdx] = rvIn
        let er = erBuf[(erIdx + Self.erLen - 336) % Self.erLen] * 0.18
            + erBuf[(erIdx + Self.erLen - 552) % Self.erLen] * 0.13
            + erBuf[(erIdx + Self.erLen - 840) % Self.erLen] * 0.09
        erIdx = (erIdx + 1) % Self.erLen

        var acc = er
        for i in 0..<cBuf.count {
            let idx = cIdx[i]
            let y = cBuf[i][idx]
            cLp[i] = y * 0.46 + cLp[i] * 0.54
            cBuf[i][idx] = rvIn * 0.24 + cLp[i] * 0.72
            cIdx[i] = (idx + 1) % cBuf[i].count
            acc += (i & 1) == 0 ? y : -y
        }
        for i in 0..<aBuf.count {
            let idx = aIdx[i]
            let bv = aBuf[i][idx]
            let y = -0.5 * acc + bv
            aBuf[i][idx] = acc + 0.5 * bv
            aIdx[i] = (idx + 1) % aBuf[i].count
            acc = y
        }
        let out = x * dry + acc * wet
        return max(-1.0, min(1.0, out))
    }

    func process(_ samples: inout [Float]) {
        for i in 0..<samples.count {
            samples[i] = processSample(samples[i])
        }
    }
}

enum PianoAccompanimentMode: Int, CaseIterable {
    case off = 0
    case accompaniment = 1
    case withMelody = 2
}

/// Real-sample polyphonic upright piano accompaniment engine — exact Swift port of Android `Piano.java`.
/// Renders 24 kHz mono PCM (9 CC0 VSCO-2-CE samples `p_36..p_84`) with `RoomReverb(wet: 0.26)`.
final class PianoEngine: ObservableObject {
    static let sampleRate: Double = 24_000
    private static let sampleMidis = [36, 43, 48, 55, 60, 67, 72, 79, 84]
    private static let releaseFrames = Int(sampleRate) * 95 / 1000
    private static let attackFrames = 48

    private struct Event {
        let start: Int
        let end: Int
        let stop: Int
        let sampleIdx: Int
        let ratio: Double
        let gain: Double
    }

    private struct HarmonyInfo {
        let tonicPc: Int
        let isMakam: Bool
        let isMinor: Bool
        let beatsPerBar: Double
        let meterTag: String
    }

    private let lock = NSLock()
    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private var samples: [[Float]] = []
    private var isSetup = false

    private var events: [Event] = []
    private var frameCursor: Int = 0
    private var totalFrames: Int = 1
    private var framesPerBeat: Double = 24_000
    private var activePlaying = false
    private let reverb = RoomReverb(wet: 0.26)

    private var activeSong: ScoreItem?
    private var activeBpm: Double = 60
    private var activeIncludeMelody = false
    private var activeReference: Double = 440

    @Published private(set) var isPlaying = false

    private func loadBankIfNeeded() -> Bool {
        if samples.count == Self.sampleMidis.count { return true }
        var loaded: [[Float]] = []
        loaded.reserveCapacity(Self.sampleMidis.count)
        for m in Self.sampleMidis {
            let name = "p_\(m)"
            guard let url = Bundle.main.url(forResource: name, withExtension: "pcm", subdirectory: "piano")
                ?? Bundle.main.url(forResource: name, withExtension: "pcm", subdirectory: "Resources/piano")
                ?? Bundle.main.url(forResource: name, withExtension: "pcm"),
                  let data = try? Data(contentsOf: url) else {
                return false
            }
            let count = data.count / 2
            var floats = [Float](repeating: 0, count: count)
            data.withUnsafeBytes { rawBuf in
                let ptr = rawBuf.bindMemory(to: Int16.self)
                for i in 0..<count {
                    floats[i] = Float(Int16(littleEndian: ptr[i])) / 32_768.0
                }
            }
            loaded.append(floats)
        }
        samples = loaded
        return true
    }

    private func setupEngineIfNeeded() -> Bool {
        guard loadBankIfNeeded() else { return false }
        if isSetup { return true }
        let format = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 1)!
        let node = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let count = Int(frameCount)
            self.renderBlock(count: count, abl: abl)
            return noErr
        }
        sourceNode = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        ViorcaAudioSession.configureForPlayback()
        do {
            try engine.start()
            isSetup = true
            return true
        } catch {
            isSetup = false
            return false
        }
    }

    private func renderBlock(count: Int, abl: UnsafeMutableAudioBufferListPointer) {
        lock.lock()
        guard activePlaying, !samples.isEmpty else {
            lock.unlock()
            for buf in abl {
                if let ptr = buf.mData?.assumingMemoryBound(to: Float.self) {
                    for i in 0..<count { ptr[i] = 0 }
                }
            }
            return
        }

        let startFrame = frameCursor
        let endFrame = startFrame + count
        let curTotal = totalFrames
        let evs = events
        let bank = samples

        var mix = [Double](repeating: 0, count: count)
        for e in evs {
            if e.start >= endFrame { break }
            if e.stop <= startFrame { continue }
            let src = bank[e.sampleIdx]
            let srcLast = src.count - 1
            guard srcLast >= 1 else { continue }
            let f0 = max(startFrame, e.start)
            let f1 = min(endFrame, e.stop)
            let relStart = e.end
            let ratio = e.ratio
            let gain = e.gain
            for f in f0..<f1 {
                let rel = f - e.start
                let pos = Double(rel) * ratio
                if pos >= Double(srcLast) { break }
                var env = 1.0
                if rel < Self.attackFrames {
                    env *= 0.5 * (1.0 - cos(Double.pi * Double(rel) / Double(Self.attackFrames)))
                }
                if f >= relStart {
                    let u = Double(f - relStart) / Double(Self.releaseFrames)
                    if u >= 1.0 { break }
                    env *= 0.5 * (1.0 + cos(Double.pi * u))
                }
                mix[f - startFrame] += Self.cubic(src, pos: pos) * gain * env
            }
        }

        var outSamples = [Float](repeating: 0, count: count)
        for i in 0..<count {
            var v = mix[i]
            if v > 0.793 {
                v = 0.793 + 0.207 * tanh((v - 0.793) / 0.427)
            } else if v < -0.793 {
                v = -0.793 - 0.207 * tanh((-v - 0.793) / 0.427)
            }
            var s = reverb.processSample(Float(v))
            if startFrame == 0 && i < 240 {
                s *= Float(i) / 240.0
            }
            outSamples[i] = s
        }

        frameCursor = min(curTotal, startFrame + count)
        if startFrame + count >= curTotal {
            activePlaying = false
            DispatchQueue.main.async { self.isPlaying = false }
        }
        lock.unlock()

        for buf in abl {
            if let ptr = buf.mData?.assumingMemoryBound(to: Float.self) {
                for i in 0..<count { ptr[i] = outSamples[i] }
            }
        }
    }

    @discardableResult
    func start(song: ScoreItem, bpm: Double, startBeat: Double, includeMelody: Bool, reference: Double = 440.0) -> Bool {
        ViorcaAudioSession.configureForPlayback()
        guard setupEngineIfNeeded() else { return false }
        if !engine.isRunning {
            try? engine.start()
        }
        let clampedBpm = max(25, min(200, bpm))
        let seq = buildSequence(score: song, bpm: clampedBpm, reference: reference, includeMelody: includeMelody)
        let startFrame = max(0, min(seq.totalFrames, Int((startBeat * seq.framesPerBeat).rounded())))

        lock.lock()
        activeSong = song
        activeBpm = clampedBpm
        activeIncludeMelody = includeMelody
        activeReference = reference
        events = seq.events
        framesPerBeat = seq.framesPerBeat
        totalFrames = seq.totalFrames
        frameCursor = startFrame
        reverb.reset()
        activePlaying = true
        lock.unlock()

        isPlaying = true
        return true
    }

    func seek(toBeat beat: Double) {
        lock.lock()
        let f = max(0, min(totalFrames, Int((beat * framesPerBeat).rounded())))
        frameCursor = f
        reverb.reset()
        lock.unlock()
    }

    func updateTempo(_ newBpm: Double) {
        let clamped = max(25, min(200, newBpm))
        lock.lock()
        guard let song = activeSong, abs(clamped - activeBpm) >= 0.5 else {
            lock.unlock()
            return
        }
        let curBeat = framesPerBeat > 0 ? Double(frameCursor) / framesPerBeat : 0
        let incMel = activeIncludeMelody
        let ref = activeReference
        activeBpm = clamped
        lock.unlock()

        let seq = buildSequence(score: song, bpm: clamped, reference: ref, includeMelody: incMel)
        let newFrame = max(0, min(seq.totalFrames, Int((curBeat * seq.framesPerBeat).rounded())))

        lock.lock()
        events = seq.events
        framesPerBeat = seq.framesPerBeat
        totalFrames = seq.totalFrames
        frameCursor = newFrame
        lock.unlock()
    }

    func stop() {
        lock.lock()
        activePlaying = false
        reverb.reset()
        lock.unlock()
        isPlaying = false
    }

    func currentBeat() -> Double {
        lock.lock()
        let b = framesPerBeat > 0 ? Double(frameCursor) / framesPerBeat : 0
        lock.unlock()
        return b
    }

    func isFinished() -> Bool {
        lock.lock()
        let fin = !activePlaying && totalFrames > 1 && frameCursor >= totalFrames - 1
        lock.unlock()
        return fin
    }

    // MARK: - Harmony Analysis & Sequencing (exact port of Piano.java)

    private static func nearestSampleIndex(_ midi: Int) -> Int {
        var best = 0
        var bestDist = abs(midi - sampleMidis[0])
        for i in 1..<sampleMidis.count {
            let d = abs(midi - sampleMidis[i])
            if d < bestDist { bestDist = d; best = i }
        }
        return best
    }

    private static func cubic(_ src: [Float], pos: Double) -> Double {
        let k = Int(pos)
        if k < 0 { return 0 }
        if k >= src.count - 1 { return Double(src[src.count - 1]) }
        let t = pos - Double(k)
        let y0 = Double(src[max(0, k - 1)])
        let y1 = Double(src[k])
        let y2 = Double(src[min(src.count - 1, k + 1)])
        let y3 = Double(src[min(src.count - 1, k + 2)])
        let a0 = -0.5 * y0 + 1.5 * y1 - 1.5 * y2 + 0.5 * y3
        let a1 = y0 - 2.5 * y1 + 2.0 * y2 - 0.5 * y3
        let a2 = -0.5 * y0 + 0.5 * y2
        return ((a0 * t + a1) * t + a2) * t + y1
    }

    private func analyze(score: ScoreItem) -> HarmonyInfo {
        let tr = Locale(identifier: "tr_TR")
        let meta = "\(score.title) \(score.tip) \(score.group)".lowercased(with: tr)
        var beatsPerBar = 4.0
        var meterTag = "4/4"

        if let re = try? NSRegularExpression(pattern: "\\b(\\d+)\\s*/\\s*(\\d+)\\b"),
           let m = re.firstMatch(in: score.tip, range: NSRange(score.tip.startIndex..., in: score.tip)),
           let r1 = Range(m.range(at: 1), in: score.tip),
           let r2 = Range(m.range(at: 2), in: score.tip),
           let num = Int(score.tip[r1]), let den = Int(score.tip[r2]),
           den > 0, num > 0, num <= 16 {
            beatsPerBar = Double(num) * (4.0 / Double(den))
            meterTag = "\(num)/\(den)"
        } else if meta.contains("menuet") || meta.contains("vals") || meta.contains("fikrimin") {
            beatsPerBar = 3.0; meterTag = "3/4"
        }

        let makamTokens = [
            "türkü", "zeybek", "uşşak", "ussak", "hicaz", "kürdi", "kurdi",
            "rast", "segâh", "segah", "hüseyni", "huseyni", "hüzzam", "huzzam",
            "saba", "nikriz", "beyati", "ferahnak", "şehnaz", "sehnaz",
            "eviç", "evic", "gerdaniye", "muhayyer", "suzidilara", "acem",
            "sarı gelin", "sari gelin", "eklemedir", "fikrimin"
        ]
        var isMakam = score.group.hasPrefix("5.") || makamTokens.contains { meta.contains($0) }

        var tonicPc = -1
        if meta.contains("re majör") || meta.contains("re major") { tonicPc = 2 }
        else if meta.contains("la majör") || meta.contains("la major") { tonicPc = 9 }
        else if meta.contains("sol majör") || meta.contains("sol major") { tonicPc = 7 }
        else if meta.contains("mi minör") || meta.contains("mi minor") { tonicPc = 4 }
        else if meta.contains("mi majör") || meta.contains("mi major")
            || meta.contains("menuet") || meta.contains("ilkbahar") || meta.contains("partita") { tonicPc = 4 }
        else if meta.contains("sol karar") { tonicPc = 7 }
        else if meta.contains("la karar") { tonicPc = 9 }

        if tonicPc < 0 {
            for n in score.notes.reversed() where n.midi > 0 {
                tonicPc = ((n.midi % 12) + 12) % 12
                break
            }
            if tonicPc < 0 { tonicPc = 9 }
        }

        let isMinor: Bool
        if meta.contains("majör") || meta.contains("major") || meta.contains("mahur")
            || meta.contains("çargâh") || meta.contains("rast")
            || meta.contains("menuet") || meta.contains("ilkbahar") {
            isMinor = false
        } else if meta.contains("minör") || meta.contains("minor") || meta.contains("nihavend")
            || meta.contains("kürdi") || meta.contains("kurdi") || meta.contains("uşşak")
            || meta.contains("ussak") || meta.contains("hüseyni") || meta.contains("saba")
            || meta.contains("beyati") || meta.contains("buselik") {
            isMinor = true
        } else {
            var m3 = 0.0, bigM3 = 0.0
            for n in score.notes where n.midi > 0 {
                let rel = (((n.midi % 12) - tonicPc) % 12 + 12) % 12
                if rel == 3 { m3 += n.beats } else if rel == 4 { bigM3 += n.beats }
            }
            isMinor = m3 > bigM3
        }

        if meta.contains("nihavend") || meta.contains("mahur") || meta.contains("çargâh") {
            isMakam = false
        }
        return HarmonyInfo(tonicPc: tonicPc, isMakam: isMakam, isMinor: isMinor, beatsPerBar: beatsPerBar, meterTag: meterTag)
    }

    private func buildSequence(score: ScoreItem, bpm: Double, reference: Double, includeMelody: Bool) -> (events: [Event], framesPerBeat: Double, totalFrames: Int) {
        let fpb = Self.sampleRate * 60.0 / max(20.0, bpm)
        let totalLen = max(1, Int((score.length * fpb).rounded()))
        let harmony = analyze(score: score)
        var list: [Event] = []
        list.reserveCapacity(score.notes.count * 3 + 32)

        func addEvent(_ beatStart: Double, _ beatEnd: Double, _ midi: Int, _ gain: Double) {
            guard beatEnd > beatStart + 0.02 else { return }
            let s = max(0, Int((beatStart * fpb).rounded()))
            let e = min(totalLen, Int((beatEnd * fpb).rounded()))
            guard s < totalLen, e > s else { return }
            let si = Self.nearestSampleIndex(midi)
            let ratio = pow(2.0, Double(midi - Self.sampleMidis[si]) / 12.0) * (reference / 440.0)
            let maxFrames = Int(floor(Double(samples[si].count - 2) / max(0.25, ratio)))
            let stop = min(s + max(1, maxFrames), e + Self.releaseFrames)
            list.append(Event(start: s, end: e, stop: stop, sampleIdx: si, ratio: ratio, gain: gain))
        }

        let bpb = harmony.beatsPerBar
        let barCount = max(1, Int(ceil(score.length / bpb - 1e-6)))
        var prevBass = -1

        for bar in 0..<barCount {
            let barStart = Double(bar) * bpb
            let barEnd = min(score.length, barStart + bpb)
            let pcWeight = collectWeights(score: score, startBeat: barStart, endBeat: barEnd)
            let totalWeight = pcWeight.reduce(0, +)
            if totalWeight <= 1e-4 { continue }

            let isLastBar = (bar == barCount - 1)
            if harmony.isMakam {
                let rootPc = isLastBar ? harmony.tonicPc : pickMakamRoot(pcWeight, tonicPc: harmony.tonicPc)
                let bass = placeBass(rootPc, prevBass: prevBass)
                prevBass = bass
                var upper = (pcWeight[(rootPc + 6) % 12] > pcWeight[(rootPc + 7) % 12] * 1.4 && pcWeight[(rootPc + 6) % 12] > totalWeight * 0.25)
                    ? placeMid(rootPc + 5, minMidi: bass + 12)
                    : placeMid(rootPc + 7, minMidi: bass + 12)
                var octave = rootPc + 12 <= bass + 24 ? placeMid(rootPc, minMidi: bass + 12) : bass + 12
                while upper <= bass + 4 { upper += 12 }
                while upper > 64 { upper -= 12 }
                while octave <= bass + 7 { octave += 12 }
                while octave > 65 { octave -= 12 }

                let pulses = makamPulses(meterTag: harmony.meterTag, bpb: bpb)
                if isLastBar {
                    addEvent(barStart, barEnd, bass, 0.42)
                    addEvent(barStart + 0.03, barEnd, upper, 0.26)
                    addEvent(barStart + 0.06, barEnd, octave, 0.22)
                } else {
                    for p in 0..<pulses.count {
                        let t0 = barStart + pulses[p]
                        if t0 >= barEnd - 0.05 { break }
                        let t1 = (p + 1 < pulses.count) ? min(barEnd, barStart + pulses[p + 1]) : barEnd
                        if p == 0 {
                            addEvent(t0, min(barEnd, t0 + max(1.5, (t1 - t0) * 1.6)), bass, 0.40)
                            addEvent(t0 + 0.03, t1, upper, 0.23)
                        } else if p % 2 == 1 {
                            addEvent(t0, t1, upper, 0.20)
                            if p == 1 && bpb >= 4.0 {
                                addEvent(t0 + 0.02, t1, octave, 0.17)
                            }
                        } else {
                            addEvent(t0, t1, bass, 0.30)
                            addEvent(t0 + 0.025, t1, octave, 0.18)
                        }
                    }
                }
            } else {
                let chord = isLastBar
                    ? [harmony.tonicPc, (harmony.tonicPc + (harmony.isMinor ? 3 : 4)) % 12, (harmony.tonicPc + 7) % 12]
                    : pickDiatonicTriad(pcWeight, tonicPc: harmony.tonicPc, isMinor: harmony.isMinor)
                let bass = placeBass(chord[0], prevBass: prevBass)
                prevBass = bass
                let tones = voiceTriad(chord, bass: bass)

                if isLastBar {
                    addEvent(barStart, barEnd, bass, 0.42)
                    addEvent(barStart + 0.03, barEnd, tones[0], 0.24)
                    addEvent(barStart + 0.055, barEnd, tones[1], 0.23)
                    addEvent(barStart + 0.08, barEnd, tones[2], 0.21)
                } else if abs(bpb - 3.0) < 0.05 {
                    addEvent(barStart, barEnd, bass, 0.39)
                    let t2 = barStart + 1.0, t3 = barStart + 2.0
                    if t2 < barEnd - 0.05 {
                        addEvent(t2, min(barEnd, t2 + 0.95), tones[0], 0.20)
                        addEvent(t2 + 0.015, min(barEnd, t2 + 0.95), tones[1], 0.19)
                    }
                    if t3 < barEnd - 0.05 {
                        addEvent(t3, min(barEnd, t3 + 0.95), tones[1], 0.18)
                        addEvent(t3 + 0.015, min(barEnd, t3 + 0.95), tones[2], 0.18)
                    }
                } else if bpb <= 2.1 {
                    addEvent(barStart, barEnd, bass, 0.39)
                    addEvent(barStart + 0.03, min(barEnd, barStart + 0.95), tones[0], 0.20)
                    if barStart + 1.0 < barEnd - 0.05 {
                        addEvent(barStart + 1.0, barEnd, tones[1], 0.20)
                        addEvent(barStart + 1.02, barEnd, tones[2], 0.18)
                    }
                } else {
                    addEvent(barStart, barEnd, bass, 0.40)
                    let step = min(1.0, bpb / 4.0)
                    let s0 = barStart + step, s1 = barStart + step * 2, s2 = barStart + step * 3
                    if s0 < barEnd - 0.05 {
                        addEvent(s0, min(barEnd, s0 + step * 0.95), tones[0], 0.19)
                        addEvent(s0 + 0.015, min(barEnd, s0 + step * 0.95), tones[1], 0.18)
                    }
                    if s1 < barEnd - 0.05 {
                        addEvent(s1, min(barEnd, s1 + step * 1.4), placeMid(chord[2], minMidi: bass + 12), 0.25)
                        addEvent(s1 + 0.02, min(barEnd, s1 + step * 0.95), tones[2], 0.18)
                    }
                    if s2 < barEnd - 0.05 {
                        addEvent(s2, barEnd, tones[0], 0.17)
                        addEvent(s2 + 0.015, barEnd, tones[1], 0.17)
                    }
                }
            }
        }

        if includeMelody {
            for n in score.notes where n.midi > 0 {
                let m = max(36, min(91, n.midi))
                let g = n.beats >= 1.5 ? 0.50 : 0.44
                addEvent(n.start, n.start + n.beats, m, g)
            }
        }

        list.sort { $0.start < $1.start }
        return (list, fpb, totalLen)
    }

    private func makamPulses(meterTag: String, bpb: Double) -> [Double] {
        switch meterTag {
        case "2/4": return [0.0, 1.0]
        case "3/4": return [0.0, 1.0, 2.0]
        case "5/8": return [0.0, 1.0]
        case "7/8": return [0.0, 1.0, 2.0]
        case "9/8": return [0.0, 1.0, 2.0, 3.0]
        case "10/8": return [0.0, 1.5, 2.5, 3.5]
        case "13/8": return [0.0, 1.5, 2.5, 4.0, 5.0]
        case "9/4": return [0.0, 2.0, 4.0, 6.0, 7.5]
        case "6/4": return [0.0, 2.0, 3.0, 5.0]
        default:
            if bpb <= 2.1 { return [0.0, 1.0] }
            if abs(bpb - 3.0) < 0.05 { return [0.0, 1.0, 2.0] }
            return [0.0, 1.0, 2.0, 3.0]
        }
    }

    private func collectWeights(score: ScoreItem, startBeat: Double, endBeat: Double) -> [Double] {
        var w = [Double](repeating: 0, count: 12)
        for n in score.notes where n.midi > 0 {
            let ns = n.start, ne = n.start + n.beats
            if ne <= startBeat { continue }
            if ns >= endBeat { break }
            let ov = min(ne, endBeat) - max(ns, startBeat)
            if ov > 0 {
                let pc = ((n.midi % 12) + 12) % 12
                let accent = abs(ns - startBeat) < 0.05 ? 1.4 : 1.0
                w[pc] += ov * accent
            }
        }
        return w
    }

    private func pickMakamRoot(_ pcWeight: [Double], tonicPc: Int) -> Int {
        let fourth = (tonicPc + 5) % 12
        let fifth = (tonicPc + 7) % 12
        let tonicScore = pcWeight[tonicPc] * 1.35 + pcWeight[fifth] * 0.35
        let fifthScore = pcWeight[fifth] * 1.10
        let fourthScore = pcWeight[fourth] * 1.05
        if fourthScore > tonicScore * 1.35 && fourthScore >= fifthScore { return fourth }
        if fifthScore > tonicScore * 1.45 { return fifth }
        return tonicPc
    }

    private func pickDiatonicTriad(_ pcWeight: [Double], tonicPc: Int, isMinor: Bool) -> [Int] {
        let degrees = isMinor
            ? [[0, 3, 7], [3, 7, 10], [5, 8, 12], [7, 11, 14], [7, 10, 14], [8, 12, 15], [10, 14, 17]]
            : [[0, 4, 7], [2, 5, 9], [4, 7, 11], [5, 9, 12], [7, 11, 14], [9, 12, 16]]
        var best: [Int]?
        var bestScore = -1e9
        for deg in degrees {
            let r = (tonicPc + deg[0]) % 12
            let t = (tonicPc + deg[1]) % 12
            let f = (tonicPc + deg[2]) % 12
            var s = pcWeight[r] * 1.25 + pcWeight[t] * 1.0 + pcWeight[f] * 1.1
            if deg[0] == 0 { s *= 1.12 }
            for pc in 0..<12 where pcWeight[pc] > 0 && pc != r && pc != t && pc != f {
                if isSemitoneApart(pc, r) || isSemitoneApart(pc, t) || isSemitoneApart(pc, f) {
                    s -= pcWeight[pc] * 0.55
                }
            }
            if s > bestScore { bestScore = s; best = [r, t, f] }
        }
        return best ?? [tonicPc, (tonicPc + (isMinor ? 3 : 4)) % 12, (tonicPc + 7) % 12]
    }

    private func isSemitoneApart(_ a: Int, _ b: Int) -> Bool {
        let d = abs(a - b)
        return d == 1 || d == 11
    }

    private func placeBass(_ pc: Int, prevBass: Int) -> Int {
        let base = 36 + pc
        if prevBass >= 0 {
            var best = base
            var bestDist = abs(base - prevBass)
            for cand in [base - 12, base, base + 12] where cand >= 36 && cand <= 50 {
                let d = abs(cand - prevBass)
                if d < bestDist { bestDist = d; best = cand }
            }
            return best
        }
        return base > 46 ? base - 12 : base
    }

    private func placeMid(_ pc: Int, minMidi: Int) -> Int {
        let p = ((pc % 12) + 12) % 12
        var m = 48 + p
        while m < minMidi { m += 12 }
        while m > 65 { m -= 12 }
        return m
    }

    private func voiceTriad(_ chord: [Int], bass: Int) -> [Int] {
        var out = [
            placeMid(chord[0], minMidi: bass + 10),
            placeMid(chord[1], minMidi: max(48, bass + 10)),
            placeMid(chord[2], minMidi: max(48, bass + 10))
        ]
        out.sort()
        if out[1] <= out[0] + 1 { out[1] = min(67, out[1] + 12) }
        if out[2] <= out[1] + 1 { out[2] = min(69, out[2] + 12) }
        out.sort()
        return out
    }
}
