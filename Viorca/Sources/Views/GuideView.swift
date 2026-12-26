import SwiftUI
import UIKit

enum BundleAssets {
    static func image(_ name: String, ext: String = "jpg") -> UIImage? {
        let candidates: [URL?] = [
            Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Resources/Images"),
            Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Images"),
            Bundle.main.url(forResource: name, withExtension: ext)
        ]
        for case let url? in candidates {
            if let img = UIImage(contentsOfFile: url.path) { return img }
        }
        return nil
    }
}

struct GuideView: View {
    let songs: [ScoreItem]
    let onSelectSong: (ScoreItem) -> Void

    @EnvironmentObject private var violin: ViolinSamplerEngine
    @State private var selectedTab = 0

    // Care checklist state
    @State private var careChecks: Set<Int> = []
    private let careItems = [
        "Çalmadan önce reçineyi yaya 2–3 kez sür.",
        "Yay kıllarını çalarken gergin, işin bitince gevşek bırak.",
        "Çalışma sonrası gövde ve telleri kuru mikrofiber bezle sil.",
        "Kemanı kalorifer ve doğrudan güneş ışığından uzak kutusunda sakla.",
        "Çalmadan önce akordu (Sol–Re–La–Mi) kontrol et."
    ]

    // Interactive note reading data (16 notes: Sol3..La5)
    private let staffNotes: [(name: String, midi: Int, step: Int, hand: String)] = [
        ("Sol3", 55, -3, "SOL · 0"), ("La3", 57, -2, "SOL · 1"), ("Si3", 59, -1, "SOL · 2"),
        ("Do4", 60, 0, "SOL · 3"),  ("Re4", 62, 1, "RE · 0"),  ("Mi4", 64, 2, "RE · 1"),
        ("Fa#4", 66, 3, "RE · 2"),  ("Sol4", 67, 4, "RE · 3"), ("La4", 69, 5, "LA · 0"),
        ("Si4", 71, 6, "LA · 1"),   ("Do#5", 73, 7, "LA · 2"), ("Re5", 74, 8, "LA · 3"),
        ("Mi5", 76, 9, "Mİ · 0"),   ("Fa#5", 78, 10, "Mİ · 1"),("Sol#5", 80, 11, "Mİ · 2"),
        ("La5", 81, 12, "Mİ · 3")
    ]
    @State private var tappedNoteIdx = 8 // La4 default

