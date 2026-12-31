import AVFoundation
import Foundation

/// Shared audio session coordinator preventing playback engines from downgrading
/// an active microphone / recorder session to `.playback` and cutting off input.
enum ViorcaAudioSession {
    private static let lock = NSLock()
    private static var activeInputCount = 0

    static func beginInput() throws {
        lock.lock()
        activeInputCount += 1
        lock.unlock()
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetooth, .mixWithOthers])
            try session.setActive(true)
        } catch {
            lock.lock()
            activeInputCount = max(0, activeInputCount - 1)
            lock.unlock()
            throw error
        }
    }

    static func endInput() {
        lock.lock()
        activeInputCount = max(0, activeInputCount - 1)
        lock.unlock()
    }

    static func configureForPlayback() {
        lock.lock()
        let hasInput = activeInputCount > 0
        lock.unlock()
        let session = AVAudioSession.sharedInstance()
        if hasInput {
            try? session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetooth, .mixWithOthers])
        } else {
            try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        }
        try? session.setActive(true)
    }
}

/// Live in-memory microphone pitch tracker (never writes or sends audio).
final class MicrophoneEngine: ObservableObject {
    @Published var detectedHz: Double = 0
    @Published var sampleTick: Int = 0
    @Published var isListening: Bool = false
    @Published var permissionDenied: Bool = false
    @Published var statusMessage: String = "Hazır"

    private let engine = AVAudioEngine()
    private let detector = PitchDetector()
    private var ringBuffer = [Float](repeating: 0, count: PitchDetector.windowSize)
    private var writeIndex = 0
    private var samplesSinceDetect = 0

    func start() {
        guard !isListening else { return }
        let session = AVAudioSession.sharedInstance()
        session.requestRecordPermission { [weak self] granted in
            DispatchQueue.main.async {
                guard let self else { return }
                if granted {
                    self.permissionDenied = false
                    self.beginCapture()
                } else {
                    self.permissionDenied = true
                    self.statusMessage = "Mikrofon izni verilmedi"
                }
            }
        }
    }

    func stop() {
        guard isListening else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        ViorcaAudioSession.endInput()
        isListening = false
        detectedHz = 0
        statusMessage = "Durduruldu"
    }

    private func beginCapture() {
        var didBeginInput = false
        do {
            try ViorcaAudioSession.beginInput()
            didBeginInput = true

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            let sampleRate = format.sampleRate

            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: AVAudioFrameCount(PitchDetector.hopSize), format: format) { [weak self] buffer, _ in
                guard let self, let channelData = buffer.floatChannelData?[0] else { return }
                let frameLength = Int(buffer.frameLength)
                var localWindow = [Float](repeating: 0, count: PitchDetector.windowSize)
                var shouldDetect = false

                for i in 0..<frameLength {
                    self.ringBuffer[self.writeIndex] = channelData[i]
                    self.writeIndex = (self.writeIndex + 1) % PitchDetector.windowSize
                    self.samplesSinceDetect += 1
                    if self.samplesSinceDetect >= PitchDetector.hopSize {
                        self.samplesSinceDetect = 0
                        shouldDetect = true
                    }
                }

                guard shouldDetect else { return }
                let w = self.writeIndex
                for i in 0..<PitchDetector.windowSize {
                    localWindow[i] = self.ringBuffer[(w + i) % PitchDetector.windowSize]
                }
                let hz = self.detector.detect(samples: localWindow, sampleRate: sampleRate)
                DispatchQueue.main.async {
                    self.detectedHz = hz
                    self.sampleTick &+= 1
                }
            }

            try engine.start()
            isListening = true
            statusMessage = "Dinliyor"
        } catch {
            if didBeginInput { ViorcaAudioSession.endInput() }
            statusMessage = "Mikrofon başlatılamadı"
            isListening = false
        }
    }
}
