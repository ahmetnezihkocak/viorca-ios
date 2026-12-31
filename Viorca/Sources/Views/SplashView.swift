import SwiftUI

/// Full-bleed luthier splash screen mirroring Android `SplashView.java`.
struct SplashView: View {
    let onFinish: () -> Void
    @State private var opacity: Double = 0
    @State private var scale: CGFloat = 0.94

    var body: some View {
        ZStack {
            ViorcaTheme.bg.ignoresSafeArea()

            if let bg = BundleAssets.image("bg_splash", ext: "jpg") {
                Image(uiImage: bg)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .overlay(
                        LinearGradient(
                            colors: [.black.opacity(0.20), ViorcaTheme.bg.opacity(0.82)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }

            VStack(spacing: 14) {
                if let emblem = BundleAssets.image("viorca_emblem", ext: "png") {
                    Image(uiImage: emblem)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 96, height: 96)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .stroke(ViorcaTheme.brass.opacity(0.7), lineWidth: 1.5)
                        )
                        .shadow(color: .black.opacity(0.6), radius: 14, x: 0, y: 6)
                }

                Text("Viorca")
                    .font(.system(size: 42, weight: .bold, design: .serif))
                    .foregroundColor(ViorcaTheme.ivory)
                    .shadow(color: .black.opacity(0.75), radius: 6, x: 0, y: 2)

                Text("Türkçe Keman Çalışma Stüdyosu")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(ViorcaTheme.brass)
                    .tracking(1.1)
            }
            .opacity(opacity)
            .scaleEffect(scale)
        }
        .contentShape(Rectangle())
        .onTapGesture { onFinish() }
        .onAppear {
            withAnimation(.easeOut(duration: 0.45)) {
                opacity = 1
                scale = 1
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.35) {
                onFinish()
            }
        }
    }
}
