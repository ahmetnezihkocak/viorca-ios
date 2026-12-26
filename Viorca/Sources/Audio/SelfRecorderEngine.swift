import AVFoundation
import Foundation

/// Ephemeral 60-second RAM-only self-recorder & player (never saves files to disk).
final class SelfRecorderEngine: ObservableObject {
    @Published var isRecording = false
    @Published var isPlaying = false
    @Published var hasRecording = false
    @Published var statusText = "Hazır"

    private let maxDurationSec = 60
    private let sampleRate: Double = 22_050
    private var samples: [Float] = []
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var isPlayerAttached = false

    func startRecording() {
        stopPlayback()
        samples.removeAll(keepingCapacity: true)
        let session = AVAudioSession.sharedInstance()
        session.requestRecordPermission { [weak self] granted in
            DispatchQueue.main.async {
                guard let self else { return }
                guard granted else {
                    self.statusText = "Mikrofon izni gerekli"
                    return
                }
                self.beginRecord()
            }
        }
    }

    func stopRecording() {
        guard isRecording else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isRecording = false
        hasRecording = !samples.isEmpty
        let sec = Double(samples.count) / sampleRate
        statusText = hasRecording ? String(format: "Kayıt hazır (%.1f sn)", sec) : "Kayıt boş"
    }

    func playRecording() {
        guard hasRecording, !samples.isEmpty else { return }
        stopRecording()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let ch = buffer.floatChannelData?[0] else { return }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        for i in 0..<samples.count { ch[i] = samples[i] }

        if !isPlayerAttached {
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            isPlayerAttached = true
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        try? engine.start()
        isPlaying = true
        statusText = "Oynatılıyor..."
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: []) { [weak self] in
            DispatchQueue.main.async {
                self?.isPlaying = false
                self?.statusText = "Dinleme tamamlandı"
            }
        }
        player.play()
    }

    func stopPlayback() {
        guard isPlaying else { return }
        player.stop()
        isPlaying = false
        statusText = hasRecording ? "Kayıt hazır" : "Hazır"
    }

    func clear() {
        stopRecording()
        stopPlayback()
        samples.removeAll(keepingCapacity: false)
        hasRecording = false
        statusText = "Hazır"
    }

    private func beginRecord() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker])
            try session.setActive(true)
            let input = engine.inputNode
            let inputFormat = input.outputFormat(forBus: 0)
            let ratio = max(1.0, inputFormat.sampleRate / sampleRate)
            let maxSamples = Int(sampleRate) * maxDurationSec

            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 2048, format: inputFormat) { [weak self] buffer, _ in
                guard let self, let data = buffer.floatChannelData?[0] else { return }
                let len = Int(buffer.frameLength)
                var idx = 0.0
                while Int(idx) < len {
                    if self.samples.count >= maxSamples {
                        DispatchQueue.main.async { self.stopRecording() }
                        return
                    }
                    self.samples.append(data[Int(idx)])
                    idx += ratio
                }
            }
            try engine.start()
            isRecording = true
            statusText = "Kaydediliyor (maks. 60 sn)..."
        } catch {
            isRecording = false
            statusText = "Kayıt başlatılamadı"
        }
    }
}
