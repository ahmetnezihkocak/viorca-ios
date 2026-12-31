import SwiftUI

/// Shared vector engraving helpers mirroring Android `SheetView.java` & `PracticeView.java`.
/// NO Unicode musical rests (𝄽) — fixes iPadOS missing-glyph `[?]` box permanently!
enum EngravingGlyphs {
    static func drawRest(ctx: inout GraphicsContext, beats: Double, cx: CGFloat, staffTop: CGFloat, step: CGFloat, ink: Color) {
        if beats >= 3.5 {
            // Whole rest hanging from line 4 (second from top)
            ctx.fill(Path(CGRect(x: cx - 5.2, y: staffTop + step, width: 10.4, height: step * 0.5)), with: .color(ink))
        } else if beats >= 1.85 {
            // Half rest sitting on line 3 (middle)
            ctx.fill(Path(CGRect(x: cx - 5.2, y: staffTop + step * 2 - step * 0.5, width: 10.4, height: step * 0.5)), with: .color(ink))
        } else if beats >= 0.85 {
            // Exact vector quarter rest zig-zag (SheetView.java#L1052-L1064)
            var p = Path()
            p.move(to: CGPoint(x: cx - 1.8, y: staffTop + step * 0.65))
            p.addLine(to: CGPoint(x: cx + 2.8, y: staffTop + step * 1.45))
            p.addLine(to: CGPoint(x: cx - 2.4, y: staffTop + step * 2.15))
            p.addLine(to: CGPoint(x: cx + 2.6, y: staffTop + step * 2.95))
            p.addQuadCurve(
                to: CGPoint(x: cx + 0.5, y: staffTop + step * 3.65),
                control: CGPoint(x: cx - 2.1, y: staffTop + step * 3.15)
            )
            ctx.stroke(p, with: .color(ink), style: StrokeStyle(lineWidth: max(1.9, step * 0.28), lineCap: .round, lineJoin: .round))
        } else {
            // Eighth / sixteenth rest
            let topY = staffTop + step * 1.25
            let botY = staffTop + step * 3.25
            var stem = Path()
            stem.move(to: CGPoint(x: cx + 2.5, y: topY))
            stem.addLine(to: CGPoint(x: cx - 2.0, y: botY))
            ctx.stroke(stem, with: .color(ink), style: StrokeStyle(lineWidth: max(1.4, step * 0.20), lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - 3.6, y: topY, width: 4.4, height: 4.4)), with: .color(ink))
            if beats <= 0.375 {
                ctx.fill(Path(ellipseIn: CGRect(x: cx - 4.9, y: topY + step * 0.65, width: 4.2, height: 4.2)), with: .color(ink))
            }
        }
    }

    static func drawTrebleClef(ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, scale: CGFloat, color: Color) {
        var c = ctx
        c.translateBy(x: x, y: y)
        c.scaleBy(x: scale, y: scale)
        var p = Path()
        p.move(to: CGPoint(x: 4, y: 3))
        p.addCurve(to: CGPoint(x: 6, y: -7), control1: CGPoint(x: -6, y: 0), control2: CGPoint(x: -1, y: -10))
        p.addCurve(to: CGPoint(x: -3, y: 9), control1: CGPoint(x: 17, y: -1), control2: CGPoint(x: 7, y: 15))
        p.addCurve(to: CGPoint(x: 4, y: -32), control1: CGPoint(x: -20, y: -2), control2: CGPoint(x: 9, y: -18))
        p.addCurve(to: CGPoint(x: -1, y: -17), control1: CGPoint(x: 2, y: -40), control2: CGPoint(x: -4, y: -27))
        p.addLine(to: CGPoint(x: 6, y: 15))
        p.addCurve(to: CGPoint(x: -4, y: 17), control1: CGPoint(x: 8, y: 25), control2: CGPoint(x: -5, y: 25))
        c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round))
        c.fill(Path(ellipseIn: CGRect(x: -5.6, y: 14.4, width: 5.2, height: 5.2)), with: .color(color))
    }

    static func drawWave(ctx: inout GraphicsContext, cx: CGFloat, y: CGFloat, width: CGFloat, amp: CGFloat, color: Color) {
        let step = width / 4.0
        var p = Path()
        p.move(to: CGPoint(x: cx - width * 0.5, y: y))
        for k in 0..<4 {
            let s = cx - width * 0.5 + CGFloat(k) * step
            let h = y + (k % 2 == 0 ? -amp : amp)
            p.addCurve(
                to: CGPoint(x: s + step, y: y),
                control1: CGPoint(x: s + step / 3.0, y: h),
                control2: CGPoint(x: s + 2.0 * step / 3.0, y: h)
            )
        }
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
    }

    static func drawSlideArc(ctx: inout GraphicsContext, x0: CGFloat, x1: CGFloat, y: CGFloat, arch: CGFloat, color: Color) {
        let midX = (x0 + x1) * 0.5
        let cy = y + arch
        var p = Path()
        p.move(to: CGPoint(x: x0, y: y))
        p.addQuadCurve(to: CGPoint(x: x1, y: y), control: CGPoint(x: midX, y: cy))
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))

        var tx = x1 - midX
        var ty = y - cy
        let len = hypot(tx, ty)
        if len > 0.001 {
            tx /= len
            ty /= len
            let head: CGFloat = 4.6
            let wing: CGFloat = 2.6
            let bx = x1 - tx * head
            let by = y - ty * head
            let nx = -ty
            let ny = tx
            var arrow = Path()
            arrow.move(to: CGPoint(x: x1, y: y))
            arrow.addLine(to: CGPoint(x: bx + nx * wing, y: by + ny * wing))
            arrow.addLine(to: CGPoint(x: bx - nx * wing, y: by - ny * wing))
            arrow.closeSubpath()
            ctx.fill(arrow, with: .color(color))
        }
    }

    static func drawNoteGlyph(
        ctx: inout GraphicsContext,
        note: ScoreNote,
        cx: CGFloat,
        staffTop: CGFloat,
        half: CGFloat,
        ink: Color,
        paperBg: Color,
        withStem: Bool = true
    ) {
        let octUp = note.step > 13
        let drawStep = octUp ? note.step - 7 : note.step
        let y = staffTop + CGFloat(10 - drawStep) * half

        // Ledger lines
        var k = 12
        while k <= drawStep {
            let ly = staffTop + CGFloat(10 - k) * half
            var lp = Path()
            lp.move(to: CGPoint(x: cx - 6.8, y: ly))
            lp.addLine(to: CGPoint(x: cx + 6.8, y: ly))
            ctx.stroke(lp, with: .color(ink), lineWidth: 1.0)
            k += 2
        }
        var m = 0
        while m >= drawStep {
            let ly = staffTop + CGFloat(10 - m) * half
            var lp = Path()
            lp.move(to: CGPoint(x: cx - 6.8, y: ly))
            lp.addLine(to: CGPoint(x: cx + 6.8, y: ly))
            ctx.stroke(lp, with: .color(ink), lineWidth: 1.0)
            m -= 2
        }

        if octUp {
            ctx.draw(Text("8va").font(.system(size: 7.2, weight: .bold)).foregroundColor(ink),
                     at: CGPoint(x: cx + 10.5, y: staffTop - 4))
        }
        if note.name.contains("b") || note.name.contains("#") {
            let sym = note.name.contains("b") ? "♭" : "♯"
            ctx.draw(Text(sym).font(.system(size: 11, weight: .regular)).foregroundColor(ink),
                     at: CGPoint(x: cx - 9.8, y: y))
        }

        if withStem && note.beats < 3.8 {
            let up = drawStep < 6
            let sx = cx + (up ? 3.8 : -3.8)
            let tipY = y + (up ? -16.5 : 16.5)
            var sp = Path()
            sp.move(to: CGPoint(x: sx, y: y))
            sp.addLine(to: CGPoint(x: sx, y: tipY))
            ctx.stroke(sp, with: .color(ink), lineWidth: 1.3)

            let flags = note.beats <= 0.375 ? 2 : (note.beats <= 0.78 ? 1 : 0)
            if flags > 0 {
                let dir: CGFloat = up ? 1 : -1
                for f in 0..<flags {
                    let sy = tipY + dir * CGFloat(f) * 3.8
                    var fp = Path()
                    fp.move(to: CGPoint(x: sx, y: sy))
                    fp.addCurve(
                        to: CGPoint(x: sx + 4.2, y: sy + dir * 7.2),
                        control1: CGPoint(x: sx + 1.3, y: sy + dir * 3.0),
                        control2: CGPoint(x: sx + 5.8, y: sy + dir * 3.5)
                    )
                    ctx.stroke(fp, with: .color(ink), style: StrokeStyle(lineWidth: 1.25, lineCap: .round))
                }
            }
        }

        // Rotated oval notehead
        var hc = ctx
        hc.translateBy(x: cx, y: y)
        hc.rotate(by: .degrees(-20))
        hc.fill(Path(ellipseIn: CGRect(x: -4.4, y: -3.0, width: 8.8, height: 6.0)), with: .color(ink))
        if note.beats >= 2.0 {
            hc.fill(Path(ellipseIn: CGRect(x: -2.4, y: -1.5, width: 4.8, height: 3.0)), with: .color(paperBg))
        }

        // Augmentation dot
        let dotted = abs(note.beats - 0.75) < 0.02 || abs(note.beats - 1.5) < 0.02
            || abs(note.beats - 2.5) < 0.02 || abs(note.beats - 3.0) < 0.02
        if dotted {
            ctx.fill(Path(ellipseIn: CGRect(x: cx + 6.4, y: y - (drawStep % 2 == 0 ? 2.5 : 0.8), width: 2.8, height: 2.8)), with: .color(ink))
        }
    }

    static func drawStringBadge(ctx: inout GraphicsContext, cx: CGFloat, y0: CGFloat, y1: CGFloat, halfW: CGFloat, str: String, label: String, color: Color) {
        let rect = CGRect(x: cx - halfW, y: y0, width: halfW * 2, height: y1 - y0)
        let rad = min(5.5, rect.height * 0.5)
        let isReal = (str == "SOL" || str == "RE" || str == "LA" || str == "Mİ" || str == "MI")
        ctx.fill(Path(roundedRect: rect, cornerRadius: rad), with: .color(isReal ? color : Color(hex: 0xEAE0CC)))
        ctx.draw(
            Text(label)
                .font(.system(size: min(10.5, rect.height * 0.62), weight: .bold))
                .foregroundColor(isReal ? Color(hex: 0xFAF3E6) : ViorcaTheme.inkSoft),
            at: CGPoint(x: cx, y: rect.midY)
        )
    }

    static func drawPosBadge(ctx: inout GraphicsContext, cx: CGFloat, y0: CGFloat, y1: CGFloat, text: String, dark: Bool, ink: Color) {
        let approxW = max(24, CGFloat(text.count) * 5.8 + 9)
        let rect = CGRect(x: cx - approxW * 0.5, y: y0, width: approxW, height: y1 - y0)
        if dark {
            ctx.fill(Path(roundedRect: rect, cornerRadius: 3.5), with: .color(ink))
            ctx.draw(Text(text).font(.system(size: 8.2, weight: .bold)).foregroundColor(Color(hex: 0xFAF3E6)),
                     at: CGPoint(x: cx, y: rect.midY))
        } else {
            ctx.fill(Path(roundedRect: rect, cornerRadius: 3.5), with: .color(ViorcaTheme.lightTop))
            ctx.stroke(Path(roundedRect: rect, cornerRadius: 3.5), with: .color(ink), lineWidth: 0.9)
            ctx.draw(Text(text).font(.system(size: 8.2, weight: .bold)).foregroundColor(ink),
                     at: CGPoint(x: cx, y: rect.midY))
        }
    }

    static func drawBeatPill(ctx: inout GraphicsContext, cx: CGFloat, y0: CGFloat, y1: CGFloat, beats: Double, maxHW: CGFloat, active: Bool, ink: Color) {
        let lbl = "\(ScoreItem.formatBeats(beats)) vr"
        let hw = min(maxHW, max(16, CGFloat(lbl.count) * 3.1 + 5))
        let rect = CGRect(x: cx - hw, y: y0, width: hw * 2, height: y1 - y0)
        ctx.fill(Path(roundedRect: rect, cornerRadius: 4.5), with: .color(active ? ink : Color(hex: 0xEFE2CA)))
        ctx.stroke(Path(roundedRect: rect, cornerRadius: 4.5), with: .color(active ? ink : Color(hex: 0xC2A77D)), lineWidth: 0.8)
        ctx.draw(Text(lbl).font(.system(size: 8.2, weight: .bold)).foregroundColor(active ? Color(hex: 0xFAF3E6) : ink),
                 at: CGPoint(x: cx, y: rect.midY))
    }
}

