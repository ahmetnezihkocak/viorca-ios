import SwiftUI

enum StudyMode: Int, CaseIterable, Identifiable {
    case practice = 0
    case flow = 1
    case listen = 2
    case sheet = 3
    case read = 4

    var id: Int { rawValue }
    var label: String {
        switch self {
        case .practice: return "Alıştırma"
        case .flow: return "Akış"
        case .listen: return "Dinle"
        case .sheet: return "Nota"
        case .read: return "Oku"
        }
    }
    var isA4Sheet: Bool { self == .sheet || self == .read }
}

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

/// Exact SwiftUI port of Android `MainActivity.layout()` + `PracticeView.java` + `SheetView.java`.
struct SheetPracticeView: View {
    let song: ScoreItem
    var songs: [ScoreItem] = []
    var onSelectSong: ((ScoreItem) -> Void)? = nil
    var onOpenGuide: (() -> Void)? = nil
    var onClose: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var progress: ProgressStore
    @EnvironmentObject private var mic: MicrophoneEngine
    @EnvironmentObject private var tone: ReferenceToneEngine
    @EnvironmentObject private var metronome: MetronomeEngine
    @EnvironmentObject private var recorder: SelfRecorderEngine
    @EnvironmentObject private var violin: ViolinSamplerEngine

    @State private var studyMode: StudyMode = .practice
    @State private var style: SheetStyle = .original
    @State private var colorStrings = true
    @State private var isPlaying = false
    @State private var guideAudioOn = true
    @State private var tempo: Double
    @State private var startDate: Date?
    @State private var currentBeat: Double = 0
    @State private var sliderBeat: Double = 0
    @State private var isScrubbing = false
    @State private var practiceStart: Date?
    @State private var lastTriggeredIdx = -1
    @State private var droneMidi: Int? = nil

    @State private var showSettings = false
    @State private var showSongPicker = false

    @State private var heardCounts: [Int]
    @State private var hitCounts: [Int]
    @State private var summaryBanner = ""

    private let droneOptions: [(String, Int?)] = [("Kapalı", nil), ("Sol", 55), ("Re", 62), ("La", 69), ("Mi", 76)]

    // Per-song time signature heuristic matching Android `SheetView.java#L226-238`
    private var timeSig: (num: Int, den: Int, barBeats: Double) {
        let t = song.title
        if t.contains("Menuet") || t.contains("Fikrimin") || t.contains("3/4") {
            return (3, 4, 3.0)
        } else if t.contains("Harmandalı") || t.contains("9/8") {
            return (9, 8, 4.5)
        } else if t.contains("Sarı Gelin") || t.contains("10/8") {
            return (10, 8, 5.0)
        } else if t.contains("2/4") {
            return (2, 4, 2.0)
        }
        return (4, 4, 4.0)
    }

    init(
        song: ScoreItem,
        songs: [ScoreItem] = [],
        onSelectSong: ((ScoreItem) -> Void)? = nil,
        onOpenGuide: (() -> Void)? = nil,
        onClose: (() -> Void)? = nil
    ) {
        self.song = song
        self.songs = songs
        self.onSelectSong = onSelectSong
        self.onOpenGuide = onOpenGuide
        self.onClose = onClose
        _tempo = State(initialValue: Double(max(35, min(180, song.tempo))))
        _heardCounts = State(initialValue: Array(repeating: 0, count: song.notes.count))
        _hitCounts = State(initialValue: Array(repeating: 0, count: song.notes.count))
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscapeWide = geo.size.width >= 760 && geo.size.width > geo.size.height

            ZStack {
                ViorcaTheme.bg.ignoresSafeArea()

                TimelineView(.animation(paused: !isPlaying)) { timeline in
                    let beat = isScrubbing ? sliderBeat : computeBeat(now: timeline.date)
                    let activeIdx = song.noteIndex(at: beat)
                    let activeNote = song.notes.indices.contains(activeIdx) ? song.notes[activeIdx] : nil

                    Group {
                        if isLandscapeWide {
                            HStack(spacing: 16) {
                                mainStage(beat: beat, activeIdx: activeIdx, activeNote: activeNote, availW: geo.size.width - 334)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                                VStack(spacing: 10) {
                                    headerBar
                                    modeStrip
                                    if studyMode.isA4Sheet {
                                        styleChipStrip
                                    }
                                    Spacer()
                                    if !summaryBanner.isEmpty {
                                        Text(summaryBanner)
                                            .font(.system(size: 12.5, weight: .bold))
                                            .foregroundColor(ViorcaTheme.green)
                                            .multilineTextAlignment(.center)
                                    }
                                    liveStatusStrip(activeNote: activeNote, beat: beat, activeIdx: activeIdx)
                                    if studyMode != .read {
                                        progressBar(beat: beat, activeIdx: activeIdx)
                                        bottomControls
                                    } else {
                                        readModeFooter
                                    }
                                }
                                .frame(width: 290)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                        } else {
                            VStack(spacing: 8) {
                                headerBar
                                modeStrip
                                if studyMode.isA4Sheet {
                                    styleChipStrip
                                }
                                mainStage(beat: beat, activeIdx: activeIdx, activeNote: activeNote, availW: geo.size.width - 28)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                                if !summaryBanner.isEmpty {
                                    Text(summaryBanner)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(ViorcaTheme.green)
                                }
                                liveStatusStrip(activeNote: activeNote, beat: beat, activeIdx: activeIdx)
                                if studyMode != .read {
                                    progressBar(beat: beat, activeIdx: activeIdx)
                                    bottomControls
                                } else {
                                    readModeFooter
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.top, 8)
                            .padding(.bottom, 10)
                        }
                    }
                    .onChange(of: activeIdx) { newIdx in
                        handleNoteStep(newIdx)
                    }
                }
            }
        }
        .sheet(isPresented: $showSettings) { settingsSheet }
        .fullScreenCover(isPresented: $showSongPicker) {
            LibraryView(
                songs: songs,
                onSelect: { next in
                    showSongPicker = false
                    stopSession()
                    onSelectSong?(next)
                },
                onClose: { showSongPicker = false }
            )
        }
        .onChange(of: tempo) { newVal in
            metronome.updateTempo(newVal)
        }
        .onChange(of: mic.detectedHz) { hz in
            guard isPlaying, studyMode != .listen, studyMode != .read, hz > 0 else { return }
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

    // MARK: - Top Header & Strips (exact Android MainActivity.java#L1271-1320)

    private var headerBar: some View {
        HStack(spacing: 8) {
            LuthierButton(title: "←", style: .icon, fontSize: 19, height: 44) {
                stopSession()
                if let onClose { onClose() } else { dismiss() }
            }
            .frame(width: 44)

            Button {
                if !songs.isEmpty { showSongPicker = true }
            } label: {
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(song.title)  ▾")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(ViorcaTheme.ivory)
                        .lineLimit(1)
                    let droneTag = droneMidi.flatMap { m in droneOptions.first { $0.1 == m }?.0 }.map { "  ·  Dem: \($0)" } ?? ""
                    Text("\(studyMode.label)  ·  \(Int(tempo)) BPM  ·  \(timeSig.num)/\(timeSig.den)\(droneTag)")
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: 0xC9B79F))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .frame(height: 46)
                .background(
                    LinearGradient(colors: [Color(hex: 0x281C14), Color(hex: 0x1B130E)], startPoint: .top, endPoint: .bottom)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(hex: 0x7A5832), lineWidth: 1))
            }
            .buttonStyle(.plain)

            LuthierButton(title: "⚙", style: .icon, fontSize: 18, height: 44) {
                showSettings = true
            }
            .frame(width: 44)
        }
    }

