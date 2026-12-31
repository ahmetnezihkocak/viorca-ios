import SwiftUI

/// Exact 1:1 SwiftUI port of Android `SplashView.java`:
/// Full-bleed breathing/swaying 3D violin artwork, 26 drifting golden rosin dust particles,
/// espresso bottom scrim, Viorca wordmark + breathing hairline divider,
/// sculpted ebony & antique-brass "Başlamak için dokun" plaque with animated shimmer sweep
/// and diamond brass rivets, playing `intro_vivaldi.m4a` on tap (never auto-dismisses).
struct SplashView: View {
    let onFinish: () -> Void
    @EnvironmentObject private var introPlayer: IntroAudioPlayer

    @State private var startDate = Date()
    @State private var leaving = false
    @State private var exitStart = Date()

    private static let exitDuration: Double = 0.62
    private static let particles: [(x: Double, y: Double, r: Double, s: Double, a: Double)] = {
        var seed: Int64 = 424242
        var arr: [(Double, Double, Double, Double, Double)] = []
        arr.reserveCapacity(26)
        func nextRand() -> Int64 {
            seed = (seed &* 1_103_515_245 &+ 12_345) & 0x7fff_ffff
            return seed
        }
        for _ in 0..<26 {
            let px = Double(nextRand() % 1000) / 1000.0
            let py = Double(nextRand() % 1000) / 1000.0
            let pr = 0.9 + Double(nextRand() % 22) / 10.0
            let ps = 0.018 + Double(nextRand() % 26) / 1000.0
            let pa = Double(nextRand() % 628) / 100.0
            arr.append((px, py, pr, ps, pa))
        }
        return arr
    }()

