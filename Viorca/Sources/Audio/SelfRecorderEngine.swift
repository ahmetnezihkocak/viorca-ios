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
    private let samplesLock = NSLock()
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var isPlayerAttached = false

    func startRecording() {
        stopPlayback()
        samplesLock.lock()
        samples.removeAll(keepingCapacity: true)
        samplesLock.unlock()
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
        ViorcaAudioSession.endInput()
        isRecording = false
        samplesLock.lock()
        let count = samples.count
        samplesLock.unlock()
        hasRecording = count > 0
        let sec = Double(count) / sampleRate
        statusText = hasRecording ? String(format: "Kayıt hazır (%.1f sn)", sec) : "Kayıt boş"
    }

    func playRecording() {
        stopRecording()
        samplesLock.lock()
        let snapshot = samples
        samplesLock.unlock()
        guard hasRecording, !snapshot.isEmpty else { return }
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(snapshot.count)),
              let ch = buffer.floatChannelData?[0] else { return }
        buffer.frameLength = AVAudioFrameCount(snapshot.count)
        for i in 0..<snapshot.count { ch[i] = snapshot[i] }

        if !isPlayerAttached {
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            isPlayerAttached = true
        }
        ViorcaAudioSession.configureForPlayback()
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
        samplesLock.lock()
        samples.removeAll(keepingCapacity: false)
        samplesLock.unlock()
        hasRecording = false
        statusText = "Hazır"
    }

    private func beginRecord() {
        var didBeginInput = false
        do {
            try ViorcaAudioSession.beginInput()
            didBeginInput = true
            let input = engine.inputNode
            let inputFormat = input.outputFormat(forBus: 0)
            let ratio = max(1.0, inputFormat.sampleRate / sampleRate)
            let maxSamples = Int(sampleRate) * maxDurationSec

            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 2048, format: inputFormat) { [weak self] buffer, _ in
                guard let self, let data = buffer.floatChannelData?[0] else { return }
                let len = Int(buffer.frameLength)
                var idx = 0.0
                var hitLimit = false
                self.samplesLock.lock()
                while Int(idx) < len {
                    if self.samples.count >= maxSamples {
                        hitLimit = true
                        break
                    }
                    self.samples.append(data[Int(idx)])
                    idx += ratio
                }
                self.samplesLock.unlock()
                if hitLimit {
                    DispatchQueue.main.async { self.stopRecording() }
                }
            }
            try engine.start()
            isRecording = true
            statusText = "Kaydediliyor (maks. 60 sn)..."
        } catch {
            if didBeginInput { ViorcaAudioSession.endInput() }
            isRecording = false
            statusText = "Kayıt başlatılamadı"
        }
    }
}