    private var modeStrip: some View {
        HStack(spacing: 5) {
            ForEach(StudyMode.allCases) { m in
                LuthierButton(
                    title: m.label,
                    style: .chip,
                    active: studyMode == m,
                    fontSize: 11,
                    height: 34
                ) {
                    if m == .read { stopAudioOnly() }
                    studyMode = m
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var styleChipStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(SheetStyle.allCases) { s in
                    LuthierButton(title: s.label, style: .chip, active: style == s, fontSize: 11, height: 30) {
                        style = s
                    }
                }
            }
        }
    }

    // MARK: - Main Stage (A4 vertical sheet vs Practice card + Fingerboard)

    @ViewBuilder
    private func mainStage(beat: Double, activeIdx: Int, activeNote: ScoreNote?, availW: CGFloat) -> some View {
        if studyMode.isA4Sheet {
            verticalA4Sheet(beat: beat, activeIdx: activeIdx, availW: max(300, availW))
        } else {
            VStack(spacing: 10) {
                practiceStripCard(beat: beat, activeIdx: activeIdx, activeNote: activeNote)
                    .frame(maxHeight: .infinity)
                fingerboardCard(activeNote: activeNote)
            }
        }
    }

    // Vertical A4 parchment multi-system sheet matching Android `SheetView.java`
    private func verticalA4Sheet(beat: Double, activeIdx: Int, availW: CGFloat) -> some View {
        let paperW = min(availW, 680)
        let systems = buildSystems(paperW: paperW)
        let rowH: CGFloat = style == .original ? 114 : (style == .raw ? 96 : (style == .noteFinger ? 128 : 112))
        let headerH: CGFloat = 78
        let totalH = headerH + CGFloat(systems.count) * rowH + 40

        return ScrollView(.vertical, showsIndicators: true) {
            Canvas { ctx, size in
                // A4 parchment paper background
                let paperRect = CGRect(x: 0, y: 0, width: size.width, height: size.height)
                ctx.fill(
                    Path(roundedRect: paperRect, cornerRadius: 12),
                    with: .linearGradient(
                        Gradient(colors: [Color(hex: 0xFBF6EB), Color(hex: 0xF4EBD8)]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )
                ctx.stroke(Path(roundedRect: paperRect.insetBy(dx: 0.75, dy: 0.75), cornerRadius: 12),
                           with: .color(Color(hex: 0xCCB593)), lineWidth: 1.5)

                // A4 Title & Tempo Header
                ctx.draw(
                    Text(song.title).font(.system(size: 19, weight: .bold, design: .serif)).foregroundColor(ViorcaTheme.ink),
                    at: CGPoint(x: size.width / 2, y: 26)
                )
                ctx.draw(
                    Text("♩ = \(Int(tempo)) BPM  ·  \(timeSig.num)/\(timeSig.den)  ·  \(song.group.isEmpty ? "Viorca" : song.group)")
                        .font(.system(size: 11.5)).foregroundColor(ViorcaTheme.inkSoft),
                    at: CGPoint(x: size.width / 2, y: 48)
                )
                var rule = Path()
                rule.move(to: CGPoint(x: 24, y: 64))
                rule.addLine(to: CGPoint(x: size.width - 24, y: 64))
                ctx.stroke(rule, with: .color(Color(hex: 0xC2A77D)), lineWidth: 1.0)

                let lineGap: CGFloat = 9.5
                let stepPx: CGFloat = lineGap / 2

                for (rIdx, sys) in systems.enumerated() {
                    let rowTop = headerH + CGFloat(rIdx) * rowH
                    let staffTop = rowTop + 26
                    let baseY = staffTop + lineGap * 4
                    let contentL: CGFloat = style == .fingerOnly ? 22 : (rIdx == 0 ? 58 : 40)
                    let contentR: CGFloat = size.width - 18

                    // Measure number at system start
                    if style == .original {
                        ctx.draw(Text("\(sys.firstBar)").font(.system(size: 9.5, weight: .semibold)).foregroundColor(ViorcaTheme.inkSoft),
                                 at: CGPoint(x: contentL - 10, y: staffTop - 10))
                    }

                    // 5 staff lines
                    if style != .fingerOnly {
                        for i in 0..<5 {
                            let y = staffTop + CGFloat(i) * lineGap
                            var p = Path()
                            p.move(to: CGPoint(x: 18, y: y))
                            p.addLine(to: CGPoint(x: contentR, y: y))
                            ctx.stroke(p, with: .color(Color(hex: 0x7F6E5B)), lineWidth: 0.9)
                        }
                        // Treble clef
                        ctx.draw(Text("𝄞").font(.system(size: 38)).foregroundColor(ViorcaTheme.ink),
                                 at: CGPoint(x: 28, y: staffTop + lineGap * 2.2))
                        // Stacked time signature on first system
                        if rIdx == 0 && style == .original {
                            ctx.draw(Text("\(timeSig.num)").font(.system(size: 13.5, weight: .bold, design: .serif)).foregroundColor(ViorcaTheme.ink),
                                     at: CGPoint(x: 47, y: staffTop + lineGap * 1.05))
                            ctx.draw(Text("\(timeSig.den)").font(.system(size: 13.5, weight: .bold, design: .serif)).foregroundColor(ViorcaTheme.ink),
                                     at: CGPoint(x: 47, y: staffTop + lineGap * 3.0))
                        }
                    }

                    // Draw barlines inside system
                    var prevBar = -1
                    for item in sys.items {
                        let bar = Int(floor((song.notes[item.idx].start + 0.01) / timeSig.barBeats))
                        if prevBar >= 0 && bar != prevBar && style != .fingerOnly {
                            let bx = item.x - 10
                            var bp = Path()
                            bp.move(to: CGPoint(x: bx, y: staffTop))
                            bp.addLine(to: CGPoint(x: bx, y: baseY))
                            ctx.stroke(bp, with: .color(ViorcaTheme.ink.opacity(0.6)), lineWidth: 1.0)
                        }
                        prevBar = bar
                    }
                    // Final double barline on last system
                    if rIdx == systems.count - 1 && style != .fingerOnly {
                        let fx = contentR - 5
                        var f1 = Path(); f1.move(to: CGPoint(x: fx, y: staffTop)); f1.addLine(to: CGPoint(x: fx, y: baseY))
                        var f2 = Path(); f2.move(to: CGPoint(x: fx + 4, y: staffTop)); f2.addLine(to: CGPoint(x: fx + 4, y: baseY))
                        ctx.stroke(f1, with: .color(ViorcaTheme.ink.opacity(0.8)), lineWidth: 1.0)
                        ctx.stroke(f2, with: .color(ViorcaTheme.ink), lineWidth: 2.6)
                    }

                    // Smooth tempo-synced gliding playhead inside the active system
                    if studyMode != .read,
                       let activeItem = sys.items.first(where: { $0.idx == activeIdx }) {
                        let cur = song.notes[activeIdx]
                        let frac = max(0, min(1, (beat - cur.start) / max(0.05, cur.beats)))
                        let nextX: CGFloat = sys.items.first(where: { $0.idx == activeIdx + 1 })?.x ?? (activeItem.x + 26)
                        let px = activeItem.x + (nextX - activeItem.x) * CGFloat(frac)
                        ctx.fill(
                            Path(roundedRect: CGRect(x: activeItem.x - 14, y: staffTop - 16, width: 28, height: rowH - 18), cornerRadius: 7),
                            with: .color(ViorcaTheme.gold.opacity(0.24))
                        )
                        var ph = Path()
                        ph.move(to: CGPoint(x: px, y: staffTop - 16))
                        ph.addLine(to: CGPoint(x: px, y: staffTop + lineGap * 4 + 36))
                        ctx.stroke(ph, with: .color(Color(hex: 0xD97706)), lineWidth: 2.2)
                    }

                    // Sloped beams for adjacent eighth notes in Original style
                    if style == .original {
                        var bi = 0
                        while bi + 1 < sys.items.count {
                            let ia = sys.items[bi], ib = sys.items[bi + 1]
                            let a = song.notes[ia.idx], b = song.notes[ib.idx]
                            let barA = Int(floor((a.start + 0.01) / timeSig.barBeats))
                            let barB = Int(floor((b.start + 0.01) / timeSig.barBeats))
                            if barA == barB && !a.isRest && !b.isRest && a.beats <= 0.6 && b.beats <= 0.6 {
                                let y1 = baseY - CGFloat(a.step) * stepPx
                                let y2 = baseY - CGFloat(b.step) * stepPx
                                let up = (a.step + b.step) / 2 < 4
                                let sx1 = up ? ia.x + 5.2 : ia.x - 5.2
                                let sx2 = up ? ib.x + 5.2 : ib.x - 5.2
                                let sy1 = up ? y1 - 21 : y1 + 21
                                let sy2 = up ? y2 - 21 : y2 + 21
                                var bm = Path()
                                bm.move(to: CGPoint(x: sx1, y: sy1))
                                bm.addLine(to: CGPoint(x: sx2, y: sy2))
                                ctx.stroke(bm, with: .color(ViorcaTheme.ink), lineWidth: 2.8)
                                bi += 2
                                continue
                            }
                            bi += 1
                        }
                    }

                    // Notes, rests, slurs, bow marks & Sol3-safe lyrics
                    for (pos, item) in sys.items.enumerated() {
                        let note = song.notes[item.idx]
                        let x = item.x
                        let eval = heardCounts[item.idx] >= 2 ? (hitCounts[item.idx] * 2 > heardCounts[item.idx] ? 1 : -1) : 0
                        let nCol: Color = eval > 0 ? ViorcaTheme.greenDeep
                            : (eval < 0 ? ViorcaTheme.redDeep
                               : (style == .original ? ViorcaTheme.ink
                                  : (colorStrings ? ViorcaTheme.stringColor(for: note.stringName) : ViorcaTheme.ink)))

                        // Bow mark Π / V
                        if !note.isRest {
                            ctx.draw(Text(item.idx % 2 == 0 ? "Π" : "V").font(.system(size: 8.5, weight: .bold)).foregroundColor(ViorcaTheme.inkSoft),
                                     at: CGPoint(x: x, y: staffTop - 11))
                        }

                        if style == .fingerOnly {
                            let label = note.isRest ? "Es" : (note.finger.isEmpty ? "0" : note.finger)
                            ctx.fill(Path(roundedRect: CGRect(x: x - 11, y: staffTop + 4, width: 22, height: 22), cornerRadius: 6),
                                     with: .color(nCol.opacity(0.18)))
                            ctx.draw(Text(label).font(.system(size: 12, weight: .bold)).foregroundColor(nCol),
                                     at: CGPoint(x: x, y: staffTop + 15))
                        } else if note.isRest {
                            ctx.draw(Text("𝄽").font(.system(size: 20)).foregroundColor(ViorcaTheme.inkSoft),
                                     at: CGPoint(x: x, y: staffTop + lineGap * 2))
                        } else {
                            let y = baseY - CGFloat(note.step) * stepPx
                            let headRect = CGRect(x: x - 5.6, y: y - 4.0, width: 11.2, height: 8.0)
                            if note.beats >= 2.0 {
                                ctx.stroke(Path(ellipseIn: headRect), with: .color(nCol), lineWidth: 1.7)
                            } else {
                                ctx.fill(Path(ellipseIn: headRect), with: .color(nCol))
                            }
                            if note.beats < 4.0 {
                                var sp = Path()
                                let up = note.step < 4
                                let sx = up ? x + 5.2 : x - 5.2
                                sp.move(to: CGPoint(x: sx, y: y))
                                sp.addLine(to: CGPoint(x: sx, y: up ? y - 21 : y + 21))
                                ctx.stroke(sp, with: .color(nCol), lineWidth: 1.25)
                            }
                            var lStep = -2
                            while lStep >= note.step {
                                let ly = baseY - CGFloat(lStep) * stepPx
                                var lp = Path()
                                lp.move(to: CGPoint(x: x - 8.5, y: ly))
                                lp.addLine(to: CGPoint(x: x + 8.5, y: ly))
                                ctx.stroke(lp, with: .color(ViorcaTheme.ink.opacity(0.65)), lineWidth: 0.9)
                                lStep -= 2
                            }
                            // Legato slur between consecutive same-string stepwise notes
                            if style == .original && pos + 1 < sys.items.count {
                                let nextNote = song.notes[sys.items[pos + 1].idx]
                                if !nextNote.isRest && note.stringName == nextNote.stringName && nextNote.midi != note.midi && abs(nextNote.midi - note.midi) <= 2 && note.beats >= 1.5 {
                                    let nx = sys.items[pos + 1].x
                                    let ny = baseY - CGFloat(nextNote.step) * stepPx
                                    var slur = Path()
                                    slur.move(to: CGPoint(x: x, y: y + 8))
                                    slur.addQuadCurve(to: CGPoint(x: nx, y: ny + 8), control: CGPoint(x: (x + nx) / 2, y: max(y, ny) + 18))
                                    ctx.stroke(slur, with: .color(ViorcaTheme.ink.opacity(0.65)), lineWidth: 1.0)
                                }
                            }
                        }

                        // Labels positioned well below Sol3 ledger lines (zero overlap)
                        if style == .noteName {
                            ctx.draw(Text(note.name).font(.system(size: 8.5, weight: .semibold)).foregroundColor(nCol),
                                     at: CGPoint(x: x, y: baseY + 26))
                        } else if style == .noteFinger && !note.finger.isEmpty {
                            ctx.draw(Text("\(note.finger)").font(.system(size: 9, weight: .bold)).foregroundColor(nCol),
                                     at: CGPoint(x: x, y: baseY + 26))
                        }
                        if !note.lyric.isEmpty {
                            ctx.draw(Text(note.lyric).font(.system(size: 8.8)).foregroundColor(ViorcaTheme.inkSoft),
                                     at: CGPoint(x: x, y: baseY + 38))
                        }
                    }
                }
            }
            .frame(width: paperW, height: totalH)
            .frame(maxWidth: .infinity)
            .padding(.bottom, 18)
        }
    }

    private struct SystemLayout {
        let firstBar: Int
        let items: [(idx: Int, x: CGFloat)]
    }

    private func buildSystems(paperW: CGFloat) -> [SystemLayout] {
        let n = song.notes.count
        guard n > 0 else { return [] }
        var systems: [SystemLayout] = []
        let contentR = paperW - 22
        let availFirst = max(180, contentR - 64)
        let availOther = max(200, contentR - 46)

        var idx = 0
        var barCounter = 1
        while idx < n {
            let isFirst = systems.isEmpty
            let leftX: CGFloat = isFirst ? 64 : 46
            let avail = isFirst ? availFirst : availOther
            let perNoteMin: CGFloat = style == .raw ? 26 : (style == .original ? 30 : 34)
            let maxNotes = max(4, min(12, Int(avail / perNoteMin)))
            let end = min(n, idx + maxNotes)
            let count = end - idx
            let step = count > 1 ? (avail - 16) / CGFloat(count - 1) : 0
            var items: [(idx: Int, x: CGFloat)] = []
            for k in 0..<count {
                items.append((idx + k, leftX + 8 + CGFloat(k) * step))
            }
            let firstBar = Int(floor((song.notes[idx].start + 0.01) / timeSig.barBeats)) + 1
            systems.append(SystemLayout(firstBar: max(barCounter, firstBar), items: items))
            barCounter = firstBar + 1
            idx = end
        }
        return systems
    }

    // Practice/Flow/Listen horizontal parchment strip card (matches PracticeView.java)
    private func practiceStripCard(beat: Double, activeIdx: Int, activeNote: ScoreNote?) -> some View {
        let windowCount = 7
        let centerOffset = 2
        let startIdx = max(0, min(max(0, song.notes.count - windowCount), activeIdx - centerOffset))
        let endIdx = min(song.notes.count, startIdx + windowCount)

        return Canvas { ctx, size in
            let rect = CGRect(x: 0, y: 0, width: size.width, height: size.height)
            ctx.fill(
                Path(roundedRect: rect, cornerRadius: 18),
                with: .linearGradient(
                    Gradient(colors: [ViorcaTheme.lightTop, ViorcaTheme.lightBot]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )
            ctx.stroke(Path(roundedRect: rect.insetBy(dx: 0.75, dy: 0.75), cornerRadius: 18),
                       with: .color(ViorcaTheme.parchmentBorder), lineWidth: 1.4)

            let count = max(1, endIdx - startIdx)
            let gap = (size.width - 68) / CGFloat(count)
            let staffTop = max(56, size.height * 0.24)
            let lineGap: CGFloat = min(16, max(11, (size.height - 150) / 5.5))
            let stepPx = lineGap / 2
            let baseY = staffTop + lineGap * 4

            // 5 staff lines
            for i in 0..<5 {
                let y = staffTop + CGFloat(i) * lineGap
                var p = Path()
                p.move(to: CGPoint(x: 16, y: y))
                p.addLine(to: CGPoint(x: size.width - 16, y: y))
                ctx.stroke(p, with: .color(ViorcaTheme.ink.opacity(0.45)), lineWidth: 1.0)
            }
            ctx.draw(Text("𝄞").font(.system(size: lineGap * 4.4)).foregroundColor(ViorcaTheme.ink),
                     at: CGPoint(x: 34, y: staffTop + lineGap * 2.15))

            for k in startIdx..<endIdx {
                let note = song.notes[k]
                let cx = 56 + gap * (CGFloat(k - startIdx) + 0.5)
                let isActive = k == activeIdx
                let eval = heardCounts[k] >= 2 ? (hitCounts[k] * 2 > heardCounts[k] ? 1 : -1) : 0
                let strColor = colorStrings ? ViorcaTheme.stringColor(for: note.stringName) : ViorcaTheme.ink

                // Active target frame (exact PracticeView.java amber zone)
                if isActive {
                    let frac = max(0, min(1, (beat - note.start) / max(0.05, note.beats)))
                    let frameRect = CGRect(x: cx - gap * 0.46, y: 12, width: gap * 0.92, height: size.height - 24)
                    ctx.fill(Path(roundedRect: frameRect, cornerRadius: 14), with: .color(ViorcaTheme.amberZone.opacity(0.55)))
                    ctx.stroke(Path(roundedRect: frameRect, cornerRadius: 14), with: .color(ViorcaTheme.gold), lineWidth: 2.0)
                    // Beat fill bar at bottom of target frame
                    let barY = size.height - 22
                    ctx.fill(Path(roundedRect: CGRect(x: frameRect.minX + 6, y: barY, width: frameRect.width - 12, height: 4), cornerRadius: 2),
                             with: .color(Color(hex: 0xD9CCB8)))
                    ctx.fill(Path(roundedRect: CGRect(x: frameRect.minX + 6, y: barY, width: (frameRect.width - 12) * CGFloat(frac), height: 4), cornerRadius: 2),
                             with: .color(ViorcaTheme.ink))
                }

                // Result check badge
                if eval != 0 {
                    let bCol = eval > 0 ? ViorcaTheme.greenDeep : ViorcaTheme.redDeep
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - 7, y: 18, width: 14, height: 14)), with: .color(bCol))
                    ctx.draw(Text(eval > 0 ? "✓" : "×").font(.system(size: 9.5, weight: .bold)).foregroundColor(ViorcaTheme.lightTop),
                             at: CGPoint(x: cx, y: 25))
                }

                // Bow mark
                if !note.isRest {
                    ctx.draw(Text(k % 2 == 0 ? "Π" : "V").font(.system(size: 11, weight: .bold)).foregroundColor(ViorcaTheme.inkSoft),
                             at: CGPoint(x: cx, y: staffTop - 16))
                }

                if note.isRest {
                    ctx.draw(Text("𝄽").font(.system(size: 32)).foregroundColor(ViorcaTheme.inkSoft),
                             at: CGPoint(x: cx, y: staffTop + lineGap * 2))
                } else {
                    let y = baseY - CGFloat(note.step) * stepPx
                    let nCol = eval > 0 ? ViorcaTheme.greenDeep : (eval < 0 ? ViorcaTheme.redDeep : strColor)
                    let rect = CGRect(x: cx - 9, y: y - 6.5, width: 18, height: 13)
                    if note.beats >= 2.0 {
                        ctx.stroke(Path(ellipseIn: rect), with: .color(nCol), lineWidth: 2.3)
                    } else {
                        ctx.fill(Path(ellipseIn: rect), with: .color(nCol))
                    }
                    if note.beats < 4.0 {
                        let up = note.step < 4
                        let sx = up ? cx + 8.5 : cx - 8.5
                        var sp = Path()
                        sp.move(to: CGPoint(x: sx, y: y))
                        sp.addLine(to: CGPoint(x: sx, y: up ? y - 30 : y + 30))
                        ctx.stroke(sp, with: .color(nCol), lineWidth: 1.8)
                    }
                    var lStep = -2
                    while lStep >= note.step {
                        let ly = baseY - CGFloat(lStep) * stepPx
                        var lp = Path()
                        lp.move(to: CGPoint(x: cx - 14, y: ly))
                        lp.addLine(to: CGPoint(x: cx + 14, y: ly))
                        ctx.stroke(lp, with: .color(ViorcaTheme.ink.opacity(0.65)), lineWidth: 1.1)
                        lStep -= 2
                    }
                }

                // String/finger pill + note name + beat duration (well below Sol3 ledger lines)
                let labelY = baseY + lineGap * 3.1
                if !note.stringName.isEmpty && !note.isRest {
                    let pillRect = CGRect(x: cx - 24, y: labelY - 9, width: 48, height: 18)
                    ctx.fill(Path(roundedRect: pillRect, cornerRadius: 5), with: .color(strColor))
                    ctx.draw(Text("\(note.stringName) · \(note.finger)").font(.system(size: 9.5, weight: .bold)).foregroundColor(ViorcaTheme.lightTop),
                             at: CGPoint(x: cx, y: labelY))
                }
                ctx.draw(Text(note.name).font(.system(size: 12, weight: .bold)).foregroundColor(isActive ? ViorcaTheme.ink : ViorcaTheme.inkSoft),
                         at: CGPoint(x: cx, y: labelY + 18))
                ctx.draw(Text("\(ScoreItem.formatBeats(note.beats)) vr").font(.system(size: 10)).foregroundColor(ViorcaTheme.inkSoft),
                         at: CGPoint(x: cx, y: labelY + 32))
                if !note.lyric.isEmpty {
                    ctx.draw(Text(note.lyric).font(.system(size: 10.5, weight: .medium)).foregroundColor(ViorcaTheme.ink),
                             at: CGPoint(x: cx, y: labelY + 46))
                }
            }
        }
        .shadow(color: .black.opacity(0.45), radius: 10, x: 0, y: 4)
    }

    private func fingerboardCard(activeNote: ScoreNote?) -> some View {
        let strings: [(name: String, color: Color)] = [
            ("SOL", ViorcaTheme.colSol),
            ("RE", ViorcaTheme.colRe),
            ("LA", ViorcaTheme.colLa),
            ("Mİ", ViorcaTheme.colMi)
        ]
        return Canvas { ctx, size in
            let left: CGFloat = 52
            let right: CGFloat = size.width - 18
            let boardW = right - left
            let topY: CGFloat = 18
            let rowH: CGFloat = (size.height - 28) / 4

            ctx.fill(
                Path(roundedRect: CGRect(x: left, y: topY - 4, width: boardW, height: size.height - 22), cornerRadius: 8),
                with: .linearGradient(
                    Gradient(colors: [Color(hex: 0x261B15), Color(hex: 0x160F0B)]),
                    startPoint: CGPoint(x: left, y: topY - 4),
                    endPoint: CGPoint(x: left, y: size.height - 8)
                )
            )
            ctx.fill(Path(CGRect(x: left, y: topY - 4, width: 5, height: size.height - 22)),
                     with: .color(ViorcaTheme.ivory.opacity(0.82)))

            for f in 1...4 {
                let fx = left + boardW * (CGFloat(f) / 4.6)
                var guide = Path()
                guide.move(to: CGPoint(x: fx, y: topY - 2))
                guide.addLine(to: CGPoint(x: fx, y: size.height - 10))
                ctx.stroke(guide, with: .color(ViorcaTheme.brass.opacity(0.24)), lineWidth: 1)
                ctx.draw(Text("\(f)").font(.system(size: 9.5, weight: .bold)).foregroundColor(ViorcaTheme.muted),
                         at: CGPoint(x: fx, y: 8))
            }

            for (i, s) in strings.enumerated() {
                let sy = topY + rowH * (CGFloat(i) + 0.5)
                let isActiveStr = activeNote?.stringName.uppercased() == s.name || (s.name == "Mİ" && activeNote?.stringName.uppercased() == "MI")
                ctx.draw(Text(s.name).font(.system(size: 11, weight: .bold)).foregroundColor(isActiveStr ? s.color : ViorcaTheme.dim),
                         at: CGPoint(x: 24, y: sy))

                var line = Path()
                line.move(to: CGPoint(x: left, y: sy))
                line.addLine(to: CGPoint(x: right, y: sy))
                ctx.stroke(line, with: .color(isActiveStr ? s.color : ViorcaTheme.dim.opacity(0.35)), lineWidth: isActiveStr ? 2.8 : 1.4)

                if isActiveStr, let n = activeNote, !n.isRest {
                    let fNum = Int(n.finger.prefix(1)) ?? 0
                    let fx = fNum == 0 ? left + 2.5 : (left + boardW * (CGFloat(min(4, fNum)) / 4.6))
                    let r: CGFloat = 11
                    ctx.fill(Path(ellipseIn: CGRect(x: fx - r, y: sy - r, width: r * 2, height: r * 2)), with: .color(s.color))
                    ctx.stroke(Path(ellipseIn: CGRect(x: fx - r, y: sy - r, width: r * 2, height: r * 2)), with: .color(ViorcaTheme.ivory), lineWidth: 2)
                    ctx.draw(Text("\(fNum)").font(.system(size: 11, weight: .bold)).foregroundColor(ViorcaTheme.ivory),
                             at: CGPoint(x: fx, y: sy))
                }
            }
        }
        .frame(height: 118)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color(hex: 0x1E1510))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(ViorcaTheme.border, lineWidth: 1))
    }

