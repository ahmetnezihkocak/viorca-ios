import SwiftUI

/// Exact SwiftUI port of Android `CountdownOverlay.java`:
/// Dark ebony veil, radial brass glow halo, carved walnut medallion disc,
/// double antique-brass bevel, sweeping gold progress arc, serif numeral pop,
/// and tap-to-cancel gesture.
struct CountdownOverlay: View {
    let seconds: Int
    let onTick: (Int) -> Void
    let onComplete: () -> Void
    let onCancel: () -> Void

    @State private var startDate = Date()
    @State private var lastTickDigit = -1
    @State private var finished = false

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = timeline.date.timeIntervalSince(startDate)
            let total = Double(max(1, seconds))
            let remaining = max(0, total - elapsed)
            let digit = max(1, Int(ceil(remaining)))
            let secFrac = remaining.truncatingRemainder(dividingBy: 1.0)
            let arcFrac = secFrac == 0 ? 1.0 : secFrac
            let popProgress = 1.0 - arcFrac
            let popScale = 1.0 + 0.14 * exp(-popProgress * 7.5)

            ZStack {
                Color(hex: 0x120D09, alpha: 0.80)
                    .ignoresSafeArea()

                GeometryReader { geo in
                    let r = min(min(geo.size.width, geo.size.height) * 0.24, 102)
                    let cx = geo.size.width * 0.5
                    let cy = geo.size.height * 0.46

                    ZStack {
                        // Outer brass glow halo
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color(hex: 0xF4A825, alpha: 0.27),
                                        Color(hex: 0xD97F12, alpha: 0.09),
                                        Color(hex: 0x120D09, alpha: 0.0)
                                    ],
                                    center: .center,
                                    startRadius: 0,
                                    endRadius: r * 1.48
                                )
                            )
                            .frame(width: r * 2.96, height: r * 2.96)

                        // Carved walnut medallion disc
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [Color(hex: 0x2E2118), Color(hex: 0x1C140E), Color(hex: 0x120C08)],
                                    center: UnitPoint(x: 0.5, y: 0.36),
                                    startRadius: 0,
                                    endRadius: r * 1.15
                                )
                            )
                            .frame(width: r * 2, height: r * 2)

                        // Double antique-brass hairline bevel
                        Circle()
                            .stroke(Color(hex: 0xB88332, alpha: 0.55), lineWidth: 1.6)
                            .frame(width: r * 2, height: r * 2)
                        Circle()
                            .stroke(Color(hex: 0xF4C76B, alpha: 0.28), lineWidth: 0.8)
                            .frame(width: (r - 6) * 2, height: (r - 6) * 2)

                        // Recessed track ring + smooth sweeping gold arc
                        Circle()
                            .stroke(Color(hex: 0xF4A825, alpha: 0.20), lineWidth: 5.5)
                            .frame(width: (r - 12) * 2, height: (r - 12) * 2)

                        Circle()
                            .trim(from: 0, to: CGFloat(arcFrac))
                            .stroke(ViorcaTheme.gold, style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: (r - 12) * 2, height: (r - 12) * 2)

                        // Large warm-ivory serif digit
                        Text("\(digit)")
                            .font(.system(size: r * 1.06, weight: .bold, design: .serif))
                            .foregroundColor(Color(hex: 0xFCF6E8))
                            .shadow(color: .black.opacity(0.67), radius: 8, x: 0, y: 3)
                            .scaleEffect(popScale)
                    }
                    .position(x: cx, y: cy)

                    VStack(spacing: 6) {
                        Text("Hazırlan  ·  Yayı yerleştir")
                            .font(.system(size: 15.5, weight: .semibold))
                            .foregroundColor(Color(hex: 0xF0E2CC))
                        Text("İptal etmek için dokun")
                            .font(.system(size: 12))
                            .foregroundColor(Color(hex: 0xC4B39F, alpha: 0.7))
                    }
                    .position(x: cx, y: cy + r + 42)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                guard !finished else { return }
                finished = true
                onCancel()
            }
            .onChange(of: digit) { newDigit in
                if !finished && remaining > 0.01 && newDigit != lastTickDigit {
                    lastTickDigit = newDigit
                    onTick(newDigit)
                }
            }
            .onChange(of: remaining) { rem in
                if !finished && rem <= 0.01 {
                    finished = true
                    DispatchQueue.main.async { onComplete() }
                }
            }
        }
        .onAppear {
            startDate = Date()
            lastTickDigit = seconds
            onTick(seconds)
        }
    }
}
