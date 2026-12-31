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

/// Exact SwiftUI port of Android `GuideView.java`:
/// Walnut gradient, bespoke `‹ Geri` header, 4 equal-width luthier tabs
/// (`Duruş & El · Yay & Ses · Plan · Nota Okuma`), 15/30/45m daily timer, and interactive staff.
struct GuideView: View {
    let songs: [ScoreItem]
    let onBack: () -> Void
    let onSelectSong: (ScoreItem) -> Void

    @EnvironmentObject private var violin: ViolinSamplerEngine
    @EnvironmentObject private var progress: ProgressStore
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

    // 15 / 30 / 45 dk daily study timer (matches GuideView.java)
    @State private var planPreset = 1 // 0=15dk, 1=30dk, 2=45dk
    @State private var timerBlockIdx = 0
    @State private var timerRemainingSec = 300
    @State private var timerRunning = false
    @State private var timerSessionSec = 0
    @State private var doneBlocks: Set<Int> = []
    private let stageNames = ["Akort & Boş Tel", "Teknik & Parmak", "Gam & Makam", "Eser & Eşlik"]
    private let timerTick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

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
    @State private var quizFeedback = "Bu nota hangisi?"
    @State private var quizScore = 0

    private let tabTitles = ["Duruş & El", "Yay & Ses", "Plan", "Nota Okuma"]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0x221710), ViorcaTheme.bg, Color(hex: 0x120C09)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            GeometryReader { geo in
                let wide = geo.size.width >= 560
                let hPad: CGFloat = wide ? 24 : 14
                let maxW = wide ? min(760, geo.size.width - hPad * 2) : geo.size.width - hPad * 2

                VStack(spacing: 10) {
                    // Sticky top header matching GuideView.java
                    HStack(spacing: 12) {
                        LuthierButton(
                            title: "‹ Geri",
                            style: .ebony,
                            fontSize: 13.5,
                            height: 38
                        ) {
                            stopTimerAndFlush()
                            onBack()
                        }

                        VStack(alignment: .leading, spacing: 1) {
                            Text("Duruş, Yay & Çalışma Planı")
                                .font(.system(size: wide ? 21 : 18.5, weight: .bold, design: .serif))
                                .foregroundColor(ViorcaTheme.ivory)
                                .lineLimit(1)
                            Text("İnteraktif 3D teknik rehber  ·  6 haftalık müfredat")
                                .font(.system(size: 11.5))
                                .foregroundColor(ViorcaTheme.brass)
                                .lineLimit(1)
                        }
                        Spacer()
                    }

                    // 4 equal-width luthier PEG tabs
                    HStack(spacing: 6) {
                        ForEach(0..<4, id: \.self) { idx in
                            LuthierButton(
                                title: tabTitles[idx],
                                style: .ebony,
                                active: selectedTab == idx,
                                fullWidth: true,
                                fontSize: wide ? 12.2 : 10.5,
                                height: 38
                            ) {
                                if selectedTab == 2 && idx != 2 { stopTimerAndFlush() }
                                selectedTab = idx
                            }
                        }
                    }

                    // Scrollable body
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 14) {
                            switch selectedTab {
                            case 0: postureTab
                            case 1: bowTab
                            case 2: planTab
                            default: noteReadingTab
                            }
                        }
                        .padding(.top, 2)
                        .padding(.bottom, 26)
                    }
                }
                .frame(width: max(280, maxW))
                .padding(.top, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .onAppear {
            timerRemainingSec = presetMinutes(planPreset)[0] * 60
            makeQuiz()
        }
        .onDisappear { stopTimerAndFlush() }
        .onReceive(timerTick) { _ in
            guard timerRunning else { return }
            timerSessionSec += 1
            if timerRemainingSec > 1 {
                timerRemainingSec -= 1
            } else {
                flushTimerSeconds()
                doneBlocks.insert(timerBlockIdx)
                let mins = presetMinutes(planPreset)
                if timerBlockIdx < 3 {
                    timerBlockIdx += 1
                    timerRemainingSec = mins[timerBlockIdx] * 60
                } else {
                    timerRemainingSec = 0
                    timerRunning = false
                }
            }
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
            LuthierCard(featured: false, padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Keman Bakımı & Hazırlık Kontrol Listesi")
                        .font(.system(size: 16, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.gold)
                    ForEach(careItems.indices, id: \.self) { i in
                        let done = careChecks.contains(i)
                        Button {
                            if done { careChecks.remove(i) } else { careChecks.insert(i) }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(done ? ViorcaTheme.green : ViorcaTheme.muted)
                                Text(careItems[i])
                                    .font(.system(size: 13.5))
                                    .foregroundColor(done ? ViorcaTheme.muted : ViorcaTheme.ivory)
                                    .strikethrough(done)
                                    .multilineTextAlignment(.leading)
                                Spacer()
                            }
                            .padding(.vertical, 3)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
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
        let mins = presetMinutes(planPreset)
        let lessons = songs.filter { $0.isLesson }
        return VStack(spacing: 14) {
            // Daily 15/30/45 min timer card (matches GuideView.java)
            LuthierCard(featured: true, padding: 15) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("GÜNLÜK ÇALIŞMA ZAMANLAYICISI")
                                .font(.system(size: 9.5, weight: .bold))
                                .tracking(1.1)
                                .foregroundColor(ViorcaTheme.gold)
                            Text("Aşama \(timerBlockIdx + 1)/4  ·  \(stageNames[timerBlockIdx])")
                                .font(.system(size: 14.5, weight: .bold, design: .serif))
                                .foregroundColor(ViorcaTheme.ivory)
                        }
                        Spacer()
                        Text(String(format: "%02d:%02d", timerRemainingSec / 60, timerRemainingSec % 60))
                            .font(.system(size: 26, weight: .bold, design: .monospaced))
                            .foregroundColor(ViorcaTheme.gold)
                    }

                    HStack(spacing: 6) {
                        LuthierButton(title: "15 dk", style: .chip, active: planPreset == 0, fontSize: 11.5, height: 32) { selectPreset(0) }
                        LuthierButton(title: "30 dk", style: .chip, active: planPreset == 1, fontSize: 11.5, height: 32) { selectPreset(1) }
                        LuthierButton(title: "45 dk", style: .chip, active: planPreset == 2, fontSize: 11.5, height: 32) { selectPreset(2) }
                        Spacer()
                        LuthierButton(
                            title: timerRunning ? "Duraklat" : "Başlat",
                            systemImage: timerRunning ? "pause.fill" : "play.fill",
                            style: .brass,
                            fontSize: 12.5,
                            height: 34
                        ) {
                            timerRunning.toggle()
                            if !timerRunning { flushTimerSeconds() }
                        }
                    }

                    HStack(spacing: 6) {
                        ForEach(0..<4, id: \.self) { i in
                            let done = doneBlocks.contains(i)
                            let cur = i == timerBlockIdx
                            Text("\(i + 1). \(mins[i]) dk")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(done ? ViorcaTheme.green : (cur ? ViorcaTheme.gold : ViorcaTheme.muted))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .background(cur ? ViorcaTheme.gold.opacity(0.14) : Color.black.opacity(0.18))
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                    }
                }
            }

            // Curriculum lesson list
            VStack(alignment: .leading, spacing: 9) {
                Text("Adım Adım Çalışma Planı (\(lessons.count) ders)")
                    .font(.system(size: 15.5, weight: .bold, design: .serif))
                    .foregroundColor(ViorcaTheme.gold)
                ForEach(lessons) { lesson in
                    Button {
                        stopTimerAndFlush()
                        onSelectSong(lesson)
                    } label: {
                        LuthierCard(featured: false, padding: 12) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(lesson.title)
                                        .font(.system(size: 14.5, weight: .semibold, design: .serif))
                                        .foregroundColor(ViorcaTheme.ivory)
                                        .multilineTextAlignment(.leading)
                                    Text("\(lesson.group)  ·  \(lesson.tempo) BPM")
                                        .font(.system(size: 11.5))
                                        .foregroundColor(ViorcaTheme.dim)
                                }
                                Spacer()
                                if progress.isMastered(lesson.title) {
                                    Image(systemName: "checkmark.seal.fill")
                                        .foregroundColor(ViorcaTheme.green)
                                }
                                GoldChevron(color: ViorcaTheme.gold)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var noteReadingTab: some View {
        VStack(spacing: 14) {
            LuthierCard(featured: false, padding: 15) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Etkileşimli Dizek (Sol3 – La5)")
                        .font(.system(size: 16, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.gold)
                    Text("Notaya dokunarak gerçek akustik keman sesini dinle.")
                        .font(.system(size: 12))
                        .foregroundColor(ViorcaTheme.dim)

                    let sel = staffNotes[tappedNoteIdx]
                    singleNoteStaff(step: sel.step, color: ViorcaTheme.ink)
                        .frame(height: 110)
                        .background(LinearGradient(colors: [ViorcaTheme.lightTop, ViorcaTheme.lightBot], startPoint: .top, endPoint: .bottom))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ViorcaTheme.parchmentBorder, lineWidth: 1.2))

                    HStack {
                        Text(sel.name)
                            .font(.system(size: 22, weight: .bold, design: .serif))
                            .foregroundColor(ViorcaTheme.gold)
                        Text("·  \(sel.hand)")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(ViorcaTheme.ivory)
                        Spacer()
                        LuthierButton(title: "Tekrar Çal", systemImage: "speaker.wave.2.fill", style: .brass, fontSize: 12, height: 34) {
                            violin.playNote(midi: sel.midi, duration: 1.0)
                        }
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 7)], spacing: 7) {
                        ForEach(staffNotes.indices, id: \.self) { i in
                            let item = staffNotes[i]
                            let isSel = i == tappedNoteIdx
                            Button {
                                tappedNoteIdx = i
                                violin.playNote(midi: item.midi, duration: 0.9)
                            } label: {
                                VStack(spacing: 2) {
                                    Text(item.name).font(.system(size: 12.5, weight: .bold))
                                    Text(item.hand).font(.system(size: 9.5))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(isSel ? ViorcaTheme.gold : ViorcaTheme.panel)
                                .foregroundColor(isSel ? ViorcaTheme.inkDark : ViorcaTheme.ivory)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ViorcaTheme.border, lineWidth: 0.8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Mini Quiz
            LuthierCard(featured: false, padding: 15) {
                VStack(spacing: 11) {
                    HStack {
                        Text("Dizek Mini Test")
                            .font(.system(size: 16, weight: .bold, design: .serif))
                            .foregroundColor(ViorcaTheme.gold)
                        Spacer()
                        Text("Skor: \(quizScore)")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(ViorcaTheme.green)
                    }

                    singleNoteStaff(step: staffNotes[quizTargetIdx].step, color: ViorcaTheme.ink)
                        .frame(height: 114)
                        .background(LinearGradient(colors: [ViorcaTheme.lightTop, ViorcaTheme.lightBot], startPoint: .top, endPoint: .bottom))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ViorcaTheme.parchmentBorder, lineWidth: 1.2))

                    Text(quizFeedback)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(quizFeedback.hasPrefix("Doğru") ? ViorcaTheme.green : ViorcaTheme.ivory)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                        ForEach(quizOptions, id: \.self) { idx in
                            LuthierButton(title: staffNotes[idx].name, style: .ebony, fontSize: 14, height: 42) {
                                answerQuiz(idx)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
    }

    private func singleNoteStaff(step: Int, color: Color) -> some View {
        Canvas { ctx, size in
            let gap: CGFloat = 12.5
            let top: CGFloat = (size.height - gap * 4) / 2
            let baseY = top + gap * 4
            let stepPx = gap / 2

            for i in 0..<5 {
                let y = top + CGFloat(i) * gap
                var p = Path()
                p.move(to: CGPoint(x: 24, y: y))
                p.addLine(to: CGPoint(x: size.width - 24, y: y))
                ctx.stroke(p, with: .color(color.opacity(0.55)), lineWidth: 1)
            }
            ctx.draw(Text("𝄞").font(.system(size: 52)).foregroundColor(color), at: CGPoint(x: 42, y: top + gap * 2.15))

            let cx = size.width / 2 + 10
            let cy = baseY - CGFloat(step) * stepPx
            ctx.fill(Path(ellipseIn: CGRect(x: cx - 10, y: cy - 7, width: 20, height: 14)), with: .color(ViorcaTheme.colSol))

            var l = -2
            while l >= step {
                let ly = baseY - CGFloat(l) * stepPx
                var lp = Path()
                lp.move(to: CGPoint(x: cx - 16, y: ly))
                lp.addLine(to: CGPoint(x: cx + 16, y: ly))
                ctx.stroke(lp, with: .color(color.opacity(0.75)), lineWidth: 1.2)
                l -= 2
            }
            var h = 10
            while h <= step {
                let hy = baseY - CGFloat(h) * stepPx
                var hp = Path()
                hp.move(to: CGPoint(x: cx - 16, y: hy))
                hp.addLine(to: CGPoint(x: cx + 16, y: hy))
                ctx.stroke(hp, with: .color(color.opacity(0.75)), lineWidth: 1.2)
                h += 2
            }
        }
    }

    private func presetMinutes(_ preset: Int) -> [Int] {
        if preset == 0 { return [3, 4, 4, 4] }
        if preset == 2 { return [7, 10, 13, 15] }
        return [5, 7, 8, 10]
    }

    private func selectPreset(_ p: Int) {
        stopTimerAndFlush()
        planPreset = p
        timerBlockIdx = 0
        doneBlocks.removeAll()
        timerRemainingSec = presetMinutes(p)[0] * 60
    }

    private func stopTimerAndFlush() {
        timerRunning = false
        flushTimerSeconds()
    }

    private func flushTimerSeconds() {
        if timerSessionSec >= 3 {
            progress.addPracticeSeconds(timerSessionSec)
        }
        timerSessionSec = 0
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
        LuthierCard(featured: false, padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(.system(size: 16, weight: .bold, design: .serif))
                    .foregroundColor(ViorcaTheme.gold)
                if let uiImg = BundleAssets.image(imageName, ext: "jpg") {
                    Image(uiImage: uiImg)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity, minHeight: 260, maxHeight: 290)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ViorcaTheme.brass.opacity(0.45), lineWidth: 1))
                }
                Text(body)
                    .font(.system(size: 13.5))
                    .foregroundColor(ViorcaTheme.ivory)
                    .lineSpacing(3)
            }
        }
    }
}