/// Complete 1:1 SwiftUI port of Android `SheetView.java` supporting ALL 5 styles:
/// `Orijinal` · `Ham Nota` · `Nota+İsim` · `Nota+Prm` · `Parmak`
/// with proportional original measures, sloped 8th/16th beams, legato slurs,
/// large finger numerals (scaled by `fingerScale`), string/position/beat badges,
/// slide arrow arcs, A-B loop markers, tap-to-jump, long-press loop, and smooth playhead.
struct SheetCanvasView: View {
    let song: ScoreItem
    let style: SheetStyle
    let beat: Double
    let activeIdx: Int
    let isRunning: Bool
    let isReadMode: Bool
    let colorStrings: Bool
    let fingerScale: CGFloat
    let loopStart: Int
    let loopEnd: Int
    let heardCounts: [Int]
    let hitCounts: [Int]
    let minPaperHeight: CGFloat
    let availWidth: CGFloat

    private static let paperTop = Color(hex: 0xFBF6EB)
    private static let paperBot = Color(hex: 0xF4EBD8)
    private static let paperEdge = Color(hex: 0xCCB593)
    private static let rule = Color(hex: 0xC2A77D)
    private static let staffInk = Color(hex: 0x7F6E5B)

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

    private func strColor(_ str: String) -> Color {
        colorStrings ? ViorcaTheme.stringColor(for: str) : ViorcaTheme.ink
    }

    struct LayoutData {
        let paperW: CGFloat
        let contentL: CGFloat
        let contentR: CGFloat
        let headerH: CGFloat
        let rowH: CGFloat
        let cols: Int
        let gap: CGFloat
        let startX: CGFloat
        let rows: [Int]
        let totalRows: Int
        let origNoteX: [CGFloat]
        let origBarIndex: [Int]
        let origRowFirstBar: [Int]
    }

