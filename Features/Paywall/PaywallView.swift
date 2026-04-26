import SwiftUI

struct PaywallView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @StateObject private var viewModel = PaywallViewModel()

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                AppColors.paywallBg.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        PaywallHeroSection()

                        VStack(spacing: AppSpacing.lg) {
                            PaywallTitleSection()

                            PaywallPlansSection(
                                plans: viewModel.plans,
                                selected: viewModel.selectedPlan,
                                onSelect: viewModel.select
                            )

                            PaywallBenefitsTable()

                            PaywallCTASection {
                                viewModel.continueAsPremium()
                                coordinator.go(.camera)
                            }

                            PaywallFooter()
                        }
                        .padding(.horizontal, AppSpacing.lg)
                        .padding(.bottom, AppSpacing.xl)
                    }
                }
                .ignoresSafeArea(edges: .top)

                if viewModel.canClose {
                    Button {
                        coordinator.go(.camera)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Color.primary)
                            .frame(width: 34, height: 34)
                            .background(.white.opacity(0.9))
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.15), radius: 4, x: 0, y: 2)
                    }
                    // Đặt close button ngay dưới status bar / Dynamic Island
                    .padding(.leading, AppSpacing.lg)
                    .padding(.top, geo.safeAreaInsets.top + AppSpacing.sm)
                    .transition(.opacity.combined(with: .scale))
                    .animation(.spring(response: 0.4), value: viewModel.canClose)
                    .ignoresSafeArea(edges: .all)
                }
            }
        }
        .ignoresSafeArea(edges: .top)
        .task { await viewModel.revealCloseButton() }
    }
}

// MARK: - Hero
private struct PaywallHeroSection: View {
    var body: some View {
        Image("image")
            .resizable()
            .renderingMode(.original)
            .scaledToFill()
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Title
private struct PaywallTitleSection: View {
    var body: some View {
        Text("Random Filter Premium")
            .font(.system(size: 24, weight: .bold, design: .rounded))
            .foregroundStyle(.black)
            .multilineTextAlignment(.center)
            .padding(.top, AppSpacing.md)
    }
}

// MARK: - Plans
private struct PaywallPlansSection: View {
    let plans: [SubscriptionPlan]
    let selected: SubscriptionPlan
    let onSelect: (SubscriptionPlan) -> Void

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            ForEach(plans) { plan in
                PlanCard(
                    plan: plan,
                    isSelected: plan == selected,
                    onTap: { onSelect(plan) }
                )
            }
        }
    }
}

private struct PlanCard: View {
    let plan: SubscriptionPlan
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            ZStack(alignment: .top) {
                VStack(spacing: 4) {
                    // Spacer for badge area
                    Color.clear.frame(height: plan.isBestOffer ? 28 : 0)

                    Text(plan.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isSelected ? AppColors.splashHeroBorder : .gray)

                    Text(plan.price)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(isSelected ? AppColors.splashHeroBorder : .black)

                    if let sub = plan.subPrice {
                        Text(sub)
                            .font(.system(size: 10, weight: .regular))
                            .foregroundStyle(.gray)
                    } else {
                        Spacer().frame(height: 14)
                    }
                }
                .padding(.vertical, AppSpacing.md)
                .padding(.horizontal, AppSpacing.sm)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.white)
                        .shadow(
                            color: isSelected
                                ? AppColors.splashHeroBorder.opacity(0.35)
                                : Color.black.opacity(0.06),
                            radius: isSelected ? 10 : 4,
                            x: 0, y: 3
                        )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(
                            isSelected ? AppColors.splashHeroBorder : AppColors.paywallCardBorder,
                            lineWidth: isSelected ? 2 : 1
                        )
                }

                // Best Offer badge
                if plan.isBestOffer {
                    HStack(spacing: 4) {
                        Image("tick")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 14, height: 14)
                        Text("Best Offer")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [AppColors.paywallCTAStart, AppColors.paywallCTAEnd],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
                    .offset(y: -14)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Benefits table
private struct PaywallBenefitsTable: View {
    private let rows: [(label: String, freeSupport: Bool)] = [
        ("Remove ads",                false),
        ("Record with random filters", true),
        ("Unlock all trending filters", false),
        ("Record without use limit",   false),
        ("Unlock all features",        false)
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Spacer()
                Text("Free")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.gray)
                    .frame(width: 60, alignment: .center)

                Text("Premium")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(
                            LinearGradient(
                                colors: [AppColors.paywallCTAStart, AppColors.paywallCTAEnd],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    )
                    .frame(width: 80, alignment: .center)
            }
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.sm)

            Divider().padding(.horizontal, AppSpacing.md)

            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(spacing: 0) {
                    Text(row.label)
                        .font(.system(size: 13))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    // Free column
                    Group {
                        if row.freeSupport {
                            Image("support")
                                .resizable()
                                .scaledToFit()
                        } else {
                            Image("not_support")
                                .resizable()
                                .scaledToFit()
                        }
                    }
                    .frame(width: 20, height: 20)
                    .frame(width: 60, alignment: .center)

                    // Premium column
                    Image("support")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 20, height: 20)
                        .frame(width: 80, alignment: .center)
                }
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, 12)

                if index < rows.count - 1 {
                    Divider()
                        .padding(.horizontal, AppSpacing.md)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.06), radius: 6, x: 0, y: 3)
        )
    }
}

// MARK: - CTA
private struct PaywallCTASection: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Continue")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(
                    LinearGradient(
                        colors: [AppColors.paywallCTAStart, AppColors.paywallCTAEnd],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .shadow(color: AppColors.paywallCTAStart.opacity(0.45), radius: 10, x: 0, y: 6)
        }
    }
}

// MARK: - Footer
private struct PaywallFooter: View {
    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            FooterLink("Privacy Policy")
            Text("|").foregroundStyle(.gray.opacity(0.5))
            FooterLink("Restore")
            Text("|").foregroundStyle(.gray.opacity(0.5))
            FooterLink("Term of Use")
        }
        .font(.system(size: 11))
        .foregroundStyle(.gray)
    }
}

private struct FooterLink: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View {
        Button(title) { /* mock */ }
            .font(.system(size: 11))
            .foregroundStyle(.gray)
    }
}

#Preview {
    PaywallView()
        .environmentObject(AppCoordinator())
}