    private func clamp01(_ v: Double) -> Double { max(0.0, min(1.0, v)) }
    private func easeOutCubic(_ t: Double) -> Double {
        let u = 1.0 - clamp01(t)
        return 1.0 - u * u * u
    }
    private func easeInOut(_ t: Double) -> Double {
        let u = clamp01(t)
        return u * u * (3.0 - 2.0 * u)
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            let sec = max(0, timeline.date.timeIntervalSince(startDate))
            let entry = easeOutCubic(sec / 0.65)
            let exitProg = leaving ? clamp01(timeline.date.timeIntervalSince(exitStart) / Self.exitDuration) : 0.0
            let exitFade = 1.0 - easeInOut(exitProg)
            let textIn = easeOutCubic((sec - 0.12) / 0.55)
            let subIn = easeOutCubic((sec - 0.28) / 0.55)
            let pulse = 0.88 + 0.12 * sin(sec * 2.1)
            let btnPulse = 0.5 + 0.5 * sin(sec * 2.2)

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let safeBot = max(geo.safeAreaInsets.bottom, 14)
                let titleY = min(h * 0.70, h - safeBot - 152) + (1.0 - textIn) * 14.0

                ZStack {
                    ViorcaTheme.bg.ignoresSafeArea()

                    // Full-bleed 3D violin artwork with breathing zoom & gentle parallax sway
                    if let bg = BundleAssets.image("bg_splash", ext: "jpg") {
                        let breath = 1.045 + 0.025 * sin(sec * 0.58)
                        let exitZoom = 1.0 + 0.08 * easeInOut(exitProg)
                        let swayX = sin(sec * 0.37) * w * 0.014
                        let swayY = cos(sec * 0.29) * h * 0.008
                        Image(uiImage: bg)
                            .resizable()
                            .scaledToFill()
                            .frame(width: w, height: h)
                            .scaleEffect(breath * exitZoom)
                            .offset(x: swayX, y: swayY)
                            .opacity((0.45 + 0.55 * entry) * exitFade)
                            .clipped()
                            .ignoresSafeArea()
                    }

                    // 26 deterministic drifting golden rosin dust particles
                    Canvas { ctx, size in
                        let goldLight = Color(hex: 0xFAD074)
                        for p in Self.particles {
                            var yNorm = (p.y - sec * p.s).truncatingRemainder(dividingBy: 1.0)
                            if yNorm < 0 { yNorm += 1.0 }
                            let edgeFade = min(1.0, min(yNorm * 5.0, (1.0 - yNorm) * 4.0))
                            let shimmer = 0.45 + 0.55 * sin(sec * 1.6 + p.a)
                            let xPos = (p.x + sin(sec * 0.45 + p.a) * 0.018) * size.width
                            let yPos = yNorm * size.height * 0.78
                            let alpha = (135.0 / 255.0) * edgeFade * shimmer * entry * exitFade
                            if alpha <= 0.012 { continue }
                            let r = p.r
                            ctx.fill(
                                Path(ellipseIn: CGRect(x: xPos - r, y: yPos - r, width: r * 2, height: r * 2)),
                                with: .color(goldLight.opacity(alpha))
                            )
                        }
                    }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                    // Smooth espresso bottom scrim
                    VStack(spacing: 0) {
                        Spacer()
                        LinearGradient(
                            stops: [
                                .init(color: Color(hex: 0x16100C, alpha: 0.0), location: 0.0),
                                .init(color: Color(hex: 0x16100C, alpha: 0.60), location: 0.38),
                                .init(color: Color(hex: 0x16100C, alpha: 0.925), location: 0.72),
                                .init(color: Color(hex: 0x16100C, alpha: 1.0), location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: h * 0.54)
                    }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                    // Wordmark, hairline divider, subtitle & sculpted entrance plaque
                    ZStack {
                        Text("Viorca")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundColor(ViorcaTheme.ivory)
                            .shadow(color: .black.opacity(0.6), radius: 2, x: 0, y: 2)
                            .opacity(textIn * exitFade)
                            .position(x: w * 0.5, y: titleY - 12)

                        RoundedRectangle(cornerRadius: 1)
                            .fill(Color(hex: 0xFAD074))
                            .frame(width: max(2, 60 * textIn * pulse), height: 1.8)
                            .opacity(0.86 * textIn * exitFade)
                            .position(x: w * 0.5, y: titleY + 14)

                        Text("Türkçe Keman Çalışma Stüdyosu")
                            .font(.system(size: 13.5))
                            .foregroundColor(Color(hex: 0xD2C2AD))
                            .opacity(0.90 * subIn * exitFade)
                            .position(x: w * 0.5, y: titleY + 34 + (1.0 - subIn) * 8.0)

                        entrancePlaque(sec: sec, btnPulse: btnPulse)
                            .opacity(subIn * exitFade)
                            .position(x: w * 0.5, y: titleY + 80)

                        Text("SOL  ·  RE  ·  LA  ·  Mİ    ·    v1.3.0")
                            .font(.system(size: 11))
                            .foregroundColor(Color(hex: 0xD2C2AD))
                            .opacity(0.65 * subIn * exitFade)
                            .position(x: w * 0.5, y: h - safeBot - 16)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { triggerEnter() }
            }
        }
        .onAppear {
            startDate = Date()
        }
    }

    private func entrancePlaque(sec: Double, btnPulse: Double) -> some View {
        let btnW: CGFloat = 216
        let btnH: CGFloat = 48
        let rad: CGFloat = 12
        let haloGrow = CGFloat(btnPulse * 5.5)
        let sweepPhase = (sec * 0.42).truncatingRemainder(dividingBy: 1.8)
        let sx = -40 + (btnW + 80) * CGFloat(sweepPhase)

        return ZStack {
            // Soft outer golden halo breathing gently
            RoundedRectangle(cornerRadius: rad + haloGrow, style: .continuous)
                .stroke(ViorcaTheme.gold.opacity((1.0 - btnPulse) * 0.41), lineWidth: 1.1)
                .frame(width: btnW + haloGrow * 2, height: btnH + haloGrow * 2)

            // Oiled ebony wood fill + animated brushed-brass shimmer sweep
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: Color(hex: 0x312217, alpha: 0.93), location: 0.0),
                        .init(color: Color(hex: 0x1E140E, alpha: 0.93), location: 0.52),
                        .init(color: Color(hex: 0x140D09, alpha: 0.93), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                if sweepPhase < 1.0 {
                    LinearGradient(
                        colors: [
                            Color(hex: 0xFAD074, alpha: 0.0),
                            Color(hex: 0xFAD074, alpha: 0.16),
                            Color(hex: 0xFAD074, alpha: 0.0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 64, height: btnH)
                    .position(x: sx, y: btnH * 0.5)
                }
            }
            .frame(width: btnW, height: btnH)
            .clipShape(RoundedRectangle(cornerRadius: rad, style: .continuous))
            .shadow(color: .black.opacity(0.67), radius: 5, x: 0, y: 2.5)

            // Outer beveled antique-brass rim
            RoundedRectangle(cornerRadius: rad, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [Color(hex: 0xF8D27D), Color(hex: 0xC78726), Color(hex: 0x6E3E08)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.45
                )
                .frame(width: btnW, height: btnH)
                .opacity((195.0 + 55.0 * btnPulse) / 255.0)

            // Engraved inner hairline inlay
            RoundedRectangle(cornerRadius: rad - 3.6, style: .continuous)
                .stroke(Color(hex: 0xFAD074, alpha: 0.37), lineWidth: 0.7)
                .frame(width: btnW - 7.2, height: btnH - 7.2)

            // Diamond brass rivets & serif engraved label
            HStack {
                diamondRivet(btnPulse: btnPulse)
                Spacer()
                Text("Başlamak için dokun")
                    .font(.system(size: 14.5, weight: .bold, design: .serif))
                    .foregroundColor(ViorcaTheme.ivory)
                Spacer()
                diamondRivet(btnPulse: btnPulse)
            }
            .padding(.horizontal, 12)
            .frame(width: btnW, height: btnH)
        }
    }

    private func diamondRivet(btnPulse: Double) -> some View {
        Rectangle()
            .fill(Color(hex: 0xFAD074).opacity((155.0 + 65.0 * btnPulse) / 255.0))
            .frame(width: 3.8, height: 3.8)
            .rotationEffect(.degrees(45))
    }

    private func triggerEnter() {
        guard !leaving else { return }
        leaving = true
        exitStart = Date()
        introPlayer.play()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.56) {
            onFinish()
        }
    }
}
