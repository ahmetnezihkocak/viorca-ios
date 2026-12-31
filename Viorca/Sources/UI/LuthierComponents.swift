import SwiftUI
import UIKit

/// Exact Android palette & typography tokens from HomeView.java, LuthierButton.java & PracticeView.java.
enum ViorcaTheme {
    // Dark studio wood & antique brass
    static let bg = Color(hex: 0x16100C)
    static let panel = Color(hex: 0x231A14)
    static let ebonyTop = Color(hex: 0x2E2118)
    static let ebonyMid = Color(hex: 0x201610)
    static let ebonyBot = Color(hex: 0x160F0B)
    static let gold = Color(hex: 0xF4A825)
    static let brass = Color(hex: 0xD8A556)
    static let brassHi = Color(hex: 0xFDE6A2)
    static let brassMid = Color(hex: 0xEDB444)
    static let brassLo = Color(hex: 0xC98620)
    static let ivory = Color(hex: 0xF9F2E4)
    static let dim = Color(hex: 0xD4C4AE)
    static let muted = Color(hex: 0xB59F85)
    static let inkDark = Color(hex: 0x180D05)
    static let cardBorder = Color(hex: 0xD8A556).opacity(0.45)
    static let border = Color(hex: 0xD8A556).opacity(0.32)
    static let card = Color(hex: 0x221811).opacity(0.92)
    static let cream = ivory

    // Parchment sheet card (PracticeView.java)
    static let lightTop = Color(hex: 0xFCF8EE)
    static let lightBot = Color(hex: 0xF2E6D0)
    static let parchmentBorder = Color(hex: 0xD9C5A7)
    static let ink = Color(hex: 0x241710)
    static let inkSoft = Color(hex: 0x634D3E)
    static let amberZone = Color(hex: 0xFFE08A)

    // Feedback & string colors (exact PracticeView.java hex)
    static let green = Color(hex: 0x22C55E)
    static let greenDeep = Color(hex: 0x15803D)
    static let red = Color(hex: 0xEF4444)
    static let redDeep = Color(hex: 0xDC2626)
    static let colSol = Color(hex: 0xD62828)
    static let colRe = Color(hex: 0x0057D9)
    static let colLa = Color(hex: 0x008236)
    static let colMi = Color(hex: 0x8A1CC7)

    static let blue = colRe
    static let purple = colMi

    static func stringColor(for name: String) -> Color {
        switch name.uppercased() {
        case "SOL": return colSol
        case "RE": return colRe
        case "LA": return colLa
        case "Mİ", "MI": return colMi
        default: return gold
        }
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

/// Hand-crafted luthier plaque card mirroring Android `HomeView.LuthierCard`.
struct LuthierCard<Content: View>: View {
    var featured: Bool = false
    var padding: CGFloat = 14
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(
                LinearGradient(
                    colors: featured
                        ? [Color(hex: 0x352417, alpha: 0.90), Color(hex: 0x20150E, alpha: 0.92)]
                        : [Color(hex: 0x271B13, alpha: 0.86), Color(hex: 0x1A110C, alpha: 0.89)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(
                        featured ? ViorcaTheme.brass.opacity(0.68) : ViorcaTheme.brass.opacity(0.36),
                        lineWidth: featured ? 1.3 : 1.0
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12.5, style: .continuous)
                    .inset(by: 3)
                    .stroke(ViorcaTheme.brassHi.opacity(featured ? 0.16 : 0.08), lineWidth: 0.7)
            )
            .shadow(color: .black.opacity(0.38), radius: 8, x: 0, y: 4)
    }
}

/// Hand-crafted ebony/brass button mirroring Android `LuthierButton.java`.
struct LuthierButton: View {
    enum Style { case ebony, brass, chip, icon }

    let title: String
    var systemImage: String? = nil
    var style: Style = .ebony
    var active: Bool = false
    var fontSize: CGFloat = 13.5
    var height: CGFloat = 40
    let action: () -> Void

    private var isBrass: Bool { style == .brass || active }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: fontSize, weight: .semibold))
                }
                if !title.isEmpty {
                    Text(title)
                        .font(isBrass
                              ? .system(size: fontSize, weight: .bold, design: .serif)
                              : .system(size: fontSize, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .foregroundColor(isBrass ? ViorcaTheme.inkDark : ViorcaTheme.ivory)
            .padding(.horizontal, style == .icon ? 8 : (style == .chip ? 11 : 14))
            .frame(height: height)
            .background(buttonBackground)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        isBrass ? ViorcaTheme.brassHi.opacity(0.85) : ViorcaTheme.brass.opacity(0.55),
                        lineWidth: 1.0
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: max(4, cornerRadius - 2.5), style: .continuous)
                    .inset(by: 2.5)
                    .stroke(isBrass ? ViorcaTheme.inkDark.opacity(0.18) : ViorcaTheme.brassHi.opacity(0.12), lineWidth: 0.6)
            )
            .shadow(color: .black.opacity(0.32), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(LuthierPressStyle())
    }

    private var cornerRadius: CGFloat {
        switch style {
        case .chip: return height * 0.46
        case .icon: return 11
        default: return 11
        }
    }

    private var buttonBackground: LinearGradient {
        if isBrass {
            return LinearGradient(
                colors: [ViorcaTheme.brassHi, ViorcaTheme.brassMid, ViorcaTheme.brassLo],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            return LinearGradient(
                colors: [ViorcaTheme.ebonyTop, ViorcaTheme.ebonyMid, ViorcaTheme.ebonyBot],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

private struct LuthierPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.965 : 1.0)
            .animation(.easeOut(duration: 0.09), value: configuration.isPressed)
    }
}

/// Framed 3D icon badge mirroring `HomeView.LuthierIcon`.
struct LuthierIconBadge: View {
    let imageName: String
    let accent: Color
    var size: CGFloat = 56

    var body: some View {
        ZStack {
            if let img = BundleAssets.image(imageName, ext: "jpg") {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(ViorcaTheme.panel)
                    .frame(width: size, height: size)
            }
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(accent.opacity(0.75), lineWidth: 1.3)
                .frame(width: size, height: size)
        }
        .shadow(color: accent.opacity(0.22), radius: 5, x: 0, y: 2)
    }
}

struct GoldChevron: View {
    var color: Color = ViorcaTheme.gold
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(color.opacity(0.9))
    }
}
