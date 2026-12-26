import SwiftUI

struct ContentView: View {
    let songs: [ScoreItem]
    @EnvironmentObject private var progress: ProgressStore
    @EnvironmentObject private var mic: MicrophoneEngine
    @EnvironmentObject private var tone: ReferenceToneEngine
    @EnvironmentObject private var metronome: MetronomeEngine
    @EnvironmentObject private var recorder: SelfRecorderEngine
    @EnvironmentObject private var violin: ViolinSamplerEngine

    @State private var selectedTab = 0
    @State private var selectedSong: ScoreItem?
    @State private var searchText = ""
    @State private var favoritesOnly = false

    private var filteredSongs: [ScoreItem] {
        songs.filter { item in
            let favOK = !favoritesOnly || progress.isFavorite(item.title)
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let searchOK = q.isEmpty
                || item.title.localizedCaseInsensitiveContains(q)
                || item.group.localizedCaseInsensitiveContains(q)
            return favOK && searchOK
        }
    }

    private var groupedSongs: [(group: String, items: [ScoreItem])] {
        var map: [String: [ScoreItem]] = [:]
        var order: [String] = []
        for s in filteredSongs {
            let key = s.group.isEmpty ? "Diğer Eserler" : s.group
            if map[key] == nil {
                order.append(key)
                map[key] = []
            }
            map[key]?.append(s)
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            homeTab
                .tabItem { Label("Ana Ekran", systemImage: "house.fill") }
                .tag(0)

            libraryTab
                .tabItem { Label("Eserler", systemImage: "music.note.list") }
                .tag(1)

            GuideView(songs: songs) { song in
                selectedSong = song
            }
            .tabItem { Label("Rehber", systemImage: "book.fill") }
            .tag(2)

            TunerView()
                .tabItem { Label("Akort", systemImage: "tuningfork") }
                .tag(3)

            aboutTab
                .tabItem { Label("Hakkında", systemImage: "info.circle") }
                .tag(4)
        }
        .tint(ViorcaTheme.gold)
        .background(ViorcaTheme.bg.ignoresSafeArea())
        .sheet(item: $selectedSong) { song in
            SheetPracticeView(song: song)
                .environmentObject(progress)
                .environmentObject(mic)
                .environmentObject(tone)
                .environmentObject(metronome)
                .environmentObject(recorder)
                .environmentObject(violin)
        }
    }