    // MARK: - Bottom Bar (exact Android MainActivity.java#L1354-1397)

    private func liveStatusStrip(activeNote: ScoreNote?, beat: Double, activeIdx: Int) -> some View {
        HStack {
            Text("\(activeIdx + 1)/\(song.notes.count)  ·  \(String(format: "%.1f/%.0f vr", beat, song.length))")
                .font(.system(size: 12).monospacedDigit())
                .foregroundColor(ViorcaTheme.dim)
            Spacer()
            if mic.isListening && mic.detectedHz > 0, let n = activeNote, !n.isRest {
                let cents = PitchDetector.cents(hz: mic.detectedHz, targetMidi: n.midi)
                Text(String(format: "%+.0f sent", cents))
                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundColor(abs(cents) <= 40 ? ViorcaTheme.green : ViorcaTheme.red)
            }
        }
        .padding(.horizontal, 4)
    }

    private func progressBar(beat: Double, activeIdx: Int) -> some View {
        Slider(
            value: Binding(
                get: { isScrubbing ? sliderBeat : beat },
                set: { val in
                    isScrubbing = true
                    sliderBeat = val
                }
            ),
            in: 0...max(1, song.length),
            onEditingChanged: { editing in
                if !editing {
                    currentBeat = sliderBeat
                    if isPlaying { startDate = Date() }
                    isScrubbing = false
                }
            }
        )
        .tint(ViorcaTheme.gold)
    }

