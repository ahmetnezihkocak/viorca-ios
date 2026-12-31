import SwiftUI

/// Exact Android navigation shell: Splash -> Home -> (Library / Guide / Tuner / Practice / About).
/// No iOS TabView.
struct ContentView: View {
    let songs: [ScoreItem]
    @EnvironmentObject private var progress: ProgressStore

    @State private var showSplash = true
    @State private var lastSong: ScoreItem?
    @State private var activeRoute: Route?
    @State private var showAbout = false

    enum Route: Identifiable {
        case library
        case guide
        case tuner
        case practice(ScoreItem)

        var id: String {
            switch self {
            case .library: return "library"
            case .guide: return "guide"
            case .tuner: return "tuner"
            case .practice(let s): return "practice_\(s.title)"
            }
        }
    }

    var body: some View {
        ZStack {
            HomeView(
                songs: songs,
                currentSong: lastSong ?? songs.first,
                onOpenGuide: { activeRoute = .guide },
                onContinue: {
                    if let target = lastSong ?? songs.first {
                        activeRoute = .practice(target)
                    }
                },
                onOpenLibrary: { activeRoute = .library },
                onOpenTuner: { activeRoute = .tuner },
                onOpenAbout: { showAbout = true }
            )

            if showSplash {
                SplashView {
                    withAnimation(.easeOut(duration: 0.3)) {
                        showSplash = false
                    }
                }
                .transition(.opacity)
                .zIndex(10)
            }
        }
        .fullScreenCover(item: $activeRoute) { route in
            switch route {
            case .library:
                LibraryView(
                    songs: songs,
                    onSelect: { song in
                        lastSong = song
                        activeRoute = .practice(song)
                    },
                    onClose: { activeRoute = nil }
                )
            case .guide:
                VStack(spacing: 0) {
                    HStack {
                        LuthierButton(title: "Ana Ekran", systemImage: "chevron.left", style: .chip, fontSize: 12.5, height: 34) {
                            activeRoute = nil
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(ViorcaTheme.bg)

                    GuideView(songs: songs) { song in
                        lastSong = song
                        activeRoute = .practice(song)
                    }
                }
                .background(ViorcaTheme.bg.ignoresSafeArea())
            case .tuner:
                TunerView { activeRoute = nil }
            case .practice(let song):
                SheetPracticeView(song: song) {
                    activeRoute = nil
                }
            }
        }
        .sheet(isPresented: $showAbout) {
            aboutSheet
        }
    }

    private var aboutSheet: some View {
        ZStack {
            ViorcaTheme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Hakkında & Lisanslar")
                            .font(.system(size: 22, weight: .bold, design: .serif))
                            .foregroundColor(ViorcaTheme.gold)
                        Spacer()
                        LuthierButton(title: "Tamam", style: .brass, fontSize: 13, height: 34) {
                            showAbout = false
                        }
                    }

                    LuthierCard(featured: false, padding: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Viorca iOS  ·  v1.3.0 (Build 8)")
                                .font(.headline)
                                .foregroundColor(ViorcaTheme.ivory)
                            Text("Ücretsiz, reklamsız ve çevrimdışı çalışabilen keman çalışma stüdyosu (\(songs.count) içerik).")
                                .font(.subheadline)
                                .foregroundColor(ViorcaTheme.dim)
                        }
                    }

                    LuthierCard(featured: false, padding: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("GİZLİLİK VE MİKROFON")
                                .font(.caption.bold())
                                .foregroundColor(ViorcaTheme.gold)
                            Text("• Mikrofon yalnızca canlı akort, perde ölçümü ve geçici kendini kaydetme için cihaz belleğinde (RAM) işlenir.\n• Ses dosyaya yazılmaz, saklanmaz veya dışarı gönderilmez.\n• Reklam, analiz veya takip SDK'sı içermez.")
                                .font(.subheadline)
                                .foregroundColor(ViorcaTheme.ivory)
                        }
                    }

                    LuthierCard(featured: false, padding: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("SES, NOTA VE AÇIK LİSANS ATIFLARI")
                                .font(.caption.bold())
                                .foregroundColor(ViorcaTheme.gold)
                            Text("1. Solo Keman Nota Bankası (ph_55–ph_84.pcm): VSCO-2-CE, CC0 1.0 Kamu Malı.\n\n2. Türk Müziği Sembolik Nota Verisi (eserler.json): MTG/SymbTr, CC BY-NC-SA 4.0.\n\n3. Klasik Nota Kaynakları: Bach BWV 1006 Menuet I (CC BY-SA 4.0), Vivaldi İlkbahar 1. Bölüm (Mutopia Project, Kamu Malı).")
                                .font(.footnote)
                                .foregroundColor(ViorcaTheme.dim)
                        }
                    }
                }
                .padding(20)
            }
        }
    }
}
