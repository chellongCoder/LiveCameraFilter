import SwiftUI

struct SplashView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @StateObject private var viewModel = SplashViewModel()
    @StateObject private var interstitialAdManager = InterstitialAdManager()

    var body: some View {
        ZStack {
            AppColors.splashPink.ignoresSafeArea()

            SplashWatermarkLayer()
                .ignoresSafeArea()

            SplashHeroLayer(
                userImage: viewModel.heroUserImage,
                accessories: viewModel.accessories
            )

            SplashLoadingLayer(
                loadingDuration: viewModel.loadingDuration
            )
        }
        .task {
            await interstitialAdManager.loadIfNeeded()
        }
        .task {
            guard let nextRoute = await viewModel.start() else { return }
            await interstitialAdManager.presentIfAvailable()
            coordinator.go(nextRoute)
        }
    }
}

private struct SplashWatermarkLayer: View {
    private let rows = 16
    private let columns = 4

    private var watermarkGradient: LinearGradient {
        LinearGradient(
            colors: [
                AppColors.splashPinkDeep.opacity(0.85),
                AppColors.splashPinkDeep.opacity(0.55)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var body: some View {
        VStack(spacing: 18) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: 14) {
                    ForEach(0..<columns, id: \.self) { _ in
                        Text("RANDOM")
                            .font(.system(size: 44, weight: .heavy, design: .rounded).italic())
                            .foregroundStyle(watermarkGradient)
                            .fixedSize()
                    }
                }
                .offset(x: row.isMultiple(of: 2) ? -60 : 28)
            }
        }
        .rotationEffect(.degrees(-12))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .allowsHitTesting(false)
    }
}

private struct SplashHeroLayer: View {
    let userImage: String
    let accessories: [SplashSticker]

    private let heroSize = CGSize(width: 220, height: 280)

    var body: some View {
        ZStack {
            ForEach(accessories) { sticker in
                Image(sticker.imageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: sticker.size, height: sticker.size)
                    .rotationEffect(sticker.rotation)
                    .shadow(color: AppColors.splashAccent.opacity(0.35), radius: 10, x: 0, y: 6)
                    .offset(sticker.offset)
            }

            heroCard

            randomBadge
                .offset(x: 90, y: -130)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    private var heroCard: some View {
        Image(userImage)
            .resizable()
            .scaledToFill()
            .frame(width: heroSize.width, height: heroSize.height)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(AppColors.splashHeroBorder, lineWidth: 6)
            }
            .rotationEffect(.degrees(-3))
            .shadow(color: AppColors.splashAccent.opacity(0.4), radius: 16, x: 0, y: 10)
    }

    private var randomBadge: some View {
        Text("Random")
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundStyle(AppColors.splashHeroBorder)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(
                Capsule().fill(Color.white)
            )
            .overlay {
                Capsule().stroke(AppColors.splashHeroBorder, lineWidth: 2)
            }
            .rotationEffect(.degrees(-12))
            .shadow(color: AppColors.splashAccent.opacity(0.3), radius: 6, x: 0, y: 4)
    }
}

private struct SplashLoadingLayer: View {
    let loadingDuration: TimeInterval

    private let progressStepCount = 10

    @State private var progress: Double = 0

    var body: some View {
        if #available(iOS 17.0, *) {
            VStack(spacing: AppSpacing.md) {
                Image("random")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 206, height: 64)
                    .accessibilityLabel("Random Filter")
                
                Text("Loading...")
                    .font(AppFonts.caption)
                    .foregroundStyle(AppColors.splashAccent)
                
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .tint(AppColors.splashAccent)
                    .frame(width: 200)
            }
            .padding(.bottom, 200)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .task(id: loadingDuration) {
                await runProgress()
            }
        } else {
            // Fallback on earlier versions
        }
    }

    @MainActor
    private func runProgress() async {
        progress = 0

        guard loadingDuration > 0 else {
            progress = 1
            return
        }

        let stepDuration = loadingDuration / Double(progressStepCount)

        for step in 1...progressStepCount {
            do {
                try await Task.sleep(for: .seconds(stepDuration))
            } catch {
                return
            }

            progress = Double(step) / Double(progressStepCount)
        }
    }
}

#Preview {
    SplashView()
        .environmentObject(AppCoordinator())
}
