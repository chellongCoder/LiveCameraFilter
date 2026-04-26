import AVFoundation
import SwiftUI

struct CameraView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @StateObject private var viewModel = CameraViewModel()

    var body: some View {
        ZStack {
            // Full-screen camera preview
            Color.black.ignoresSafeArea()
            CameraPreviewView(session: viewModel.session.session)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // ── Top bar ──────────────────────────────────
                CameraTopBar(
                    isRecording: viewModel.isRecording,
                    timeRemaining: viewModel.timeRemaining,
                    onFlip: { viewModel.flipCamera() }
                )

                Spacer()

                // ── Bottom controls ───────────────────────────
                CameraBottomControls(
                    selectedDuration: $viewModel.selectedDuration,
                    isRecording: viewModel.isRecording,
                    onRecord: { viewModel.toggleRecording() }
                )
                .padding(.bottom, AppSpacing.xl)
            }
        }
        // Navigate to Result when video is ready
        .onChange(of: viewModel.recordedVideoURL) { url in
            guard let url else { return }
            coordinator.go(.result(url))
        }
        // Sync timer label when user changes duration before recording
        .onChange(of: viewModel.selectedDuration) { _ in
            viewModel.updateTimerForDuration()
        }
        .task { await viewModel.setup() }
        .onDisappear { viewModel.stopSession() }
        .alert("Camera Access Required", isPresented: $viewModel.permissionDenied) {
            Button("Open Settings") {
                guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                UIApplication.shared.open(url)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Please enable Camera access in Settings to record videos.")
        }
    }
}

// MARK: - Top bar

private struct CameraTopBar: View {
    let isRecording: Bool
    let timeRemaining: Int
    let onFlip: () -> Void

    var body: some View {
        HStack(alignment: .center) {
            // Recording indicator + countdown
            if isRecording {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 8, height: 8)
                    Text(timeString(from: timeRemaining))
                        .font(.system(size: 16, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.black.opacity(0.4), in: Capsule())
            }

            Spacer()

            // Flip camera button
            Button(action: onFlip) {
                Image(systemName: "arrow.triangle.2.circlepath.camera")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.35), in: Circle())
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.top, AppSpacing.sm)
    }

    private func timeString(from seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return m > 0 ? String(format: "%d:%02d", m, s) : "\(s)s"
    }
}

// MARK: - Bottom controls

private struct CameraBottomControls: View {
    @Binding var selectedDuration: RecordingDuration
    let isRecording: Bool
    let onRecord: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.lg) {
            // Duration picker
            DurationPicker(selected: $selectedDuration, disabled: isRecording)

            // Record button
            RecordButton(isRecording: isRecording, action: onRecord)
        }
    }
}

// MARK: - Duration picker

private struct DurationPicker: View {
    @Binding var selected: RecordingDuration
    let disabled: Bool

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            ForEach(RecordingDuration.allCases) { duration in
                Button {
                    selected = duration
                } label: {
                    Text(duration.title)
                        .font(.system(size: 14, weight: selected == duration ? .bold : .regular))
                        .foregroundStyle(selected == duration ? .black : .white)
                        .frame(minWidth: 48, minHeight: 34)
                        .background(
                            selected == duration
                                ? Color.white
                                : Color.white.opacity(0.2),
                            in: Capsule()
                        )
                }
                .disabled(disabled)
            }
        }
    }
}

// MARK: - Record button

private struct RecordButton: View {
    let isRecording: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                // Outer white ring
                Circle()
                    .stroke(.white, lineWidth: 4)
                    .frame(width: 80, height: 80)

                // Inner: red circle (idle) or red rounded rect (recording)
                if isRecording {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.red)
                        .frame(width: 32, height: 32)
                        .transition(.scale.combined(with: .opacity))
                } else {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 64, height: 64)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isRecording)
        }
    }
}

#Preview {
    CameraView()
        .environmentObject(AppCoordinator())
}
