import SwiftUI

/// Bespoke luthier library picker mirroring Android `MainActivity.choose()`.
struct LibraryView: View {
    let songs: [ScoreItem]
    let onSelect: (ScoreItem) -> Void
    let onClose: () -> Void

    @EnvironmentObject private var progress: ProgressStore
    @State private var searchText = ""
    @State private var filter = 0 // 0=Tümü, 1=Favoriler, 2=Dersler, 3=Eserler

    private var filtered: [ScoreItem] {
        songs.filter { s in
            let fOK: Bool
            switch filter {
            case 1: fOK = progress.isFavorite(s.title)
            case 2: fOK = s.isLesson
            case 3: fOK = !s.isLesson
            default: fOK = true
            }
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let sOK = q.isEmpty
                || s.title.localizedCaseInsensitiveContains(q)
                || s.group.localizedCaseInsensitiveContains(q)
            return fOK && sOK
        }
    }

    private var grouped: [(group: String, items: [ScoreItem])] {
        var map: [String: [ScoreItem]] = [:]
        var order: [String] = []
        for s in filtered {
            let k = s.group.isEmpty ? "Diğer Eserler" : s.group
            if map[k] == nil { order.append(k); map[k] = [] }
            map[k]?.append(s)
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    var body: some View {
        ZStack {
            ViorcaTheme.bg.ignoresSafeArea()

            VStack(spacing: 12) {
                // Top bar
                HStack(spacing: 10) {
                    LuthierButton(title: "Geri", systemImage: "chevron.left", style: .chip, fontSize: 12.5, height: 36, action: onClose)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Dersler & Eserler")
                            .font(.system(size: 20, weight: .bold, design: .serif))
                            .foregroundColor(ViorcaTheme.ivory)
                        Text("\(filtered.count) / \(songs.count) içerik")
                            .font(.system(size: 11.5))
                            .foregroundColor(ViorcaTheme.muted)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                // Search bar
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(ViorcaTheme.brass)
                    TextField("Eser, türkü veya ders ara...", text: $searchText)
                        .foregroundColor(ViorcaTheme.ivory)
                        .tint(ViorcaTheme.gold)
                    if !searchText.isEmpty {
                        Button { searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(ViorcaTheme.muted)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(ViorcaTheme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ViorcaTheme.border, lineWidth: 1))
                .padding(.horizontal, 16)

                // Chip filters
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        LuthierButton(title: "Tümü", style: .chip, active: filter == 0, fontSize: 12, height: 34) { filter = 0 }
                        LuthierButton(title: "Favoriler (\(progress.favoriteCount(in: songs)))", style: .chip, active: filter == 1, fontSize: 12, height: 34) { filter = 1 }
                        LuthierButton(title: "Dersler", style: .chip, active: filter == 2, fontSize: 12, height: 34) { filter = 2 }
                        LuthierButton(title: "Eserler", style: .chip, active: filter == 3, fontSize: 12, height: 34) { filter = 3 }
                    }
                    .padding(.horizontal, 16)
                }

                // Grouped list
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(grouped, id: \.group) { section in
                            HStack(spacing: 10) {
                                Text(section.group.uppercased(with: Locale(identifier: "tr_TR")))
                                    .font(.system(size: 10.5, weight: .bold))
                                    .tracking(1.0)
                                    .foregroundColor(ViorcaTheme.brass)
                                LinearGradient(colors: [ViorcaTheme.brass.opacity(0.45), .clear], startPoint: .leading, endPoint: .trailing)
                                    .frame(height: 1)
                            }
                            .padding(.top, 6)

                            ForEach(section.items) { song in
                                songCard(song)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
    }

    private func songCard(_ song: ScoreItem) -> some View {
        LuthierCard(featured: false, padding: 8) {
            HStack(spacing: 6) {
                Button {
                    progress.toggleFavorite(song.title)
                } label: {
                    Image(systemName: progress.isFavorite(song.title) ? "heart.fill" : "heart")
                        .font(.system(size: 22))
                        .foregroundColor(progress.isFavorite(song.title) ? ViorcaTheme.gold : ViorcaTheme.muted)
                        .frame(width: 48, height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    onSelect(song)
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(song.title)
                            .font(.system(size: 15.5, weight: .semibold, design: .serif))
                            .foregroundColor(ViorcaTheme.ivory)
                            .lineLimit(1)
                        let best = progress.bestPercent(song.title)
                        Text("\(song.tempo) BPM  ·  \(song.notes.count) nota" + (best >= 0 ? "  ·  En iyi: %\(best)" : ""))
                            .font(.system(size: 11.5))
                            .foregroundColor(ViorcaTheme.dim)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if progress.isMastered(song.title) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundColor(ViorcaTheme.green)
                        .padding(.trailing, 4)
                }
                GoldChevron(color: ViorcaTheme.brass)
                    .padding(.trailing, 6)
            }
        }
    }
}