    static func timeSignature(for title: String) -> (num: Int, den: Int, barBeats: Double) {
        if title.contains("Menuet") || title.contains("Fikrimin") || title.contains("3/4") {
            return (3, 4, 3.0)
        } else if title.contains("Harmandalı") || title.contains("9/8") {
            return (9, 8, 4.5)
        } else if title.contains("Sarı Gelin") || title.contains("10/8") {
            return (10, 8, 5.0)
        } else if title.contains("2/4") {
            return (2, 4, 2.0)
        }
        return (4, 4, 4.0)
    }

    static func computeLayout(song: ScoreItem, style: SheetStyle, availWidth: CGFloat) -> LayoutData {
        let pW = min(max(300, availWidth), 740)
        let hasStaff = (style != .fingerOnly)
        let contentL: CGFloat = hasStaff ? 44 : 20
        let contentR: CGFloat = pW - 16
        let avail = max(180, contentR - contentL)
        let n = song.notes.count

        let barBeats = timeSignature(for: song.title).barBeats
        let origBarIndex = song.notes.map { Int(floor(($0.start + 0.01) / barBeats)) }

        if style == .original && n > 0 {
            let rowH: CGFloat = 118
            let headerH: CGFloat = 86

            var measures: [(Int, Int)] = []
            var mStart = 0
            for i in 1...n {
                var boundary = (i == n) || (origBarIndex[i] != origBarIndex[i - 1])
                if !boundary && (i - mStart) >= 10 { boundary = true }
                if boundary {
                    measures.append((mStart, i))
                    mStart = i
                }
            }

            var mPrefW = [CGFloat](repeating: 0, count: measures.count)
            var noteW = [CGFloat](repeating: 0, count: n)
            for (m, range) in measures.enumerated() {
                var mw: CGFloat = 18
                for i in range.0..<range.1 {
                    let b = max(0.25, min(4.0, song.notes[i].beats))
                    var nw = 18 + 14 * CGFloat(sqrt(b))
                    if song.notes[i].name.contains("#") || song.notes[i].name.contains("b") { nw += 6 }
                    noteW[i] = nw
                    mw += nw
                }
                mPrefW[m] = max(62, mw)
            }

            var rowStarts: [Int] = []
            var rowFirstBar: [Int] = []
            var sysMeasureRange: [(Int, Int)] = []
            var mIdx = 0
            while mIdx < measures.count {
                let sysAvail = rowStarts.isEmpty ? max(140, avail - 28) : avail
                let ms = mIdx
                var sum: CGFloat = 0
                while mIdx < measures.count {
                    let w = mPrefW[mIdx]
                    if mIdx > ms && (sum + w > sysAvail * 1.06 || (mIdx - ms) >= 4) { break }
                    sum += w
                    mIdx += 1
                }
                rowStarts.append(measures[ms].0)
                rowFirstBar.append(ms + 1)
                sysMeasureRange.append((ms, mIdx))
            }
            rowStarts.append(n)
            let totalRows = max(1, rowStarts.count - 1)

            var origNoteX = [CGFloat](repeating: contentL, count: n)
            for r in 0..<totalRows {
                let (ms, me) = sysMeasureRange[r]
                let leftX = contentL + (r == 0 ? 30 : 10)
                let rightX = contentR - 8
                let usable = max(120, rightX - leftX)
                var sumPref: CGFloat = 0
                for m in ms..<me { sumPref += mPrefW[m] }
                let isLast = (r == totalRows - 1)
                let scale = (isLast && sumPref < usable * 0.65) ? 1.0 : (usable / max(1, sumPref))
                var curX = leftX
                for m in ms..<me {
                    let (s, e) = measures[m]
                    let mw = mPrefW[m] * scale
                    let padL = 8 * min(1.2, scale)
                    let padR = 8 * min(1.2, scale)
                    let innerW = max(20, mw - padL - padR)
                    var nwSum: CGFloat = 0
                    for i in s..<e { nwSum += noteW[i] }
                    var nx = curX + padL
                    for i in s..<e {
                        let cell = innerW * (noteW[i] / max(1, nwSum))
                        origNoteX[i] = nx + cell * 0.5
                        nx += cell
                    }
                    curX += mw
                }
            }

            return LayoutData(
                paperW: pW, contentL: contentL, contentR: contentR,
                headerH: headerH, rowH: rowH, cols: 8, gap: 30, startX: contentL + 18,
                rows: rowStarts, totalRows: totalRows,
                origNoteX: origNoteX, origBarIndex: origBarIndex, origRowFirstBar: rowFirstBar
            )
        }

        let minCell: CGFloat = (style == .raw) ? 44 : (style == .noteName ? 48 : (style == .noteFinger ? 58 : 54))
        let minCols = (style == .raw || style == .noteName) ? 6 : 5
        let maxCols = (style == .raw) ? 12 : (style == .noteName ? 11 : 10)
        let cols = max(minCols, min(maxCols, Int(avail / minCell)))
        let gap = avail / CGFloat(cols)
        let startX = contentL + gap * 0.5
        let rowH: CGFloat = (style == .raw) ? 98 : (style == .noteName ? 114 : (style == .noteFinger ? 168 : 122))
        let rows = song.rowStarts(maxCols: cols)
        return LayoutData(
            paperW: pW, contentL: contentL, contentR: contentR,
            headerH: 86, rowH: rowH, cols: cols, gap: gap, startX: startX,
            rows: rows, totalRows: max(1, rows.count - 1),
            origNoteX: [], origBarIndex: origBarIndex, origRowFirstBar: []
        )
    }

    static func totalHeight(layout: LayoutData, minPaperHeight: CGFloat) -> CGFloat {
        max(minPaperHeight, layout.headerH + CGFloat(layout.totalRows) * layout.rowH + 54)
    }

    static func rowTopY(for index: Int, layout: LayoutData) -> CGFloat {
        let r = ScoreItem.rowOf(rows: layout.rows, idx: max(0, index))
        return r == 0 ? 0 : layout.headerH + CGFloat(r) * layout.rowH
    }

    static func hitTest(pt: CGPoint, song: ScoreItem, style: SheetStyle, layout: LayoutData) -> Int? {
        let r = Int((pt.y - layout.headerH) / layout.rowH)
        guard r >= 0 && r < layout.totalRows else { return nil }
        let rs = layout.rows[r], re = layout.rows[r + 1]
        if style == .original && layout.origNoteX.count == song.notes.count {
            var best = rs
            var bestDist: CGFloat = .infinity
            for j in rs..<re {
                let d = abs(pt.x - layout.origNoteX[j])
                if d < bestDist { bestDist = d; best = j }
            }
            return best
        }
        let col = Int((pt.x - layout.contentL) / layout.gap)
        let idx = rs + max(0, min(re - rs - 1, col))
        return (idx >= 0 && idx < song.notes.count) ? idx : nil
    }

    private func computeLayout() -> LayoutData {
        Self.computeLayout(song: song, style: style, availWidth: availWidth)
    }

