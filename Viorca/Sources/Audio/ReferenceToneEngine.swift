import AVFoundation
import Foundation

/// Warm reference tone & continuous drone engine for Sol / Re / La / Mi strings.
final class ReferenceToneEngine: ObservableObject {
    @Published var activeDroneMidi: Int? = nil

    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private var phase: Double = 0
    private var targetHz: Double = 0
    private var gain: Double = 0
    private let sampleRate: Double = 44_100
    private var isStarted = false
    private var briefToken: Int = 0

    func toggleDrone(midi: Int, reference: Double = 440.0) {
        if activeDroneMidi == midi {
            stopDrone()
        } else {
            startDrone(midi: midi, reference: reference)
        }
    }

    func startDrone(midi: Int, reference: Double = 440.0) {
        briefToken &+= 1
        ViorcaAudioSession.configureForPlayback()
        ensureEngine()
        if isStarted && !engine.isRunning {
            try? engine.start()
        }
        targetHz = PitchDetector.hz(for: midi, reference: reference)
        gain = 0.16
        activeDroneMidi = midi
    }

    func stopDrone() {
        gain = 0
        activeDroneMidi = nil
    }

    func playBriefTone(midi: Int, duration: TimeInterval = 0.9, reference: Double = 440.0) {
        startDrone(midi: midi, reference: reference)
        let token = briefToken
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            if self?.briefToken == token {
                self?.stopDrone()
            }
        }
    }

    private func ensureEngine() {
        guard !isStarted else { return }
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let node = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let freq = self.targetHz
            let g = self.gain
            let sr = self.sampleRate

            for frame in 0..<Int(frameCount) {
                var sample: Float = 0
                if freq > 0 && g > 0 {
                    let s1 = sin(self.phase)
                    let s2 = 0.35 * sin(2.0 * self.phase)
                    let s3 = 0.14 * sin(3.0 * self.phase)
                    sample = Float((s1 + s2 + s3) * g * 0.65)
                    self.phase += (2.0 * Double.pi * freq) / sr
                    if self.phase > 2.0 * Double.pi {
                        self.phase -= 2.0 * Double.pi
                    }
                }
                for buffer in ablPointer {
                    let ptr = buffer.mData!.assumingMemoryBound(to: Float.self)
                    ptr[frame] = sample
                }
            }
            return noErr
        }
        sourceNode = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        do {
            ViorcaAudioSession.configureForPlayback()
            try engine.start()
            isStarted = true
        } catch {
            isStarted = false
        }
    }
}
