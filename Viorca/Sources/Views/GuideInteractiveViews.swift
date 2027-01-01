import SwiftUI

// MARK: - Reusable Exact Android Guide Card Components (`GuideView.java`)

struct GuideHeroCard: View {
    let imageName: String
    let badgeText: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let uiImg = BundleAssets.image(imageName, ext: "jpg") {
                Image(uiImage: uiImg)
                    .resizable()
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .frame(maxWidth: .infinity)
            } else {
                Color(hex: 0x1E1510)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .frame(maxWidth: .infinity)
            }
            LinearGradient(
                colors: [Color(hex: 0x16100C, alpha: 0.42), .clear, Color(hex: 0x16100C, alpha: 0.36)],
                startPoint: .top,
                endPoint: .bottom
            )
            Text(badgeText)
                .font(.system(size: 10.5, weight: .semibold))
                .tracking(0.9)
                .foregroundColor(ViorcaTheme.ivory)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(Color(hex: 0x1A120C, alpha: 0.80))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(ViorcaTheme.brass.opacity(0.68), lineWidth: 1))
                .padding(11)
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(ViorcaTheme.brass.opacity(0.45), lineWidth: 1.1))
        .shadow(color: .black.opacity(0.35), radius: 8, x: 0, y: 4)
    }
}

struct GuideStepCard: View {
    let heading: String
    let lead: String?
    let steps: [(title: String, detail: String)]

