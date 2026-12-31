import SwiftUI

enum SheetStyle: Int, CaseIterable, Identifiable {
    case original = 0
    case raw = 1
    case noteName = 2
    case noteFinger = 3
    case fingerOnly = 4

    var id: Int { rawValue }
    var label: String {
        switch self {
        case .original: return "Orijinal"
        case .raw: return "Ham Nota"
        case .noteName: return "Nota+İsim"
        case .noteFinger: return "Nota+Prm"
        case .fingerOnly: return "Parmak"
        }
    }
}

/// Bespoke Android-matching parchment practice studio with violin fingerboard,
/// sloped beams, legato slurs, bow marks, smooth gliding playhead, and luthier controls.
struct SheetPracticeView: View {
    let song: ScoreItem
    var onClose: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var progress: ProgressStore
    @EnvironmentObject private var mic: MicrophoneEngine
    @EnvironmentObject private var tone: ReferenceToneEngine
    @EnvironmentObject private var metronome: MetronomeEngine
    @EnvironmentObject private var recorder: SelfRecorderEngine
    @EnvironmentObject private var violin: ViolinSamplerEngine

    @State private var style: SheetStyle = .original
    @State private var isPlaying = false
    @State private var guideAudioOn = true
    @State private var tempo: Double
    @State private var startDate: Date?
    @State private var currentBeat: Double = 0
    @State private var practiceStart: Date?
    @State private var lastTriggeredIdx = -1
    @State private var droneMidi: Int? = nil

    @State private var heardCounts: [Int]
    @State private var hitCounts: [Int]
    @State private var summaryBanner = ""

    private let droneOptions: [(String, Int?)] = [("Kapalı", nil), ("Sol", 55), ("Re", 62), ("La", 69), ("Mi", 76)]

    init(song: ScoreItem, onClose: (() -> Void)? = nil) {
        self.song = song
        self.onClose = onClose
        _tempo = State(initialValue: Double(max(35, min(180, song.tempo))))
        _heardCounts = State(initialValue: Array(repeating: 0, count: song.notes.count))
        _hitCounts = State(initialValue: Array(repeating: 0, count: song.notes.count))
    }

