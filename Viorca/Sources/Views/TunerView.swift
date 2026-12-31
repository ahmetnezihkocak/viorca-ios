import SwiftUI

/// Exact Android tuning layout from `MainActivity.layout()` (tuning=true):
/// [←] [Akort] [440 Hz chip]
/// [SOL] [RE] [LA] [Mİ] PEG strip
/// Center parchment needle gauge + target comparison
/// Bottom bar: [Sesi dinle] [♪] [Başlat / Durdur]
struct TunerView: View {
    var onClose: (() -> Void)? = nil

    @EnvironmentObject private var mic: MicrophoneEngine
    @EnvironmentObject private var tone: ReferenceToneEngine
    @EnvironmentObject private var violin: ViolinSamplerEngine

    @State private var selectedIdx = 2 // LA default
    @State private var referenceHz: Double = 440.0
    @State private var showRefPicker = false

    private let strings: [(label: String, midi: Int, color: Color)] = [
        ("SOL", 55, ViorcaTheme.colSol),
        ("RE", 62, ViorcaTheme.colRe),
        ("LA", 69, ViorcaTheme.colLa),
        ("Mİ", 76, ViorcaTheme.colMi)
    ]

    var body: some View {
        let target = strings[selectedIdx]
        let targetHz = PitchDetector.hz(for: target.midi, reference: referenceHz)
        let hasSignal = mic.isListening && mic.detectedHz > 0
        let cents = hasSignal ? max(-50, min(50, PitchDetector.cents(hz: mic.detectedHz, targetMidi: target.midi, reference: referenceHz))) : 0
        let inTune = hasSignal && abs(cents) <= 12

        ZStack {
            ViorcaTheme.bg.ignoresSafeArea()

            VStack(spacing: 12) {
                // Header bar: [←] [Akort / sub] [440 Hz]
                HStack(spacing: 8) {
                    LuthierButton(title: "←", style: .icon, fontSize: 19, height: 44) {
                        stopAll()
                        onClose?()
                    }
                    .frame(width: 44)

                    VStack(alignment: .leading, spacing: 1) {
                        Text("Akort")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(ViorcaTheme.ivory)
                        Text("\(target.label)  ·  \(String(format: "%.1f", targetHz)) Hz")
                            .font(.system(size: 11))
                            .foregroundColor(Color(hex: 0xC9B79F))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .frame(height: 46)
                    .background(
                        LinearGradient(colors: [Color(hex: 0x281C14), Color(hex: 0x1B130E)], startPoint: .top, endPoint: .bottom)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(hex: 0x7A5832), lineWidth: 1))

                    LuthierButton(title: "\(Int(referenceHz)) Hz", style: .chip, fontSize: 12, height: 44) {
                        showRefPicker = true
                    }
                    .frame(width: 78)
                }

                // 4-string PEG strip directly below header (exact Android MainActivity.java#L1334-1348)
                HStack(spacing: 6) {
                    ForEach(0..<4, id: \.self) { i in
                        LuthierButton(
                            title: strings[i].label,
                            style: .ebony,
                            active: selectedIdx == i,
                            fullWidth: true,
                            fontSize: 14,
                            height: 44
                        ) {
                            selectedIdx = i
                            if tone.activeDroneMidi != nil {
                                tone.startDrone(midi: strings[i].midi, reference: referenceHz)
                            }
                        }
                    }
                }

                Spacer(minLength: 4)

                // Center parchment dial card
                VStack(spacing: 12) {
                    Text(target.label)
                        .font(.system(size: 20, weight: .bold, design: .serif))
                        .foregroundColor(target.color)

                    tunerGauge(cents: cents, active: hasSignal, inTune: inTune)
                        .frame(height: 220)

                    if hasSignal {
                        let statusText = inTune ? "✓ Akortta" : (cents < 0 ? "↑ Tizleştir (sık)" : "↓ Pesleştir (gevşet)")
                        Text(String(format: "%.1f Hz  ·  %+.0f sent", mic.detectedHz, cents))
                            .font(.system(size: 20, weight: .bold).monospacedDigit())
                            .foregroundColor(inTune ? ViorcaTheme.greenDeep : ViorcaTheme.ink)
                        Text(statusText)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(inTune ? ViorcaTheme.greenDeep : ViorcaTheme.redDeep)
                    } else {
                        Text(String(format: "Hedef: %.1f Hz", targetHz))
                            .font(.system(size: 18, weight: .bold).monospacedDigit())
                            .foregroundColor(ViorcaTheme.ink)
                        Text(mic.isListening ? "Teli çekin..." : "Başlat'a basıp \(target.label) telini çek")
                            .font(.system(size: 13.5))
                            .foregroundColor(ViorcaTheme.inkSoft)
                    }

                    // Toggle continuous drone reference inside card
                    LuthierButton(
                        title: tone.activeDroneMidi == target.midi ? "Dem Sesini Durdur" : "Sürekli Dem Sesi (\(target.label))",
                        systemImage: tone.activeDroneMidi == target.midi ? "waveform.slash" : "waveform",
                        style: .chip,
                        active: tone.activeDroneMidi == target.midi,
                        fontSize: 12,
                        height: 34
                    ) {
                        tone.toggleDrone(midi: target.midi, reference: referenceHz)
                    }
                    .padding(.top, 4)
                }
                .padding(26)
                .frame(maxWidth: 640)
                .background(LinearGradient(colors: [ViorcaTheme.lightTop, ViorcaTheme.lightBot], startPoint: .top, endPoint: .bottom))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(ViorcaTheme.parchmentBorder, lineWidth: 1.5))
                .shadow(color: .black.opacity(0.42), radius: 10, x: 0, y: 5)

                Spacer(minLength: 4)

                // Exact Android bottom control bar: [Sesi dinle] [♪] [Başlat / Durdur]
                HStack(spacing: 8) {
                    LuthierButton(title: "Sesi dinle", style: .ebony, fontSize: 13.5, height: 48) {
                        violin.playNote(midi: target.midi, duration: 1.2)
                    }
                    .frame(width: 112)

                    LuthierButton(title: "♪", style: .icon, fontSize: 19, height: 48) {
                        tone.playBriefTone(midi: target.midi, duration: 1.0, reference: referenceHz)
                    }
                    .frame(width: 50)

                    LuthierButton(
                        title: mic.isListening ? "Durdur" : "Başlat",
                        style: .brass,
                        fullWidth: true,
                        fontSize: 16,
                        height: 48
                    ) {
                        if mic.isListening { mic.stop() } else { mic.start() }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .confirmationDialog("Referans Frekans (La4)", isPresented: $showRefPicker, titleVisibility: .visible) {
            Button("440 Hz (Standart)") { setReference(440) }
            Button("442 Hz (Orkestra)") { setReference(442) }
            Button("432 Hz") { setReference(432) }
            Button("İptal", role: .cancel) {}
        }
        .onDisappear { stopAll() }
    }

    private func setReference(_ hz: Double) {
        referenceHz = hz
        if let activeMidi = tone.activeDroneMidi {
            tone.startDrone(midi: activeMidi, reference: hz)
        }
    }

    private func stopAll() {
        mic.stop()
        tone.stopDrone()
        violin.stop()
    }

    private func tunerGauge(cents: Double, active: Bool, inTune: Bool) -> some View {
        Canvas { ctx, size in
            let cx = size.width / 2
            let cy = size.height - 18
            let radius = min(size.width * 0.42, size.height - 30)

            var centerArc = Path()
            centerArc.addArc(center: CGPoint(x: cx, y: cy), radius: radius,
                             startAngle: .degrees(-102), endAngle: .degrees(-78), clockwise: false)
            ctx.stroke(centerArc, with: .color(ViorcaTheme.green.opacity(0.45)), lineWidth: 14)

            var arc = Path()
            arc.addArc(center: CGPoint(x: cx, y: cy), radius: radius,
                       startAngle: .degrees(-180), endAngle: .degrees(0), clockwise: false)
            ctx.stroke(arc, with: .color(ViorcaTheme.ink.opacity(0.28)), lineWidth: 3)

            for step in -5...5 {
                let deg = -90.0 + Double(step) * 16.0
                let rad = deg * .pi / 180.0
                let inner = radius - (step == 0 ? 20 : 11)
                var t = Path()
                t.move(to: CGPoint(x: cx + cos(rad) * inner, y: cy + sin(rad) * inner))
                t.addLine(to: CGPoint(x: cx + cos(rad) * radius, y: cy + sin(rad) * radius))
                ctx.stroke(t, with: .color(step == 0 ? ViorcaTheme.greenDeep : ViorcaTheme.inkSoft), lineWidth: step == 0 ? 2.6 : 1.4)
            }

            ctx.draw(Text("−50").font(.system(size: 11, weight: .semibold)).foregroundColor(ViorcaTheme.inkSoft),
                     at: CGPoint(x: cx - radius - 16, y: cy - 6))
            ctx.draw(Text("0").font(.system(size: 12, weight: .bold)).foregroundColor(ViorcaTheme.greenDeep),
                     at: CGPoint(x: cx, y: cy - radius - 14))
            ctx.draw(Text("+50").font(.system(size: 11, weight: .semibold)).foregroundColor(ViorcaTheme.inkSoft),
                     at: CGPoint(x: cx + radius + 16, y: cy - 6))

            let needleDeg = -90.0 + (active ? (cents / 50.0) * 76.0 : 0.0)
            let nRad = needleDeg * .pi / 180.0
            let len = radius - 10
            var needle = Path()
            needle.move(to: CGPoint(x: cx, y: cy))
            needle.addLine(to: CGPoint(x: cx + cos(nRad) * len, y: cy + sin(nRad) * len))
            let nColor = !active ? ViorcaTheme.inkSoft.opacity(0.4) : (inTune ? ViorcaTheme.greenDeep : ViorcaTheme.redDeep)
            ctx.stroke(needle, with: .color(nColor), style: StrokeStyle(lineWidth: 3.4, lineCap: .round))

            ctx.fill(Path(ellipseIn: CGRect(x: cx - 8, y: cy - 8, width: 16, height: 16)), with: .color(ViorcaTheme.ink))
        }
    }
}