    // Mini-quiz state
    @State private var quizTargetIdx = 4
    @State private var quizOptions: [Int] = [0, 4, 8, 12]
    @State private var quizFeedback = "Dizekteki notayı seç"
    @State private var quizScore = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Rehber Sekmesi", selection: $selectedTab) {
                    Text("Duruş").tag(0)
                    Text("Yay & Temas").tag(1)
                    Text("Plan").tag(2)
                    Text("Nota Okuma").tag(3)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)

                ScrollView {
                    VStack(spacing: 16) {
                        switch selectedTab {
                        case 0: postureTab
                        case 1: bowTab
                        case 2: planTab
                        default: noteReadingTab
                        }
                    }
                    .padding(16)
                }
            }
            .background(ViorcaTheme.bg.ignoresSafeArea())
            .navigationTitle("Rehber")
            .onAppear { makeQuiz() }
        }
    }

    private var postureTab: some View {
        VStack(spacing: 14) {
            guideCard(
                title: "Duruş & Keman Tutuşu",
                imageName: "guide_posture",
                body: "Omuzlarını serbest bırak, çeneyi yastığa ağırlıkla yerleştir. Kemanın sapı sol avuç içine gömülmeden başparmak ve işaret parmağı tabanında dengelenmeli."
            )
            guideCard(
                title: "Sol El & Parmak Açısı",
                imageName: "guide_lefthand",
                body: "Bileği düz tut, parmak uçlarını yuvarlak şekilde tele bas. Boş tel (0) dışında parmaklar teli köprü yönünde kaydırmadan temiz basmalı."
            )
            VStack(alignment: .leading, spacing: 10) {
                Text("Keman Bakımı & Hazırlık Kontrol Listesi")
                    .font(.headline)
                    .foregroundColor(ViorcaTheme.gold)
                ForEach(careItems.indices, id: \.self) { i in
                    let done = careChecks.contains(i)
                    Button {
                        if done { careChecks.remove(i) } else { careChecks.insert(i) }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(done ? ViorcaTheme.green : ViorcaTheme.dim)
                            Text(careItems[i])
                                .font(.subheadline)
                                .foregroundColor(done ? ViorcaTheme.dim : ViorcaTheme.cream)
                                .strikethrough(done)
                                .multilineTextAlignment(.leading)
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
            .background(ViorcaTheme.card)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(ViorcaTheme.border, lineWidth: 1))
            .cornerRadius(14)
        }
    }

    private var bowTab: some View {
        VStack(spacing: 14) {
            guideCard(
                title: "Yay Tutuşu (Bow Hold)",
                imageName: "guide_bowhold",
                body: "Başparmak hafif bükülü şekilde topuk boşluğuna yaslanır; serçe parmak çubuğun üstünde yuvarlak denge sağlar. Tüm parmaklar esnek ve yumuşak kalmalı."
            )
            guideCard(
                title: "Temas Noktası (Köprü – Klavye)",
                imageName: "guide_bowzone",
                body: "Yayı köprüye paralel ve sabit hızla çek. Π (çekiş / aşağı yay) topuktan uca, V (itiş / yukarı yay) uçtan topuğa doğru gider."
            )
        }
    }

    private var planTab: some View {
        let lessons = songs.filter { $0.isLesson }
        return VStack(alignment: .leading, spacing: 10) {
            Text("Adım Adım Çalışma Planı (\(lessons.count) ders)")
                .font(.headline)
                .foregroundColor(ViorcaTheme.gold)
            ForEach(lessons) { lesson in
                Button {
                    onSelectSong(lesson)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(lesson.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(ViorcaTheme.cream)
                                .multilineTextAlignment(.leading)
                            Text("\(lesson.group)  ·  \(lesson.tempo) BPM")
                                .font(.caption)
                                .foregroundColor(ViorcaTheme.dim)
                        }
                        Spacer()
                        Image(systemName: "play.circle.fill")
                            .font(.title3)
                            .foregroundColor(ViorcaTheme.gold)
                    }
                    .padding(12)
                    .background(ViorcaTheme.card)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(ViorcaTheme.border, lineWidth: 1))
                    .cornerRadius(12)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var noteReadingTab: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Etkileşimli Dizek (Sol3 – La5)")
                    .font(.headline)
                    .foregroundColor(ViorcaTheme.gold)
                Text("Notaya dokunarak gerçek akustik keman sesini dinle.")
                    .font(.caption)
                    .foregroundColor(ViorcaTheme.dim)

                let sel = staffNotes[tappedNoteIdx]
                HStack {
                    Text(sel.name).font(.title2.bold()).foregroundColor(ViorcaTheme.gold)
                    Text("·  \(sel.hand)").font(.subheadline).foregroundColor(ViorcaTheme.cream)
                    Spacer()
                    Button("Tekrar Çal") {
                        violin.playNote(midi: sel.midi, duration: 1.0)
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(ViorcaTheme.gold)
                    .foregroundColor(ViorcaTheme.bg)
                    .cornerRadius(8)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 8)], spacing: 8) {
                    ForEach(staffNotes.indices, id: \.self) { i in
                        let item = staffNotes[i]
                        let isSelected = i == tappedNoteIdx
                        Button {
                            tappedNoteIdx = i
                            violin.playNote(midi: item.midi, duration: 0.9)
                        } label: {
                            VStack(spacing: 2) {
                                Text(item.name).font(.subheadline.bold())
                                Text(item.hand).font(.caption2)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(isSelected ? ViorcaTheme.gold : ViorcaTheme.panel)
                            .foregroundColor(isSelected ? ViorcaTheme.bg : ViorcaTheme.cream)
                            .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
            .background(ViorcaTheme.card)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(ViorcaTheme.border, lineWidth: 1))
            .cornerRadius(14)

            // Mini Quiz
            VStack(spacing: 12) {
                HStack {
                    Text("Dizek Mini Test")
                        .font(.headline)
                        .foregroundColor(ViorcaTheme.gold)
                    Spacer()
                    Text("Skor: \(quizScore)")
                        .font(.subheadline.bold())
                        .foregroundColor(ViorcaTheme.green)
                }

                singleNoteStaff(step: staffNotes[quizTargetIdx].step)
                    .frame(height: 120)
                    .background(ViorcaTheme.panel)
                    .cornerRadius(12)

                Text(quizFeedback)
                    .font(.subheadline)
                    .foregroundColor(quizFeedback.hasPrefix("Doğru") ? ViorcaTheme.green : ViorcaTheme.cream)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(quizOptions, id: \.self) { idx in
                        Button {
                            answerQuiz(idx)
                        } label: {
                            Text(staffNotes[idx].name)
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(ViorcaTheme.panel)
                                .foregroundColor(ViorcaTheme.cream)
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(ViorcaTheme.border, lineWidth: 1))
                                .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
            .background(ViorcaTheme.card)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(ViorcaTheme.border, lineWidth: 1))
            .cornerRadius(14)
        }
    }

    private func singleNoteStaff(step: Int) -> some View {
        Canvas { ctx, size in
            let gap: CGFloat = 13
            let top: CGFloat = (size.height - gap * 4) / 2
            let baseY = top + gap * 4
            let stepPx = gap / 2

            for i in 0..<5 {
                let y = top + CGFloat(i) * gap
                var p = Path()
                p.move(to: CGPoint(x: 24, y: y))
                p.addLine(to: CGPoint(x: size.width - 24, y: y))
                ctx.stroke(p, with: .color(ViorcaTheme.dim.opacity(0.6)), lineWidth: 1)
            }

            let cx = size.width / 2
            let cy = baseY - CGFloat(step) * stepPx
            ctx.fill(Path(ellipseIn: CGRect(x: cx - 10, y: cy - 7, width: 20, height: 14)), with: .color(ViorcaTheme.gold))

            var l = -2
            while l >= step {
                let ly = baseY - CGFloat(l) * stepPx
                var lp = Path()
                lp.move(to: CGPoint(x: cx - 16, y: ly))
                lp.addLine(to: CGPoint(x: cx + 16, y: ly))
                ctx.stroke(lp, with: .color(ViorcaTheme.dim), lineWidth: 1.2)
                l -= 2
            }
            var h = 10
            while h <= step {
                let hy = baseY - CGFloat(h) * stepPx
                var hp = Path()
                hp.move(to: CGPoint(x: cx - 16, y: hy))
                hp.addLine(to: CGPoint(x: cx + 16, y: hy))
                ctx.stroke(hp, with: .color(ViorcaTheme.dim), lineWidth: 1.2)
                h += 2
            }
        }
    }

    private func makeQuiz() {
        quizTargetIdx = Int.random(in: 0..<staffNotes.count)
        var opts: Set<Int> = [quizTargetIdx]
        while opts.count < 4 {
            opts.insert(Int.random(in: 0..<staffNotes.count))
        }
        quizOptions = Array(opts).sorted()
        quizFeedback = "Bu nota hangisi?"
    }

    private func answerQuiz(_ idx: Int) {
        if idx == quizTargetIdx {
            quizScore += 1
            let n = staffNotes[idx]
            violin.playNote(midi: n.midi, duration: 0.7)
            quizFeedback = "Doğru: \(n.name) (\(n.hand))"
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { makeQuiz() }
        } else {
            quizFeedback = "Tekrar dene (ipucu: \(staffNotes[quizTargetIdx].hand))"
        }
    }

    private func guideCard(title: String, imageName: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .foregroundColor(ViorcaTheme.gold)
            if let uiImg = BundleAssets.image(imageName, ext: "jpg") {
                Image(uiImage: uiImg)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 280)
                    .cornerRadius(12)
            }
            Text(body)
                .font(.subheadline)
                .foregroundColor(ViorcaTheme.cream)
                .lineSpacing(3)
        }
        .padding(16)
        .background(ViorcaTheme.card)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(ViorcaTheme.border, lineWidth: 1))
        .cornerRadius(14)
    }
}