    var body: some View {
        let layout = computeLayout()
        let totalH = max(minPaperHeight, layout.headerH + CGFloat(layout.totalRows) * layout.rowH + 54)

        Canvas { ctx, size in
            // A4 parchment sheet background
            let rect = CGRect(x: 0, y: 0, width: size.width, height: size.height)
            ctx.fill(
                Path(roundedRect: rect, cornerRadius: 12),
                with: .linearGradient(
                    Gradient(colors: [Self.paperTop, Self.paperBot]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )
            ctx.stroke(Path(roundedRect: rect.insetBy(dx: 0.75, dy: 0.75), cornerRadius: 12),
                       with: .color(Self.paperEdge), lineWidth: 1.5)

            // Folio header (SheetView.java#L714-L725)
            let midX = size.width * 0.5
            ctx.draw(Text(song.title).font(.system(size: 20, weight: .bold, design: .serif)).foregroundColor(ViorcaTheme.ink),
                     at: CGPoint(x: midX, y: 30))
            let maxMidi = song.notes.map(\.midi).max() ?? 0
            let posRange = maxMidi > 83 ? "1.–6. pozisyon" : "1. pozisyon"
            let meta = "\(song.group.isEmpty ? "Viorca Keman" : song.group)  ·  \(song.tempo) BPM  ·  \(song.notes.count) öğe  ·  \(posRange)"
            ctx.draw(Text(meta).font(.system(size: 11.5)).foregroundColor(ViorcaTheme.inkSoft),
                     at: CGPoint(x: midX, y: 52))
            var r1 = Path(); r1.move(to: CGPoint(x: 20, y: 66)); r1.addLine(to: CGPoint(x: size.width - 20, y: 66))
            var r2 = Path(); r2.move(to: CGPoint(x: 20, y: 69)); r2.addLine(to: CGPoint(x: size.width - 20, y: 69))
            ctx.stroke(r1, with: .color(Self.rule), lineWidth: 1.1)
            ctx.stroke(r2, with: .color(Self.rule.opacity(0.4)), lineWidth: 0.5)

            // 1) Draw smooth gliding playhead BEHIND all glyphs
            if !isReadMode && (isRunning || beat > 0.001) && !song.notes.isEmpty {
                drawSmoothPlayhead(ctx: &ctx, layout: layout)
            }

            // 2) Draw every system / row
            for r in 0..<layout.totalRows {
                let ry = layout.headerH + CGFloat(r) * layout.rowH
                let rowStart = layout.rows[r]
                let rowEnd = layout.rows[r + 1]
                var rc = ctx
                rc.translateBy(x: 0, y: ry)

                if r > 0 && style != .original {
                    var sep = Path()
                    sep.move(to: CGPoint(x: 14, y: 0))
                    sep.addLine(to: CGPoint(x: size.width - 14, y: 0))
                    rc.stroke(sep, with: .color(Color(hex: 0xA89278, alpha: 0.24)), lineWidth: 0.7)
                }

                if style == .original {
                    drawOriginalSystem(ctx: &rc, layout: layout, r: r, rowStart: rowStart, rowEnd: rowEnd)
                } else {
                    drawGridSystem(ctx: &rc, layout: layout, r: r, rowStart: rowStart, rowEnd: rowEnd)
                }
            }

            // End flourish
            let endY = layout.headerH + CGFloat(layout.totalRows) * layout.rowH + 28
            ctx.draw(Text("— Son —").font(.system(size: 13, weight: .bold, design: .serif)).foregroundColor(ViorcaTheme.inkSoft),
                     at: CGPoint(x: midX, y: endY))
        }
        .frame(width: layout.paperW, height: totalH)
    }

    private func noteEval(_ idx: Int) -> Int {
        guard heardCounts.indices.contains(idx), hitCounts.indices.contains(idx), heardCounts[idx] >= 2 else { return 0 }
        return hitCounts[idx] * 2 > heardCounts[idx] ? 1 : -1
    }

    private func drawSmoothPlayhead(ctx: inout GraphicsContext, layout: LayoutData) {
        let isOrig = (style == .original)
        let idx = max(0, min(song.notes.count - 1, activeIdx))
        let r = ScoreItem.rowOf(rows: layout.rows, idx: idx)
        guard r >= 0 && r < layout.totalRows else { return }
        let rowStart = layout.rows[r], rowEnd = layout.rows[r + 1]
        let n = song.notes[idx]
        let u = n.beats > 0.001 ? max(0.0, min(1.0, (beat - n.start) / n.beats)) : 0.0
        let xCur = isOrig ? layout.origNoteX[idx] : (layout.startX + CGFloat(idx - rowStart) * layout.gap)
        let targetX: CGFloat
        if idx + 1 < rowEnd {
            let xNext = isOrig ? layout.origNoteX[idx + 1] : (xCur + layout.gap)
            targetX = xCur + (xNext - xCur) * CGFloat(u)
        } else {
            let tail = isOrig ? min(24, max(6, layout.contentR - xCur)) : min(layout.gap * 0.55, max(8, layout.contentR - xCur))
            targetX = xCur + tail * CGFloat(u)
        }

        let ry = layout.headerH + CGFloat(r) * layout.rowH
        let topY: CGFloat = isOrig ? (ry + 18) : (ry + 4)
        let botY: CGFloat = isOrig ? (ry + 72) : (ry + layout.rowH - 6)

        if !isOrig {
            let hw = layout.gap * 0.45
            let highlight = CGRect(x: xCur - hw, y: topY, width: hw * 2, height: botY - topY)
            ctx.fill(Path(roundedRect: highlight, cornerRadius: 7), with: .color(ViorcaTheme.gold.opacity(0.18)))
            ctx.stroke(Path(roundedRect: highlight, cornerRadius: 7), with: .color(Color(hex: 0xD97706, alpha: 0.72)), lineWidth: 1.2)
        }

        ctx.fill(Path(roundedRect: CGRect(x: targetX - 5, y: topY, width: 10, height: botY - topY), cornerRadius: 3),
                 with: .color(ViorcaTheme.gold.opacity(0.14)))
        ctx.fill(Path(roundedRect: CGRect(x: targetX - 1.1, y: topY, width: 2.2, height: botY - topY), cornerRadius: 1),
                 with: .color(Color(hex: 0xD97706, alpha: 0.78)))
    }

    private func drawOriginalSystem(ctx: inout GraphicsContext, layout: LayoutData, r: Int, rowStart: Int, rowEnd: Int) {
        let staffTop: CGFloat = 32
        let step: CGFloat = 7.4
        let half = step * 0.5
        let staffBot = staffTop + step * 4
        let leftEdge: CGFloat = 14
        let rightEdge = layout.paperW - 14

        for ln in 0..<5 {
            var p = Path()
            p.move(to: CGPoint(x: leftEdge, y: staffTop + CGFloat(ln) * step))
            p.addLine(to: CGPoint(x: rightEdge, y: staffTop + CGFloat(ln) * step))
            ctx.stroke(p, with: .color(Color(hex: 0x4E4033)), lineWidth: 0.9)
        }
        var lb = Path()
        lb.move(to: CGPoint(x: leftEdge, y: staffTop))
        lb.addLine(to: CGPoint(x: leftEdge, y: staffBot))
        ctx.stroke(lb, with: .color(ViorcaTheme.ink), lineWidth: 1.15)

        if r == 0 {
            ctx.draw(Text("♩ = \(song.tempo)").font(.system(size: 10.5, weight: .bold, design: .serif)).foregroundColor(ViorcaTheme.ink),
                     at: CGPoint(x: leftEdge + 26, y: 15))
        } else if r < layout.origRowFirstBar.count {
            ctx.draw(Text("\(layout.origRowFirstBar[r])").font(.system(size: 9)).foregroundColor(ViorcaTheme.inkSoft),
                     at: CGPoint(x: leftEdge + 6, y: 16))
        }

        EngravingGlyphs.drawTrebleClef(ctx: &ctx, x: leftEdge + 12, y: staffTop + step * 3, scale: 0.68, color: ViorcaTheme.ink)
        if r == 0 {
            ctx.draw(Text("\(timeSig.num)").font(.system(size: 13.5, weight: .bold, design: .serif)).foregroundColor(ViorcaTheme.ink),
                     at: CGPoint(x: leftEdge + 30, y: staffTop + step * 1.0))
            ctx.draw(Text("\(timeSig.den)").font(.system(size: 13.5, weight: .bold, design: .serif)).foregroundColor(ViorcaTheme.ink),
                     at: CGPoint(x: leftEdge + 30, y: staffTop + step * 3.0))
        }

        // A–B Loop bar & markers in Original style
        if !isReadMode && loopStart >= 0 && layout.origNoteX.count == song.notes.count {
            for j in rowStart..<rowEnd {
                let isA = (j == loopStart)
                let isB = (loopEnd >= 0 && j == loopEnd)
                let inRng = (loopStart >= 0 && loopEnd > loopStart && j >= loopStart && j <= loopEnd)
                if !isA && !isB && !inRng { continue }
                let cx = layout.origNoteX[j]
                if inRng {
                    ctx.fill(Path(roundedRect: CGRect(x: cx - 10, y: 2, width: 20, height: 3), cornerRadius: 1.5),
                             with: .color(ViorcaTheme.greenDeep))
                }
                if isA || isB {
                    let bx = cx
                    ctx.fill(Path(roundedRect: CGRect(x: bx - 6.5, y: 1, width: 13, height: 11.5), cornerRadius: 3),
                             with: .color(ViorcaTheme.greenDeep))
                    ctx.draw(Text(isA ? "A" : "B").font(.system(size: 8.0, weight: .bold)).foregroundColor(Color(hex: 0xFAF3E6)),
                             at: CGPoint(x: bx, y: 6.8))
                }
            }
        }

        // Measure barlines
        for j in (rowStart + 1)..<rowEnd {
            if layout.origBarIndex[j] != layout.origBarIndex[j - 1] {
                let bx = (layout.origNoteX[j - 1] + layout.origNoteX[j]) * 0.5
                var bp = Path()
                bp.move(to: CGPoint(x: bx, y: staffTop))
                bp.addLine(to: CGPoint(x: bx, y: staffBot))
                ctx.stroke(bp, with: .color(ViorcaTheme.ink.opacity(0.65)), lineWidth: 0.95)
            }
        }
        if rowEnd == song.notes.count {
            var f1 = Path(); f1.move(to: CGPoint(x: rightEdge - 4, y: staffTop)); f1.addLine(to: CGPoint(x: rightEdge - 4, y: staffBot))
            var f2 = Path(); f2.move(to: CGPoint(x: rightEdge, y: staffTop)); f2.addLine(to: CGPoint(x: rightEdge, y: staffBot))
            ctx.stroke(f1, with: .color(ViorcaTheme.ink), lineWidth: 0.95)
            ctx.stroke(f2, with: .color(ViorcaTheme.ink), lineWidth: 2.5)
        }

        // Sloped 8th/16th beams
        var inBeam = [Bool](repeating: false, count: rowEnd - rowStart)
        var i = rowStart
        while i < rowEnd {
            let n = song.notes[i]
            if n.midi == 0 || n.beats > 0.6 { i += 1; continue }
            var end = i + 1
            while end < rowEnd && song.notes[end].midi > 0 && song.notes[end].beats <= 0.6
                    && layout.origBarIndex[end] == layout.origBarIndex[i] && (end - i) < 4 {
                end += 1
            }
            if end - i >= 2 {
                drawBeamedGroup(ctx: &ctx, layout: layout, start: i, end: end, staffTop: staffTop, half: half)
                for k in i..<end { inBeam[k - rowStart] = true }
            }
            i = end
        }

        for j in rowStart..<rowEnd {
            let note = song.notes[j]
            let cx = layout.origNoteX[j]
            let ink = note.midi > 0 ? strColor(note.stringName) : ViorcaTheme.ink
            if note.midi == 0 {
                EngravingGlyphs.drawRest(ctx: &ctx, beats: note.beats, cx: cx, staffTop: staffTop, step: step, ink: ViorcaTheme.ink)
            } else if !inBeam[j - rowStart] {
                EngravingGlyphs.drawNoteGlyph(ctx: &ctx, note: note, cx: cx, staffTop: staffTop, half: half, ink: ink, paperBg: Self.paperTop, withStem: true)
            }
            if note.midi > 0 {
                let drawStep = note.step > 13 ? note.step - 7 : note.step
                let topY = min(staffTop, staffTop + CGFloat(10 - drawStep) * half - 7)
                let markY = min(staffTop - 13, topY - 8)
                if !note.mark.isEmpty {
                    let m = note.mark == "Titret" ? "~ ~" : (note.mark == "Tril" ? "tr" : note.mark)
                    ctx.draw(Text(m).font(.system(size: 8.5, weight: .bold, design: .serif)).foregroundColor(ViorcaTheme.inkSoft),
                             at: CGPoint(x: cx, y: markY))
                } else if let bow = song.bowMark(j), (j == rowStart || layout.origBarIndex[j] != layout.origBarIndex[j - 1] || note.beats >= 1.0) {
                    ctx.draw(Text(String(bow)).font(.system(size: 8.5, weight: .bold)).foregroundColor(Color(hex: 0x7A562D)),
                             at: CGPoint(x: cx, y: markY))
                }
                if !isReadMode {
                    let ev = noteEval(j)
                    if ev != 0 {
                        let bc = ev > 0 ? ViorcaTheme.greenDeep : ViorcaTheme.redDeep
                        let by = max(8, markY - 10)
                        ctx.fill(Path(ellipseIn: CGRect(x: cx - 5.2, y: by - 5.2, width: 10.4, height: 10.4)), with: .color(bc))
                        ctx.draw(Text(ev > 0 ? "✓" : "×").font(.system(size: 7.5, weight: .bold)).foregroundColor(Color(hex: 0xFAF3E6)),
                                 at: CGPoint(x: cx, y: by))
                    }
                }
            }
            // Sol3-safe lyric spacing below ledger lines
            if !note.lyric.isEmpty {
                ctx.draw(Text(note.lyric).font(.system(size: 9.2)).foregroundColor(ViorcaTheme.inkSoft),
                         at: CGPoint(x: cx, y: staffBot + 36))
            }
        }

        // Legato slurs
        for j in (rowStart + 1)..<rowEnd {
            if song.slideDirection(j) == 0 || song.notes[j].midi == 0 || song.notes[j - 1].midi == 0 { continue }
            let a = song.notes[j - 1], b = song.notes[j]
            let sa = a.step > 13 ? a.step - 7 : a.step
            let sb = b.step > 13 ? b.step - 7 : b.step
            let stemsUp = (Double(sa + sb) * 0.5) < 6.0
            let ya = staffTop + CGFloat(10 - sa) * half
            let yb = staffTop + CGFloat(10 - sb) * half
            let dir: CGFloat = stemsUp ? 1 : -1
            let x0 = layout.origNoteX[j - 1] + 2
            let x1 = layout.origNoteX[j] - 2
            let y0 = ya + dir * 7
            let y1 = yb + dir * 7
            let cy = (y0 + y1) * 0.5 + dir * 7.5
            var slur = Path()
            slur.move(to: CGPoint(x: x0, y: y0))
            slur.addQuadCurve(to: CGPoint(x: x1, y: y1), control: CGPoint(x: (x0 + x1) * 0.5, y: cy))
            ctx.stroke(slur, with: .color(ViorcaTheme.ink), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
        }
    }

    private func drawBeamedGroup(ctx: inout GraphicsContext, layout: LayoutData, start: Int, end: Int, staffTop: CGFloat, half: CGFloat) {
        let count = end - start
        var sumStep = 0
        var xs = [CGFloat](repeating: 0, count: count)
        var ys = [CGFloat](repeating: 0, count: count)
        for k in 0..<count {
            let n = song.notes[start + k]
            let ds = n.step > 13 ? n.step - 7 : n.step
            sumStep += ds
            xs[k] = layout.origNoteX[start + k]
            ys[k] = staffTop + CGFloat(10 - ds) * half
        }
        let up = (Double(sumStep) / Double(count)) < 6.0
        let stemOff: CGFloat = up ? 3.8 : -3.8
        let stemLen: CGFloat = 18.5
        let x0 = xs[0] + stemOff, x1 = xs[count - 1] + stemOff
        let rawY0 = ys[0] + (up ? -stemLen : stemLen)
        let rawY1 = ys[count - 1] + (up ? -stemLen : stemLen)
        let maxDy = min(9, max(2, (x1 - x0) * 0.18))
        let dy = max(-maxDy, min(maxDy, rawY1 - rawY0))
        let midY = (rawY0 + rawY1) * 0.5
        var by0 = midY - dy * 0.5, by1 = midY + dy * 0.5

        let minStem: CGFloat = 13.0
        for k in 0..<count {
            let t = (x1 - x0) > 0.5 ? ((xs[k] + stemOff - x0) / (x1 - x0)) : 0
            let beamAtK = by0 + t * (by1 - by0)
            if up && (ys[k] - beamAtK) < minStem {
                let sh = minStem - (ys[k] - beamAtK); by0 -= sh; by1 -= sh
            } else if !up && (beamAtK - ys[k]) < minStem {
                let sh = minStem - (beamAtK - ys[k]); by0 += sh; by1 += sh
            }
        }

        for k in 0..<count {
            let n = song.notes[start + k]
            let ink = strColor(n.stringName)
            EngravingGlyphs.drawNoteGlyph(ctx: &ctx, note: n, cx: xs[k], staffTop: staffTop, half: half, ink: ink, paperBg: Self.paperTop, withStem: false)
            let sx = xs[k] + stemOff
            let t = (x1 - x0) > 0.5 ? ((sx - x0) / (x1 - x0)) : 0
            let beamY = by0 + t * (by1 - by0)
            var sp = Path()
            sp.move(to: CGPoint(x: sx, y: ys[k]))
            sp.addLine(to: CGPoint(x: sx, y: beamY))
            ctx.stroke(sp, with: .color(ink), lineWidth: 1.25)
        }

        let beamInk = strColor(song.notes[start].stringName)
        var bp = Path(); bp.move(to: CGPoint(x: x0, y: by0)); bp.addLine(to: CGPoint(x: x1, y: by1))
        ctx.stroke(bp, with: .color(beamInk), lineWidth: 2.9)

        let secOff: CGFloat = up ? 4.2 : -4.2
        for k in 0..<count where song.notes[start + k].beats <= 0.375 {
            let next16 = (k + 1 < count && song.notes[start + k + 1].beats <= 0.375)
            let prev16 = (k > 0 && song.notes[start + k - 1].beats <= 0.375)
            let sx = xs[k] + stemOff
            let t0 = (x1 - x0) > 0.5 ? ((sx - x0) / (x1 - x0)) : 0
            let yS = by0 + t0 * (by1 - by0) + secOff
            if next16 {
                let sx2 = xs[k + 1] + stemOff
                let t1 = (x1 - x0) > 0.5 ? ((sx2 - x0) / (x1 - x0)) : 1
                var s2 = Path(); s2.move(to: CGPoint(x: sx, y: yS)); s2.addLine(to: CGPoint(x: sx2, y: by0 + t1 * (by1 - by0) + secOff))
                ctx.stroke(s2, with: .color(beamInk), lineWidth: 2.3)
            } else if !prev16 {
                let sx2 = sx + (k == 0 ? 7 : -7)
                let t1 = (x1 - x0) > 0.5 ? ((sx2 - x0) / (x1 - x0)) : t0
                var s2 = Path(); s2.move(to: CGPoint(x: sx, y: yS)); s2.addLine(to: CGPoint(x: sx2, y: by0 + t1 * (by1 - by0) + secOff))
                ctx.stroke(s2, with: .color(beamInk), lineWidth: 2.3)
            }
        }
    }

    private func drawGridSystem(ctx: inout GraphicsContext, layout: LayoutData, r: Int, rowStart: Int, rowEnd: Int) {
        let hasStaff = (style != .fingerOnly)
        let rowLen = rowEnd - rowStart
        let staffTop: CGFloat = 29
        let step: CGFloat = 6.2
        let half = step * 0.5

        // Row number margin label
        ctx.draw(Text("\(r + 1)").font(.system(size: 8.5)).foregroundColor(Color(hex: 0x7A6250, alpha: 0.65)),
                 at: CGPoint(x: 9, y: hasStaff ? 18 : 15))

        if hasStaff {
            for k in 0..<5 {
                var p = Path()
                p.move(to: CGPoint(x: 14, y: staffTop + CGFloat(k) * step))
                p.addLine(to: CGPoint(x: layout.paperW - 14, y: staffTop + CGFloat(k) * step))
                ctx.stroke(p, with: .color(Self.staffInk), lineWidth: 0.85)
            }
            EngravingGlyphs.drawTrebleClef(ctx: &ctx, x: 26, y: staffTop + step * 3, scale: 0.62, color: ViorcaTheme.ink)
        }

        // A–B Loop highlight & markers
        if !isReadMode && loopStart >= 0 {
            for col in 0..<rowLen {
                let j = rowStart + col
                let isA = (j == loopStart)
                let isB = (loopEnd >= 0 && j == loopEnd)
                let inRng = (loopStart >= 0 && loopEnd > loopStart && j >= loopStart && j <= loopEnd)
                if !isA && !isB && !inRng { continue }
                let cx = layout.startX + CGFloat(col) * layout.gap
                let hw = layout.gap * 0.45
                if inRng {
                    ctx.fill(Path(roundedRect: CGRect(x: cx - hw, y: 2, width: hw * 2, height: 3), cornerRadius: 1.5),
                             with: .color(ViorcaTheme.greenDeep))
                }
                if isA || isB {
                    let bx = isA ? (cx - hw + 8) : (cx + hw - 8)
                    ctx.fill(Path(roundedRect: CGRect(x: bx - 7, y: 1, width: 14, height: 12), cornerRadius: 3),
                             with: .color(ViorcaTheme.greenDeep))
                    ctx.draw(Text(isA ? "A" : "B").font(.system(size: 8.5, weight: .bold)).foregroundColor(Color(hex: 0xFAF3E6)),
                             at: CGPoint(x: bx, y: 7))
                }
            }
        }

        // A–B Loop bar & markers in Original style
        if !isReadMode && loopStart >= 0 && layout.origNoteX.count == song.notes.count {
            for j in rowStart..<rowEnd {
                let isA = (j == loopStart)
                let isB = (loopEnd >= 0 && j == loopEnd)
                let inRng = (loopStart >= 0 && loopEnd > loopStart && j >= loopStart && j <= loopEnd)
                if !isA && !isB && !inRng { continue }
                let cx = layout.origNoteX[j]
                if inRng {
                    ctx.fill(Path(roundedRect: CGRect(x: cx - 10, y: 2, width: 20, height: 3), cornerRadius: 1.5),
                             with: .color(ViorcaTheme.greenDeep))
                }
                if isA || isB {
                    let bx = cx
                    ctx.fill(Path(roundedRect: CGRect(x: bx - 6.5, y: 1, width: 13, height: 11.5), cornerRadius: 3),
                             with: .color(ViorcaTheme.greenDeep))
                    ctx.draw(Text(isA ? "A" : "B").font(.system(size: 8.0, weight: .bold)).foregroundColor(Color(hex: 0xFAF3E6)),
                             at: CGPoint(x: bx, y: 6.8))
                }
            }
        }

        // Measure barlines in staff modes
        if hasStaff {
            for col in 1..<rowLen {
                let j = rowStart + col
                if layout.origBarIndex[j] > layout.origBarIndex[j - 1] {
                    let bx = layout.startX + (CGFloat(col) - 0.5) * layout.gap
                    var bp = Path(); bp.move(to: CGPoint(x: bx, y: staffTop)); bp.addLine(to: CGPoint(x: bx, y: staffTop + step * 4))
                    ctx.stroke(bp, with: .color(Color(hex: 0x6F5D49, alpha: 0.65)), lineWidth: 0.9)
                }
            }
            if rowEnd == song.notes.count {
                let ex = min(layout.paperW - 14, layout.startX + (CGFloat(rowLen) - 0.5) * layout.gap)
                var f1 = Path(); f1.move(to: CGPoint(x: ex, y: staffTop)); f1.addLine(to: CGPoint(x: ex, y: staffTop + step * 4))
                var f2 = Path(); f2.move(to: CGPoint(x: ex + 3.2, y: staffTop)); f2.addLine(to: CGPoint(x: ex + 3.2, y: staffTop + step * 4))
                ctx.stroke(f1, with: .color(ViorcaTheme.ink), lineWidth: 0.9)
                ctx.stroke(f2, with: .color(ViorcaTheme.ink), lineWidth: 2.2)
            }
        }

        // Draw cells
        for col in 0..<rowLen {
            let j = rowStart + col
            let cx = layout.startX + CGFloat(col) * layout.gap
            let isAct = (j == activeIdx && !isReadMode)
            let note = song.notes[j]
            let bow = song.bowMark(j)
            switch style {
            case .raw:
                drawRawCell(ctx: &ctx, note: note, cx: cx, cellW: layout.gap, staffTop: staffTop, half: half, step: step, showNames: false, isAct: isAct, bow: bow)
            case .noteName:
                drawRawCell(ctx: &ctx, note: note, cx: cx, cellW: layout.gap, staffTop: staffTop, half: half, step: step, showNames: true, isAct: isAct, bow: bow)
            case .noteFinger:
                drawStudentCell(ctx: &ctx, note: note, cx: cx, cellW: layout.gap, staffTop: staffTop, half: half, isAct: isAct, bow: bow)
            default:
                drawFingerCell(ctx: &ctx, note: note, cx: cx, cellW: layout.gap, isAct: isAct)
            }
            if !isReadMode {
                let ev = noteEval(j)
                if ev != 0 {
                    let bc = ev > 0 ? ViorcaTheme.greenDeep : ViorcaTheme.redDeep
                    let bx = cx + layout.gap * 0.45 - 8
                    let by: CGFloat = 10
                    ctx.fill(Path(ellipseIn: CGRect(x: bx - 5.5, y: by - 5.5, width: 11, height: 11)), with: .color(bc))
                    ctx.draw(Text(ev > 0 ? "✓" : "×").font(.system(size: 7.8, weight: .bold)).foregroundColor(Color(hex: 0xFAF3E6)),
                             at: CGPoint(x: bx, y: by))
                }
            }
        }

        // Slide oval arrow arcs in Student & Finger modes
        if style == .noteFinger || style == .fingerOnly {
            let off = max(11, min(16, layout.gap * 0.24))
            let ay: CGFloat = (style == .noteFinger) ? 110 : 54
            for col in 1..<rowLen {
                let j = rowStart + col
                let slide = song.slideDirection(j)
                if slide == 0 || song.notes[j].midi == 0 { continue }
                let cx = layout.startX + CGFloat(col) * layout.gap
                let x1 = cx - off, x0 = cx - layout.gap + off
                let ink = strColor(song.notes[j].stringName)
                EngravingGlyphs.drawSlideArc(ctx: &ctx, x0: x0, x1: x1, y: ay, arch: 10.5, color: ink)
                if !song.notes[j].finger.isEmpty && song.notes[j].finger == song.notes[j - 1].finger {
                    let hint = slide > 0 ? "+½" : "−½"
                    ctx.draw(Text(hint).font(.system(size: 7.5, weight: .bold)).foregroundColor(ink),
                             at: CGPoint(x: (x0 + x1) * 0.5, y: ay + 12))
                }
            }
        }
    }

    private func drawRawCell(ctx: inout GraphicsContext, note: ScoreNote, cx: CGFloat, cellW: CGFloat, staffTop: CGFloat, half: CGFloat, step: CGFloat, showNames: Bool, isAct: Bool, bow: Character?) {
        let ink = note.midi > 0 ? strColor(note.stringName) : ViorcaTheme.inkSoft
        if note.midi == 0 {
            let midY = staffTop + step * 2
            let pill = CGRect(x: cx - 10, y: midY - 7, width: 20, height: 14)
            ctx.fill(Path(roundedRect: pill, cornerRadius: 3.5), with: .color(Color(hex: 0xEAE0CC)))
            ctx.stroke(Path(roundedRect: pill, cornerRadius: 3.5), with: .color(Self.rule), lineWidth: 0.85)
            ctx.draw(Text("ES").font(.system(size: 8.5, weight: .bold)).foregroundColor(ViorcaTheme.inkSoft),
                     at: CGPoint(x: cx, y: midY))
        } else {
            EngravingGlyphs.drawNoteGlyph(ctx: &ctx, note: note, cx: cx, staffTop: staffTop, half: half, ink: ink, paperBg: Self.paperTop)
            let drawStep = note.step > 13 ? note.step - 7 : note.step
            let topY = min(staffTop, staffTop + CGFloat(10 - drawStep) * half - 7)
            let bowY = min(staffTop - 13, topY - 8)
            if !note.mark.isEmpty {
                let m = note.mark == "Titret" ? "~ ~" : note.mark
                ctx.draw(Text(m).font(.system(size: 8.5, weight: .bold)).foregroundColor(ViorcaTheme.inkSoft),
                         at: CGPoint(x: cx, y: bowY))
            } else if let bow {
                ctx.draw(Text(String(bow)).font(.system(size: 8.8, weight: .bold)).foregroundColor(Color(hex: 0x8B6232)),
                         at: CGPoint(x: cx, y: bowY))
            }
        }
        let belowY = staffTop + step * 4 + 28
        if showNames {
            ctx.draw(Text(note.midi == 0 ? "Es" : note.name)
                .font(.system(size: 9.8, weight: isAct ? .bold : .medium))
                .foregroundColor(ink),
                     at: CGPoint(x: cx, y: belowY))
            if !note.lyric.isEmpty {
                ctx.draw(Text(note.lyric).font(.system(size: 8.8)).foregroundColor(ViorcaTheme.inkSoft),
                         at: CGPoint(x: cx, y: belowY + 14))
            }
        } else if !note.lyric.isEmpty {
            ctx.draw(Text(note.lyric).font(.system(size: 8.8)).foregroundColor(ViorcaTheme.inkSoft),
                     at: CGPoint(x: cx, y: belowY))
        }
    }

    /// Exact port of Android `SheetView.drawStudentCell()` (`Nota+Prm`)
    private func drawStudentCell(ctx: inout GraphicsContext, note: ScoreNote, cx: CGFloat, cellW: CGFloat, staffTop: CGFloat, half: CGFloat, isAct: Bool, bow: Character?) {
        let ink = note.midi > 0 ? strColor(note.stringName) : ViorcaTheme.ink
        let topLbl = (bow != nil && note.midi > 0) ? "\(bow!) \(note.name)" : note.name
        ctx.draw(Text(topLbl).font(.system(size: 9.6, weight: .bold)).foregroundColor(ink),
                 at: CGPoint(x: cx, y: 14))

        let badgeHW = (cellW - 8) * 0.5
        if note.midi == 0 {
            let midY = staffTop + half * 4
            let pill = CGRect(x: cx - 10, y: midY - 7, width: 20, height: 14)
            ctx.fill(Path(roundedRect: pill, cornerRadius: 3.5), with: .color(Color(hex: 0xEAE0CC)))
            ctx.stroke(Path(roundedRect: pill, cornerRadius: 3.5), with: .color(Self.rule), lineWidth: 0.85)
            ctx.draw(Text("ES").font(.system(size: 8.5, weight: .bold)).foregroundColor(ViorcaTheme.inkSoft), at: CGPoint(x: cx, y: midY))
            EngravingGlyphs.drawStringBadge(ctx: &ctx, cx: cx, y0: 70, y1: 86, halfW: badgeHW, str: "ES", label: "ES", color: ink)
            ctx.draw(Text("–").font(.system(size: 23, weight: .bold)).foregroundColor(ViorcaTheme.inkSoft), at: CGPoint(x: cx, y: 109))
            ctx.draw(Text("Bekle").font(.system(size: 8.6)).foregroundColor(ViorcaTheme.inkSoft), at: CGPoint(x: cx, y: 126))
        } else {
            EngravingGlyphs.drawNoteGlyph(ctx: &ctx, note: note, cx: cx, staffTop: staffTop, half: half, ink: ink, paperBg: Self.paperTop)
            EngravingGlyphs.drawStringBadge(ctx: &ctx, cx: cx, y0: 70, y1: 86, halfW: badgeHW, str: note.stringName, label: note.stringName, color: ink)
            if note.mark == "Titret" {
                EngravingGlyphs.drawWave(ctx: &ctx, cx: cx, y: 92, width: 17, amp: 1.7, color: ink)
            }
            let fSz = min(31, (isAct ? 24 : 21) * fingerScale)
            ctx.draw(Text(note.finger.isEmpty ? "0" : note.finger)
                .font(.system(size: fSz, weight: .bold))
                .foregroundColor(ink),
                     at: CGPoint(x: cx, y: 109))
            if note.beats >= 1.5 {
                var ul = Path(); ul.move(to: CGPoint(x: cx - 10, y: 122)); ul.addLine(to: CGPoint(x: cx + 10, y: 122))
                ctx.stroke(ul, with: .color(ink), lineWidth: 2.0)
            }
            if !note.position.isEmpty {
                EngravingGlyphs.drawPosBadge(ctx: &ctx, cx: cx, y0: 125, y1: 136, text: note.position, dark: note.position == "Kapalı", ink: ink)
            }
        }
        EngravingGlyphs.drawBeatPill(ctx: &ctx, cx: cx, y0: 139, y1: 151, beats: note.beats, maxHW: (cellW - 7) * 0.5, active: isAct, ink: note.midi > 0 ? ink : ViorcaTheme.ink)
        if !note.lyric.isEmpty {
            ctx.draw(Text(note.lyric).font(.system(size: 9.2, weight: .medium)).foregroundColor(ViorcaTheme.inkSoft),
                     at: CGPoint(x: cx, y: 160))
        }
    }

    /// Exact port of Android `SheetView.drawFingerCell()` (`Parmak`) — HUGE readable numerals & clean per-row lyrics!
    private func drawFingerCell(ctx: inout GraphicsContext, note: ScoreNote, cx: CGFloat, cellW: CGFloat, isAct: Bool) {
        let ink = note.midi > 0 ? strColor(note.stringName) : ViorcaTheme.ink
        let badgeHW = (cellW - 8) * 0.5
        let strLbl = note.midi == 0 ? "ES" : note.stringName
        EngravingGlyphs.drawStringBadge(ctx: &ctx, cx: cx, y0: 10, y1: 27, halfW: badgeHW, str: strLbl, label: strLbl, color: ink)

        if note.midi == 0 {
            ctx.draw(Text("–").font(.system(size: 28, weight: .bold)).foregroundColor(ViorcaTheme.inkSoft), at: CGPoint(x: cx, y: 54))
            ctx.draw(Text("Bekle").font(.system(size: 9.2)).foregroundColor(ViorcaTheme.inkSoft), at: CGPoint(x: cx, y: 74))
        } else {
            if note.mark == "Titret" {
                EngravingGlyphs.drawWave(ctx: &ctx, cx: cx, y: 34, width: 18, amp: 1.8, color: ink)
            }
            let fSz = min(40, (isAct ? 31 : 27) * fingerScale)
            ctx.draw(Text(note.finger.isEmpty ? "0" : note.finger)
                .font(.system(size: fSz, weight: .bold))
                .foregroundColor(ink),
                     at: CGPoint(x: cx, y: 54))
            if note.beats >= 1.5 {
                var ul = Path(); ul.move(to: CGPoint(x: cx - 11, y: 70)); ul.addLine(to: CGPoint(x: cx + 11, y: 70))
                ctx.stroke(ul, with: .color(ink), lineWidth: 2.2)
            }
            if !note.position.isEmpty {
                EngravingGlyphs.drawPosBadge(ctx: &ctx, cx: cx, y0: 74, y1: 86, text: note.position, dark: note.position == "Kapalı", ink: ink)
            }
        }
        EngravingGlyphs.drawBeatPill(ctx: &ctx, cx: cx, y0: 90, y1: 103, beats: note.beats, maxHW: (cellW - 7) * 0.5, active: isAct, ink: note.midi > 0 ? ink : ViorcaTheme.ink)
        if !note.lyric.isEmpty {
            ctx.draw(Text(note.lyric).font(.system(size: 10, weight: .medium)).foregroundColor(ViorcaTheme.inkSoft),
                     at: CGPoint(x: cx, y: 114))
        }
    }
}
