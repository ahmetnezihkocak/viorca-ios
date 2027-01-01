import SwiftUI
import UIKit

final class ViorcaAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        .portrait
    }
}

@main
struct ViorcaApp: App {
    @UIApplicationDelegateAdaptor(ViorcaAppDelegate.self) private var appDelegate
    @StateObject private var progress = ProgressStore()
    @StateObject private var mic = MicrophoneEngine()
    @StateObject private var tone = ReferenceToneEngine()
    @StateObject private var metronome = MetronomeEngine()
    @StateObject private var recorder = SelfRecorderEngine()
    @StateObject private var violin = ViolinSamplerEngine()
    @StateObject private var trackStore = TrackStore()
    @StateObject private var introPlayer = IntroAudioPlayer()
    @StateObject private var piano = PianoEngine()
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
                .environmentObject(introPlayer)
                .environmentObject(piano)
                .preferredColorScheme(.dark)
                .onAppear {
                    if songs.isEmpty {
                        songs = ScoreLibrary.loadBundled()
                    }
                }
        }
    }
}
