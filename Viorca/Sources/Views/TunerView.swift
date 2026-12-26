import SwiftUI

struct TunerView: View {
    @EnvironmentObject private var mic: MicrophoneEngine
    @EnvironmentObject private var tone: ReferenceToneEngine

    private let strings: [(label: String, midi: Int, hz: String, color: Color)] = [
        ("SOL", 55, "196 Hz", ViorcaTheme.red),
        ("RE", 62, "293,7 Hz", ViorcaTheme.blue),
        ("LA", 69, "440 Hz", ViorcaTheme.green),
        ("Mİ", 76, "659,3 Hz", ViorcaTheme.purple)
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    if mic.detectedHz > 0 {
                        let rawMidi = Int(PitchDetector.midi(from: mic.detectedHz).rounded())
                        let cents = PitchDetector.cents(hz: mic.detectedHz, targetMidi: rawMidi)
                        let inTune = abs(cents) <= 12
                        Text(PitchDetector.noteName(for: rawMidi))
                            .font(.system(size: 56, weight: .bold, design: .serif))
                            .foregroundColor(inTune ? ViorcaTheme.green : ViorcaTheme.gold)
                        Text(String(format: "%.1f Hz  ·  %+.0f sent", mic.detectedHz, cents))
                            .font(.headline.monospacedDigit())
                            .foregroundColor(inTune ? ViorcaTheme.green : ViorcaTheme.cream)
                    } else {
                        Text("—")
                            .font(.system(size: 56, weight: .bold, design: .serif))
                            .foregroundColor(ViorcaTheme.dim)
                        Text(mic.statusMessage)
                            .font(.subheadline)
                            .foregroundColor(ViorcaTheme.dim)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
                .background(ViorcaTheme.card)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(ViorcaTheme.border, lineWidth: 1))
                .cornerRadius(16)

                Button {
                    if mic.isListening { mic.stop() } else { mic.start() }
                } label: {
                    Label(mic.isListening ? "Akordu Durdur" : "Mikrofonu Aç ve Akort Et",
                          systemImage: mic.isListening ? "mic.slash.fill" : "mic.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(mic.isListening ? ViorcaTheme.red : ViorcaTheme.gold)
                        .foregroundColor(ViorcaTheme.bg)
                        .cornerRadius(12)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Referans & Dem Sesi")
                        .font(.headline)
                        .foregroundColor(ViorcaTheme.cream)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 12)], spacing: 12) {
                        ForEach(strings, id: \.midi) { item in
                            let active = tone.activeDroneMidi == item.midi
                            Button {
                                tone.toggleDrone(midi: item.midi)
                            } label: {
                                VStack(spacing: 4) {
                                    Text(item.label)
                                        .font(.title3.bold())
                                        .foregroundColor(active ? ViorcaTheme.bg : item.color)
                                    Text(item.hz)
                                        .font(.caption)
                                        .foregroundColor(active ? ViorcaTheme.bg.opacity(0.85) : ViorcaTheme.dim)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(active ? item.color : ViorcaTheme.card)
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(item.color.opacity(0.55), lineWidth: 1.5))
                                .cornerRadius(12)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Spacer()
            }
            .padding(20)
            .background(ViorcaTheme.bg.ignoresSafeArea())
            .navigationTitle("Akort")
            .onDisappear {
                mic.stop()
                tone.stopDrone()
            }
        }
    }
}