    private var bottomControls: some View {
        HStack(spacing: 8) {
            LuthierButton(title: "Başa dön", style: .ebony, fontSize: 13.5, height: 48, action: resetPlayback)
                .frame(width: 104)

            LuthierButton(title: "♪", style: .icon, fontSize: 19, height: 48) {
                let idx = song.noteIndex(at: currentBeat)
                if song.notes.indices.contains(idx), !song.notes[idx].isRest {
                    violin.playNote(midi: song.notes[idx].midi, duration: 1.0)
                }
            }
            .frame(width: 50)

            LuthierButton(
                title: isPlaying ? "Duraklat" : "Başlat",
                systemImage: isPlaying ? "pause.fill" : "play.fill",
                style: .brass,
                fontSize: 16,
                height: 48,
                action: togglePlayback
            )
            .frame(maxWidth: .infinity)
        }
    }

    private var readModeFooter: some View {
        Text("Sessiz okuma modu  ·  Ses/kayıt ayarları için sağ üstteki ⚙ simgesine dokun.")
            .font(.system(size: 11.5))
            .foregroundColor(ViorcaTheme.muted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
    }

    // MARK: - Settings Sheet (⚙ — mirrors Android `openSettings()`)

    private var settingsSheet: some View {
        ZStack {
            ViorcaTheme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Ayarlar & Araçlar")
                            .font(.system(size: 21, weight: .bold, design: .serif))
                            .foregroundColor(ViorcaTheme.gold)
                        Spacer()
                        LuthierButton(title: "Tamam", style: .brass, fontSize: 13, height: 34) {
                            showSettings = false
                        }
                    }

                    LuthierCard(featured: false, padding: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Tempo: \(Int(tempo)) BPM")
                                .font(.system(size: 14, weight: .semibold).monospacedDigit())
                                .foregroundColor(ViorcaTheme.ivory)
                            Slider(value: $tempo, in: 35...180, step: 1).tint(ViorcaTheme.gold)
                        }
                    }

                    LuthierCard(featured: false, padding: 14) {
                        VStack(spacing: 10) {
                            Toggle("Keman Rehber Sesi", isOn: $guideAudioOn).tint(ViorcaTheme.gold).foregroundColor(ViorcaTheme.ivory)
                            Toggle("Renkli Teller (SOL/RE/LA/Mİ)", isOn: $colorStrings).tint(ViorcaTheme.gold).foregroundColor(ViorcaTheme.ivory)
                            Toggle("Metronom", isOn: Binding(
                                get: { metronome.isEnabled },
                                set: { on in if on { metronome.start(bpm: tempo) } else { metronome.stop() } }
                            )).tint(ViorcaTheme.gold).foregroundColor(ViorcaTheme.ivory)
                            Toggle("Favorilere Ekle", isOn: Binding(
                                get: { progress.isFavorite(song.title) },
                                set: { _ in progress.toggleFavorite(song.title) }
                            )).tint(ViorcaTheme.gold).foregroundColor(ViorcaTheme.ivory)
                        }
                    }

                    LuthierCard(featured: false, padding: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("DEM SESİ (SÜREKLİ REFERANS)")
                                .font(.caption.bold()).foregroundColor(ViorcaTheme.gold)
                            HStack(spacing: 6) {
                                ForEach(droneOptions, id: \.0) { label, midi in
                                    LuthierButton(title: label, style: .chip, active: droneMidi == midi, fontSize: 11.5, height: 34) {
                                        droneMidi = midi
                                        if let m = midi { tone.startDrone(midi: m) } else { tone.stopDrone() }
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                            }
                        }
                    }

                    LuthierCard(featured: false, padding: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("KENDİNİ KAYDET & DİNLE (RAM)")
                                .font(.caption.bold()).foregroundColor(ViorcaTheme.gold)
                            Text(recorder.statusText).font(.caption).foregroundColor(ViorcaTheme.dim)
                            HStack(spacing: 8) {
                                LuthierButton(
                                    title: recorder.isRecording ? "Kaydı Durdur" : "Kaydet",
                                    systemImage: recorder.isRecording ? "stop.circle.fill" : "record.circle",
                                    style: recorder.isRecording ? .brass : .ebony,
                                    fontSize: 12.5,
                                    height: 38
                                ) {
                                    if recorder.isRecording { recorder.stopRecording() } else { recorder.startRecording() }
                                }
                                .frame(maxWidth: .infinity)
                                if recorder.hasRecording {
                                    LuthierButton(
                                        title: recorder.isPlaying ? "Dur" : "Dinle",
                                        systemImage: recorder.isPlaying ? "stop.fill" : "play.fill",
                                        style: .chip,
                                        fontSize: 12.5,
                                        height: 38
                                    ) {
                                        if recorder.isPlaying { recorder.stopPlayback() } else { recorder.playRecording() }
                                    }
                                }
                            }
                        }
                    }

                    if let onOpenGuide {
                        LuthierButton(title: "Keman Rehberi & Nota Okuma", systemImage: "book.fill", style: .ebony, fontSize: 13.5, height: 42) {
                            showSettings = false
                            onOpenGuide()
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(20)
            }
        }
    }

