import SwiftUI
import UniformTypeIdentifiers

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

/// Complete 1:1 SwiftUI port of Android `MainActivity.layout()` / `layoutSheet()` + `PracticeView.java`.
struct SheetPracticeView: View {
    let song: ScoreItem
    var songs: [ScoreItem] = []
    var initialMode: StudyMode = .practice
    var onModeChanged: ((StudyMode) -> Void)? = nil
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
    @EnvironmentObject private var trackStore: TrackStore
    @EnvironmentObject private var piano: PianoEngine
    @EnvironmentObject private var introPlayer: IntroAudioPlayer

    // Persisted settings matching Android SharedPreferences
    @AppStorage("viorca_showNotes") private var showNotes = true
    @AppStorage("viorca_flowLayout") private var flowLayout = 0          // 0=Sabit 2 satır, 1=Kayan şerit, 2=Tam sayfa
    @AppStorage("viorca_colorStrings") private var colorStrings = true
    @AppStorage("viorca_fingerSize") private var fingerSize = 1          // 0=Normal, 1=Büyük, 2=Çok Büyük
    @AppStorage("viorca_countdownSec") private var countdownSec = 3      // 0 / 3 / 5 sn
    @AppStorage("viorca_metronomeMode") private var metronomeMode = 1    // 0=Kapalı, 1=Geri Sayım, 2=Sürekli
    @AppStorage("viorca_syncOffsetMs") private var syncOffsetMs = 0      // -150..+250 ms
    @AppStorage("viorca_mistakeLimit") private var mistakeLimit = 3      // 0 / 3 / 5 yanlış
    @AppStorage("viorca_previewMode") private var previewMode = false
    @AppStorage("viorca_guideAudioOn") private var guideAudioOn = true
    @AppStorage("viorca_sheetStyle") private var sheetStyleRaw = 0
    @AppStorage("viorca_useRealViolin") private var useRealViolin = true
    @AppStorage("viorca_pianoMode") private var pianoModeRaw = 0
    @AppStorage("viorca_autoScrollSpeed") private var autoScrollSpeed = 1.0

    @State private var studyMode: StudyMode = .practice
    @State private var isPlaying = false
    @State private var showCountdown = false
    @State private var isAutoScrolling = false
    @State private var scrollResetToken = 0
    @State private var scrollNotice = ""
    @State private var tempo: Double
    @State private var activeTempoAnchor: Double
    @State private var startDate: Date?
    @State private var currentBeat: Double = 0
    @State private var sliderBeat: Double = 0
    @State private var isScrubbing = false
    @State private var practiceStart: Date?
    @State private var lastTriggeredIdx = -1
    @State private var droneMidi: Int? = nil
    @State private var activeSyncTimes: [Double]? = nil
    @State private var playingRealAudio = false
    @State private var playingLocalAudio = false
    @State private var playingPiano = false
    @State private var showAudioImporter = false

    // Guided Coach + mistake tracking + A–B Loop
    @State private var coach = Coach()
    @State private var coachProgress: Double = 0
    @State private var guidedIdx = 0
    @State private var consecutiveMistakes = 0
    @State private var loopStart = -1
    @State private var loopEnd = -1
    @State private var mistakeBanner = ""

    // Sheets / Dialogs
    @State private var showSettings = false
    @State private var showSongPicker = false
    @State private var showStorageSheet = false
    @State private var showMakamSheet = false
    @State private var showHelpAlert = false
    @State private var trackNotice = ""
    @State private var showTrackNotice = false
    @State private var selectedMakamIdx = 0
    @State private var makamNoteCount = 12

    @State private var heardCounts: [Int]
    @State private var hitCounts: [Int]
    @State private var summaryBanner = ""

    private let droneOptions: [(String, Int?)] = [("Kapalı", nil), ("Sol", 55), ("Re", 62), ("La", 69), ("Mi", 76)]
    private var style: SheetStyle { SheetStyle(rawValue: sheetStyleRaw) ?? .original }
    private var fingerScale: CGFloat { fingerSize == 2 ? 1.24 : (fingerSize == 1 ? 1.04 : 0.88) }
    private var isFullSheet: Bool { studyMode.isA4Sheet || flowLayout == 2 }
    private var hasLoop: Bool { loopStart >= 0 && loopEnd > loopStart && loopEnd < song.notes.count }

    init(
        song: ScoreItem,
        songs: [ScoreItem] = [],
        initialMode: StudyMode = .practice,
        onModeChanged: ((StudyMode) -> Void)? = nil,
        onSelectSong: ((ScoreItem) -> Void)? = nil,
        onOpenGuide: (() -> Void)? = nil,
        onClose: (() -> Void)? = nil
    ) {
        self.song = song
        self.songs = songs
        self.initialMode = initialMode
        self.onModeChanged = onModeChanged
        self.onSelectSong = onSelectSong
        self.onOpenGuide = onOpenGuide
        self.onClose = onClose
        _studyMode = State(initialValue: initialMode)
        let initialTempo = Double(max(35, min(180, song.tempo)))
        _tempo = State(initialValue: initialTempo)
        _activeTempoAnchor = State(initialValue: initialTempo)
        _heardCounts = State(initialValue: Array(repeating: 0, count: song.notes.count))
        _hitCounts = State(initialValue: Array(repeating: 0, count: song.notes.count))
    }

