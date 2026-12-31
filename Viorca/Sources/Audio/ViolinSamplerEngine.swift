import AVFoundation
import Foundation

/// Plays the 30 bundled CC0 VSCO-2-CE acoustic solo violin PCM samples (ph_55..ph_84, 24 kHz 16-bit mono)
/// with warm `RoomReverb` and real-time continuous glissando support for the interactive fingerboard.
final class ViolinSamplerEngine: ObservableObject {
    private let sampleRate: Double = 24_000
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var liveNode: AVAudioSourceNode?
    private var format: AVAudioFormat!
    private var cache: [Int: [Float]] = [:]
    private let cacheLock = NSLock()
    private var isSetup = false

    // One-shot reverb
    private let noteReverb = RoomReverb(wet: 0.16)

    // Live continuous glissando state (locked between main & audio threads)
    private let liveLock = NSLock()
    private var liveBankSnapshot: [Int: [Float]] = [:]
    private var liveGate = false
    private var liveTargetMidi: Double = 69.0
    private var liveTargetOpen = true
    private var liveCurMidi: Double = 69.0
    private var liveEnv: Double = 0.0
    private var liveVibEnv: Double = 0.0
    private var liveVibPhase: Double = 0.0
    private var liveLp: Double = 0.0
    private var liveActiveKey: Int = 69
    private var livePlayPos: Double = 0.0
    private var liveHoldFrames: Int = 0
    private let liveReverb = RoomReverb(wet: 0.06)

    func playNote(midi: Int, duration: TimeInterval = 0.9) {
        guard midi > 0 else { return }
        let clamped = max(55, min(84, midi))
        setupIfNeeded()
        guard let raw = loadPCM(midi: clamped), !raw.isEmpty else { return }

        let targetFrames = max(2400, min(Int(duration * sampleRate), raw.count))
        let tailFrames = 2400 // 100 ms natural room tail
        let totalFrames = targetFrames + tailFrames
        var temp = [Float](repeating: 0, count: totalFrames)

        let fadeOutFrames = min(1800, targetFrames / 4)
        for i in 0..<targetFrames {
            var s = raw[i]
            if i < 160 {
                s *= Float(i) / 160.0
            } else if i >= targetFrames - fadeOutFrames {
                s *= Float(targetFrames - i) / Float(fadeOutFrames)
            }
            temp[i] = s * 0.85
        }
        noteReverb.reset()
        noteReverb.process(&temp)

        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(totalFrames)),
              let dst = buf.floatChannelData?[0] else { return }
        buf.frameLength = AVAudioFrameCount(totalFrames)
        for i in 0..<totalFrames { dst[i] = temp[i] }

