import AVFoundation
import Foundation

/// Plays the bundled Vivaldi violin intro (`media/intro_vivaldi.m4a`) when entering from SplashView.
final class IntroAudioPlayer: ObservableObject {
    private var player: AVAudioPlayer?

    func play() {
        stop()
        let candidates: [URL?] = [
            Bundle.main.url(forResource: "intro_vivaldi", withExtension: "m4a", subdirectory: "media"),
            Bundle.main.url(forResource: "intro_vivaldi", withExtension: "m4a", subdirectory: "Resources/media"),
            Bundle.main.url(forResource: "intro_vivaldi", withExtension: "m4a")
        ]
        guard let url = candidates.compactMap({ $0 }).first else { return }
        do {
            ViorcaAudioSession.configureForPlayback()
            let p = try AVAudioPlayer(contentsOf: url)
            p.prepareToPlay()
            p.play()
            player = p
        } catch {
            player = nil
        }
    }

    func stop() {
        player?.stop()
        player = nil
    }
}
