import SwiftUI

/// Bespoke luthier tuner screen with live semicircular needle & reference/drone strings.
struct TunerView: View {
    var onClose: (() -> Void)? = nil

    @EnvironmentObject private var mic: MicrophoneEngine
    @EnvironmentObject private var tone: ReferenceToneEngine

    private let strings: [(label: String, midi: Int, hz: String, color: Color)] = [
        ("SOL", 55, "196,0 Hz", ViorcaTheme.colSol),
        ("RE", 62, "293,7 Hz", ViorcaTheme.colRe),
        ("LA", 69, "440,0 Hz", ViorcaTheme.colLa),
        ("Mİ", 76, "659,3 Hz", ViorcaTheme.colMi)
    ]

    var body: some View {
        ZStack {
            ViorcaTheme.bg.ignoresSafeArea()

            VStack(spacing: 18) {
                HStack {
                    if let onClose {
                        LuthierButton(title: "Ana Ekran", systemImage: "chevron.left", style: .chip, fontSize: 12.5, height: 36, action: {
                            mic.stop()
                            tone.stopDrone()
                            onClose()
                        })
                    }
                    Spacer()
                    Text("Akort Stüdyosu")
                        .font(.system(size: 20, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.ivory)
                    Spacer()
                    if onClose != nil {
                        Color.clear.frame(width: 90, height: 1)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                // Parchment dial gauge
                let rawMidi = mic.detectedHz > 0 ? Int(PitchDetector.midi(from: mic.detectedHz).rounded()) : 0
                let cents = mic.detectedHz > 0 ? max(-50, min(50, PitchDetector.cents(hz: mic.detectedHz, targetMidi: rawMidi))) : 0
                let inTune = mic.detectedHz > 0 && abs(cents) <= 12

                VStack(spacing: 8) {
                    tunerGauge(cents: cents, active: mic.detectedHz > 0, inTune: inTune)
                        .frame(height: 150)

                    Text(mic.detectedHz > 0 ? PitchDetector.noteName(for: rawMidi) : "—")
                        .font(.system(size: 52, weight: .bold, design: .serif))
                        .foregroundColor(inTune ? ViorcaTheme.greenDeep : ViorcaTheme.ink)

                    Text(mic.detectedHz > 0
                         ? String(format: "%.1f Hz  ·  %+.0f sent", mic.detectedHz, cents)
                         : mic.statusMessage)
                        .font(.system(size: 14, weight: .semibold).monospacedDigit())
                        .foregroundColor(inTune ? ViorcaTheme.greenDeep : ViorcaTheme.inkSoft)
                }
                .padding(20)
                .frame(maxWidth: 520)
                .background(
                    LinearGradient(colors: [ViorcaTheme.lightTop, ViorcaTheme.lightBot], startPoint: .top, endPoint: .bottom)
                )
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(ViorcaTheme.parchmentBorder, lineWidth: 1.5))
                .shadow(color: .black.opacity(0.42), radius: 10, x: 0, y: 5)
                .padding(.horizontal, 20)

                LuthierButton(
                    title: mic.isListening ? "Akordu Durdur" : "Mikrofonu Aç & Akort Et",
                    systemImage: mic.isListening ? "mic.slash.fill" : "mic.fill",
                    style: mic.isListening ? .ebony : .brass,
                    fontSize: 14.5,
                    height: 46
                ) {
                    if mic.isListening { mic.stop() } else { mic.start() }
                }

                // String reference & drone buttons
                VStack(alignment: .leading, spacing: 10) {
                    Text("REFERANS & DEM SESİ")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.2)
                        .foregroundColor(ViorcaTheme.brass)
                        .padding(.horizontal, 4)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 10)], spacing: 10) {
                        ForEach(strings, id: \.midi) { item in
                            let active = tone.activeDroneMidi == item.midi
                            Button {
                                tone.toggleDrone(midi: item.midi)
                            } label: {
                                LuthierCard(featured: active, padding: 14) {
                                    VStack(spacing: 4) {
                                        Text(item.label)
                                            .font(.system(size: 20, weight: .bold, design: .serif))
                                            .foregroundColor(active ? ViorcaTheme.gold : item.color)
                                        Text(item.hz)
                                            .font(.system(size: 12))
                                            .foregroundColor(ViorcaTheme.dim)
                                        Text(active ? "● Çalıyor" : "Dinle")
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundColor(active ? ViorcaTheme.green : ViorcaTheme.muted)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxWidth: 580)
                .padding(.horizontal, 20)

                Spacer()
            }
        }
        .onDisappear {
            mic.stop()
            tone.stopDrone()
        }
    }

    private func tunerGauge(cents: Double, active: Bool, inTune: Bool) -> some View {
        Canvas { ctx, size in
            let cx = size.width / 2
            let cy = size.height - 16
            let radius = min(size.width * 0.40, size.height - 30)

            // Green center sweet spot arc
            var centerArc = Path()
            centerArc.addArc(center: CGPoint(x: cx, y: cy), radius: radius,
                             startAngle: .degrees(-102), endAngle: .degrees(-78), clockwise: false)
            ctx.stroke(centerArc, with: .color(ViorcaTheme.green.opacity(0.45)), lineWidth: 12)

            // Main brass scale arc
            var arc = Path()
            arc.addArc(center: CGPoint(x: cx, y: cy), radius: radius,
                       startAngle: .degrees(-180), endAngle: .degrees(0), clockwise: false)
            ctx.stroke(arc, with: .color(ViorcaTheme.ink.opacity(0.28)), lineWidth: 3)

            // Tick marks
            for step in -5...5 {
                let deg = -90.0 + Double(step) * 16.0
                let rad = deg * .pi / 180.0
                let inner = radius - (step == 0 ? 18 : 10)
                var t = Path()
                t.move(to: CGPoint(x: cx + cos(rad) * inner, y: cy + sin(rad) * inner))
                t.addLine(to: CGPoint(x: cx + cos(rad) * radius, y: cy + sin(rad) * radius))
                ctx.stroke(t, with: .color(step == 0 ? ViorcaTheme.greenDeep : ViorcaTheme.inkSoft), lineWidth: step == 0 ? 2.5 : 1.3)
            }

            // Needle
            let needleDeg = -90.0 + (active ? (cents / 50.0) * 76.0 : 0.0)
            let nRad = needleDeg * .pi / 180.0
            let len = radius - 10
            var needle = Path()
            needle.move(to: CGPoint(x: cx, y: cy))
            needle.addLine(to: CGPoint(x: cx + cos(nRad) * len, y: cy + sin(nRad) * len))
            let nColor = !active ? ViorcaTheme.inkSoft.opacity(0.4) : (inTune ? ViorcaTheme.greenDeep : ViorcaTheme.redDeep)
            ctx.stroke(needle, with: .color(nColor), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))

            // Hub
            ctx.fill(Path(ellipseIn: CGRect(x: cx - 7, y: cy - 7, width: 14, height: 14)), with: .color(ViorcaTheme.ink))
        }
    }
}