        ViorcaAudioSession.configureForPlayback()
        if !engine.isRunning {
            try? engine.start()
        }
        player.stop()
        player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
        player.play()
    }

    func startLiveNote(midi: Double, openString: Bool) {
        let clamped = max(55.0, min(84.0, midi))
        setupIfNeeded()
        preloadAllIfNeeded()
        ViorcaAudioSession.configureForPlayback()
        if !engine.isRunning {
            try? engine.start()
        }

        liveLock.lock()
        liveTargetMidi = clamped
        liveTargetOpen = openString
        if liveEnv < 0.01 {
            liveCurMidi = clamped
            liveActiveKey = max(55, min(84, Int(clamped.rounded())))
            livePlayPos = 0.0
            liveVibEnv = 0.0
            liveVibPhase = 0.0
            liveLp = 0.0
            liveReverb.reset()
        }
        liveHoldFrames = 0
        liveGate = true
        liveLock.unlock()
    }

    func glideLiveNote(midi: Double, openString: Bool) {
        let clamped = max(55.0, min(84.0, midi))
        liveLock.lock()
        liveTargetMidi = clamped
        liveTargetOpen = openString
        liveLock.unlock()
    }

    func stopLiveNote() {
        liveLock.lock()
        liveGate = false
        liveLock.unlock()
    }

    func stop() {
        stopLiveNote()
        player.stop()
    }

    private func preloadAllIfNeeded() {
        cacheLock.lock()
        let alreadyFull = cache.count >= 30
        cacheLock.unlock()
        if alreadyFull { return }
        var snap: [Int: [Float]] = [:]
        for m in 55...84 {
            if let arr = loadPCM(midi: m) { snap[m] = arr }
        }
        liveLock.lock()
        liveBankSnapshot = snap
        liveLock.unlock()
    }

    private func loadPCM(midi: Int) -> [Float]? {
        cacheLock.lock()
        if let hit = cache[midi] {
            cacheLock.unlock()
            return hit
        }
        cacheLock.unlock()

        let name = "ph_\(midi)"
        guard let url = Bundle.main.url(forResource: name, withExtension: "pcm", subdirectory: "Resources/violin")
            ?? Bundle.main.url(forResource: name, withExtension: "pcm", subdirectory: "violin")
            ?? Bundle.main.url(forResource: name, withExtension: "pcm"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        let sampleCount = data.count / 2
        var floats = [Float](repeating: 0, count: sampleCount)
        data.withUnsafeBytes { rawBuf in
            let int16Ptr = rawBuf.bindMemory(to: Int16.self)
            for i in 0..<sampleCount {
                floats[i] = Float(Int16(littleEndian: int16Ptr[i])) / 32_768.0
            }
        }
        cacheLock.lock()
        cache[midi] = floats
        cacheLock.unlock()
        return floats
    }

    private func renderLiveBlock(count: Int, abl: UnsafeMutableAudioBufferListPointer) {
        liveLock.lock()
        if !liveGate && liveEnv < 0.0005 {
            liveEnv = 0
            liveLock.unlock()
            for buf in abl {
                if let ptr = buf.mData?.assumingMemoryBound(to: Float.self) {
                    for i in 0..<count { ptr[i] = 0 }
                }
            }
            return
        }

        let rate = sampleRate
        let attAlpha = 1.0 - exp(-1.0 / (rate * 0.014))
        let relAlpha = 1.0 - exp(-1.0 / (rate * 0.085))
        let vibUpAlpha = 1.0 - exp(-1.0 / (rate * 0.250))
        let vibDownAlpha = 1.0 - exp(-1.0 / (rate * 0.100))
        let pitchAlpha = 1.0 - exp(-1.0 / (rate * 0.042))
        let vibStep = 2.0 * Double.pi * 5.5 / rate
        let minTapFrames = Int(rate) * 70 / 1000
        let vibDelayFrames = Int(rate) * 260 / 1000
        let loopStart = 2400.0
        let xfadeLen = 1200.0

        var out = [Float](repeating: 0, count: count)
        for i in 0..<count {
            let activeGate = liveGate || liveHoldFrames < minTapFrames
            if activeGate {
                liveEnv += attAlpha * (1.0 - liveEnv)
                liveHoldFrames += 1
            } else {
                liveEnv += relAlpha * (0.0 - liveEnv)
            }

            let prevMidi = liveCurMidi
            liveCurMidi += pitchAlpha * (liveTargetMidi - liveCurMidi)
            let pitchVel = abs(liveCurMidi - prevMidi) * rate

            if abs(liveCurMidi - Double(liveActiveKey)) > 2.2 {
                let nextKey = max(55, min(84, Int(liveCurMidi.rounded())))
                if nextKey != liveActiveKey {
                    liveActiveKey = nextKey
                    if livePlayPos < loopStart { livePlayPos = loopStart }
                }
            }

            if !liveTargetOpen && activeGate && liveHoldFrames > vibDelayFrames && pitchVel < 1.5 {
                liveVibEnv += vibUpAlpha * (1.0 - liveVibEnv)
            } else {
                liveVibEnv += vibDownAlpha * (0.0 - liveVibEnv)
            }
            liveVibPhase += vibStep
            if liveVibPhase > 2.0 * Double.pi { liveVibPhase -= 2.0 * Double.pi }
            let vSin = sin(liveVibPhase)
            let instMidi = liveCurMidi + 0.12 * liveVibEnv * vSin

            var rawSample = 0.0
            if let src = liveBankSnapshot[liveActiveKey], src.count > 6400 {
                let loopEnd = Double(max(4800, src.count - 3600))
                let step = pow(2.0, (instMidi - Double(liveActiveKey)) / 12.0)
                let idx = Int(livePlayPos)
                let frac = livePlayPos - Double(idx)
                let a = Double(src[max(0, min(src.count - 1, idx))])
                let b = Double(src[max(0, min(src.count - 1, idx + 1))])
                rawSample = a + (b - a) * frac

                if livePlayPos > loopEnd - xfadeLen {
                    let u = (livePlayPos - (loopEnd - xfadeLen)) / xfadeLen
                    let wrapPos = loopStart + u * xfadeLen
                    let wi = Int(wrapPos)
                    let wf = wrapPos - Double(wi)
                    let wa = Double(src[max(0, min(src.count - 1, wi))])
                    let wb = Double(src[max(0, min(src.count - 1, wi + 1))])
                    let wrapSample = wa + (wb - wa) * wf
                    let blend = 0.5 * (1.0 - cos(Double.pi * max(0.0, min(1.0, u))))
                    rawSample = rawSample * (1.0 - blend) + wrapSample * blend
                }
                livePlayPos += step
                if livePlayPos >= loopEnd {
                    livePlayPos = loopStart + xfadeLen
                }
            }

            liveLp += 0.62 * (rawSample - liveLp)
            let vibGain = 1.0 + 0.03 * liveVibEnv * vSin
            let val = Float(liveLp * liveEnv * vibGain * 0.85)
            out[i] = liveReverb.processSample(val)
        }
        liveLock.unlock()

        for buf in abl {
            if let ptr = buf.mData?.assumingMemoryBound(to: Float.self) {
                for i in 0..<count { ptr[i] = out[i] }
            }
        }
    }

    private func setupIfNeeded() {
        guard !isSetup else { return }
        format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)

        let node = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            self.renderLiveBlock(count: Int(frameCount), abl: abl)
            return noErr
        }
        liveNode = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)

        ViorcaAudioSession.configureForPlayback()
        try? engine.start()
        isSetup = true
    }
}