    private var homeTab: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // Hero banner with real artwork
                    ZStack(alignment: .bottomLeading) {
                        if let bg = BundleAssets.image("bg_home", ext: "jpg") {
                            Image(uiImage: bg)
                                .resizable()
                                .scaledToFill()
                                .frame(height: 170)
                                .clipped()
                                .overlay(
                                    LinearGradient(
                                        colors: [.black.opacity(0.15), ViorcaTheme.bg.opacity(0.92)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                        } else {
                            ViorcaTheme.panel.frame(height: 170)
                        }

                        HStack(spacing: 12) {
                            if let emblem = BundleAssets.image("viorca_emblem", ext: "png") {
                                Image(uiImage: emblem)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 56, height: 56)
                                    .cornerRadius(12)
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                Text("VIORCA")
                                    .font(.system(size: 30, weight: .bold, design: .serif))
                                    .foregroundColor(ViorcaTheme.gold)
                                Text("Keman Çalışma & Akort Stüdyosu")
                                    .font(.subheadline)
                                    .foregroundColor(ViorcaTheme.cream.opacity(0.9))
                            }
                        }
                        .padding(16)
                    }
                    .cornerRadius(16)
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(ViorcaTheme.border, lineWidth: 1))

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 10)], spacing: 10) {
                        statCard(title: "BUGÜN", value: "\(progress.todayMinutes) dk")
                        statCard(title: "SERİ", value: "\(progress.streakDays) gün")
                        statCard(title: "TOPLAM", value: "\(progress.totalMinutes) dk")
                        statCard(title: "USTALIK", value: "\(progress.masteredCount(in: songs))")
                        statCard(title: "FAVORİ", value: "\(progress.favoriteCount(in: songs))")
                    }

                    // Quick actions
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        quickButton(title: "Eserler (\(songs.count))", icon: "music.note.list") { selectedTab = 1 }
                        quickButton(title: "Rehber & Nota Okuma", icon: "book.fill") { selectedTab = 2 }
                        quickButton(title: "Canlı Akort", icon: "tuningfork") { selectedTab = 3 }
                        if let first = songs.first {
                            quickButton(title: "İlk Dersle Başla", icon: "play.fill") { selectedSong = first }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Önerilen Başlangıç")
                            .font(.headline)
                            .foregroundColor(ViorcaTheme.cream)
                        ForEach(songs.prefix(5)) { song in
                            songRow(song)
                        }
                    }
                }
                .padding(20)
            }
            .background(ViorcaTheme.bg.ignoresSafeArea())
            .navigationTitle("Ana Ekran")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var libraryTab: some View {
        NavigationStack {
            List {
                Toggle("Sadece Favoriler", isOn: $favoritesOnly)
                    .tint(ViorcaTheme.gold)
                    .listRowBackground(ViorcaTheme.card)

                ForEach(groupedSongs, id: \.group) { section in
                    Section {
                        ForEach(section.items) { song in
                            songRow(song)
                                .listRowBackground(ViorcaTheme.card)
                        }
                    } header: {
                        Text(section.group)
                            .font(.caption.bold())
                            .foregroundColor(ViorcaTheme.gold)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(ViorcaTheme.bg.ignoresSafeArea())
            .searchable(text: $searchText, prompt: "Eser veya grup ara...")
            .navigationTitle("Eserler (\(filteredSongs.count))")
        }
    }

    private var aboutTab: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Viorca iOS  ·  v1.3.0 (Build 8)")
                        .font(.title3.bold())
                        .foregroundColor(ViorcaTheme.gold)
                    Text("Ücretsiz, reklamsız ve çevrimdışı çalışabilen keman çalışma stüdyosu (\(songs.count) ders ve eser).")
                        .foregroundColor(ViorcaTheme.cream)

                    Text("Gizlilik ve Mikrofon")
                        .font(.headline)
                        .foregroundColor(ViorcaTheme.gold)
                    Text("• Mikrofon yalnızca canlı akort, perde ölçümü ve isteğe bağlı geçici 'Kendini Kaydet' özelliği için cihaz belleğinde (RAM) işlenir.\n• Ses dosyaya yazılmaz, saklanmaz veya dışarı gönderilmez.\n• Reklam, analiz veya takip SDK'sı içermez.")
                        .font(.subheadline)
                        .foregroundColor(ViorcaTheme.cream)

                    Text("Lisans ve Kaynak Atıfları")
                        .font(.headline)
                        .foregroundColor(ViorcaTheme.gold)
                    Text("1. Tekil Keman Nota Bankası (ph_55–ph_84.pcm, Sol3–Do6): VSCO-2-CE (Versilian Studios), CC0 1.0 Kamu Malı.\n\n2. Türk Müziği Sembolik Nota Verisi (eserler.json): MTG/SymbTr, CC BY-NC-SA 4.0.\n\n3. Klasik Nota Kaynakları: Bach BWV 1006 Menuet I (CC BY-SA 4.0), Vivaldi İlkbahar 1. Bölüm (Mutopia Project, Kamu Malı).")
                        .font(.footnote)
                        .foregroundColor(ViorcaTheme.dim)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(ViorcaTheme.bg.ignoresSafeArea())
            .navigationTitle("Hakkında & Lisanslar")
        }
    }

    private func statCard(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption2.bold())
                .foregroundColor(ViorcaTheme.dim)
            Text(value)
                .font(.title3.bold())
                .foregroundColor(ViorcaTheme.gold)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(ViorcaTheme.card)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(ViorcaTheme.border, lineWidth: 1))
        .cornerRadius(12)
    }

    private func quickButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundColor(ViorcaTheme.gold)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(ViorcaTheme.cream)
                    .lineLimit(1)
                Spacer()
            }
            .padding(14)
            .background(ViorcaTheme.card)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(ViorcaTheme.border, lineWidth: 1))
            .cornerRadius(12)
        }
        .buttonStyle(.plain)
    }

    private func songRow(_ song: ScoreItem) -> some View {
        HStack(spacing: 12) {
            Button {
                progress.toggleFavorite(song.title)
            } label: {
                Image(systemName: progress.isFavorite(song.title) ? "heart.fill" : "heart")
                    .font(.title3)
                    .foregroundColor(progress.isFavorite(song.title) ? ViorcaTheme.gold : ViorcaTheme.dim)
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                selectedSong = song
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(song.title)
                        .font(.body.weight(.semibold))
                        .foregroundColor(ViorcaTheme.cream)
                        .multilineTextAlignment(.leading)
                    let best = progress.bestPercent(song.title)
                    Text("\(song.tempo) BPM · \(song.notes.count) nota" + (best >= 0 ? " · En iyi: %\(best)" : ""))
                        .font(.caption)
                        .foregroundColor(ViorcaTheme.dim)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            if progress.isMastered(song.title) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundColor(ViorcaTheme.green)
            }
        }
        .padding(.vertical, 2)
    }
}
