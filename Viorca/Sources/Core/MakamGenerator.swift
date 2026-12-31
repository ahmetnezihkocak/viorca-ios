import Foundation

/// Exact Swift port of Android `MakamGenerator.java`:
/// Generates Turkish makam scale & melodic ear/finger exercises in 1st-position violin fingering.
enum MakamGenerator {
    static let makams = ["Hicaz", "Uşşak", "Rast", "Hüseyni"]

    private struct PitchDef {
        let midi: Int
        let step: Int
        let name: String
        let hand: String
    }

    private static let scales: [[PitchDef]] = [
        [
            .init(midi: 69, step: 5, name: "La4", hand: "LA · 0"),
            .init(midi: 70, step: 6, name: "Sib4", hand: "LA · 1 Geri"),
            .init(midi: 73, step: 7, name: "Do#5", hand: "LA · 2"),
            .init(midi: 74, step: 8, name: "Re5", hand: "LA · 3"),
            .init(midi: 76, step: 9, name: "Mi5", hand: "Mİ · 0"),
            .init(midi: 77, step: 10, name: "Fa5", hand: "Mİ · 1 Geri"),
            .init(midi: 79, step: 11, name: "Sol5", hand: "Mİ · 2 Kapalı"),
            .init(midi: 81, step: 12, name: "La5", hand: "Mİ · 3")
        ],
        [
            .init(midi: 69, step: 5, name: "La4", hand: "LA · 0"),
            .init(midi: 71, step: 6, name: "Si4", hand: "LA · 1"),
            .init(midi: 72, step: 7, name: "Do5", hand: "LA · 2 Kapalı"),
            .init(midi: 74, step: 8, name: "Re5", hand: "LA · 3"),
            .init(midi: 76, step: 9, name: "Mi5", hand: "Mİ · 0"),
            .init(midi: 77, step: 10, name: "Fa5", hand: "Mİ · 1 Geri"),
            .init(midi: 79, step: 11, name: "Sol5", hand: "Mİ · 2 Kapalı"),
            .init(midi: 81, step: 12, name: "La5", hand: "Mİ · 3")
        ],
        [
            .init(midi: 55, step: -3, name: "Sol3", hand: "SOL · 0"),
            .init(midi: 57, step: -2, name: "La3", hand: "SOL · 1"),
            .init(midi: 59, step: -1, name: "Si3", hand: "SOL · 2"),
            .init(midi: 60, step: 0, name: "Do4", hand: "SOL · 3"),
            .init(midi: 62, step: 1, name: "Re4", hand: "RE · 0"),
            .init(midi: 64, step: 2, name: "Mi4", hand: "RE · 1"),
            .init(midi: 66, step: 3, name: "Fa#4", hand: "RE · 2"),
            .init(midi: 67, step: 4, name: "Sol4", hand: "RE · 3")
        ],
        [
            .init(midi: 69, step: 5, name: "La4", hand: "LA · 0"),
            .init(midi: 71, step: 6, name: "Si4", hand: "LA · 1"),
            .init(midi: 72, step: 7, name: "Do5", hand: "LA · 2 Kapalı"),
            .init(midi: 74, step: 8, name: "Re5", hand: "LA · 3"),
            .init(midi: 76, step: 9, name: "Mi5", hand: "Mİ · 0"),
            .init(midi: 78, step: 10, name: "Fa#5", hand: "Mİ · 1"),
            .init(midi: 79, step: 11, name: "Sol5", hand: "Mİ · 2 Kapalı"),
            .init(midi: 81, step: 12, name: "La5", hand: "Mİ · 3")
        ]
    ]

    private static let tips = [
        "Hedef: Hicaz aralığı (Sib4 Geri → Do#5) temiz basış ve karar sesine dönüş.",
        "Hedef: Uşşak seyrinde La4–Re5–Mi5 güçlü vurgusu ve yumuşak geçişler.",
        "Hedef: Rast dizisinde SOL ve RE telleri arasında temiz tel geçişi.",
        "Hedef: Hüseyni güçlüsü Mi5 vurgusu ve Fa#5–Sol5 yakın yarım ses kontrolü."
    ]

    static func generate(makamIndex: Int, length: Int = 12) -> ScoreItem {
        let m = max(0, min(scales.count - 1, makamIndex))
        let count = max(4, min(24, length))
        let scale = scales[m]
        var degrees = [Int](repeating: 0, count: count)
        var cur = 0
        let moves = [-2, -1, -1, 1, 1, 2]

        for i in 1..<(count - 1) {
            let remaining = (count - 1) - i
            if remaining <= 2 && cur > remaining {
                cur = max(0, cur - 1)
            } else {
                let step = moves.randomElement() ?? 1
                var next = cur + step
                if next < 0 { next = min(scale.count - 1, cur + abs(step)) }
                if next >= scale.count { next = max(0, cur - abs(step)) }
                cur = next
            }
            degrees[i] = cur
        }

        var notes: [ScoreNote] = []
        notes.reserveCapacity(count)
        var beat = 0.0
        for i in 0..<count {
            let p = scale[degrees[i]]
            let dur = (i == count - 1) ? 2.0 : ((i % 4 == 3) ? 1.5 : 1.0)
            let mark = (i == count - 1) ? "Titret" : ""
            notes.append(ScoreNote(
                id: i,
                start: beat,
                beats: dur,
                midi: p.midi,
                step: p.step,
                name: p.name,
                rawHand: p.hand,
                lyric: "",
                mark: mark
            ))
            beat += dur
        }

        return ScoreItem(
            title: "\(makams[m]) Egzersizi (\(count) nota)",
            notes: notes,
            tempo: 65,
            tip: tips[m],
            group: "Makam Egzersizi"
        )
    }
}