    var body: some View {
        ZStack {
            ViorcaTheme.bg.ignoresSafeArea()

            VStack(spacing: 10) {
                topBar

                // Style selector chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(SheetStyle.allCases) { s in
                            LuthierButton(title: s.label, style: .chip, active: style == s, fontSize: 11.5, height: 32) {
                                style = s
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                }

                TimelineView(.animation(paused: !isPlaying)) { timeline in
                    let beat = computeBeat(now: timeline.date)
                    let activeIdx = song.noteIndex(at: beat)
                    let activeNote = song.notes.indices.contains(activeIdx) ? song.notes[activeIdx] : nil

                    VStack(spacing: 10) {
                        // Parchment sheet music card (exact Android PracticeView colors)
                        parchmentCard(beat: beat, activeIdx: activeIdx, activeNote: activeNote)
                            .padding(.horizontal, 14)

                        // Violin fingerboard card (exact Android string colors & wood gradient)
                        fingerboardCard(activeNote: activeNote)
                            .padding(.horizontal, 14)
                    }
                    .onChange(of: activeIdx) { newIdx in
                        handleNoteStep(newIdx)
                    }
                }

                if !summaryBanner.isEmpty {
                    Text(summaryBanner)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(ViorcaTheme.green)
                        .padding(.horizontal, 14)
                }

                bottomControls
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
            }
        }
        .onChange(of: tempo) { newVal in
            metronome.updateTempo(newVal)
        }
        .onChange(of: mic.detectedHz) { hz in
            guard isPlaying, hz > 0 else { return }
            let beat = computeBeat(now: Date())
            let idx = song.noteIndex(at: beat)
            guard song.notes.indices.contains(idx) else { return }
            let n = song.notes[idx]
            guard !n.isRest else { return }
            heardCounts[idx] += 1
            if PitchDetector.matches(hz: hz, targetMidi: n.midi) {
                hitCounts[idx] += 1
            }
        }
        .onDisappear { stopSession() }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            LuthierButton(title: "Geri", systemImage: "chevron.left", style: .chip, fontSize: 12, height: 34) {
                stopSession()
                if let onClose { onClose() } else { dismiss() }
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(song.title)
                    .font(.system(size: 17, weight: .bold, design: .serif))
                    .foregroundColor(ViorcaTheme.ivory)
                    .lineLimit(1)
                Text(song.tip.isEmpty ? "\(song.group)  ·  \(Int(tempo)) BPM" : song.tip)
                    .font(.system(size: 11))
                    .foregroundColor(ViorcaTheme.dim)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                progress.toggleFavorite(song.title)
            } label: {
                Image(systemName: progress.isFavorite(song.title) ? "heart.fill" : "heart")
                    .font(.system(size: 21))
                    .foregroundColor(progress.isFavorite(song.title) ? ViorcaTheme.gold : ViorcaTheme.muted)
                    .frame(width: 40, height: 36)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
    }

    private func parchmentCard(beat: Double, activeIdx: Int, activeNote: ScoreNote?) -> some View {
        VStack(spacing: 0) {
            // Subtle parchment top header strip
            HStack {
                if let n = activeNote {
                    Text(n.isRest ? "Es (Sus)" : n.name)
                        .font(.system(size: 18, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.ink)
                    if !n.hand.isEmpty {
                        Text("·  \(n.hand)")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(ViorcaTheme.stringColor(for: n.stringName))
                    }
                    Text("·  \(ScoreItem.formatBeats(n.beats)) vr")
                        .font(.system(size: 12))
                        .foregroundColor(ViorcaTheme.inkSoft)
                }
                Spacer()
                if mic.isListening && mic.detectedHz > 0, let n = activeNote, !n.isRest {
                    let cents = PitchDetector.cents(hz: mic.detectedHz, targetMidi: n.midi)
                    let ok = abs(cents) <= 40
                    Text(String(format: "%+.0f sent", cents))
                        .font(.system(size: 13, weight: .bold).monospacedDigit())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(ok ? ViorcaTheme.green.opacity(0.20) : ViorcaTheme.red.opacity(0.20))
                        .foregroundColor(ok ? ViorcaTheme.greenDeep : ViorcaTheme.redDeep)
                        .clipShape(Capsule())
                } else {
                    Text(String(format: "%.1f / %.0f vr", beat, song.length))
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundColor(ViorcaTheme.inkSoft)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                parchmentStaffCanvas(beat: beat, activeIdx: activeIdx)
                    .frame(width: max(880, CGFloat(song.notes.count) * 78 + 140), height: 248)
            }
        }
        .background(
            LinearGradient(
                colors: [ViorcaTheme.lightTop, ViorcaTheme.lightBot],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(ViorcaTheme.parchmentBorder, lineWidth: 1.5)
        )
        .shadow(color: .black.opacity(0.45), radius: 10, x: 0, y: 4)
    }

    private func parchmentStaffCanvas(beat: Double, activeIdx: Int) -> some View {
        Canvas { ctx, size in
            let staffTop: CGFloat = 62
            let lineGap: CGFloat = 13.5
            let stepPx: CGFloat = lineGap / 2
            let baseY = staffTop + lineGap * 4
            let leftPad: CGFloat = 94
            let xSpacing: CGFloat = 78

            // Warm highlight column for active note
            if let cur = song.notes.indices.contains(activeIdx) ? song.notes[activeIdx] : nil {
                let frac = max(0, min(1, (beat - cur.start) / max(0.05, cur.beats)))
                let activeX = leftPad + CGFloat(activeIdx) * xSpacing
                ctx.fill(
                    Path(roundedRect: CGRect(x: activeX - 30, y: 20, width: 60, height: size.height - 32), cornerRadius: 10),
                    with: .color(ViorcaTheme.amberZone.opacity(0.42))
                )

                // Continuous tempo-synced gliding playhead
                let cursorX = leftPad + (CGFloat(activeIdx) + CGFloat(frac)) * xSpacing
                var head = Path()
                head.move(to: CGPoint(x: cursorX, y: 18))
                head.addLine(to: CGPoint(x: cursorX, y: size.height - 16))
                ctx.stroke(head, with: .color(ViorcaTheme.gold), lineWidth: 2.6)
            }

            // 5 dark-ink staff lines (unless finger-only)
            if style != .fingerOnly {
                for i in 0..<5 {
                    let y = staffTop + CGFloat(i) * lineGap
                    var p = Path()
                    p.move(to: CGPoint(x: 20, y: y))
                    p.addLine(to: CGPoint(x: size.width - 20, y: y))
                    ctx.stroke(p, with: .color(ViorcaTheme.ink.opacity(0.55)), lineWidth: 1.0)
                }

                // Treble clef glyph & 4/4 time signature
                ctx.draw(Text("𝄞").font(.system(size: 56)).foregroundColor(ViorcaTheme.ink),
                         at: CGPoint(x: 36, y: staffTop + lineGap * 2.15))
                if style == .original {
                    ctx.draw(Text("4").font(.system(size: 18, weight: .bold, design: .serif)).foregroundColor(ViorcaTheme.ink),
                             at: CGPoint(x: 62, y: staffTop + lineGap * 1.0))
                    ctx.draw(Text("4").font(.system(size: 18, weight: .bold, design: .serif)).foregroundColor(ViorcaTheme.ink),
                             at: CGPoint(x: 62, y: staffTop + lineGap * 3.0))
                }
            }

            // Measure barlines & numbers in Original style
            if style == .original {
                var lastBar = 0
                for (idx, note) in song.notes.enumerated() {
                    let bar = Int(floor((note.start + 0.001) / 4.0))
                    if bar > lastBar {
                        lastBar = bar
                        let bx = leftPad + CGFloat(idx) * xSpacing - xSpacing * 0.5
                        var bp = Path()
                        bp.move(to: CGPoint(x: bx, y: staffTop))
                        bp.addLine(to: CGPoint(x: bx, y: baseY))
                        ctx.stroke(bp, with: .color(ViorcaTheme.ink.opacity(0.55)), lineWidth: 1.1)
                        ctx.draw(Text("\(bar + 1)").font(.system(size: 10, weight: .semibold)).foregroundColor(ViorcaTheme.inkSoft),
                                 at: CGPoint(x: bx + 8, y: staffTop - 13))
                    }
                }
                let fx = leftPad + CGFloat(song.notes.count) * xSpacing - 26
                var f1 = Path(); f1.move(to: CGPoint(x: fx, y: staffTop)); f1.addLine(to: CGPoint(x: fx, y: baseY))
                var f2 = Path(); f2.move(to: CGPoint(x: fx + 5, y: staffTop)); f2.addLine(to: CGPoint(x: fx + 5, y: baseY))
                ctx.stroke(f1, with: .color(ViorcaTheme.ink.opacity(0.75)), lineWidth: 1.2)
                ctx.stroke(f2, with: .color(ViorcaTheme.ink), lineWidth: 3.2)
            }

            // Sloped beams for adjacent eighth notes in Original style
            if style == .original {
                var i = 0
                while i + 1 < song.notes.count {
                    let a = song.notes[i], b = song.notes[i + 1]
                    if !a.isRest && !b.isRest && a.beats <= 0.6 && b.beats <= 0.6 {
                        let x1 = leftPad + CGFloat(i) * xSpacing
                        let x2 = leftPad + CGFloat(i + 1) * xSpacing
                        let y1 = baseY - CGFloat(a.step) * stepPx
                        let y2 = baseY - CGFloat(b.step) * stepPx
                        let up = (a.step + b.step) / 2 < 4
                        let sx1 = up ? x1 + 7.5 : x1 - 7.5
                        let sx2 = up ? x2 + 7.5 : x2 - 7.5
                        let sy1 = up ? y1 - 28 : y1 + 28
                        let sy2 = up ? y2 - 28 : y2 + 28
                        var beam = Path()
                        beam.move(to: CGPoint(x: sx1, y: sy1))
                        beam.addLine(to: CGPoint(x: sx2, y: sy2))
                        ctx.stroke(beam, with: .color(ViorcaTheme.ink), lineWidth: 3.6)
                        i += 2
                        continue
                    }
                    i += 1
                }
            }

            // Notes, rests, bow marks, feedback badges & labels
            for (idx, note) in song.notes.enumerated() {
                let x = leftPad + CGFloat(idx) * xSpacing
                let isActive = idx == activeIdx
                let eval = heardCounts[idx] >= 2 ? (hitCounts[idx] * 2 > heardCounts[idx] ? 1 : -1) : 0
                let noteColor: Color = eval > 0 ? ViorcaTheme.greenDeep : (eval < 0 ? ViorcaTheme.redDeep : (style == .original ? ViorcaTheme.ink : ViorcaTheme.stringColor(for: note.stringName)))

                // Bow mark Π / V above staff
                if !note.isRest {
                    ctx.draw(Text(idx % 2 == 0 ? "Π" : "V").font(.system(size: 11, weight: .bold)).foregroundColor(ViorcaTheme.inkSoft),
                             at: CGPoint(x: x, y: staffTop - 26))
                }

                // Result dot badge
                if eval != 0 {
                    let bColor = eval > 0 ? ViorcaTheme.greenDeep : ViorcaTheme.redDeep
                    ctx.fill(Path(ellipseIn: CGRect(x: x - 6, y: staffTop - 44, width: 12, height: 12)), with: .color(bColor))
                    ctx.draw(Text(eval > 0 ? "✓" : "×").font(.system(size: 8.5, weight: .bold)).foregroundColor(ViorcaTheme.lightTop),
                             at: CGPoint(x: x, y: staffTop - 38))
                }

                if style == .fingerOnly {
                    let label = note.isRest ? "Es" : (note.finger.isEmpty ? note.name : note.finger)
                    let bg = isActive ? ViorcaTheme.gold : ViorcaTheme.stringColor(for: note.stringName)
                    ctx.fill(Path(roundedRect: CGRect(x: x - 22, y: staffTop + 10, width: 44, height: 44), cornerRadius: 11),
                             with: .color(bg.opacity(isActive ? 1.0 : 0.16)))
                    ctx.stroke(Path(roundedRect: CGRect(x: x - 22, y: staffTop + 10, width: 44, height: 44), cornerRadius: 11),
                               with: .color(bg), lineWidth: 1.5)
                    ctx.draw(Text(label).font(.system(size: 18, weight: .bold)).foregroundColor(isActive ? ViorcaTheme.inkDark : ViorcaTheme.ink),
                             at: CGPoint(x: x, y: staffTop + 32))
                } else if note.isRest {
                    ctx.draw(Text("𝄽").font(.system(size: 28)).foregroundColor(ViorcaTheme.inkSoft),
                             at: CGPoint(x: x, y: staffTop + lineGap * 2))
                } else {
                    let y = baseY - CGFloat(note.step) * stepPx
                    let rect = CGRect(x: x - 8, y: y - 5.5, width: 16, height: 11)
                    if note.beats >= 2.0 {
                        ctx.stroke(Path(ellipseIn: rect), with: .color(noteColor), lineWidth: 2.2)
                    } else {
                        ctx.fill(Path(ellipseIn: rect), with: .color(noteColor))
                    }
                    if note.beats < 4.0 {
                        var sp = Path()
                        let up = note.step < 4
                        let sx = up ? x + 7.5 : x - 7.5
                        sp.move(to: CGPoint(x: sx, y: y))
                        sp.addLine(to: CGPoint(x: sx, y: up ? y - 28 : y + 28))
                        ctx.stroke(sp, with: .color(noteColor), lineWidth: 1.5)
                    }
                    // Ledger lines below E4
                    var lStep = -2
                    while lStep >= note.step {
                        let ly = baseY - CGFloat(lStep) * stepPx
                        var lp = Path()
                        lp.move(to: CGPoint(x: x - 12, y: ly))
                        lp.addLine(to: CGPoint(x: x + 12, y: ly))
                        ctx.stroke(lp, with: .color(ViorcaTheme.ink.opacity(0.65)), lineWidth: 1.0)
                        lStep -= 2
                    }
                }

                // Bottom labels clearly below Sol3 ledger lines (no lyric overlap)
                if style == .noteName || style == .original {
                    ctx.draw(Text(note.name).font(.system(size: 10.5, weight: .bold)).foregroundColor(isActive ? ViorcaTheme.colSol : ViorcaTheme.ink),
                             at: CGPoint(x: x, y: baseY + 52))
                }
                if (style == .noteFinger || style == .original) && !note.finger.isEmpty {
                    ctx.draw(Text(note.finger).font(.system(size: 10, weight: .semibold)).foregroundColor(ViorcaTheme.stringColor(for: note.stringName)),
                             at: CGPoint(x: x, y: baseY + 67))
                }
                if !note.lyric.isEmpty {
                    ctx.draw(Text(note.lyric).font(.system(size: 10, weight: .medium)).foregroundColor(ViorcaTheme.inkSoft),
                             at: CGPoint(x: x, y: baseY + 84))
                }
                ctx.draw(Text("\(ScoreItem.formatBeats(note.beats)) vr").font(.system(size: 9)).foregroundColor(ViorcaTheme.inkSoft.opacity(0.8)),
                         at: CGPoint(x: x, y: baseY + 99))
            }
        }
    }

    /// Bespoke ebony violin fingerboard mirroring Android `PracticeView` lower panel.
    private func fingerboardCard(activeNote: ScoreNote?) -> some View {
        let strings: [(name: String, color: Color)] = [
            ("SOL", ViorcaTheme.colSol),
            ("RE", ViorcaTheme.colRe),
            ("LA", ViorcaTheme.colLa),
            ("Mİ", ViorcaTheme.colMi)
        ]

        return VStack(spacing: 6) {
            Canvas { ctx, size in
                let left: CGFloat = 52
                let right: CGFloat = size.width - 20
                let boardW = right - left
                let topY: CGFloat = 18
                let rowH: CGFloat = (size.height - 32) / 4

                // Dark ebony wood fingerboard background
                ctx.fill(Path(roundedRect: CGRect(x: left, y: topY - 4, width: boardW, height: size.height - 24), cornerRadius: 8),
                         with: .linearGradient(Gradient(colors: [Color(hex: 0x261B15), Color(hex: 0x160F0B)]),
                                               startPoint: CGPoint(x: left, y: topY - 4),
                                               endPoint: CGPoint(x: left, y: size.height - 10)))

                // Nut bar (0 open position)
                ctx.fill(Path(CGRect(x: left, y: topY - 4, width: 5, height: size.height - 24)),
                         with: .color(ViorcaTheme.ivory.opacity(0.8)))

                // Guide position markers (1, 2, 3, 4)
                for f in 1...4 {
                    let fx = left + boardW * (CGFloat(f) / 4.6)
                    var guide = Path()
                    guide.move(to: CGPoint(x: fx, y: topY - 2))
                    guide.addLine(to: CGPoint(x: fx, y: size.height - 12))
                    ctx.stroke(guide, with: .color(ViorcaTheme.brass.opacity(0.22)), lineWidth: 1)
                    ctx.draw(Text("\(f)").font(.system(size: 9, weight: .bold)).foregroundColor(ViorcaTheme.muted),
                             at: CGPoint(x: fx, y: 8))
                }

                // 4 strings
                for (i, s) in strings.enumerated() {
                    let sy = topY + rowH * (CGFloat(i) + 0.5)
                    let isActiveStr = activeNote?.stringName.uppercased() == s.name || (s.name == "Mİ" && activeNote?.stringName.uppercased() == "MI")
                    ctx.draw(Text(s.name).font(.system(size: 11, weight: .bold)).foregroundColor(isActiveStr ? s.color : ViorcaTheme.dim),
                             at: CGPoint(x: 24, y: sy))

                    var line = Path()
                    line.move(to: CGPoint(x: left, y: sy))
                    line.addLine(to: CGPoint(x: right, y: sy))
                    ctx.stroke(line, with: .color(isActiveStr ? s.color : ViorcaTheme.dim.opacity(0.35)), lineWidth: isActiveStr ? 2.8 : 1.4)

                    // Active finger dot
                    if isActiveStr, let n = activeNote, !n.isRest {
                        let fNum = Int(n.finger.prefix(1)) ?? 0
                        let fx = fNum == 0 ? left + 2.5 : (left + boardW * (CGFloat(min(4, fNum)) / 4.6))
                        let r: CGFloat = 11
                        ctx.fill(Path(ellipseIn: CGRect(x: fx - r, y: sy - r, width: r * 2, height: r * 2)),
                                 with: .color(s.color))
                        ctx.stroke(Path(ellipseIn: CGRect(x: fx - r, y: sy - r, width: r * 2, height: r * 2)),
                                   with: .color(ViorcaTheme.ivory), lineWidth: 2)
                        ctx.draw(Text("\(fNum)").font(.system(size: 11, weight: .bold)).foregroundColor(ViorcaTheme.ivory),
                                 at: CGPoint(x: fx, y: sy))
                    }
                }
            }
            .frame(height: 122)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color(hex: 0x1E1510))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(ViorcaTheme.border, lineWidth: 1))
    }

    private var bottomControls: some View {
        LuthierCard(featured: false, padding: 11) {
            VStack(spacing: 9) {
                HStack(spacing: 8) {
                    LuthierButton(
                        title: isPlaying ? "Duraklat" : "Başlat",
                        systemImage: isPlaying ? "pause.fill" : "play.fill",
                        style: .brass,
                        fontSize: 14,
                        height: 42,
                        action: togglePlayback
                    )

                    LuthierButton(title: "", systemImage: "backward.end.fill", style: .icon, height: 42, action: resetPlayback)

                    LuthierButton(
                        title: "Keman",
                        systemImage: guideAudioOn ? "speaker.wave.2.fill" : "speaker.slash.fill",
                        style: .chip,
                        active: guideAudioOn,
                        fontSize: 11.5,
                        height: 42
                    ) { guideAudioOn.toggle() }

                    LuthierButton(
                        title: "Metronom",
                        systemImage: "metronome",
                        style: .chip,
                        active: metronome.isEnabled,
                        fontSize: 11.5,
                        height: 42
                    ) {
                        if metronome.isEnabled { metronome.stop() } else { metronome.start(bpm: tempo) }
                    }

                    Spacer()

                    Menu {
                        ForEach(droneOptions, id: \.0) { label, midi in
                            Button(label) {
                                droneMidi = midi
                                if let m = midi { tone.startDrone(midi: m) } else { tone.stopDrone() }
                            }
                        }
                    } label: {
                        let dName = droneOptions.first { $0.1 == droneMidi }?.0 ?? "Kapalı"
                        Text("Dem: \(dName)")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(droneMidi == nil ? ViorcaTheme.ivory : ViorcaTheme.gold)
                            .padding(.horizontal, 10)
                            .frame(height: 36)
                            .background(ViorcaTheme.ebonyTop)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(ViorcaTheme.brass.opacity(0.5), lineWidth: 1))
                    }

                    LuthierButton(
                        title: recorder.isRecording ? "Dur" : "Kayıt",
                        systemImage: recorder.isRecording ? "stop.circle.fill" : "record.circle",
                        style: .chip,
                        active: recorder.isRecording,
                        fontSize: 11.5,
                        height: 36
                    ) {
                        if recorder.isRecording { recorder.stopRecording() } else { recorder.startRecording() }
                    }

                    if recorder.hasRecording {
                        LuthierButton(
                            title: "",
                            systemImage: recorder.isPlaying ? "stop.fill" : "play.fill",
                            style: .icon,
                            height: 36
                        ) {
                            if recorder.isPlaying { recorder.stopPlayback() } else { recorder.playRecording() }
                        }
                    }
                }

                HStack(spacing: 10) {
                    Text("Tempo: \(Int(tempo)) BPM")
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundColor(ViorcaTheme.dim)
                        .frame(width: 108, alignment: .leading)
                    Slider(value: $tempo, in: 35...180, step: 1)
                        .tint(ViorcaTheme.gold)
                }
            }
        }
    }

    private func computeBeat(now: Date) -> Double {
        guard isPlaying, let startDate else { return currentBeat }
        let elapsed = now.timeIntervalSince(startDate)
        return min(song.length, currentBeat + elapsed * (tempo / 60.0))
    }

    private func handleNoteStep(_ idx: Int) {
        guard isPlaying, idx != lastTriggeredIdx, song.notes.indices.contains(idx) else { return }
        lastTriggeredIdx = idx
        let note = song.notes[idx]
        if guideAudioOn && !note.isRest {
            let dur = max(0.25, note.beats * (60.0 / tempo))
            violin.playNote(midi: note.midi, duration: dur)
        }
        if idx == song.notes.count - 1 {
            let delay = max(0.3, note.beats * (60.0 / tempo))
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                if isPlaying && lastTriggeredIdx == idx { finishRun() }
            }
        }
    }

    private func togglePlayback() {
        if isPlaying {
            if let s = startDate {
                currentBeat = min(song.length, currentBeat + Date().timeIntervalSince(s) * (tempo / 60.0))
            }
            isPlaying = false
            startDate = nil
            mic.stop()
            violin.stop()
        } else {
            if currentBeat >= song.length {
                currentBeat = 0
                heardCounts = Array(repeating: 0, count: song.notes.count)
                hitCounts = Array(repeating: 0, count: song.notes.count)
                summaryBanner = ""
            }
            lastTriggeredIdx = -1
            startDate = Date()
            if practiceStart == nil { practiceStart = Date() }
            isPlaying = true
            mic.start()
        }
    }

    private func resetPlayback() {
        isPlaying = false
        startDate = nil
        currentBeat = 0
        lastTriggeredIdx = -1
        summaryBanner = ""
        heardCounts = Array(repeating: 0, count: song.notes.count)
        hitCounts = Array(repeating: 0, count: song.notes.count)
        mic.stop()
        violin.stop()
    }

    private func finishRun() {
        isPlaying = false
        startDate = nil
        mic.stop()
        var good = 0, total = 0
        for i in song.notes.indices where !song.notes[i].isRest {
            total += 1
            if heardCounts[i] >= 2 && hitCounts[i] * 2 > heardCounts[i] { good += 1 }
        }
        let pct = total == 0 ? 0 : Int((Double(good) * 100.0 / Double(total)).rounded())
        progress.recordResult(song.title, percent: pct)
        summaryBanner = "Tamamlandı · Başarı: %\(pct) (\(good)/\(total) nota)"
    }

    private func stopSession() {
        isPlaying = false
        startDate = nil
        mic.stop()
        metronome.stop()
        tone.stopDrone()
        violin.stop()
        recorder.stopRecording()
        recorder.stopPlayback()
        if let ps = practiceStart {
            progress.addPracticeSeconds(Int(Date().timeIntervalSince(ps)))
            practiceStart = nil
        }
    }
}
