import Foundation

/// YIN normalized difference pitch detector — exact port of Android `Pitch.java`.
/// Designed for real-time violin pitch tracking (G3–C6) on a single audio thread.
final class PitchDetector {
    static let defaultSampleRate: Double = 44_100
    static let windowSize: Int = 2048
    static let hopSize: Int = 512

    private var diff = [Double](repeating: 0, count: 400)

    func detect(samples: [Float], sampleRate: Double = PitchDetector.defaultSampleRate) -> Double {
        let count = min(samples.count, Self.windowSize)
        guard count >= Self.windowSize else { return 0 }

        var sum: Double = 0
        var power: Double = 0
        for i in 0..<count {
            // Match Android Int16 scale threshold (110/32768 ≈ 0.00335)
            let s = Double(samples[i]) * 32_768.0
            sum += s
            power += s * s
        }
        let mean = sum / Double(count)
        if (power / Double(count) - mean * mean) < (110.0 * 110.0) {
            return 0
        }

        let maxLag = min(diff.count, count / 2)
        var cumulative: Double = 0
        var candidate = 0

        for lag in 1..<maxLag {
            var d: Double = 0
            var j = 0
            let limit = count - maxLag
            while j < limit {
                let delta = Double(samples[j] - samples[j + lag]) * 32_768.0
                d += delta * delta
                j += 2
            }
            cumulative += d
            diff[lag] = cumulative == 0 ? 1.0 : (d * Double(lag) / cumulative)
            if lag >= 24 && diff[lag - 1] < 0.16 && diff[lag] >= diff[lag - 1] {
                candidate = lag - 1
                break
            }
        }

        guard candidate > 0 && candidate + 1 < maxLag else { return 0 }
        let a = diff[candidate - 1]
        let b = diff[candidate]
        let c = diff[candidate + 1]
        let shift = (a - c) / (2.0 * (a + c - 2.0 * b) + 1e-12)
        let hz = sampleRate / (Double(candidate) + shift)
        return (hz >= 135.0 && hz <= 2200.0) ? hz : 0
    }

    static func midi(from hz: Double) -> Double {
        69.0 + 12.0 * log2(hz / 440.0)
    }

    static func hz(for midi: Int, reference: Double = 440.0) -> Double {
        reference * pow(2.0, Double(midi - 69) / 12.0)
    }

    static func cents(hz: Double, targetMidi: Int, reference: Double = 440.0) -> Double {
        100.0 * (midi(from: hz * 440.0 / reference) - Double(targetMidi))
    }

    static func matches(hz: Double, targetMidi: Int, reference: Double = 440.0) -> Bool {
        hz > 0 && targetMidi > 0 && abs(cents(hz: hz, targetMidi: targetMidi, reference: reference)) <= 40.0
    }

    static func noteName(for midi: Int) -> String {
        let names = ["Do", "Do#", "Re", "Re#", "Mi", "Fa", "Fa#", "Sol", "Sol#", "La", "La#", "Si"]
        let idx = ((midi % 12) + 12) % 12
        let oct = (midi / 12) - 1
        return "\(names[idx])\(oct)"
    }
}
