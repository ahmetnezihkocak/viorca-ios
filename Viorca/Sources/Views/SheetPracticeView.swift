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

struct SheetPracticeView: View {
    let song: ScoreItem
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

    // Per-note live evaluation
    @State private var heardCounts: [Int]
    @State private var hitCounts: [Int]
    @State private var summaryBanner = ""

    private let droneOptions: [(String, Int?)] = [("Kapalı", nil), ("Sol", 55), ("Re", 62), ("La", 69), ("Mi", 76)]

    init(song: ScoreItem) {
        self.song = song
        _tempo = State(initialValue: Double(max(35, min(180, song.tempo))))
        _heardCounts = State(initialValue: Array(repeating: 0, count: song.notes.count))
        _hitCounts = State(initialValue: Array(repeating: 0, count: song.notes.count))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                if !song.tip.isEmpty {
                    Text(song.tip)
                        .font(.footnote)
                        .foregroundColor(ViorcaTheme.gold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                }

                // 5 Sheet style selector
                Picker("Görünüm", selection: $style) {
                    ForEach(SheetStyle.allCases) { s in
                        Text(s.label).tag(s)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)

                TimelineView(.animation(paused: !isPlaying)) { timeline in
                    let beat = computeBeat(now: timeline.date)
                    let activeIdx = song.noteIndex(at: beat)
                    let activeNote = song.notes.indices.contains(activeIdx) ? song.notes[activeIdx] : nil

                    VStack(spacing: 10) {
                        liveBadge(activeNote: activeNote, beat: beat)
                            .padding(.horizontal, 16)

                        ScrollViewReader { proxy in
                            ScrollView(.horizontal, showsIndicators: true) {
                                staffCanvas(beat: beat, activeIdx: activeIdx)
                                    .frame(width: max(920, CGFloat(song.notes.count) * 80 + 140), height: 265)
                            }
                            .background(ViorcaTheme.card)
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(ViorcaTheme.border, lineWidth: 1))
                            .cornerRadius(14)
                            .padding(.horizontal, 16)
                        }
                    }
                    .onChange(of: activeIdx) { newIdx in
                        handleNoteStep(newIdx)
                    }
                }

                if !summaryBanner.isEmpty {
                    Text(summaryBanner)
                        .font(.subheadline.bold())
                        .foregroundColor(ViorcaTheme.green)
                        .padding(.horizontal, 16)
                }

                controlsPanel
                    .padding(.horizontal, 16)

                Spacer()
            }
            .padding(.top, 8)
            .background(ViorcaTheme.bg.ignoresSafeArea())
            .navigationTitle(song.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") {
                        stopSession()
                        dismiss()
                    }
                    .foregroundColor(ViorcaTheme.gold)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        progress.toggleFavorite(song.title)
                    } label: {
                        Image(systemName: progress.isFavorite(song.title) ? "heart.fill" : "heart")
                            .foregroundColor(ViorcaTheme.gold)
                    }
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
                if isPlaying && lastTriggeredIdx == idx {
                    finishRun()
                }
            }
        }
    }

    private func liveBadge(activeNote: ScoreNote?, beat: Double) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(activeNote?.name ?? "—")
                    .font(.title2.bold())
                    .foregroundColor(ViorcaTheme.cream)
                if let n = activeNote, !n.hand.isEmpty {
                    Text("\(n.hand)  ·  \(ScoreItem.formatBeats(n.beats)) vr")
                        .font(.subheadline)
                        .foregroundColor(ViorcaTheme.stringColor(for: n.stringName))
                }
            }
            Spacer()
            if mic.isListening && mic.detectedHz > 0, let n = activeNote, !n.isRest {
                let cents = PitchDetector.cents(hz: mic.detectedHz, targetMidi: n.midi)
                let ok = abs(cents) <= 40
                Text(String(format: "%+.0f sent", cents))
                    .font(.headline.monospacedDigit())
                    .foregroundColor(ok ? ViorcaTheme.green : ViorcaTheme.red)
            } else {
                Text(String(format: "%.1f / %.0f vuruş", beat, song.length))
                    .font(.caption.monospacedDigit())
                    .foregroundColor(ViorcaTheme.dim)
            }
        }
        .padding(12)
        .background(ViorcaTheme.panel)
        .cornerRadius(12)
    }

    private func staffCanvas(beat: Double, activeIdx: Int) -> some View {
        Canvas { ctx, size in
            let staffTop: CGFloat = 68
            let lineGap: CGFloat = 14
            let stepPx: CGFloat = lineGap / 2
            let baseY = staffTop + lineGap * 4
            let leftPad: CGFloat = 88
            let xSpacing: CGFloat = 80

            // Draw 5 staff lines (except finger-only mode)
            if style != .fingerOnly {
                for i in 0..<5 {
                    let y = staffTop + CGFloat(i) * lineGap
                    var p = Path()
                    p.move(to: CGPoint(x: 24, y: y))
                    p.addLine(to: CGPoint(x: size.width - 24, y: y))
                    ctx.stroke(p, with: .color(ViorcaTheme.dim.opacity(0.45)), lineWidth: 1)
                }

                // Time signature badge in Original style
                if style == .original {
                    ctx.draw(Text("4").font(.title3.bold()).foregroundColor(ViorcaTheme.gold),
                             at: CGPoint(x: 48, y: staffTop + lineGap * 1.1))
                    ctx.draw(Text("4").font(.title3.bold()).foregroundColor(ViorcaTheme.gold),
                             at: CGPoint(x: 48, y: staffTop + lineGap * 3.0))
                }
            }

            // Tempo-synced smooth gliding playhead across ALL 5 styles
            if let cur = song.notes.indices.contains(activeIdx) ? song.notes[activeIdx] : nil {
                let frac = max(0, min(1, (beat - cur.start) / max(0.05, cur.beats)))
                let cursorX = leftPad + (CGFloat(activeIdx) + CGFloat(frac)) * xSpacing
                var head = Path()
                head.move(to: CGPoint(x: cursorX, y: 20))
                head.addLine(to: CGPoint(x: cursorX, y: size.height - 20))
                ctx.stroke(head, with: .color(ViorcaTheme.gold.opacity(0.88)), lineWidth: 2.6)
            }

            // Measure barlines in Original style (every 4 beats)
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
                        ctx.stroke(bp, with: .color(ViorcaTheme.dim.opacity(0.5)), lineWidth: 1.2)
                        ctx.draw(Text("\(bar + 1)").font(.caption2).foregroundColor(ViorcaTheme.dim),
                                 at: CGPoint(x: bx + 8, y: staffTop - 16))
                    }
                }
                // Final double barline
                let fx = leftPad + CGFloat(song.notes.count) * xSpacing - 26
                var f1 = Path(); f1.move(to: CGPoint(x: fx, y: staffTop)); f1.addLine(to: CGPoint(x: fx, y: baseY))
                var f2 = Path(); f2.move(to: CGPoint(x: fx + 5, y: staffTop)); f2.addLine(to: CGPoint(x: fx + 5, y: baseY))
                ctx.stroke(f1, with: .color(ViorcaTheme.gold.opacity(0.7)), lineWidth: 1.2)
                ctx.stroke(f2, with: .color(ViorcaTheme.gold), lineWidth: 3)
            }

            // Notes
            for (idx, note) in song.notes.enumerated() {
                let x = leftPad + CGFloat(idx) * xSpacing
                let isActive = idx == activeIdx
                let eval = heardCounts[idx] >= 2 ? (hitCounts[idx] * 2 > heardCounts[idx] ? 1 : -1) : 0
                let evalColor: Color = eval > 0 ? ViorcaTheme.green : (eval < 0 ? ViorcaTheme.red : (isActive ? ViorcaTheme.gold : ViorcaTheme.stringColor(for: note.stringName)))

                // Alternating bow mark Π / V above staff
                if !note.isRest {
                    let bowSym = (idx % 2 == 0) ? "Π" : "V"
                    ctx.draw(Text(bowSym).font(.caption2.bold()).foregroundColor(ViorcaTheme.dim),
                             at: CGPoint(x: x, y: staffTop - 28))
                }

                if style == .fingerOnly {
                    let label = note.isRest ? "Es" : (note.finger.isEmpty ? note.name : note.finger)
                    ctx.fill(Path(roundedRect: CGRect(x: x - 24, y: staffTop + 12, width: 48, height: 48), cornerRadius: 10),
                             with: .color(evalColor.opacity(isActive ? 0.95 : 0.25)))
                    ctx.draw(Text(label).font(.title3.bold()).foregroundColor(isActive ? ViorcaTheme.bg : ViorcaTheme.cream),
                             at: CGPoint(x: x, y: staffTop + 36))
                } else if note.isRest {
                    ctx.draw(Text("𝄽").font(.title2).foregroundColor(ViorcaTheme.dim),
                             at: CGPoint(x: x, y: staffTop + lineGap * 2))
                } else {
                    let y = baseY - CGFloat(note.step) * stepPx
                    let rect = CGRect(x: x - 8.5, y: y - 6, width: 17, height: 12)
                    if note.beats >= 2.0 {
                        ctx.stroke(Path(ellipseIn: rect), with: .color(evalColor), lineWidth: 2.2)
                    } else {
                        ctx.fill(Path(ellipseIn: rect), with: .color(evalColor))
                    }
                    // Stem
                    if note.beats < 4.0 {
                        var sp = Path()
                        let up = note.step < 4
                        let sx = up ? x + 8 : x - 8
                        sp.move(to: CGPoint(x: sx, y: y))
                        sp.addLine(to: CGPoint(x: sx, y: up ? y - 30 : y + 30))
                        ctx.stroke(sp, with: .color(evalColor), lineWidth: 1.6)
                    }
                    // Ledger lines below E4
                    var lStep = -2
                    while lStep >= note.step {
                        let ly = baseY - CGFloat(lStep) * stepPx
                        var lp = Path()
                        lp.move(to: CGPoint(x: x - 13, y: ly))
                        lp.addLine(to: CGPoint(x: x + 13, y: ly))
                        ctx.stroke(lp, with: .color(ViorcaTheme.dim.opacity(0.65)), lineWidth: 1)
                        lStep -= 2
                    }
                }

                // Bottom labels clearly below G3 ledger lines (no lyric overlap)
                if style == .noteName || style == .original {
                    ctx.draw(Text(note.name).font(.caption2.bold()).foregroundColor(isActive ? ViorcaTheme.gold : ViorcaTheme.cream),
                             at: CGPoint(x: x, y: baseY + 58))
                }
                if (style == .noteFinger || style == .original) && !note.finger.isEmpty {
                    ctx.draw(Text(note.finger).font(.caption2).foregroundColor(ViorcaTheme.dim),
                             at: CGPoint(x: x, y: baseY + 76))
                }
                if !note.lyric.isEmpty {
                    ctx.draw(Text(note.lyric).font(.caption2).foregroundColor(ViorcaTheme.gold.opacity(0.9)),
                             at: CGPoint(x: x, y: baseY + 96))
                }
                // Beat duration hint
                ctx.draw(Text("\(ScoreItem.formatBeats(note.beats)) vr").font(.system(size: 9)).foregroundColor(ViorcaTheme.dim.opacity(0.8)),
                         at: CGPoint(x: x, y: baseY + 112))
            }
        }
    }

    private var controlsPanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    togglePlayback()
                } label: {
                    Label(isPlaying ? "Duraklat" : "Başlat", systemImage: isPlaying ? "pause.fill" : "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(ViorcaTheme.gold)
                        .foregroundColor(ViorcaTheme.bg)
                        .cornerRadius(12)
                }

                Button {
                    resetPlayback()
                } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.headline)
                        .padding(12)
                        .background(ViorcaTheme.card)
                        .foregroundColor(ViorcaTheme.cream)
                        .cornerRadius(12)
                }
            }

            HStack(spacing: 8) {
                Toggle("Keman Sesi", isOn: $guideAudioOn)
                    .font(.caption.bold())
                    .tint(ViorcaTheme.gold)
                    .padding(10)
                    .background(ViorcaTheme.card)
                    .cornerRadius(10)

                Button {
                    if metronome.isEnabled { metronome.stop() } else { metronome.start(bpm: tempo) }
                } label: {
                    Label("Metronom", systemImage: metronome.isEnabled ? "metronome.fill" : "metronome")
                        .font(.caption.bold())
                        .padding(10)
                        .frame(maxWidth: .infinity)
                        .background(metronome.isEnabled ? ViorcaTheme.gold : ViorcaTheme.card)
                        .foregroundColor(metronome.isEnabled ? ViorcaTheme.bg : ViorcaTheme.cream)
                        .cornerRadius(10)
                }
            }

            // Tempo slider
            HStack {
                Text("Tempo: \(Int(tempo)) BPM")
                    .font(.subheadline.monospacedDigit())
                    .foregroundColor(ViorcaTheme.cream)
                Slider(value: $tempo, in: 35...180, step: 1)
                    .tint(ViorcaTheme.gold)
            }
            .padding(12)
            .background(ViorcaTheme.card)
            .cornerRadius(12)

            // Drone & Self-Recorder strip
            HStack(spacing: 8) {
                Menu {
                    ForEach(droneOptions, id: \.0) { label, midi in
                        Button(label) {
                            droneMidi = midi
                            if let m = midi { tone.startDrone(midi: m) } else { tone.stopDrone() }
                        }
                    }
                } label: {
                    let activeName = droneOptions.first { $0.1 == droneMidi }?.0 ?? "Kapalı"
                    Label("Dem: \(activeName)", systemImage: "waveform")
                        .font(.caption.bold())
                        .padding(10)
                        .frame(maxWidth: .infinity)
                        .background(droneMidi == nil ? ViorcaTheme.card : ViorcaTheme.green.opacity(0.25))
                        .foregroundColor(ViorcaTheme.cream)
                        .cornerRadius(10)
                }

                Button {
                    if recorder.isRecording { recorder.stopRecording() } else { recorder.startRecording() }
                } label: {
                    Label(recorder.isRecording ? "Durdur" : "Kaydet", systemImage: recorder.isRecording ? "stop.circle.fill" : "record.circle")
                        .font(.caption.bold())
                        .padding(10)
                        .frame(maxWidth: .infinity)
                        .background(recorder.isRecording ? ViorcaTheme.red : ViorcaTheme.card)
                        .foregroundColor(recorder.isRecording ? ViorcaTheme.bg : ViorcaTheme.cream)
                        .cornerRadius(10)
                }

                if recorder.hasRecording {
                    Button {
                        if recorder.isPlaying { recorder.stopPlayback() } else { recorder.playRecording() }
                    } label: {
                        Image(systemName: recorder.isPlaying ? "stop.fill" : "play.fill")
                            .padding(10)
                            .background(ViorcaTheme.gold.opacity(0.25))
                            .foregroundColor(ViorcaTheme.gold)
                            .cornerRadius(10)
                    }
                }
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
        var good = 0
        var total = 0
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
