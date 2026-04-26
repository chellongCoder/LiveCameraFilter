import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @StateObject private var viewModel = OnboardingViewModel()

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            VStack(spacing: AppSpacing.lg) {
                TabView(selection: $viewModel.currentIndex) {
                    ForEach(Array(viewModel.steps.enumerated()), id: \.element.id) { index, step in
                        VStack(spacing: AppSpacing.lg) {
                            Image(step.imageName)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 420)

                            VStack(spacing: AppSpacing.sm) {
                                Text(step.title)
                                    .font(AppFonts.title)
                                    .foregroundStyle(AppColors.textPrimary)
                                    .multilineTextAlignment(.center)

                                Text(step.subtitle)
                                    .font(AppFonts.body)
                                    .foregroundStyle(AppColors.textSecondary)
                                    .multilineTextAlignment(.center)
                            }

                            NativeAdSlotView(style: .medium)
                        }
                        .padding(AppSpacing.lg)
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: AppSpacing.sm) {
                    ForEach(viewModel.steps.indices, id: \.self) { index in
                        Circle()
                            .fill(index == viewModel.currentIndex ? AppColors.primary : AppColors.textSecondary.opacity(0.35))
                            .frame(width: 8, height: 8)
                    }
                }

                Button {
                    if viewModel.advance() {
                        coordinator.go(.paywall)
                    }
                } label: {
                    Text(viewModel.isLastStep ? "Get Started" : "Next")
                        .font(AppFonts.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(AppColors.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .padding(.horizontal, AppSpacing.lg)
                .padding(.bottom, AppSpacing.lg)
            }
        }
    }
}

#Preview {
    OnboardingView()
        .environmentObject(AppCoordinator())
}