    // MARK: - Playback Engine Helpers

    private func computeBeat(now: Date) -> Double {
        guard isPlaying, let startDate else { return currentBeat }
        let elapsed = now.timeIntervalSince(startDate)
        return min(song.length, currentBeat + elapsed * (tempo / 60.0))
    }

    private func handleNoteStep(_ idx: Int) {
        guard isPlaying, idx != lastTriggeredIdx, song.notes.indices.contains(idx) else { return }
        lastTriggeredIdx = idx
        let note = song.notes[idx]
        if guideAudioOn && !note.isRest && studyMode != .read {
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
            stopAudioOnly()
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
            if studyMode != .listen && studyMode != .read {
                mic.start()
            }
        }
    }

    private func resetPlayback() {
        stopAudioOnly()
        currentBeat = 0
        sliderBeat = 0
        lastTriggeredIdx = -1
        summaryBanner = ""
        heardCounts = Array(repeating: 0, count: song.notes.count)
        hitCounts = Array(repeating: 0, count: song.notes.count)
    }

    private func stopAudioOnly() {
        isPlaying = false
        startDate = nil
        mic.stop()
        violin.stop()
    }

    private func finishRun() {
        stopAudioOnly()
        if studyMode == .listen || studyMode == .read { return }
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
        stopAudioOnly()
        metronome.stop()
        tone.stopDrone()
        recorder.stopRecording()
        recorder.stopPlayback()
        if let ps = practiceStart {
            progress.addPracticeSeconds(Int(Date().timeIntervalSince(ps)))
            practiceStart = nil
        }
    }
}
