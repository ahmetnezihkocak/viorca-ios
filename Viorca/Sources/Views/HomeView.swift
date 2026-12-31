import AVFoundation
import SwiftUI

/// Exact SwiftUI port of Android `HomeView.java` (no TabView, full-bleed 3D studio background, luthier plaques).
struct HomeView: View {
    let songs: [ScoreItem]
    let currentSong: ScoreItem?
    let lastModeRaw: Int
    let onOpenGuide: () -> Void
    let onContinue: () -> Void
    let onOpenLibrary: () -> Void
    let onOpenTuner: () -> Void
    let onOpenAbout: () -> Void

    @EnvironmentObject private var progress: ProgressStore
    @EnvironmentObject private var trackStore: TrackStore

    var body: some View {
        GeometryReader { geo in
            let isWide = geo.size.width >= 560
            let hPad: CGFloat = isWide ? 28 : 18
            let maxW: CGFloat = isWide ? min(740, geo.size.width - hPad * 2) : geo.size.width - hPad * 2

            ZStack {
                ViorcaTheme.bg.ignoresSafeArea()

                // Layer 1: Full-bleed 3D violin studio background
                if let bg = BundleAssets.image("bg_home", ext: "jpg") {
                    Image(uiImage: bg)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .ignoresSafeArea()
                }

                // Layer 2: Soft warm TL->BR scrim matching HomeView.java
                LinearGradient(
                    colors: [
                        Color(hex: 0x16100C, alpha: 0.74),
                        Color(hex: 0x16100C, alpha: 0.42),
                        Color(hex: 0x16100C, alpha: 0.14)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                // Layer 3: Centered bespoke luthier plaques
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        headerBar
                        guideFeatureCard(wide: isWide)
                        continueCard
                        statsStrip
                        sectionDivider
                        primaryCards(wide: isWide)
                        footerSection
                    }
                    .frame(width: max(280, maxW))
                    .padding(.vertical, 20)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var headerBar: some View {
        HStack(spacing: 12) {
            if let emblem = BundleAssets.image("viorca_emblem", ext: "png") {
                Image(uiImage: emblem)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(ViorcaTheme.brass.opacity(0.65), lineWidth: 1.0)
                    )
                    .shadow(color: .black.opacity(0.5), radius: 5, x: 0, y: 2)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("Viorca")
                    .font(.system(size: 27, weight: .bold, design: .serif))
                    .foregroundColor(ViorcaTheme.ivory)
                    .shadow(color: .black.opacity(0.7), radius: 4, x: 0, y: 1)
                Text("Türkçe keman çalışma stüdyosu  ·  v1.3.0")
                    .font(.system(size: 12.5))
                    .foregroundColor(ViorcaTheme.dim)
                    .shadow(color: .black.opacity(0.65), radius: 3, x: 0, y: 1)
            }

            Spacer()

            LuthierButton(
                title: "\(songs.count) içerik",
                style: .chip,
                fontSize: 11.5,
                height: 34,
                action: onOpenLibrary
            )
        }
        .padding(.bottom, 2)
    }

    private func guideFeatureCard(wide: Bool) -> some View {
        Button(action: onOpenGuide) {
            LuthierCard(featured: true, padding: wide ? 14 : 12) {
                HStack(spacing: wide ? 14 : 12) {
                    ZStack {
                        if let img = BundleAssets.image("guide_posture", ext: "jpg") {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(width: wide ? 120 : 90, height: wide ? 74 : 58)
                                .clipped()
                        }
                        LoopVideoThumbView(videoName: "guide_posture_loop")
                            .frame(width: wide ? 120 : 90, height: wide ? 74 : 58)
                            .clipped()
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(ViorcaTheme.brass.opacity(0.72), lineWidth: 1.2)
                            .frame(width: wide ? 120 : 90, height: wide ? 74 : 58)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        Text("KEMAN REHBERİ")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(1.1)
                            .foregroundColor(ViorcaTheme.gold)
                        Text("Duruş, Yay & Çalışma Planı")
                            .font(.system(size: wide ? 17 : 15, weight: .bold, design: .serif))
                            .foregroundColor(ViorcaTheme.ivory)
                            .lineLimit(1)
                        Text("Duruş · yay kılavuzu · nota okuma · 6 haftalık plan")
                            .font(.system(size: wide ? 11.8 : 11))
                            .foregroundColor(ViorcaTheme.dim)
                            .lineLimit(2)
                    }

                    Spacer(minLength: 4)
                    GoldChevron(color: ViorcaTheme.gold)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var continueCard: some View {
        let isTuner = (lastModeRaw == 5)
        let modeName: String = {
            switch lastModeRaw {
            case 1: return "AKIŞ"
            case 2: return "DİNLE"
            case 3: return "NOTA"
            case 4: return "OKU"
            case 5: return "AKORT"
            default: return "ALIŞTIRMA"
            }
        }()
        let kickerText = isTuner ? "SON BÖLÜM  ·  AKORT" : "SEÇİLİ PARÇA  ·  \(modeName)"
        let titleText = isTuner ? "Boş tel akordu" : (currentSong?.title ?? "La teli · 0–4 parmak")
        let audioBadge = (!isTuner && currentSong != nil && trackStore.hasRealViolin(currentSong!)) ? "  ·  ★ Gerçek keman" : ""
        let progText: String = {
            let todayMin = progress.todayMinutes
            let streak = progress.streakDays
            if todayMin > 0 || streak > 0 {
                return "Bugün \(todayMin) dk" + (streak > 0 ? " · \(streak) gün seri" : "")
            }
            return ""
        }()
        let baseMeta = isTuner
            ? "SOL · RE · LA · Mİ  ·  Canlı ibre"
            : "\(currentSong?.group.isEmpty == false ? currentSong!.group : "Keman dersi")  ·  \(currentSong?.tempo ?? 60) BPM\(audioBadge)"
        let subText = progText.isEmpty ? baseMeta : "\(baseMeta)  ·  \(progText)"

        return Button(action: onContinue) {
            LuthierCard(featured: true, padding: 14) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(kickerText)
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.0)
                            .foregroundColor(ViorcaTheme.gold)
                        Text(titleText)
                            .font(.system(size: 17, weight: .bold, design: .serif))
                            .foregroundColor(ViorcaTheme.ivory)
                            .lineLimit(1)
                        Text(subText)
                            .font(.system(size: 12))
                            .foregroundColor(ViorcaTheme.dim)
                            .lineLimit(1)
                    }
                    Spacer()
                    LuthierButton(
                        title: "Devam",
                        style: .brass,
                        fontSize: 13.5,
                        height: 40,
                        action: onContinue
                    )
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var statsStrip: some View {
        LuthierCard(featured: false, padding: 10) {
            HStack(spacing: 0) {
                statCell(label: "BUGÜN", value: "\(progress.todayMinutes) dk", highlight: false)
                brassDivider
                statCell(label: "SERİ", value: "\(progress.streakDays) gün", highlight: progress.streakDays > 0)
                brassDivider
                statCell(label: "TOPLAM", value: "\(progress.totalMinutes) dk", highlight: false)
                brassDivider
                statCell(label: "USTALIK", value: "\(progress.masteredCount(in: songs))/\(songs.count)", highlight: false)
                brassDivider
                statCell(label: "FAVORİ", value: "\(progress.favoriteCount(in: songs))", highlight: false)
            }
        }
    }

    private func statCell(label: String, value: String, highlight: Bool) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.system(size: 9, weight: .bold))
                .tracking(0.7)
                .foregroundColor(ViorcaTheme.muted)
            Text(value)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(highlight ? ViorcaTheme.gold : ViorcaTheme.ivory)
        }
        .frame(maxWidth: .infinity)
    }

    private var brassDivider: some View {
        Rectangle()
            .fill(ViorcaTheme.brass.opacity(0.28))
            .frame(width: 1, height: 24)
    }

    private var sectionDivider: some View {
        HStack(spacing: 12) {
            Text("NE ÇALIŞMAK İSTERSİN?")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.4)
                .foregroundColor(ViorcaTheme.brass)
                .shadow(color: .black.opacity(0.7), radius: 3, x: 0, y: 1)
            LinearGradient(
                colors: [ViorcaTheme.brass.opacity(0.55), .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 1)
        }
        .padding(.top, 2)
    }

    private func primaryCards(wide: Bool) -> some View {
        let libCard = modeCard(
            title: "Dersler & Eserler",
            subtitle: "\(songs.count) içerik · Nakarat, ders ve besteler",
            iconName: "icon_library",
            accent: Color(hex: 0xE8B468),
            wide: wide,
            action: onOpenLibrary
        )
        let tunerCard = modeCard(
            title: "Akort",
            subtitle: "4 boş tel, canlı ibre ve referans Hz",
            iconName: "icon_tuner",
            accent: Color(hex: 0xF07373),
            wide: wide,
            action: onOpenTuner
        )

        return Group {
            if wide {
                HStack(spacing: 12) {
                    libCard
                    tunerCard
                }
            } else {
                VStack(spacing: 10) {
                    libCard
                    tunerCard
                }
            }
        }
    }

    private func modeCard(title: String, subtitle: String, iconName: String, accent: Color, wide: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            LuthierCard(featured: false, padding: wide ? 13 : 15) {
                HStack(spacing: wide ? 11 : 14) {
                    LuthierIconBadge(imageName: iconName, accent: accent, size: wide ? 58 : 54)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(.system(size: wide ? 15.5 : 17.5, weight: .bold, design: .serif))
                            .foregroundColor(ViorcaTheme.ivory)
                            .lineLimit(1)
                        Text(subtitle)
                            .font(.system(size: wide ? 11.5 : 12.5))
                            .foregroundColor(ViorcaTheme.dim)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 4)
                    GoldChevron(color: accent)
                }
                .frame(minHeight: wide ? 76 : 60)
            }
        }
        .buttonStyle(.plain)
    }

    private var footerSection: some View {
        VStack(spacing: 6) {
            Text("SOL  ·  RE  ·  LA  ·  Mİ    ·    Sesler cihazda işlenir")
                .font(.system(size: 11.5))
                .foregroundColor(ViorcaTheme.muted)
                .shadow(color: .black.opacity(0.85), radius: 4, x: 0, y: 1)
                .padding(.top, 4)

            Button(action: onOpenAbout) {
                Text("Hakkında  ·  Gizlilik  ·  Lisanslar")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(ViorcaTheme.brass)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .shadow(color: .black.opacity(0.85), radius: 4, x: 0, y: 1)
            }
            .buttonStyle(.plain)
        }
    }
}

/// Hardware-accelerated muted looping MP4 thumbnail matching Android `HomeView.LoopVideoThumb`.
private struct LoopVideoThumbView: UIViewRepresentable {
    let videoName: String

    func makeUIView(context: Context) -> PlayerContainerView {
        let view = PlayerContainerView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        view.alpha = 0

        let candidates: [URL?] = [
            Bundle.main.url(forResource: videoName, withExtension: "mp4", subdirectory: "media"),
            Bundle.main.url(forResource: videoName, withExtension: "mp4", subdirectory: "Resources/media"),
            Bundle.main.url(forResource: videoName, withExtension: "mp4")
        ]
        if let url = candidates.compactMap({ $0 }).first {
            let item = AVPlayerItem(url: url)
            let queue = AVQueuePlayer(playerItem: item)
            queue.isMuted = true
            queue.actionAtItemEnd = .none
            let looper = AVPlayerLooper(player: queue, templateItem: item)
            view.playerLayer.player = queue
            view.playerLayer.videoGravity = .resizeAspectFill
            context.coordinator.player = queue
            context.coordinator.looper = looper
            queue.play()
            UIView.animate(withDuration: 0.25, delay: 0.12) {
                view.alpha = 1
            }
        }
        return view
    }

    func updateUIView(_ uiView: PlayerContainerView, context: Context) {
        uiView.playerLayer.frame = uiView.bounds
        context.coordinator.player?.play()
    }

    static func dismantleUIView(_ uiView: PlayerContainerView, coordinator: Coordinator) {
        coordinator.player?.pause()
        coordinator.looper?.disableLooping()
        coordinator.looper = nil
        coordinator.player = nil
        uiView.playerLayer.player = nil
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var player: AVQueuePlayer?
        var looper: AVPlayerLooper?
    }

    final class PlayerContainerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
