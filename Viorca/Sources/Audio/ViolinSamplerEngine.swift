import AVFoundation
import Foundation

/// Plays the 30 bundled CC0 VSCO-2-CE acoustic solo violin PCM samples (ph_55..ph_84, 24 kHz 16-bit mono).
final class ViolinSamplerEngine: ObservableObject {
    private let sampleRate: Double = 24_000
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var format: AVAudioFormat!
    private var cache: [Int: [Float]] = [:]
    private var isSetup = false

    func playNote(midi: Int, duration: TimeInterval = 0.9) {
        guard midi > 0 else { return }
        let clamped = max(55, min(84, midi))
        setupIfNeeded()
        guard let raw = loadPCM(midi: clamped), !raw.isEmpty else { return }

        let targetFrames = max(2400, min(Int(duration * sampleRate), raw.count))
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(targetFrames)),
              let dst = buf.floatChannelData?[0] else { return }
        buf.frameLength = AVAudioFrameCount(targetFrames)

        let fadeOutFrames = min(1800, targetFrames / 4)
        for i in 0..<targetFrames {
            var s = raw[i]
            if i < 160 {
                s *= Float(i) / 160.0
            } else if i >= targetFrames - fadeOutFrames {
                s *= Float(targetFrames - i) / Float(fadeOutFrames)
            }
            dst[i] = s * 0.85
        }

        if !engine.isRunning {
            try? engine.start()
        }
        player.stop()
        player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
        player.play()
    }

    func stop() {
        player.stop()
    }

    private func loadPCM(midi: Int) -> [Float]? {
        if let hit = cache[midi] { return hit }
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
        cache[midi] = floats
        return floats
    }

    private func setupIfNeeded() {
        guard !isSetup else { return }
        format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        try? engine.start()
        isSetup = true
    }
}
