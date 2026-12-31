import Foundation

/// Exact port of Android `Coach.java` — uses timestamps in seconds, not display frames.
final class Coach {
    static let holdDuration: TimeInterval = 0.30
    static let feedbackDuration: TimeInterval = 0.45
    static let releaseDuration: TimeInterval = 0.12

    private var since: TimeInterval = -1
    private var passed: TimeInterval = -1
    private var previous: TimeInterval = -1
    private var silence: TimeInterval = -1
    private var needsRelease = false

    func clear() {
        since = -1
        passed = -1
        previous = -1
        silence = -1
        needsRelease = false
    }

    func enter(repeatNote: Bool) {
        clear()
        needsRelease = repeatNote
    }

    /// Returns true once the note has been held cleanly for `holdDuration` + `feedbackDuration`.
    func sample(targetMidi: Int, hz: Double, now: TimeInterval, reference: Double = 440.0) -> Bool {
        if passed >= 0 {
            return (now - passed) >= Self.feedbackDuration
        }
        if previous >= 0 && (now - previous) > 0.08 {
            since = -1
            silence = -1
        }
        previous = now

        if needsRelease {
            if hz > 0 {
                silence = -1
            } else if silence < 0 {
                silence = now
            } else if (now - silence) >= Self.releaseDuration {
                needsRelease = false
            }
            return false
        }

        let ok = (targetMidi == 0) ? (hz == 0) : PitchDetector.matches(hz: hz, targetMidi: targetMidi, reference: reference)
        if !ok {
            since = -1
        } else if since < 0 {
            since = now
        } else if (now - since) >= Self.holdDuration {
            passed = now
        }
        return false
    }

    var progress: Double {
        if passed >= 0 { return 1.0 }
        if since < 0 || previous < since { return 0.0 }
        return min(1.0, (previous - since) / Self.holdDuration)
    }

    var isPassed: Bool { passed >= 0 }
}
