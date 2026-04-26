import AVKit
import SwiftUI

struct ResultView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @StateObject private var viewModel: ResultViewModel

    init(videoURL: URL) {
        _viewModel = StateObject(wrappedValue: ResultViewModel(videoURL: videoURL))
    }

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            VStack(spacing: AppSpacing.lg) {
                VideoPlayer(player: viewModel.player)
                    .frame(maxHeight: 520)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                HStack(spacing: AppSpacing.md) {
                    Button {
                        Task { await viewModel.save() }
                    } label: {
                        Label("Save", systemImage: "square.and.arrow.down")
                            .frame(maxWidth: .infinity)
                    }

                    Button {
                        coordinator.go(.camera)
                    } label: {
                        Label("Retry", systemImage: "arrow.counterclockwise")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)

                NativeAdSlotView(style: .expanded)
            }
            .padding(AppSpacing.lg)
        }
        .alert("Save failed", isPresented: $viewModel.showSaveError) {
            Button("OK", role: .cancel) {}
        }
    }
}