    var body: some View {
        LuthierCard(featured: false, padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                Text(heading)
                    .font(.system(size: 17, weight: .bold, design: .serif))
                    .foregroundColor(ViorcaTheme.ivory)
                if let lead, !lead.isEmpty {
                    Text(lead)
                        .font(.system(size: 12.5))
                        .foregroundColor(ViorcaTheme.dim)
                        .lineSpacing(2)
                }
                ForEach(steps.indices, id: \.self) { i in
                    if i > 0 {
                        Rectangle().fill(ViorcaTheme.brass.opacity(0.18)).frame(height: 1)
                    }
                    HStack(alignment: .top, spacing: 11) {
                        Text("\(i + 1)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(ViorcaTheme.inkDark)
                            .frame(width: 24, height: 24)
                            .background(ViorcaTheme.brass)
                            .clipShape(Circle())
                            .padding(.top, 1)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(steps[i].title)
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(ViorcaTheme.gold)
                            Text(steps[i].detail)
                                .font(.system(size: 12.5))
                                .foregroundColor(ViorcaTheme.dim)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }
}

struct GuideDoDontCard: View {
    let heading: String
    let pairs: [(wrong: String, right: String)]

    var body: some View {
        LuthierCard(featured: false, padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                Text(heading)
                    .font(.system(size: 17, weight: .bold, design: .serif))
                    .foregroundColor(ViorcaTheme.ivory)
                ForEach(pairs.indices, id: \.self) { i in
                    if i > 0 {
                        Rectangle().fill(ViorcaTheme.brass.opacity(0.16)).frame(height: 1)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .top, spacing: 8) {
                            Text("✗").font(.system(size: 13, weight: .bold)).foregroundColor(Color(hex: 0xF07878))
                            Text(pairs[i].wrong)
                                .font(.system(size: 12.5))
                                .foregroundColor(Color(hex: 0xF5B5B5))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        HStack(alignment: .top, spacing: 8) {
                            Text("✓").font(.system(size: 13, weight: .bold)).foregroundColor(Color(hex: 0x5AD98A))
                            Text(pairs[i].right)
                                .font(.system(size: 12.5))
                                .foregroundColor(ViorcaTheme.ivory)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }
}

struct GuideGlossaryCard: View {
    let heading: String
    let items: [(term: String, desc: String)]

    var body: some View {
        LuthierCard(featured: false, padding: 15) {
            VStack(alignment: .leading, spacing: 9) {
                Text(heading)
                    .font(.system(size: 17, weight: .bold, design: .serif))
                    .foregroundColor(ViorcaTheme.ivory)
                ForEach(items.indices, id: \.self) { i in
                    if i > 0 {
                        Rectangle().fill(ViorcaTheme.brass.opacity(0.15)).frame(height: 1)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(items[i].term)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(ViorcaTheme.gold)
                        Text(items[i].desc)
                            .font(.system(size: 12.2))
                            .foregroundColor(ViorcaTheme.dim)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

struct GuideCalloutCard: View {
    let heading: String
    let accent: Color
    let bodyText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(heading)
                .font(.system(size: 15, weight: .bold, design: .serif))
                .foregroundColor(accent)
            Text(bodyText)
                .font(.system(size: 12.5))
                .foregroundColor(ViorcaTheme.dim)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(hex: 0x251B12))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(accent.opacity(0.55), lineWidth: 1.1))
    }
}

// MARK: - Interactive 1st-Position Fingerboard Map (`GuideView.FingerboardMapView`)

struct FingerboardMapInteractiveView: View {
    @EnvironmentObject private var violin: ViolinSamplerEngine
    @State private var scaleOverlay = 0 // 0=Serbest, 1=Re Majör, 2=Hicaz(La), 3=Uşşak(La), 4=Rast(Sol)
    @State private var statusText = "♪  Dokun ve dinle · 1. pozisyon haritası"
    @State private var statusActive = false
    @State private var lastTappedKey: String = ""

    private let scaleNames = ["Serbest", "Re Majör", "Hicaz (La)", "Uşşak (La)", "Rast (Sol)"]
    private let strings: [(name: String, baseMidi: Int, color: Color)] = [
        ("SOL", 55, ViorcaTheme.colSol),
        ("RE", 62, ViorcaTheme.colRe),
        ("LA", 69, ViorcaTheme.colLa),
        ("Mİ", 76, ViorcaTheme.colMi)
    ]

    // Pitch classes for scale overlays & karar (tonic)
    private func scaleInfo() -> (pcs: Set<Int>, kararPC: Int?) {
        switch scaleOverlay {
        case 1: return ([2, 4, 6, 7, 9, 11, 1], 2)     // Re Majör (D)
        case 2: return ([9, 10, 1, 2, 4, 5, 7], 9)     // Hicaz (A)
        case 3: return ([9, 11, 0, 2, 4, 5, 7], 9)     // Uşşak (A)
        case 4: return ([7, 9, 11, 0, 2, 4, 6], 7)     // Rast (G)
        default: return ([], nil)
        }
    }

    var body: some View {
        LuthierCard(featured: false, padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                Text("1. Pozisyon Klavye Haritası (SOL · RE · LA · Mİ)")
                    .font(.system(size: 16.5, weight: .bold, design: .serif))
                    .foregroundColor(ViorcaTheme.ivory)
                Text("Bir notaya dokunarak gerçek keman sesini dinle veya basılı tutup kaydırarak kesintisiz glissando yap.")
                    .font(.system(size: 12.2))
                    .foregroundColor(ViorcaTheme.dim)

                // Scale / Makam selector chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(scaleNames.indices, id: \.self) { i in
                            LuthierButton(title: scaleNames[i], style: .chip, active: scaleOverlay == i, fontSize: 11, height: 32) {
                                scaleOverlay = i
                                if i == 0 {
                                    statusText = "♪  Dokun ve dinle · 1. pozisyon haritası"
                                    statusActive = false
                                } else {
                                    statusText = "★  \(scaleNames[i]) dizisi vurgulandı · Altın halka: karar sesi"
                                    statusActive = true
                                }
                            }
                        }
                    }
                }

                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let info = scaleInfo()

                    Canvas { ctx, size in
                        let left: CGFloat = 52
                        let right = size.width - 14
                        let boardW = right - left
                        let topY: CGFloat = 24
                        let boardH = size.height - 34
                        let rowH = boardH / 4

                        // Ebony fingerboard wood
                        ctx.fill(
                            Path(roundedRect: CGRect(x: left, y: topY, width: boardW, height: boardH), cornerRadius: 8),
                            with: .linearGradient(
                                Gradient(colors: [Color(hex: 0x2B1F17), Color(hex: 0x160F0B)]),
                                startPoint: CGPoint(x: left, y: topY),
                                endPoint: CGPoint(x: left, y: topY + boardH)
                            )
                        )
                        // Ivory nut (0)
                        ctx.fill(Path(CGRect(x: left - 3, y: topY, width: 6, height: boardH)), with: .color(ViorcaTheme.ivory.opacity(0.85)))
                        ctx.draw(Text("0").font(.system(size: 9.5, weight: .bold)).foregroundColor(ViorcaTheme.muted), at: CGPoint(x: left, y: 11))

                        // Semitone columns 1..7 (covers Geri 1, 1, Kapalı 2, 2, 3, İleri 3, 4)
                        let posLabels = ["1b", "1", "2b", "2", "3", "3#", "4"]
                        for semi in 1...7 {
                            let sx = left + boardW * (CGFloat(semi) / 7.5)
                            let major = (semi == 2 || semi == 4 || semi == 5 || semi == 7)
                            var line = Path()
                            line.move(to: CGPoint(x: sx, y: topY))
                            line.addLine(to: CGPoint(x: sx, y: topY + boardH))
                            ctx.stroke(line, with: .color(ViorcaTheme.brass.opacity(major ? 0.30 : 0.12)), lineWidth: major ? 1.1 : 0.7)
                            ctx.draw(Text(posLabels[semi - 1]).font(.system(size: 9, weight: major ? .bold : .regular)).foregroundColor(major ? ViorcaTheme.dim : ViorcaTheme.muted),
                                     at: CGPoint(x: sx, y: 11))
                        }

                        // Strings & interactive note dots
                        for (sIdx, st) in strings.enumerated() {
                            let sy = topY + rowH * (CGFloat(sIdx) + 0.5)
                            ctx.draw(Text(st.name).font(.system(size: 11.5, weight: .bold)).foregroundColor(st.color), at: CGPoint(x: 24, y: sy))
                            var sp = Path()
                            sp.move(to: CGPoint(x: left, y: sy))
                            sp.addLine(to: CGPoint(x: right, y: sy))
                            ctx.stroke(sp, with: .color(st.color.opacity(0.65)), lineWidth: CGFloat(3.0 - Double(sIdx) * 0.45))

                            for semi in 0...7 {
                                let midi = st.baseMidi + semi
                                let pc = midi % 12
                                let inScale = info.pcs.contains(pc)
                                let isKarar = (info.kararPC == pc)
                                let key = "\(sIdx)-\(semi)"
                                let isLast = (key == lastTappedKey)
                                let dx = semi == 0 ? left : (left + boardW * (CGFloat(semi) / 7.5))

                                if inScale || isLast || (scaleOverlay == 0 && (semi == 0 || semi == 2 || semi == 4 || semi == 5 || semi == 7)) {
                                    let r: CGFloat = isLast ? 11.5 : (isKarar ? 10.5 : (inScale ? 9.0 : 6.5))
                                    let fillCol: Color = isLast ? ViorcaTheme.gold : (isKarar ? ViorcaTheme.gold : (inScale ? st.color : st.color.opacity(0.38)))
                                    ctx.fill(Path(ellipseIn: CGRect(x: dx - r, y: sy - r, width: r * 2, height: r * 2)), with: .color(fillCol))
                                    if isKarar {
                                        ctx.stroke(Path(ellipseIn: CGRect(x: dx - r - 2.5, y: sy - r - 2.5, width: (r + 2.5) * 2, height: (r + 2.5) * 2)),
                                                   with: .color(ViorcaTheme.brassHi), lineWidth: 1.5)
                                    } else if inScale || isLast {
                                        ctx.stroke(Path(ellipseIn: CGRect(x: dx - r, y: sy - r, width: r * 2, height: r * 2)),
                                                   with: .color(ViorcaTheme.ivory.opacity(0.85)), lineWidth: 1.2)
                                    }
                                    if inScale || isLast {
                                        let shortName = PitchDetector.noteName(for: midi).replacingOccurrences(of: "3", with: "").replacingOccurrences(of: "4", with: "").replacingOccurrences(of: "5", with: "").replacingOccurrences(of: "6", with: "")
                                        ctx.draw(Text(shortName).font(.system(size: 7.2, weight: .bold)).foregroundColor(isKarar || isLast ? ViorcaTheme.inkDark : ViorcaTheme.ivory),
                                                 at: CGPoint(x: dx, y: sy))
                                    }
                                }
                            }
                        }
                    }
                    .overlay(
                        FingerboardTouchOverlay(
                            onTap: { pt in
                                let left: CGFloat = 52
                                let boardW = max(1, w - 66)
                                let topY: CGFloat = 24
                                let boardH = max(1, h - 34)
                                let sIdx = max(0, min(3, Int((pt.y - topY) / (boardH / 4))))
                                let normX = (pt.x - left) / boardW
                                let semi = max(0, min(7, Int((normX * 7.5).rounded())))
                                let st = strings[sIdx]
                                let midi = st.baseMidi + semi
                                lastTappedKey = "\(sIdx)-\(semi)"
                                let nName = PitchDetector.noteName(for: midi)
                                statusText = "♪  \(nName)  ·  \(st.name) teli  ·  \(semi == 0 ? "0 (Boş tel)" : "+\(semi) yarım ses")"
                                statusActive = true
                                violin.playNote(midi: midi, duration: 0.95)
                            },
                            onHoldStart: { pt in
                                let left: CGFloat = 52
                                let boardW = max(1, w - 66)
                                let topY: CGFloat = 24
                                let boardH = max(1, h - 34)
                                let sIdx = max(0, min(3, Int((pt.y - topY) / (boardH / 4))))
                                let semiFloat = max(0.0, min(7.0, Double((pt.x - left) / boardW) * 7.5))
                                let st = strings[sIdx]
                                let midiFloat = Double(st.baseMidi) + semiFloat
                                let semiInt = Int(semiFloat.rounded())
                                lastTappedKey = "\(sIdx)-\(semiInt)"
                                statusText = "≈  \(PitchDetector.noteName(for: st.baseMidi + semiInt))  ·  \(st.name) teli (Kaydırarak çal)"
                                statusActive = true
                                violin.startLiveNote(midi: midiFloat, openString: semiFloat < 0.25)
                            },
                            onHoldMove: { pt in
                                let left: CGFloat = 52
                                let boardW = max(1, w - 66)
                                let topY: CGFloat = 24
                                let boardH = max(1, h - 34)
                                let sIdx = max(0, min(3, Int((pt.y - topY) / (boardH / 4))))
                                let semiFloat = max(0.0, min(7.0, Double((pt.x - left) / boardW) * 7.5))
                                let st = strings[sIdx]
                                let midiFloat = Double(st.baseMidi) + semiFloat
                                let semiInt = Int(semiFloat.rounded())
                                lastTappedKey = "\(sIdx)-\(semiInt)"
                                statusText = "≈  \(PitchDetector.noteName(for: st.baseMidi + semiInt))  ·  \(st.name) teli"
                                violin.glideLiveNote(midi: midiFloat, openString: semiFloat < 0.25)
                            },
                            onHoldEnd: {
                                violin.stopLiveNote()
                            }
                        )
                    )
                }
                .frame(height: 208)
                .onDisappear { violin.stopLiveNote() }

                Text(statusText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(statusActive ? ViorcaTheme.gold : ViorcaTheme.brass)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(Color(hex: 0x1C140F))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ViorcaTheme.brass.opacity(0.35), lineWidth: 1))
            }
        }
    }
}

// MARK: - Animated Bow Pace Trainer (`GuideView.BowPaceTrainerView`)

struct BowPaceTrainerCardView: View {
    @EnvironmentObject private var metronome: MetronomeEngine
    @State private var beatsPerBow = 4
    @State private var bpm = 60
    @State private var running = false
    @State private var startDate = Date()
    @State private var lastBeatIndex = -1

    var body: some View {
        LuthierCard(featured: true, padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Canlı Yay Çekiş Kılavuzu (Π Aşağı / V Yukarı)")
                    .font(.system(size: 16.5, weight: .bold, design: .serif))
                    .foregroundColor(ViorcaTheme.ivory)
                Text("Ekrandaki yay imleciyle birebir aynı hızda çekerek topuk–uç dengesini ve eşit ses hacmini oturt.")
                    .font(.system(size: 12.2))
                    .foregroundColor(ViorcaTheme.dim)

                TimelineView(.animation(paused: !running)) { timeline in
                    let elapsed = running ? max(0, timeline.date.timeIntervalSince(startDate)) : 0
                    let totalBeats = elapsed * Double(bpm) / 60.0
                    let bowNum = Int(floor(totalBeats / Double(beatsPerBow)))
                    let downBow = (bowNum % 2 == 0)
                    let frac = (totalBeats.truncatingRemainder(dividingBy: Double(beatsPerBow))) / Double(beatsPerBow)
                    let pos = running ? (downBow ? frac : (1.0 - frac)) : 0.0
                    let curBeatInBow = Int(floor(totalBeats)) % beatsPerBow

                    VStack(spacing: 8) {
                        Canvas { ctx, size in
                            let bgRect = CGRect(x: 0, y: 0, width: size.width, height: size.height)
                            ctx.fill(Path(roundedRect: bgRect, cornerRadius: 12), with: .color(Color(hex: 0x1A120C)))
                            ctx.stroke(Path(roundedRect: bgRect.insetBy(dx: 0.75, dy: 0.75), cornerRadius: 12),
                                       with: .color(ViorcaTheme.brass.opacity(0.45)), lineWidth: 1)

                            let trackL: CGFloat = 24
                            let trackR = size.width - 24
                            let trackY = size.height * 0.50

                            // Zone labels
                            ctx.draw(Text("TOPUK").font(.system(size: 9.5, weight: .bold)).foregroundColor(ViorcaTheme.muted), at: CGPoint(x: trackL + 16, y: 18))
                            ctx.draw(Text("ORTA").font(.system(size: 9.5, weight: .bold)).foregroundColor(ViorcaTheme.muted), at: CGPoint(x: size.width * 0.5, y: 18))
                            ctx.draw(Text("UÇ").font(.system(size: 9.5, weight: .bold)).foregroundColor(ViorcaTheme.muted), at: CGPoint(x: trackR - 10, y: 18))

                            // Direction banner
                            let dirTxt = running ? (downBow ? "Π  AŞAĞI ÇEK →" : "←  V  YUKARI İT") : "Hazır · Başlat'a dokun"
                            ctx.draw(Text(dirTxt).font(.system(size: 12, weight: .bold)).foregroundColor(running ? ViorcaTheme.gold : ViorcaTheme.dim),
                                     at: CGPoint(x: size.width * 0.5, y: size.height - 16))

                            // Track rail
                            var rail = Path()
                            rail.move(to: CGPoint(x: trackL, y: trackY))
                            rail.addLine(to: CGPoint(x: trackR, y: trackY))
                            ctx.stroke(rail, with: .color(ViorcaTheme.brass.opacity(0.32)), style: StrokeStyle(lineWidth: 6, lineCap: .round))

                            // Beat ticks along track
                            for b in 0...beatsPerBow {
                                let tx = trackL + (trackR - trackL) * (CGFloat(b) / CGFloat(beatsPerBow))
                                var tk = Path(); tk.move(to: CGPoint(x: tx, y: trackY - 9)); tk.addLine(to: CGPoint(x: tx, y: trackY + 9))
                                ctx.stroke(tk, with: .color(ViorcaTheme.brass.opacity(0.45)), lineWidth: 1.1)
                            }

                            // Active gliding bow frog cursor
                            let cx = trackL + (trackR - trackL) * CGFloat(pos)
                            ctx.fill(Path(ellipseIn: CGRect(x: cx - 18, y: trackY - 18, width: 36, height: 36)),
                                     with: .color(ViorcaTheme.gold.opacity(0.24)))
                            ctx.fill(Path(ellipseIn: CGRect(x: cx - 11, y: trackY - 11, width: 22, height: 22)),
                                     with: .color(ViorcaTheme.gold))
                            ctx.stroke(Path(ellipseIn: CGRect(x: cx - 11, y: trackY - 11, width: 22, height: 22)),
                                       with: .color(ViorcaTheme.ivory), lineWidth: 2)
                            ctx.draw(Text(downBow ? "Π" : "V").font(.system(size: 11, weight: .bold)).foregroundColor(ViorcaTheme.inkDark),
                                     at: CGPoint(x: cx, y: trackY))
                        }
                        .frame(height: 108)
                        .onChange(of: Int(floor(totalBeats))) { newBeat in
                            if running && newBeat != lastBeatIndex {
                                lastBeatIndex = newBeat
                                metronome.playSingleClick(accent: curBeatInBow == 0)
                            }
                        }
                    }
                }

                // Beats per bow selector
                HStack(spacing: 6) {
                    ForEach([2, 4, 8], id: \.self) { b in
                        LuthierButton(title: "\(b) vuruş / yay", style: .ebony, active: beatsPerBow == b, fullWidth: true, fontSize: 11.5, height: 34) {
                            beatsPerBow = b
                            startDate = Date()
                            lastBeatIndex = -1
                        }
                    }
                }

                // BPM + Start/Stop
                HStack(spacing: 6) {
                    ForEach([45, 60, 75], id: \.self) { t in
                        LuthierButton(title: "\(t) BPM", style: .chip, active: bpm == t, fullWidth: true, fontSize: 11, height: 38) {
                            bpm = t
                            startDate = Date()
                            lastBeatIndex = -1
                        }
                    }
                    LuthierButton(title: running ? "■ Durdur" : "▶ Başlat", style: .brass, fullWidth: true, fontSize: 12.5, height: 38) {
                        running.toggle()
                        if running {
                            startDate = Date()
                            lastBeatIndex = -1
                        } else {
                            metronome.stop()
                        }
                    }
                }
            }
        }
        .onDisappear {
            running = false
            metronome.stop()
        }
    }
}

// MARK: - Sound Diagnostic Tool (`GuideView.buildSoundDiagnosticCard`)

struct SoundDiagnosticCardView: View {
    let onStartLesson: (String) -> Void
    @State private var selectedIdx = 0

    private let symptoms: [(label: String, cause: String, steps: String, lesson: String)] = [
        ("Cızırtı var",
         "Neden: Yaya aşırı baskı veya çok yavaş çekiş.",
         "1. İşaret parmağı baskısını yarıya indir; kol ağırlığını doğal bırak.\n2. Yayı köprü–klavye ortasına alıp bir tık daha hızlı çek.",
         "Boş tel alıştırması"),
        ("Ses havalı",
         "Neden: Yetersiz temas ağırlığı veya yayın klavyeye kayması.",
         "1. Yayı köprüye 1 cm yaklaştır ve tellere 90° paralel tut.\n2. Reçinenin yeterli olduğundan emin ol; işaret parmağıyla yumuşak ağırlık ver.",
         "Boş tel alıştırması"),
        ("Komşu tele çarpıyor",
         "Neden: Sağ dirsek yüksekliğinin tel açısına sabitlenmemesi.",
         "1. Çaldığın telin dirsek yüksekliğini aynada sabitle (SOL en yüksek, Mİ en alçak).\n2. Tel değiştirirken sadece bileği değil tüm kolu tek parça indir/kaldır.",
         "Tel geçişi · Komşu teller"),
        ("Yay zıplıyor",
         "Neden: Sert tutuş (düz başparmak/serçe) veya yay kıllarının aşırı gerginliği.",
         "1. Yay vidasını hafifçe gevşet (çubuk–kıl arası ~1 kalem kalınlığı).\n2. Sağ başparmağı ve serçeyi yuvarlak bük; yayın orta bölgesinde dur-kalk çalış.",
         "Ritimli boş tel (Dur-Kalk)")
    ]

    var body: some View {
        let cur = symptoms[selectedIdx]
        LuthierCard(featured: true, padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Hızlı Ses Sorunu Teşhis Aracı")
                    .font(.system(size: 16.5, weight: .bold, design: .serif))
                    .foregroundColor(ViorcaTheme.ivory)
                Text("Çalarken duyduğun sorunu seç; anında 2 adımlık düzeltme ve ilgili egzersizi aç.")
                    .font(.system(size: 12.2))
                    .foregroundColor(ViorcaTheme.dim)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(symptoms.indices, id: \.self) { i in
                        LuthierButton(title: symptoms[i].label, style: .ebony, active: selectedIdx == i, fullWidth: true, fontSize: 11.5, height: 36) {
                            selectedIdx = i
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(cur.cause)
                        .font(.system(size: 12.8, weight: .bold))
                        .foregroundColor(ViorcaTheme.gold)
                    Text(cur.steps)
                        .font(.system(size: 12.2))
                        .foregroundColor(ViorcaTheme.dim)
                        .lineSpacing(2.5)
                        .fixedSize(horizontal: false, vertical: true)
                    LuthierButton(title: "▶  \(cur.lesson)", style: .ebony, fullWidth: true, fontSize: 12.2, height: 38) {
                        onStartLesson(cur.lesson)
                    }
                }
                .padding(12)
                .background(Color(hex: 0x17110D))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ViorcaTheme.brass.opacity(0.35), lineWidth: 1))
            }
        }
    }
}

/// UIKit gesture overlay supporting tap + hold-and-glide glissando without blocking `ScrollView` drags.
private struct FingerboardTouchOverlay: UIViewRepresentable {
    let onTap: (CGPoint) -> Void
    let onHoldStart: (CGPoint) -> Void
    let onHoldMove: (CGPoint) -> Void
    let onHoldEnd: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        let lp = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        lp.minimumPressDuration = 0.14
        lp.allowableMovement = 24
        tap.require(toFail: lp)
        view.addGestureRecognizer(tap)
        view.addGestureRecognizer(lp)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject {
        var parent: FingerboardTouchOverlay
        init(_ parent: FingerboardTouchOverlay) { self.parent = parent }

        @objc func handleTap(_ gr: UITapGestureRecognizer) {
            guard gr.state == .ended, let v = gr.view else { return }
            parent.onTap(gr.location(in: v))
        }

        @objc func handleLongPress(_ gr: UILongPressGestureRecognizer) {
            guard let v = gr.view else { return }
            let pt = gr.location(in: v)
            switch gr.state {
            case .began: parent.onHoldStart(pt)
            case .changed: parent.onHoldMove(pt)
            case .ended, .cancelled, .failed: parent.onHoldEnd()
            default: break
            }
        }
    }
}
