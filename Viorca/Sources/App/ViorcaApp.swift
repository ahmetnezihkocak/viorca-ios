import SwiftUI

enum ViorcaTheme {
    static let bg = Color(red: 0.086, green: 0.063, blue: 0.047)       // #16100c
    static let panel = Color(red: 0.137, green: 0.102, blue: 0.078)    // #231a14
    static let card = Color(red: 0.165, green: 0.122, blue: 0.094)     // #2a1f18
    static let border = Color(red: 0.847, green: 0.647, blue: 0.337).opacity(0.28)
    static let gold = Color(red: 0.847, green: 0.647, blue: 0.337)     // #d8a556
    static let cream = Color(red: 0.961, green: 0.925, blue: 0.867)
    static let dim = Color(red: 0.725, green: 0.663, blue: 0.588)
    static let green = Color(red: 0.353, green: 0.784, blue: 0.514)
    static let red = Color(red: 0.878, green: 0.353, blue: 0.314)
    static let blue = Color(red: 0.345, green: 0.616, blue: 0.914)
    static let purple = Color(red: 0.694, green: 0.486, blue: 0.914)

    static func stringColor(for name: String) -> Color {
        switch name.uppercased() {
        case "SOL": return red
        case "RE": return blue
        case "LA": return green
        case "Mİ", "MI": return purple
        default: return gold
        }
    }
}

@main
struct ViorcaApp: App {
    @StateObject private var progress = ProgressStore()
    @StateObject private var mic = MicrophoneEngine()
    @StateObject private var tone = ReferenceToneEngine()
    @StateObject private var metronome = MetronomeEngine()
    @StateObject private var recorder = SelfRecorderEngine()
    @StateObject private var violin = ViolinSamplerEngine()
    @State private var songs: [ScoreItem] = []

    var body: some Scene {
        WindowGroup {
            ContentView(songs: songs)
                .environmentObject(progress)
                .environmentObject(mic)
                .environmentObject(tone)
                .environmentObject(metronome)
                .environmentObject(recorder)
                .environmentObject(violin)
                .preferredColorScheme(.dark)
                .onAppear {
                    if songs.isEmpty {
                        songs = ScoreLibrary.loadBundled()
                    }
                }
        }
    }
}
