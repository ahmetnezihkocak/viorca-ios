import SwiftUI

@main
struct ViorcaApp: App {
    @StateObject private var progress = ProgressStore()
    @StateObject private var mic = MicrophoneEngine()
    @StateObject private var tone = ReferenceToneEngine()
    @StateObject private var metronome = MetronomeEngine()
    @StateObject private var recorder = SelfRecorderEngine()
    @StateObject private var violin = ViolinSamplerEngine()
    @StateObject private var trackStore = TrackStore()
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
                .environmentObject(trackStore)
                .preferredColorScheme(.dark)
                .onAppear {
                    if songs.isEmpty {
                        songs = ScoreLibrary.loadBundled()
                    }
                }
        }
    }
}
