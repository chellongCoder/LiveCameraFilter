import Foundation

struct OnboardingStep: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let imageName: String

    static let all: [OnboardingStep] = [
        OnboardingStep(
            title: "Record with cinematic filters",
            subtitle: "Capture short videos with fast native camera controls.",
            imageName: "Onboarding4"
        ),
        OnboardingStep(
            title: "Try a fresh look every time",
            subtitle: "Random filters keep every clip visually distinct.",
            imageName: "Onboarding5"
        ),
        OnboardingStep(
            title: "Save and share instantly",
            subtitle: "Export finished clips to your photo library.",
            imageName: "Onboarding6"
        )
    ]
}
