import AVFoundation
import Foundation

/// Lightweight woodblock metronome (no external audio files needed).
final class MetronomeEngine: ObservableObject {
    @Published var isEnabled = false
    @Published var currentBeatInBar = 0

    private let engine = AVAudioEngine()
    private var player = AVAudioPlayerNode()
    private var format: AVAudioFormat!
    private var strongTick: AVAudioPCMBuffer?
    private var weakTick: AVAudioPCMBuffer?
    private var timer: Timer?
    private var beatCounter = 0
    private var bpm: Double = 60
    private var beatsPerBar: Int = 4
    private var isSetup = false

    func start(bpm: Double, beatsPerBar: Int = 4) {
        self.bpm = max(35, min(200, bpm))
        self.beatsPerBar = max(2, min(8, beatsPerBar))
        setupIfNeeded()
        stopTimer()
        beatCounter = 0
        isEnabled = true
        tick()
        scheduleTimer()
    }

    func updateTempo(_ newBpm: Double) {
        let clamped = max(35, min(200, newBpm))
        guard abs(clamped - bpm) >= 0.5 else { return }
        bpm = clamped
        if isEnabled {
            stopTimer()
            scheduleTimer()
        }
    }

    func stop() {
        stopTimer()
        isEnabled = false
        currentBeatInBar = 0
    }

    func playSingleClick(accent: Bool = true) {
        setupIfNeeded()
        ViorcaAudioSession.configureForPlayback()
        guard let buf = accent ? strongTick : weakTick else { return }
        if !engine.isRunning {
            try? engine.start()
        }
        player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
        if !player.isPlaying {
            player.play()
        }
    }

    private func scheduleTimer() {
        let interval = 60.0 / bpm
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        let isAccent = (beatCounter % beatsPerBar) == 0
        let beatNum = (beatCounter % beatsPerBar) + 1
        beatCounter += 1
        DispatchQueue.main.async {
            self.currentBeatInBar = beatNum
        }
        guard let buf = isAccent ? strongTick : weakTick else { return }
        if !engine.isRunning {
            ViorcaAudioSession.configureForPlayback()
            try? engine.start()
        }
        player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
        if !player.isPlaying {
            player.play()
        }
    }

    private func setupIfNeeded() {
        guard !isSetup else { return }
        let sr: Double = 44_100
        format = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1)!
        strongTick = makeClick(freq: 1480, amp: 0.45, durationMs: 32, sampleRate: sr)
        weakTick = makeClick(freq: 980, amp: 0.28, durationMs: 26, sampleRate: sr)
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        ViorcaAudioSession.configureForPlayback()
        try? engine.start()
        isSetup = true
    }

    private func makeClick(freq: Double, amp: Float, durationMs: Double, sampleRate: Double) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(sampleRate * durationMs / 1000.0)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let data = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        for i in 0..<Int(frames) {
            let t = Double(i) / sampleRate
            let env = exp(-t * 140.0)
            data[i] = Float(sin(2.0 * Double.pi * freq * t) * env) * amp
        }
        return buffer
    }
}