    private func noteEval(_ idx: Int) -> Int {
        guard heardCounts.indices.contains(idx), hitCounts.indices.contains(idx), heardCounts[idx] >= 2 else { return 0 }
        return hitCounts[idx] * 2 > heardCounts[idx] ? 1 : -1
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscapeWide = !isFullSheet && geo.size.width >= 760 && geo.size.width > geo.size.height

            ZStack {
                ViorcaTheme.bg.ignoresSafeArea()

                TimelineView(.animation(paused: !isPlaying)) { timeline in
                    let beat = isScrubbing ? sliderBeat : computeBeat(now: timeline.date)
                    let activeIdx = (studyMode == .practice && !previewMode && isPlaying)
                        ? max(0, min(song.notes.count - 1, guidedIdx))
                        : song.noteIndex(at: beat)
                    let activeNote = song.notes.indices.contains(activeIdx) ? song.notes[activeIdx] : nil

                    Group {
                        if isLandscapeWide {
                            HStack(spacing: 16) {
                                mainStage(beat: beat, activeIdx: activeIdx, activeNote: activeNote, availW: geo.size.width - 334, availH: geo.size.height - 24)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                VStack(spacing: 10) {
                                    headerBar
                                    modeStrip
                                    if !isFullSheet && loopStart >= 0 { loopStrip }
                                    if !isFullSheet && studyMode == .listen && pianoModeRaw == 0 && !trackStore.hasLocalAudio(song) && !trackStore.hasRealViolin(song) { downloadStrip }
                                    Spacer()
                                    bannerView
                                    liveStatusStrip(activeNote: activeNote, beat: beat, activeIdx: activeIdx)
                                    progressBar(beat: beat)
                                    bottomControls
                                }
                                .frame(width: 290)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                        } else {
                            VStack(spacing: 7) {
                                headerBar
                                modeStrip
                                if studyMode != .read && (studyMode == .listen || studyMode == .sheet) && pianoModeRaw == 0 && !trackStore.hasLocalAudio(song) && !trackStore.hasRealViolin(song) {
                                    downloadStrip
                                }
                                if studyMode != .read && loopStart >= 0 {
                                    loopStrip
                                }
                                if isFullSheet {
                                    styleChipStrip
                                }
                                mainStage(beat: beat, activeIdx: activeIdx, activeNote: activeNote, availW: geo.size.width - 28, availH: geo.size.height - 240)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                bannerView
                                if studyMode != .read {
                                    liveStatusStrip(activeNote: activeNote, beat: beat, activeIdx: activeIdx)
                                    progressBar(beat: beat)
                                }
                                bottomControls
                            }
                            .padding(.horizontal, 12)
                            .padding(.top, 8)
                            .padding(.bottom, 10)
                        }
                    }
                    .onChange(of: activeIdx) { newIdx in
                        if !(studyMode == .practice && !previewMode) {
                            handleNoteStep(newIdx)
                        }
                    }
                }

                if showCountdown {
                    CountdownOverlay(
                        seconds: max(1, countdownSec),
                        onTick: { digit in
                            if metronomeMode >= 1 {
                                metronome.playSingleClick(accent: digit == max(1, countdownSec))
                            }
                        },
                        onComplete: {
                            showCountdown = false
                            beginPlaybackNow()
                        },
                        onCancel: {
                            showCountdown = false
                            metronome.stop()
                        }
                    )
                    .zIndex(20)
                }
            }
        }
        .sheet(isPresented: $showSettings) { settingsSheet }
        .sheet(isPresented: $showStorageSheet) { storageSheet }
        .sheet(isPresented: $showMakamSheet) { makamSheet }
        .alert("Ders Rehberi", isPresented: $showHelpAlert) {
            Button("Anladım", role: .cancel) {}
        } message: {
            Text("Kalından inceye teller: SOL · RE · LA · Mİ\nRenkli mod: SOL Kırmızı · RE Mavi · LA Yeşil · Mİ Mor\n\n0 Boş tel · 1 İşaret · 2 Orta · 3 Yüzük · 4 Serçe\nGeri: 1. veya 2. parmağı üst eşiğe yaklaştır · İleri: 3. parmağı köprüye kaydır\n~ ~ Vibrato · ╰▸ Bağlı/kaydırma geçişi\nvr: Vuruş süresi (1 vr = tam, 0,5 vr = yarım)\n\nUzun basarak A–B döngüsü kurabilirsin.")
        }
        .alert("Keman Kaydı", isPresented: $showTrackNotice) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(trackNotice)
        }
        .fullScreenCover(isPresented: $showSongPicker) {
            LibraryView(
                songs: songs,
                onSelect: { next in
                    showSongPicker = false
                    stopSession()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        onSelectSong?(next)
                    }
                },
                onClose: { showSongPicker = false }
            )
        }
        .fileImporter(isPresented: $showAudioImporter, allowedContentTypes: [.audio]) { result in
            switch result {
            case .success(let url):
                switch trackStore.importLocalAudio(from: url, for: song) {
                case .success:
                    pianoModeRaw = 0
                    resetPlayback()
                    trackNotice = "Cihazdaki ses kaydı bu esere bağlandı."
                case .failure(let err):
                    trackNotice = "Ses dosyası eklenemedi: \(err.localizedDescription)"
                }
                showTrackNotice = true
            case .failure(let err):
                trackNotice = "Ses seçilemedi: \(err.localizedDescription)"
                showTrackNotice = true
            }
        }
        .onChange(of: tempo) { newVal in
            metronome.updateTempo(newVal)
            if isPlaying {
                if playingPiano {
                    piano.updateTempo(newVal)
                } else if playingRealAudio {
                    trackStore.setRate(Float(max(0.5, min(2.0, newVal / Double(song.tempo)))))
                } else if let s = startDate {
                    currentBeat = min(song.length, currentBeat + Date().timeIntervalSince(s) * (activeTempoAnchor / 60.0))
                    startDate = Date()
                }
            }
            activeTempoAnchor = newVal
        }
        .onChange(of: mic.sampleTick) { _ in
            handleMicSample(hz: mic.detectedHz)
        }
        .onDisappear { stopSession() }
    }

    // MARK: - Header & Strips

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
                    let speedTag = String(format: "%.1f×", autoScrollSpeed).replacingOccurrences(of: ".", with: ",")
                    let audioTag: String = {
                        guard studyMode == .listen || studyMode == .sheet else { return "" }
                        if pianoModeRaw == 1 { return "  ·  Piyano eşliği" }
                        if pianoModeRaw == 2 { return "  ·  Piyano + melodi" }
                        if trackStore.hasLocalAudio(song) { return "  ·  Yerel kayıt" }
                        if trackStore.hasRealViolin(song) && useRealViolin { return "  ·  ★ Gerçek keman" }
                        return "  ·  Sentez"
                    }()
                    let subText = studyMode == .read
                        ? "Serbest Okuma  ·  \(song.notes.count) nota  ·  Hız \(speedTag)\(droneTag)"
                        : "\(studyMode.label)  ·  \(Int(tempo)) BPM\(audioTag)\(droneTag)"
                    Text(subText)
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: 0xC9B79F))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .frame(height: 46)
                .background(
                    LinearGradient(colors: [Color(hex: 0x281C14), Color(hex: 0x1B130E)], startPoint: .top, endPoint: .bottom)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(hex: 0x7A5832), lineWidth: 1))
            }
            .buttonStyle(.plain)

            if isFullSheet {
                LuthierButton(title: "Renkli", style: .chip, active: colorStrings, fontSize: 11.5, height: 44) {
                    colorStrings.toggle()
                }
                .frame(width: 72)
            }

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
                    fullWidth: true,
                    fontSize: 11.5,
                    height: 36
                ) {
                    stopAudioOnly()
                    isAutoScrolling = false
                    studyMode = m
                    onModeChanged?(m)
                }
            }
        }
    }

    private var styleChipStrip: some View {
        HStack(spacing: 4) {
            ForEach(SheetStyle.allCases) { s in
                LuthierButton(
                    title: s.label,
                    style: .chip,
                    active: style == s,
                    fullWidth: true,
                    fontSize: 10.5,
                    height: 34
                ) {
                    sheetStyleRaw = s.rawValue
                }
            }
        }
    }

    private var downloadStrip: some View {
        Button {
            guard !trackStore.isDownloading else { return }
            trackStore.download(song: song) { ok, msg in
                if ok { activeSyncTimes = trackStore.loadNoteTimes(for: song) }
                trackNotice = msg
                showTrackNotice = true
            }
        } label: {
            Text(trackStore.isDownloading ? "İndiriliyor… \(Int(trackStore.downloadProgress * 100))%" : "Sentez ses  ·  ⬇ Gerçek keman kaydını indir")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(Color(hex: 0xFFD573))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(
                    LinearGradient(colors: [Color(hex: 0x2E2112), Color(hex: 0x3A2915), Color(hex: 0x2E2112)], startPoint: .leading, endPoint: .trailing)
                )
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color(hex: 0xB88332), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var loopStrip: some View {
        HStack(spacing: 8) {
            let lbl = hasLoop
                ? "Döngü: A (#\(loopStart + 1)) → B (#\(loopEnd + 1))"
                : "Döngü başlangıcı: A (#\(loopStart + 1)) · B için başka notaya uzun bas"
            Text(lbl)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(Color(hex: 0x86EFAC))
                .lineLimit(1)
            Spacer()
            Button("Temizle") {
                loopStart = -1; loopEnd = -1
            }
            .font(.system(size: 11.5, weight: .bold))
            .foregroundColor(ViorcaTheme.gold)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(Color(hex: 0x142A1C))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ViorcaTheme.greenDeep, lineWidth: 1))
    }

    @ViewBuilder
    private var bannerView: some View {
        if !mistakeBanner.isEmpty {
            Text(mistakeBanner)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(ViorcaTheme.red)
        } else if !scrollNotice.isEmpty {
            Text(scrollNotice)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(ViorcaTheme.gold)
        } else if !summaryBanner.isEmpty {
            Text(summaryBanner)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(ViorcaTheme.green)
        }
    }

    // MARK: - Main Stage

    @ViewBuilder
    private func mainStage(beat: Double, activeIdx: Int, activeNote: ScoreNote?, availW: CGFloat, availH: CGFloat) -> some View {
        if isFullSheet {
            a4SheetScroll(beat: beat, activeIdx: activeIdx, availW: max(300, availW), minPaperH: max(460, availH))
        } else if flowLayout == 0 {
            // Sabit 2 satır (matches Android PracticeView TWO_TOTAL_H)
            VStack(spacing: 10) {
                twoRowParchmentCard(beat: beat, activeIdx: activeIdx, availW: max(300, availW))
                    .frame(height: min(440, max(310, availH * 0.66)))
                fingerboardCard(activeNote: activeNote)
                    .frame(height: min(170, max(124, availH * 0.27)))
            }
        } else {
            // Kayan şerit (7-note rolling window)
            VStack(spacing: 12) {
                Spacer(minLength: 0)
                practiceStripCard(beat: beat, activeIdx: activeIdx)
                    .frame(height: min(350, max(255, availH * 0.56)))
                fingerboardCard(activeNote: activeNote)
                    .frame(height: min(170, max(124, availH * 0.28)))
                Spacer(minLength: 0)
            }
        }
    }

    private func a4SheetScroll(beat: Double, activeIdx: Int, availW: CGFloat, minPaperH: CGFloat) -> some View {
        let layout = SheetCanvasView.computeLayout(song: song, style: style, availWidth: availW)
        let totalH = SheetCanvasView.totalHeight(layout: layout, minPaperHeight: minPaperH)
        let songDurSec = max(4.0, song.length * 60.0 / max(30.0, tempo))
        let followY: CGFloat? = (isPlaying && studyMode == .sheet)
            ? SheetCanvasView.rowTopY(for: activeIdx, layout: layout)
            : nil

        return SheetScrollContainer(
            contentWidth: layout.paperW,
            contentHeight: totalH,
            isAutoScrolling: studyMode == .read && isAutoScrolling,
            autoScrollSpeed: autoScrollSpeed,
            songDurationSec: songDurSec,
            followRowY: followY,
            resetScrollToken: scrollResetToken,
            onTapPoint: { pt in
                guard studyMode != .read else { return }
                if let idx = SheetCanvasView.hitTest(pt: pt, song: song, style: style, layout: layout) {
                    jumpTo(idx)
                }
            },
            onLongPressPoint: { pt in
                guard studyMode != .read else { return }
                if let idx = SheetCanvasView.hitTest(pt: pt, song: song, style: style, layout: layout) {
                    markLoopNote(idx)
                }
            },
            onAutoScrollFinished: {
                isAutoScrolling = false
            },
            onCannotAutoScroll: {
                isAutoScrolling = false
                scrollNotice = "Tüm sayfa zaten ekrana sığıyor"
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                    if scrollNotice == "Tüm sayfa zaten ekrana sığıyor" { scrollNotice = "" }
                }
            }
        ) {
            SheetCanvasView(
                song: song,
                style: style,
                beat: beat,
                activeIdx: activeIdx,
                isRunning: isPlaying,
                isReadMode: studyMode == .read,
                colorStrings: colorStrings,
                fingerScale: fingerScale,
                loopStart: loopStart,
                loopEnd: loopEnd,
                heardCounts: heardCounts,
                hitCounts: hitCounts,
                minPaperHeight: minPaperH,
                availWidth: availW
            )
        }
    }

    private func twoRowParchmentCard(beat: Double, activeIdx: Int, availW: CGFloat) -> some View {
        let cols = max(4, min(8, Int((availW - 60) / 72)))
        let rows = song.rowStarts(maxCols: cols)
        let activeRow = ScoreItem.rowOf(rows: rows, idx: activeIdx)
        let firstRow = max(0, (activeRow / 2) * 2)

        return VStack(spacing: 8) {
            ForEach(0..<2, id: \.self) { offset in
                let r = firstRow + offset
                if r < max(0, rows.count - 1) {
                    let rs = rows[r], re = rows[r + 1]
                    practiceRowCanvas(rowStart: rs, rowEnd: re, activeIdx: activeIdx, beat: beat, isActiveRow: r == activeRow)
                } else {
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private func practiceRowCanvas(rowStart: Int, rowEnd: Int, activeIdx: Int, beat: Double, isActiveRow: Bool) -> some View {
        let count = max(1, rowEnd - rowStart)
        return Canvas { ctx, size in
            let rect = CGRect(x: 0, y: 0, width: size.width, height: size.height)
            ctx.fill(
                Path(roundedRect: rect, cornerRadius: 18),
                with: .linearGradient(
                    Gradient(colors: isActiveRow ? [ViorcaTheme.lightTop, ViorcaTheme.lightBot] : [Color(hex: 0xF6ECDB), Color(hex: 0xEDE0C8)]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )
            ctx.stroke(Path(roundedRect: rect.insetBy(dx: 0.75, dy: 0.75), cornerRadius: 18),
                       with: .color(isActiveRow ? ViorcaTheme.parchmentBorder : ViorcaTheme.parchmentBorder.opacity(0.6)), lineWidth: 1.3)

            let gap = (size.width - 66) / CGFloat(count)
            let lineGap: CGFloat = min(13, max(9.5, size.height * 0.062))
            let stepPx = lineGap / 2
            let staffTop = max(26, size.height * 0.17)
            let baseY = staffTop + lineGap * 4

            if showNotes {
                for i in 0..<5 {
                    let y = staffTop + CGFloat(i) * lineGap
                    var p = Path(); p.move(to: CGPoint(x: 14, y: y)); p.addLine(to: CGPoint(x: size.width - 14, y: y))
                    ctx.stroke(p, with: .color(ViorcaTheme.ink.opacity(0.45)), lineWidth: 0.9)
                }
                EngravingGlyphs.drawTrebleClef(ctx: &ctx, x: 28, y: staffTop + lineGap * 3, scale: lineGap * 0.072, color: ViorcaTheme.ink)
            }

            for j in rowStart..<rowEnd {
                let note = song.notes[j]
                let cx = 52 + gap * (CGFloat(j - rowStart) + 0.5)
                let isAct = (j == activeIdx && isActiveRow)
                let eval = noteEval(j)
                let strColor = colorStrings ? ViorcaTheme.stringColor(for: note.stringName) : ViorcaTheme.ink

                if loopStart >= 0 {
                    let isA = (j == loopStart)
                    let isB = (loopEnd >= 0 && j == loopEnd)
                    let inRng = (loopEnd > loopStart && j >= loopStart && j <= loopEnd)
                    if inRng {
                        ctx.fill(Path(roundedRect: CGRect(x: cx - gap * 0.45, y: 3, width: gap * 0.90, height: 3.2), cornerRadius: 1.5),
                                 with: .color(ViorcaTheme.greenDeep))
                    }
                    if isA || isB {
                        let bx = isA ? (cx - gap * 0.45 + 8) : (cx + gap * 0.45 - 8)
                        ctx.fill(Path(roundedRect: CGRect(x: bx - 7, y: 1, width: 14, height: 12), cornerRadius: 3),
                                 with: .color(ViorcaTheme.greenDeep))
                        ctx.draw(Text(isA ? "A" : "B").font(.system(size: 8.5, weight: .bold)).foregroundColor(Color(hex: 0xFAF3E6)),
                                 at: CGPoint(x: bx, y: 7))
                    }
                }

                if isAct {
                    let frac = (studyMode == .practice && !previewMode)
                        ? coachProgress
                        : max(0, min(1, (beat - note.start) / max(0.05, note.beats)))
                    let fr = CGRect(x: cx - gap * 0.46, y: 8, width: gap * 0.92, height: size.height - 16)
                    ctx.fill(Path(roundedRect: fr, cornerRadius: 12), with: .color(ViorcaTheme.amberZone.opacity(0.55)))
                    ctx.stroke(Path(roundedRect: fr, cornerRadius: 12), with: .color(ViorcaTheme.gold), lineWidth: 1.9)
                    let by = fr.maxY - 7
                    ctx.fill(Path(roundedRect: CGRect(x: fr.minX + 5, y: by, width: fr.width - 10, height: 3.8), cornerRadius: 2), with: .color(Color(hex: 0xD9CCB8)))
                    ctx.fill(Path(roundedRect: CGRect(x: fr.minX + 5, y: by, width: (fr.width - 10) * CGFloat(frac), height: 3.8), cornerRadius: 2), with: .color(eval > 0 ? ViorcaTheme.greenDeep : ViorcaTheme.ink))
                }

                if eval != 0 {
                    let bc = eval > 0 ? ViorcaTheme.greenDeep : ViorcaTheme.redDeep
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - 6, y: 12, width: 12, height: 12)), with: .color(bc))
                    ctx.draw(Text(eval > 0 ? "✓" : "×").font(.system(size: 8.5, weight: .bold)).foregroundColor(ViorcaTheme.lightTop), at: CGPoint(x: cx, y: 18))
                }

                if showNotes {
                    if note.isRest {
                        EngravingGlyphs.drawRest(ctx: &ctx, beats: note.beats, cx: cx, staffTop: staffTop, step: lineGap, ink: ViorcaTheme.inkSoft)
                    } else {
                        let drawCol = eval > 0 ? ViorcaTheme.greenDeep : (eval < 0 ? ViorcaTheme.redDeep : strColor)
                        EngravingGlyphs.drawNoteGlyph(ctx: &ctx, note: note, cx: cx, staffTop: staffTop, half: stepPx, ink: drawCol, paperBg: ViorcaTheme.lightTop)
                        if let bow = song.bowMark(j) {
                            let drawStep = note.step > 13 ? note.step - 7 : note.step
                            let topNoteY = min(staffTop, staffTop + CGFloat(10 - drawStep) * stepPx - 7)
                            ctx.draw(Text(String(bow)).font(.system(size: 9.5, weight: .bold)).foregroundColor(ViorcaTheme.inkSoft),
                                     at: CGPoint(x: cx, y: min(staffTop - 14, topNoteY - 9)))
                        }
                    }
                }

                // String badge + BIG finger numeral + underline + pos badge + vr + lyric
                let badgeY0 = showNotes ? (baseY + lineGap * 1.9) : (size.height * 0.16)
                let badgeHW = min(30, gap * 0.42)
                if !note.isRest && !note.stringName.isEmpty {
                    EngravingGlyphs.drawStringBadge(ctx: &ctx, cx: cx, y0: badgeY0, y1: badgeY0 + 16, halfW: badgeHW, str: note.stringName, label: note.stringName, color: strColor)
                } else if note.isRest {
                    EngravingGlyphs.drawStringBadge(ctx: &ctx, cx: cx, y0: badgeY0, y1: badgeY0 + 16, halfW: badgeHW, str: "ES", label: "ES", color: ViorcaTheme.inkSoft)
                }

                let fingerY = badgeY0 + 30
                if note.isRest {
                    ctx.draw(Text("–").font(.system(size: 20, weight: .bold)).foregroundColor(ViorcaTheme.inkSoft), at: CGPoint(x: cx, y: fingerY))
                } else {
                    if note.mark == "Titret" {
                        EngravingGlyphs.drawWave(ctx: &ctx, cx: cx, y: badgeY0 + 19, width: 16, amp: 1.4, color: strColor)
                    }
                    let fSz = min(30, (isAct ? 23 : 20) * fingerScale)
                    ctx.draw(Text(note.finger.isEmpty ? "0" : note.finger).font(.system(size: fSz, weight: .bold)).foregroundColor(strColor), at: CGPoint(x: cx, y: fingerY))
                    if note.beats >= 1.5 {
                        var ul = Path(); ul.move(to: CGPoint(x: cx - 10, y: fingerY + 12)); ul.addLine(to: CGPoint(x: cx + 10, y: fingerY + 12))
                        ctx.stroke(ul, with: .color(strColor), lineWidth: 2.0)
                    }
                }
                let bottomLabel = note.lyric.isEmpty ? note.name : "\(note.name) · \(note.lyric)"
                ctx.draw(Text(bottomLabel).font(.system(size: 9.2, weight: .medium)).foregroundColor(ViorcaTheme.inkSoft),
                         at: CGPoint(x: cx, y: size.height - 19))
            }
        }
        .overlay(
            HStack(spacing: 0) {
                ForEach(rowStart..<rowEnd, id: \.self) { j in
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { jumpTo(j) }
                        .onLongPressGesture(minimumDuration: 0.45) { markLoopNote(j) }
                }
            }
            .padding(.leading, 52)
            .padding(.trailing, 14)
        )
        .shadow(color: .black.opacity(0.35), radius: 8, x: 0, y: 3)
    }

    private func practiceStripCard(beat: Double, activeIdx: Int) -> some View {
        let windowCount = 7
        let startIdx = max(0, min(max(0, song.notes.count - windowCount), activeIdx - 2))
        let endIdx = min(song.notes.count, startIdx + windowCount)

        return Canvas { ctx, size in
            let rect = CGRect(x: 0, y: 0, width: size.width, height: size.height)
            ctx.fill(Path(roundedRect: rect, cornerRadius: 20),
                     with: .linearGradient(Gradient(colors: [ViorcaTheme.lightTop, ViorcaTheme.lightBot]),
                                           startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: size.height)))
            ctx.stroke(Path(roundedRect: rect.insetBy(dx: 0.75, dy: 0.75), cornerRadius: 20),
                       with: .color(ViorcaTheme.parchmentBorder), lineWidth: 1.4)

            let count = max(1, endIdx - startIdx)
            let gap = (size.width - 72) / CGFloat(count)
            let lineGap: CGFloat = min(16, max(12, size.height * 0.052))
            let stepPx = lineGap / 2
            let staffTop = max(56, (size.height - lineGap * 4) * 0.30)
            let baseY = staffTop + lineGap * 4

            if showNotes {
                for i in 0..<5 {
                    let y = staffTop + CGFloat(i) * lineGap
                    var p = Path(); p.move(to: CGPoint(x: 16, y: y)); p.addLine(to: CGPoint(x: size.width - 16, y: y))
                    ctx.stroke(p, with: .color(ViorcaTheme.ink.opacity(0.45)), lineWidth: 1.0)
                }
                EngravingGlyphs.drawTrebleClef(ctx: &ctx, x: 34, y: staffTop + lineGap * 3, scale: lineGap * 0.088, color: ViorcaTheme.ink)
            }

            for k in startIdx..<endIdx {
                let note = song.notes[k]
                let cx = 58 + gap * (CGFloat(k - startIdx) + 0.5)
                let isActive = k == activeIdx
                let eval = noteEval(k)
                let strColor = colorStrings ? ViorcaTheme.stringColor(for: note.stringName) : ViorcaTheme.ink

                if loopStart >= 0 {
                    let isA = (k == loopStart)
                    let isB = (loopEnd >= 0 && k == loopEnd)
                    let inRng = (loopEnd > loopStart && k >= loopStart && k <= loopEnd)
                    if inRng {
                        ctx.fill(Path(roundedRect: CGRect(x: cx - gap * 0.45, y: 4, width: gap * 0.90, height: 3.5), cornerRadius: 1.5),
                                 with: .color(ViorcaTheme.greenDeep))
                    }
                    if isA || isB {
                        let bx = isA ? (cx - gap * 0.45 + 8) : (cx + gap * 0.45 - 8)
                        ctx.fill(Path(roundedRect: CGRect(x: bx - 7.5, y: 2, width: 15, height: 13), cornerRadius: 3),
                                 with: .color(ViorcaTheme.greenDeep))
                        ctx.draw(Text(isA ? "A" : "B").font(.system(size: 8.8, weight: .bold)).foregroundColor(Color(hex: 0xFAF3E6)),
                                 at: CGPoint(x: bx, y: 8.5))
                    }
                }

                if isActive {
                    let frac = (studyMode == .practice && !previewMode)
                        ? coachProgress
                        : max(0, min(1, (beat - note.start) / max(0.05, note.beats)))
                    let fr = CGRect(x: cx - gap * 0.45, y: 12, width: gap * 0.90, height: size.height - 24)
                    ctx.fill(Path(roundedRect: fr, cornerRadius: 14), with: .color(ViorcaTheme.amberZone.opacity(0.56)))
                    ctx.stroke(Path(roundedRect: fr, cornerRadius: 14), with: .color(ViorcaTheme.gold), lineWidth: 2.2)
                    let barY = fr.maxY - 9
                    ctx.fill(Path(roundedRect: CGRect(x: fr.minX + 6, y: barY, width: fr.width - 12, height: 4.5), cornerRadius: 2), with: .color(Color(hex: 0xD9CCB8)))
                    ctx.fill(Path(roundedRect: CGRect(x: fr.minX + 6, y: barY, width: (fr.width - 12) * CGFloat(frac), height: 4.5), cornerRadius: 2), with: .color(eval > 0 ? ViorcaTheme.greenDeep : ViorcaTheme.ink))
                }

                if eval != 0 {
                    let bc = eval > 0 ? ViorcaTheme.greenDeep : ViorcaTheme.redDeep
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - 7, y: 18, width: 14, height: 14)), with: .color(bc))
                    ctx.draw(Text(eval > 0 ? "✓" : "×").font(.system(size: 9.5, weight: .bold)).foregroundColor(ViorcaTheme.lightTop), at: CGPoint(x: cx, y: 25))
                }

                if showNotes {
                    if note.isRest {
                        // Crisp vector rest glyph — NO Unicode [?] box!
                        EngravingGlyphs.drawRest(ctx: &ctx, beats: note.beats, cx: cx, staffTop: staffTop, step: lineGap, ink: ViorcaTheme.inkSoft)
                    } else {
                        let drawCol = eval > 0 ? ViorcaTheme.greenDeep : (eval < 0 ? ViorcaTheme.redDeep : strColor)
                        EngravingGlyphs.drawNoteGlyph(ctx: &ctx, note: note, cx: cx, staffTop: staffTop, half: stepPx, ink: drawCol, paperBg: ViorcaTheme.lightTop)
                        if let bow = song.bowMark(k) {
                            let drawStep = note.step > 13 ? note.step - 7 : note.step
                            let topNoteY = min(staffTop, staffTop + CGFloat(10 - drawStep) * stepPx - 10)
                            ctx.draw(Text(String(bow)).font(.system(size: 11.5, weight: .bold)).foregroundColor(ViorcaTheme.inkSoft),
                                     at: CGPoint(x: cx, y: min(staffTop - 22, topNoteY - 12)))
                        }
                    }
                }

                let badgeY = baseY + lineGap * 2.5
                let badgeHW = min(32, gap * 0.42)
                EngravingGlyphs.drawStringBadge(ctx: &ctx, cx: cx, y0: badgeY, y1: badgeY + 18, halfW: badgeHW,
                                                str: note.isRest ? "ES" : note.stringName, label: note.isRest ? "ES" : note.stringName,
                                                color: note.isRest ? ViorcaTheme.inkSoft : strColor)

                let fingerY = badgeY + 36
                if note.isRest {
                    ctx.draw(Text("–").font(.system(size: 24, weight: .bold)).foregroundColor(ViorcaTheme.inkSoft), at: CGPoint(x: cx, y: fingerY))
                } else {
                    if note.mark == "Titret" {
                        EngravingGlyphs.drawWave(ctx: &ctx, cx: cx, y: badgeY + 22, width: 17, amp: 1.6, color: strColor)
                    }
                    let fSz = min(34, (isActive ? 26 : 23) * fingerScale)
                    ctx.draw(Text(note.finger.isEmpty ? "0" : note.finger).font(.system(size: fSz, weight: .bold)).foregroundColor(strColor), at: CGPoint(x: cx, y: fingerY))
                }
                EngravingGlyphs.drawBeatPill(ctx: &ctx, cx: cx, y0: fingerY + 16, y1: fingerY + 30, beats: note.beats, maxHW: badgeHW, active: isActive, ink: note.isRest ? ViorcaTheme.ink : strColor)
                if !note.lyric.isEmpty {
                    ctx.draw(Text(note.lyric).font(.system(size: 11, weight: .medium)).foregroundColor(ViorcaTheme.ink),
                             at: CGPoint(x: cx, y: fingerY + 42))
                }
            }
        }
        .overlay(
            HStack(spacing: 0) {
                ForEach(startIdx..<endIdx, id: \.self) { k in
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { jumpTo(k) }
                        .onLongPressGesture(minimumDuration: 0.45) { markLoopNote(k) }
                }
            }
            .padding(.leading, 58)
            .padding(.trailing, 14)
        )
        .shadow(color: .black.opacity(0.45), radius: 10, x: 0, y: 4)
    }

    private func fingerboardCard(activeNote: ScoreNote?) -> some View {
        let strings: [(name: String, color: Color)] = [
            ("SOL", ViorcaTheme.colSol), ("RE", ViorcaTheme.colRe),
            ("LA", ViorcaTheme.colLa), ("Mİ", ViorcaTheme.colMi)
        ]
        return Canvas { ctx, size in
            let left: CGFloat = 54
            let right: CGFloat = size.width - 18
            let boardW = right - left
            let topY: CGFloat = 20
            let rowH: CGFloat = (size.height - 30) / 4

            ctx.fill(Path(roundedRect: CGRect(x: left, y: topY - 4, width: boardW, height: size.height - 24), cornerRadius: 9),
                     with: .linearGradient(Gradient(colors: [Color(hex: 0x261B15), Color(hex: 0x160F0B)]),
                                           startPoint: CGPoint(x: left, y: topY - 4), endPoint: CGPoint(x: left, y: size.height - 8)))
            ctx.fill(Path(CGRect(x: left, y: topY - 4, width: 5, height: size.height - 24)), with: .color(ViorcaTheme.ivory.opacity(0.82)))

            for f in 1...4 {
                let fx = left + boardW * (CGFloat(f) / 4.6)
                var guide = Path(); guide.move(to: CGPoint(x: fx, y: topY - 2)); guide.addLine(to: CGPoint(x: fx, y: size.height - 10))
                ctx.stroke(guide, with: .color(ViorcaTheme.brass.opacity(0.24)), lineWidth: 1)
                ctx.draw(Text("\(f)").font(.system(size: 10.5, weight: .bold)).foregroundColor(ViorcaTheme.muted), at: CGPoint(x: fx, y: 8))
            }

            for (i, s) in strings.enumerated() {
                let sy = topY + rowH * (CGFloat(i) + 0.5)
                let isActiveStr = activeNote?.stringName.uppercased() == s.name || (s.name == "Mİ" && activeNote?.stringName.uppercased() == "MI")
                ctx.draw(Text(s.name).font(.system(size: 12, weight: .bold)).foregroundColor(isActiveStr ? s.color : ViorcaTheme.dim), at: CGPoint(x: 24, y: sy))
                var line = Path(); line.move(to: CGPoint(x: left, y: sy)); line.addLine(to: CGPoint(x: right, y: sy))
                ctx.stroke(line, with: .color(isActiveStr ? s.color : ViorcaTheme.dim.opacity(0.35)), lineWidth: isActiveStr ? 3.0 : 1.5)
                if isActiveStr, let n = activeNote, !n.isRest {
                    let fNum = Int(n.finger.prefix(1)) ?? 0
                    let fx = fNum == 0 ? left + 2.5 : (left + boardW * (CGFloat(min(4, fNum)) / 4.6))
                    let r: CGFloat = fingerSize == 2 ? 15 : (fingerSize == 1 ? 13 : 11)
                    ctx.fill(Path(ellipseIn: CGRect(x: fx - r, y: sy - r, width: r * 2, height: r * 2)), with: .color(s.color))
                    ctx.stroke(Path(ellipseIn: CGRect(x: fx - r, y: sy - r, width: r * 2, height: r * 2)), with: .color(ViorcaTheme.ivory), lineWidth: 2)
                    ctx.draw(Text("\(fNum)").font(.system(size: r, weight: .bold)).foregroundColor(ViorcaTheme.ivory), at: CGPoint(x: fx, y: sy))
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color(hex: 0x1E1510))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(ViorcaTheme.border, lineWidth: 1))
    }

    // MARK: - Centered Counter & Bottom Bar

    private func liveStatusStrip(activeNote: ScoreNote?, beat: Double, activeIdx: Int) -> some View {
        ZStack {
            Text("\(activeIdx + 1)/\(song.notes.count)  ·  \(String(format: "%.1f/%.0f vr", beat, song.length))")
                .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                .foregroundColor(ViorcaTheme.dim)
            HStack {
                Spacer()
                if mic.isListening && mic.detectedHz > 0, let n = activeNote, !n.isRest {
                    let cents = PitchDetector.cents(hz: mic.detectedHz, targetMidi: n.midi)
                    Text(String(format: "%+.0f sent", cents))
                        .font(.system(size: 12, weight: .bold).monospacedDigit())
                        .foregroundColor(abs(cents) <= 40 ? ViorcaTheme.green : ViorcaTheme.red)
                }
            }
        }
        .padding(.horizontal, 4)
    }

    private func progressBar(beat: Double) -> some View {
        Slider(
            value: Binding(
                get: { isScrubbing ? sliderBeat : beat },
                set: { val in isScrubbing = true; sliderBeat = val }
            ),
            in: 0...max(1, song.length),
            onEditingChanged: { editing in
                if !editing {
                    currentBeat = sliderBeat
                    guidedIdx = song.noteIndex(at: sliderBeat)
                    lastTriggeredIdx = -1
                    if isPlaying {
                        if playingPiano {
                            piano.seek(toBeat: sliderBeat)
                        } else if playingLocalAudio {
                            let dur = trackStore.durationSeconds()
                            if dur > 0 && song.length > 0 {
                                trackStore.seek(to: (sliderBeat / song.length) * dur)
                            }
                        } else if playingRealAudio, let times = activeSyncTimes {
                            trackStore.seek(to: song.secondsAtBeat(sliderBeat, times: times))
                        } else {
                            startDate = Date()
                        }
                    }
                    isScrubbing = false
                }
            }
        )
        .tint(ViorcaTheme.gold)
    }

    @ViewBuilder
    private var bottomControls: some View {
        if studyMode == .read {
            // Exact Android `layoutSheet()` readMode bar: [Başa] [−] [1,0×] [+] [Kaydır]
            HStack(spacing: 6) {
                LuthierButton(title: "Başa", style: .ebony, fontSize: 13, height: 46) {
                    isAutoScrolling = false
                    currentBeat = 0
                    scrollResetToken += 1
                }
                .frame(width: 68)
                LuthierButton(title: "−", style: .chip, fontSize: 16, height: 46) {
                    autoScrollSpeed = max(0.4, (autoScrollSpeed - 0.2).rounded(toPlaces: 1))
                }
                .frame(width: 42)
                Text(String(format: "%.1f×", autoScrollSpeed).replacingOccurrences(of: ".", with: ","))
                    .font(.system(size: 13, weight: .bold).monospacedDigit())
                    .foregroundColor(ViorcaTheme.ivory)
                    .frame(width: 46)
                LuthierButton(title: "+", style: .chip, fontSize: 16, height: 46) {
                    autoScrollSpeed = min(2.6, (autoScrollSpeed + 0.2).rounded(toPlaces: 1))
                }
                .frame(width: 42)
                LuthierButton(title: isAutoScrolling ? "Duraklat" : "Kaydır", style: .brass, fullWidth: true, fontSize: 15, height: 46) {
                    isAutoScrolling.toggle()
                }
            }
        } else {
            HStack(spacing: 8) {
                LuthierButton(title: "Başa dön", style: .ebony, fullWidth: true, fontSize: 13.5, height: 48, action: resetPlayback)
                    .frame(width: 112)
                LuthierButton(title: "♪", style: .icon, fontSize: 19, height: 48) {
                    let idx = song.noteIndex(at: currentBeat)
                    if song.notes.indices.contains(idx), !song.notes[idx].isRest {
                        violin.playNote(midi: song.notes[idx].midi, duration: 1.0)
                    }
                }
                .frame(width: 52)
                LuthierButton(
                    title: isPlaying ? "Duraklat" : "Başlat",
                    systemImage: isPlaying ? "pause.fill" : "play.fill",
                    style: .brass,
                    fullWidth: true,
                    fontSize: 16,
                    height: 48,
                    action: togglePlayback
                )
            }
        }
    }

    // MARK: - Complete Settings Sheet (12 Android Sections)

    private func settingsSectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .bold))
            .tracking(1.1)
            .foregroundColor(ViorcaTheme.gold)
    }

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

                    settingsSectionTitle("GÖRÜNÜM")
                    LuthierCard(featured: false, padding: 12) {
                        VStack(spacing: 8) {
                            HStack(spacing: 6) {
                                LuthierButton(title: "Notalı", style: .chip, active: showNotes, fullWidth: true, fontSize: 12.5, height: 36) { showNotes = true }
                                LuthierButton(title: "Parmak", style: .chip, active: !showNotes, fullWidth: true, fontSize: 12.5, height: 36) { showNotes = false }
                            }
                            HStack(spacing: 6) {
                                LuthierButton(title: "Sabit 2 satır", style: .chip, active: flowLayout == 0, fullWidth: true, fontSize: 11.5, height: 36) { flowLayout = 0 }
                                LuthierButton(title: "Kayan şerit", style: .chip, active: flowLayout == 1, fullWidth: true, fontSize: 11.5, height: 36) { flowLayout = 1 }
                                LuthierButton(title: "Tam sayfa", style: .chip, active: flowLayout == 2, fullWidth: true, fontSize: 11.5, height: 36) { flowLayout = 2 }
                            }
                            HStack(spacing: 6) {
                                LuthierButton(title: "Standart renk", style: .chip, active: !colorStrings, fullWidth: true, fontSize: 12.5, height: 36) { colorStrings = false }
                                LuthierButton(title: "Renkli teller", style: .chip, active: colorStrings, fullWidth: true, fontSize: 12.5, height: 36) { colorStrings = true }
                            }
                        }
                    }

                    settingsSectionTitle("PARMAK BOYUTU")
                    HStack(spacing: 6) {
                        let fs = ["Normal", "Büyük", "Çok Büyük"]
                        ForEach(0..<3, id: \.self) { i in
                            LuthierButton(title: fs[i], style: .chip, active: fingerSize == i, fullWidth: true, fontSize: 12, height: 36) { fingerSize = i }
                        }
                    }

                    settingsSectionTitle("GERİ SAYIM (BAŞLAT ÖNCESİ)")
                    HStack(spacing: 6) {
                        let vals = [0, 3, 5]
                        let lbls = ["Kapalı", "3 sn", "5 sn"]
                        ForEach(0..<3, id: \.self) { i in
                            LuthierButton(title: lbls[i], style: .chip, active: countdownSec == vals[i], fullWidth: true, fontSize: 12.5, height: 36) { countdownSec = vals[i] }
                        }
                    }

                    settingsSectionTitle("METRONOM (AHŞAP TIK SESİ)")
                    HStack(spacing: 6) {
                        let mLbls = ["Kapalı", "Geri Sayım", "Sürekli"]
                        ForEach(0..<3, id: \.self) { i in
                            LuthierButton(title: mLbls[i], style: .chip, active: metronomeMode == i, fullWidth: true, fontSize: 12, height: 36) {
                                metronomeMode = i
                                if i == 2 && isPlaying { metronome.start(bpm: tempo) } else { metronome.stop() }
                            }
                        }
                    }

                    settingsSectionTitle("SES–GÖRÜNTÜ SENKRONU (BLUETOOTH)")
                    HStack(spacing: 6) {
                        LuthierButton(title: "−", style: .ebony, fontSize: 16, height: 38) { syncOffsetMs = max(-150, syncOffsetMs - 25) }.frame(width: 44)
                        Text("\(syncOffsetMs > 0 ? "+" : "")\(syncOffsetMs) ms")
                            .font(.system(size: 14, weight: .bold).monospacedDigit())
                            .foregroundColor(ViorcaTheme.ivory)
                            .frame(maxWidth: .infinity)
                        LuthierButton(title: "+", style: .ebony, fontSize: 16, height: 38) { syncOffsetMs = min(250, syncOffsetMs + 25) }.frame(width: 44)
                        LuthierButton(title: "Sıfırla", style: .chip, fontSize: 11.5, height: 38) { syncOffsetMs = 0 }.frame(width: 70)
                    }

                    settingsSectionTitle("TEMPO")
                    LuthierCard(featured: false, padding: 12) {
                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                LuthierButton(title: "−", style: .ebony, fontSize: 16, height: 36) { tempo = max(35, tempo - 5) }.frame(width: 46)
                                Text("\(Int(tempo)) BPM")
                                    .font(.system(size: 15, weight: .bold).monospacedDigit())
                                    .foregroundColor(ViorcaTheme.ivory)
                                    .frame(maxWidth: .infinity)
                                LuthierButton(title: "+", style: .ebony, fontSize: 16, height: 36) { tempo = min(180, tempo + 5) }.frame(width: 46)
                            }
                            Slider(value: $tempo, in: 35...180, step: 1).tint(ViorcaTheme.gold)
                        }
                    }

                    settingsSectionTitle(studyMode == .listen ? "DİNLEME KAYNAĞI" : "TAKİP KAYNAĞI")
                    VStack(spacing: 8) {
                        HStack(spacing: 6) {
                            LuthierButton(title: "Keman", style: .chip, active: pianoModeRaw == 0, fullWidth: true, fontSize: 11.5, height: 36) { pianoModeRaw = 0 }
                            LuthierButton(title: "Piyano eşliği", style: .chip, active: pianoModeRaw == 1, fullWidth: true, fontSize: 11.2, height: 36) { pianoModeRaw = 1 }
                            LuthierButton(title: "Piyano+Melodi", style: .chip, active: pianoModeRaw == 2, fullWidth: true, fontSize: 11.0, height: 36) { pianoModeRaw = 2 }
                        }
                        HStack(spacing: 6) {
                            LuthierButton(title: "Mikrofon", style: .chip, active: !previewMode, fullWidth: true, fontSize: 12.5, height: 36) { previewMode = false }
                            LuthierButton(title: "İzleme", style: .chip, active: previewMode, fullWidth: true, fontSize: 12.5, height: 36) { previewMode = true }
                        }
                        HStack(spacing: 6) {
                            LuthierButton(title: "Gerçek Keman (.m4a)", style: .chip, active: useRealViolin, fullWidth: true, fontSize: 11.5, height: 36) { useRealViolin = true; pianoModeRaw = 0 }
                            LuthierButton(title: "Solo Sentez", style: .chip, active: !useRealViolin, fullWidth: true, fontSize: 11.5, height: 36) { useRealViolin = false; pianoModeRaw = 0 }
                        }
                        HStack(spacing: 6) {
                            LuthierButton(title: "📁 Cihazdan ses seç…", style: .ebony, fullWidth: true, fontSize: 12, height: 38) {
                                showSettings = false
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                    showAudioImporter = true
                                }
                            }
                            if trackStore.hasLocalAudio(song) {
                                LuthierButton(title: "✕ Kaldır", style: .chip, fontSize: 11.5, height: 38) {
                                    trackStore.removeLocalAudio(for: song)
                                    resetPlayback()
                                }
                            }
                        }
                        HStack(spacing: 6) {
                            LuthierButton(title: "Keman Sesi", style: .chip, active: guideAudioOn, fullWidth: true, fontSize: 12, height: 36) { guideAudioOn.toggle() }
                            LuthierButton(
                                title: progress.isFavorite(song.title) ? "♥ Favoride" : "♡ Favoriye Ekle",
                                style: .chip,
                                active: progress.isFavorite(song.title),
                                fullWidth: true,
                                fontSize: 12,
                                height: 36
                            ) { progress.toggleFavorite(song.title) }
                        }
                        if !song.hasBundledAudio {
                            LuthierButton(
                                title: trackStore.isDownloaded(song) ? "✓ Gerçek Keman İndirildi" : (trackStore.isDownloading ? "İndiriliyor…" : "⬇ Gerçek Keman Kaydı İndir (GitHub)"),
                                style: .ebony,
                                fullWidth: true,
                                fontSize: 12.5,
                                height: 40
                            ) {
                                guard !trackStore.isDownloading else { return }
                                trackStore.download(song: song) { ok, msg in
                                    if ok { activeSyncTimes = trackStore.loadNoteTimes(for: song) }
                                    trackNotice = msg
                                    showTrackNotice = true
                                }
                            }
                        }
                    }

                    settingsSectionTitle("HATA TEKRARI (BÖLÜM BAŞINA DÖN)")
                    HStack(spacing: 6) {
                        let vals = [0, 3, 5]
                        let lbls = ["Kapalı", "3 yanlış", "5 yanlış"]
                        ForEach(0..<3, id: \.self) { i in
                            LuthierButton(title: lbls[i], style: .chip, active: mistakeLimit == vals[i], fullWidth: true, fontSize: 12, height: 36) { mistakeLimit = vals[i]; consecutiveMistakes = 0 }
                        }
                    }

                    settingsSectionTitle("SÜREKLİ DEM SESİ (ENTONASYON ÇAPASI)")
                    HStack(spacing: 5) {
                        ForEach(droneOptions, id: \.0) { label, midi in
                            LuthierButton(title: label, style: .chip, active: droneMidi == midi, fullWidth: true, fontSize: 11.5, height: 36) {
                                droneMidi = midi
                                if let m = midi { tone.startDrone(midi: m) } else { tone.stopDrone() }
                            }
                        }
                    }

                    settingsSectionTitle("KENDİNİ KAYDET & DİNLE (GEÇİCİ RAM)")
                    LuthierCard(featured: false, padding: 12) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(recorder.statusText).font(.caption).foregroundColor(ViorcaTheme.dim)
                            HStack(spacing: 8) {
                                LuthierButton(
                                    title: recorder.isRecording ? "Kaydı Durdur" : "🎙 Kendini Kaydet (60 sn)",
                                    style: recorder.isRecording ? .brass : .ebony,
                                    fullWidth: true,
                                    fontSize: 12.5,
                                    height: 38
                                ) {
                                    if recorder.isRecording { recorder.stopRecording() } else { recorder.startRecording() }
                                }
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

                    settingsSectionTitle("DEPOLAMA & KEMAN KAYITLARI")
                    LuthierButton(
                        title: "İndirilen Kayıtlar (\(trackStore.downloadedCount(in: songs)) · \(trackStore.totalDownloadedMBString))",
                        style: .ebony,
                        fullWidth: true,
                        fontSize: 13,
                        height: 40
                    ) {
                        showSettings = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { showStorageSheet = true }
                    }

                    settingsSectionTitle("REHBER & EGZERSİZ")
                    HStack(spacing: 6) {
                        LuthierButton(title: "Ders rehberi", style: .ebony, fullWidth: true, fontSize: 12.5, height: 40) { showHelpAlert = true }
                        if let onOpenGuide {
                            LuthierButton(title: "Duruş & Plan", style: .ebony, fullWidth: true, fontSize: 12.5, height: 40) {
                                showSettings = false; onOpenGuide()
                            }
                        }
                    }
                    LuthierButton(title: "✨ Makam / Dizi Egzersizi Üret", style: .brass, fullWidth: true, fontSize: 13, height: 42) {
                        showSettings = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { showMakamSheet = true }
                    }
                }
                .padding(20)
            }
        }
    }

    private var storageSheet: some View {
        ZStack {
            ViorcaTheme.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("İndirilen Keman Kayıtları")
                        .font(.system(size: 20, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.gold)
                    Spacer()
                    LuthierButton(title: "Kapat", style: .brass, fontSize: 12.5, height: 34) { showStorageSheet = false }
                }
                let downloaded = songs.filter { trackStore.isDownloaded($0) }
                Text("Gömülü: 18 eser/nakarat (.m4a) · İndirilen: \(downloaded.count) kayıt (\(trackStore.totalDownloadedMBString))")
                    .font(.caption).foregroundColor(ViorcaTheme.dim)

                if downloaded.isEmpty {
                    LuthierCard(featured: false, padding: 16) {
                        Text("Henüz GitHub'dan indirilmiş ek keman kaydı yok.\n\nEser içindeki '⬇ Gerçek keman kaydını indir' şeridiyle tek dokunuşla indirebilirsin.")
                            .font(.subheadline).foregroundColor(ViorcaTheme.ivory)
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(downloaded) { item in
                                LuthierCard(featured: false, padding: 10) {
                                    HStack {
                                        Text(item.title).font(.subheadline).foregroundColor(ViorcaTheme.ivory).lineLimit(1)
                                        Spacer()
                                        LuthierButton(title: "Sil", style: .chip, fontSize: 11.5, height: 30) { trackStore.delete(item) }
                                    }
                                }
                            }
                        }
                    }
                    LuthierButton(title: "Tümünü Sil", style: .ebony, fullWidth: true, fontSize: 13, height: 40) { trackStore.deleteAll() }
                }
                Spacer()
            }
            .padding(20)
        }
    }

    private var makamSheet: some View {
        ZStack {
            ViorcaTheme.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Makam / Dizi Egzersizi Üret")
                        .font(.system(size: 20, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.gold)
                    Spacer()
                    LuthierButton(title: "İptal", style: .chip, fontSize: 12.5, height: 34) { showMakamSheet = false }
                }
                settingsSectionTitle("MAKAM")
                HStack(spacing: 6) {
                    ForEach(0..<MakamGenerator.makams.count, id: \.self) { i in
                        LuthierButton(title: MakamGenerator.makams[i], style: .chip, active: selectedMakamIdx == i, fullWidth: true, fontSize: 12, height: 38) { selectedMakamIdx = i }
                    }
                }
                settingsSectionTitle("NOTA SAYISI: \(makamNoteCount)")
                HStack(spacing: 6) {
                    ForEach([8, 12, 16, 20], id: \.self) { n in
                        LuthierButton(title: "\(n)", style: .chip, active: makamNoteCount == n, fullWidth: true, fontSize: 12.5, height: 38) { makamNoteCount = n }
                    }
                }
                Spacer()
                LuthierButton(title: "Egzersizi Oluştur & Başla", style: .brass, fullWidth: true, fontSize: 14.5, height: 46) {
                    let ex = MakamGenerator.generate(makamIndex: selectedMakamIdx, length: makamNoteCount)
                    showMakamSheet = false
                    stopSession()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        onSelectSong?(ex)
                    }
                }
            }
            .padding(20)
        }
    }

    // MARK: - Playback, Coach, Countdown, Sync Offset, Mistake Retry & A–B Loop

    private func computeBeat(now: Date) -> Double {
        guard isPlaying else { return currentBeat }
        if playingPiano {
            let b = min(song.length, piano.currentBeat())
            if hasLoop && b >= song.notes[loopEnd].start + song.notes[loopEnd].beats {
                DispatchQueue.main.async { self.jumpTo(self.loopStart) }
                return song.notes[loopStart].start
            }
            if !hasLoop && (piano.isFinished() || b >= song.length - 0.001) {
                DispatchQueue.main.async {
                    if self.isPlaying && self.playingPiano { self.finishRun() }
                }
            }
            return b
        }
        if playingRealAudio {
            let sec = trackStore.currentTimeSeconds() + Double(syncOffsetMs) / 1000.0
            let b: Double
            if playingLocalAudio {
                let dur = max(0.1, trackStore.durationSeconds())
                b = min(song.length, max(0, (sec / dur) * song.length))
            } else if let times = activeSyncTimes {
                b = min(song.length, song.beatAtSeconds(sec, times: times))
            } else {
                b = currentBeat
            }
            if hasLoop && b >= song.notes[loopEnd].start + song.notes[loopEnd].beats {
                DispatchQueue.main.async { self.jumpTo(self.loopStart) }
                return song.notes[loopStart].start
            }
            if !hasLoop && (trackStore.isAudioFinished() || b >= song.length - 0.001) {
                DispatchQueue.main.async {
                    if self.isPlaying && self.playingRealAudio { self.finishRun() }
                }
            }
            return b
        }
        if studyMode == .practice && !previewMode {
            return song.notes.indices.contains(guidedIdx) ? song.notes[guidedIdx].start : currentBeat
        }
        guard let startDate else { return currentBeat }
        let elapsed = now.timeIntervalSince(startDate)
        let b = currentBeat + max(0, elapsed) * (activeTempoAnchor / 60.0)
        if hasLoop && b >= song.notes[loopEnd].start + song.notes[loopEnd].beats {
            DispatchQueue.main.async { self.jumpTo(self.loopStart) }
            return song.notes[loopStart].start
        }
        return min(song.length, b)
    }

    private func handleNoteStep(_ idx: Int) {
        guard isPlaying, idx != lastTriggeredIdx, song.notes.indices.contains(idx) else { return }
        if lastTriggeredIdx >= 0 && lastTriggeredIdx < idx && !previewMode && studyMode != .listen && studyMode != .read {
            if song.notes.indices.contains(lastTriggeredIdx) {
                let prev = song.notes[lastTriggeredIdx]
                let prevEval = noteEval(lastTriggeredIdx)
                if !prev.isRest && prevEval < 0 {
                    consecutiveMistakes += 1
                    if mistakeLimit > 0 && consecutiveMistakes >= mistakeLimit {
                        consecutiveMistakes = 0
                        let target = hasLoop ? loopStart : 0
                        mistakeBanner = "\(mistakeLimit) yanlış · Bölüm başına dönüldü"
                        jumpTo(target)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { mistakeBanner = "" }
                        return
                    }
                } else if !prev.isRest && prevEval > 0 {
                    consecutiveMistakes = 0
                }
            }
        }
        lastTriggeredIdx = idx
        let note = song.notes[idx]
        if !playingRealAudio && !playingPiano && guideAudioOn && !note.isRest && studyMode != .read {
            let dur = max(0.25, note.beats * (60.0 / tempo))
            violin.playNote(midi: note.midi, duration: dur)
        }
        if !playingRealAudio && !playingPiano && idx == song.notes.count - 1 {
            let delay = max(0.3, note.beats * (60.0 / tempo))
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                if isPlaying && !playingRealAudio && !playingPiano && lastTriggeredIdx == idx { finishRun() }
            }
        }
    }

    private func handleMicSample(hz: Double) {
        guard isPlaying, !previewMode, studyMode != .listen, studyMode != .read else { return }
        if studyMode == .practice {
            guard song.notes.indices.contains(guidedIdx) else { return }
            let n = song.notes[guidedIdx]
            let now = Date().timeIntervalSinceReferenceDate
            let advance = coach.sample(targetMidi: n.isRest ? 0 : n.midi, hz: hz, now: now)
            coachProgress = coach.progress
            if hz > 0 && !n.isRest && heardCounts.indices.contains(guidedIdx) && hitCounts.indices.contains(guidedIdx) {
                heardCounts[guidedIdx] += 1
                if PitchDetector.matches(hz: hz, targetMidi: n.midi) { hitCounts[guidedIdx] += 1 }
            }
            if advance {
                let nextIdx = guidedIdx + 1
                if hasLoop && nextIdx > loopEnd {
                    guidedIdx = loopStart
                } else if nextIdx >= song.notes.count {
                    finishRun(); return
                } else {
                    guidedIdx = nextIdx
                }
                let repeatNote = guidedIdx > 0 && song.notes[guidedIdx].midi == song.notes[guidedIdx - 1].midi
                coach.enter(repeatNote: repeatNote)
                coachProgress = 0
                currentBeat = song.notes[guidedIdx].start
                if guideAudioOn && !song.notes[guidedIdx].isRest {
                    violin.playNote(midi: song.notes[guidedIdx].midi, duration: 0.7)
                }
            }
        } else if hz > 0 {
            let beat = computeBeat(now: Date())
            let idx = song.noteIndex(at: beat)
            guard song.notes.indices.contains(idx), heardCounts.indices.contains(idx), hitCounts.indices.contains(idx) else { return }
            let n = song.notes[idx]
            guard !n.isRest else { return }
            heardCounts[idx] += 1
            if PitchDetector.matches(hz: hz, targetMidi: n.midi) { hitCounts[idx] += 1 }
        }
    }

    private func togglePlayback() {
        if isPlaying {
            if playingPiano {
                currentBeat = computeBeat(now: Date())
                piano.stop()
            } else if playingRealAudio {
                currentBeat = computeBeat(now: Date())
                trackStore.pausePlayback()
            } else if let s = startDate {
                currentBeat = min(song.length, currentBeat + Date().timeIntervalSince(s) * (activeTempoAnchor / 60.0))
            }
            stopAudioOnly()
            return
        }
        if countdownSec > 0 && currentBeat < 0.01 && !showCountdown && studyMode != .listen {
            showCountdown = true
            return
        }
        beginPlaybackNow()
    }

    private func beginPlaybackNow() {
        introPlayer.stop()
        if currentBeat >= song.length {
            currentBeat = hasLoop ? song.notes[loopStart].start : 0
            guidedIdx = hasLoop ? loopStart : 0
            heardCounts = Array(repeating: 0, count: song.notes.count)
            hitCounts = Array(repeating: 0, count: song.notes.count)
            summaryBanner = ""
        }
        lastTriggeredIdx = -1
        consecutiveMistakes = 0
        mistakeBanner = ""
        coach.clear()
        coachProgress = 0
        activeTempoAnchor = tempo
        if practiceStart == nil { practiceStart = Date() }

        if studyMode == .listen || studyMode == .sheet {
            // 1. Piano accompaniment / piano+melody (exact Android Piano.java port)
            if pianoModeRaw > 0 {
                if piano.start(song: song, bpm: tempo, startBeat: currentBeat, includeMelody: pianoModeRaw == 2) {
                    playingPiano = true
                    playingRealAudio = false
                    playingLocalAudio = false
                    isPlaying = true
                    if metronomeMode == 2 { metronome.start(bpm: tempo) }
                    return
                }
            }
            // 2. User-imported local audio file for this piece
            if trackStore.hasLocalAudio(song) {
                let rate = Float(max(0.5, min(2.0, tempo / Double(song.tempo))))
                if trackStore.playAudio(for: song, startSec: 0, rate: rate, preferLocal: true) {
                    let dur = trackStore.durationSeconds()
                    if currentBeat > 0 && dur > 0 && song.length > 0 {
                        trackStore.seek(to: (currentBeat / song.length) * dur)
                    }
                    activeSyncTimes = nil
                    playingPiano = false
                    playingLocalAudio = true
                    playingRealAudio = true
                    isPlaying = true
                    if metronomeMode == 2 { metronome.start(bpm: tempo) }
                    return
                }
            }
            // 3. Bundled or GitHub-downloaded real violin `.m4a`
            if useRealViolin && trackStore.hasRealViolin(song) {
                let times = trackStore.loadNoteTimes(for: song)
                activeSyncTimes = times
                let startSec = times != nil ? song.secondsAtBeat(currentBeat, times: times) : 0
                let rate = Float(max(0.5, min(2.0, tempo / Double(song.tempo))))
                if trackStore.playAudio(for: song, startSec: startSec, rate: rate, preferLocal: false) {
                    playingPiano = false
                    playingLocalAudio = false
                    playingRealAudio = true
                    isPlaying = true
                    if metronomeMode == 2 { metronome.start(bpm: tempo) }
                    return
                }
            }
        }

        playingPiano = false
        playingLocalAudio = false
        playingRealAudio = false
        startDate = Date()
        isPlaying = true
        if metronomeMode == 2 { metronome.start(bpm: tempo) }
        if !previewMode && studyMode != .listen && studyMode != .read {
            mic.start()
        }
    }

    private func jumpTo(_ idx: Int) {
        guard song.notes.indices.contains(idx) else { return }
        guidedIdx = idx
        currentBeat = song.notes[idx].start
        sliderBeat = currentBeat
        lastTriggeredIdx = -1
        coach.clear()
        coachProgress = 0
        if isPlaying {
            if playingPiano {
                piano.seek(toBeat: currentBeat)
            } else if playingLocalAudio {
                let dur = trackStore.durationSeconds()
                if dur > 0 && song.length > 0 {
                    trackStore.seek(to: (currentBeat / song.length) * dur)
                }
            } else if playingRealAudio, let times = activeSyncTimes {
                let sec = song.secondsAtBeat(currentBeat, times: times)
                let rate = Float(max(0.5, min(2.0, tempo / Double(song.tempo))))
                _ = trackStore.playAudio(for: song, startSec: sec, rate: rate, preferLocal: false)
            } else {
                startDate = Date()
            }
        }
    }

    private func markLoopNote(_ idx: Int) {
        guard song.notes.indices.contains(idx) else { return }
        if loopStart < 0 || loopEnd >= 0 {
            loopStart = idx; loopEnd = -1
        } else if idx == loopStart {
            loopStart = -1; loopEnd = -1
        } else {
            let a = min(loopStart, idx), b = max(loopStart, idx)
            loopStart = a; loopEnd = b
            jumpTo(a)
        }
    }

    private func resetPlayback() {
        stopAudioOnly()
        showCountdown = false
        currentBeat = hasLoop ? song.notes[loopStart].start : 0
        sliderBeat = currentBeat
        guidedIdx = hasLoop ? loopStart : 0
        lastTriggeredIdx = -1
        consecutiveMistakes = 0
        mistakeBanner = ""
        summaryBanner = ""
        coach.clear()
        coachProgress = 0
        heardCounts = Array(repeating: 0, count: song.notes.count)
        hitCounts = Array(repeating: 0, count: song.notes.count)
    }

    private func stopAudioOnly() {
        isPlaying = false
        playingPiano = false
        playingLocalAudio = false
        playingRealAudio = false
        startDate = nil
        mic.stop()
        violin.stop()
        piano.stop()
        trackStore.stopPlayback()
        metronome.stop()
    }

    private func finishRun() {
        stopAudioOnly()
        if studyMode == .listen || studyMode == .read || previewMode { return }
        var good = 0, total = 0
        for i in song.notes.indices where !song.notes[i].isRest {
            total += 1
            if noteEval(i) > 0 { good += 1 }
        }
        let pct = total == 0 ? 0 : Int((Double(good) * 100.0 / Double(total)).rounded())
        progress.recordResult(song.title, percent: pct)
        summaryBanner = "Tamamlandı · Başarı: %\(pct) (\(good)/\(total) nota)"
    }

    private func stopSession() {
        showCountdown = false
        isAutoScrolling = false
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

private extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let p = pow(10.0, Double(places))
        return (self * p).rounded() / p
    }
}
