# FilterCamera — Random Filter

> iOS technical exercise for Volio.
> A short-form video camera app with an AR sticker mini-game built entirely on a GPU compositing pipeline.

---

## Table of Contents

1. [Requirements](#requirements)
2. [Build & Run](#build--run)
3. [Architecture](#architecture)
4. [Third-party Libraries](#third-party-libraries)
5. [Features](#features)
6. [What's Done / Not Done](#whats-done--not-done)
7. [Improvements Given More Time](#improvements-given-more-time)

---

## Requirements

| Item | Version |
|---|---|
| Xcode | 15.0 + |
| iOS Deployment Target | **16.0** |
| Swift | 5.9 |
| Device | Physical device required (camera / Metal GPU) |

> **Note:** The app cannot run on Simulator because it requires a real camera for `AVCaptureVideoDataOutput` and a Metal GPU for `MTKView` rendering.

---

## Build & Run

```bash
# 1. Clone the repo
git clone <repo-url>
cd FilterCamera

# 2. Open the workspace (SPM packages resolve automatically)
open FilterCamera.xcworkspace

# 3. Select your physical device as the run destination
# Xcode → Product menu → Destination → <your iPhone>

# 4. Set your development team
# Signing & Capabilities → Team → (your Apple ID)

# 5. Run
Cmd + R
```

No additional steps needed — Google Mobile Ads and UMP are fetched via **Swift Package Manager** automatically when Xcode resolves the workspace.

---

## Architecture

### Pattern: MVVM + Coordinator

```
FilterCameraApp
└── AppCoordinator  (@MainActor ObservableObject, owns AppRoute state)
    ├── SplashView        / SplashViewModel
    ├── OnboardingView    / OnboardingViewModel
    ├── PaywallView       / PaywallViewModel
    ├── CameraView        / CameraViewModel
    └── ResultView        / ResultViewModel
```

**Why MVVM + Coordinator?**

- **MVVM** keeps Views as pure layout (no business logic), making each screen independently testable.
- **Coordinator** (`AppCoordinator`) owns the navigation state as a single `@Published var route: AppRoute` enum. Screens call `coordinator.go(.nextRoute)` — they never import or reference each other directly. This eliminates the tight coupling of `NavigationLink` + state machines scattered across views.
- The pattern fits the exercise scope perfectly: simple enough not to over-engineer, structured enough to scale to multi-tab navigation or deep-links without rewrites.

### Navigation

```swift
enum AppRoute {
    case splash
    case onboarding
    case paywall
    case camera
    case result(URL)
}
```

`AppCoordinator` is injected into the SwiftUI environment at the root. Every child reads it via `@EnvironmentObject` and calls `coordinator.go(_:)` to navigate.

### GPU Video Pipeline

The camera pipeline was designed to support **real-time AR filter compositing** while simultaneously writing a filtered video to disk — without blocking the main thread.

```
AVCaptureSession (sessionQueue)
  └── AVCaptureVideoDataOutput  ─┐
  └── AVCaptureAudioDataOutput  ─┤
                                 │ videoQueue / audioQueue
                                 ▼
                          CameraViewModel (nonisolated delegate)
                                 │
                         FilterEngine.process()
                          ├── CIImage.oriented(.right)     ← rotate landscape→portrait
                          ├── WeddingRingsFilter.compose() ← GPU compositing
                          └── CIImage.cropped(to: frame)   ← clamp extent
                                 │
                    ┌────────────┴────────────┐
                    ▼                         ▼
            MetalPreviewView           VideoRecorder
           (MTKView, live UI)       (AVAssetWriter, file)
```

**Key design decisions:**

| Decision | Reason |
|---|---|
| `AVCaptureVideoDataOutput` instead of `AVCaptureMovieFileOutput` | `MovieFileOutput` writes raw H.264 — it cannot intercept frames for filter compositing. `VideoDataOutput` gives per-frame `CVPixelBuffer` access. |
| `CIContext(mtlDevice:)` for compositing | Keeps the entire composite pipeline on the GPU. Avoids CPU round-trips that would cause frame drops. |
| `MTKView` (`isPaused = true`, manual `draw()`) | Pull-based rendering avoids tearing. `draw()` is called exactly when a new filtered frame is ready, not on a fixed display-link cadence. |
| `AVAssetWriter` with `AVAssetWriterInputPixelBufferAdaptor` | Writes filtered `CIImage` frames to `.mov` — the only approach that supports both filtered preview and filtered recording from the same composited frame. |
| `OSAllocatedUnfairLock` for cross-queue state | Physics state is mutated on `videoQueue` and read by `compose()`. `OSAllocatedUnfairLock` is the lowest-overhead lock available on Apple platforms (< `NSLock`, < `DispatchQueue`). |

### AR Filter — WeddingRingsFilter

```
StickerFilter (protocol)
  └── WeddingRingsFilter
        ├── Physics: gravity / restitution / corridor bounce
        ├── Rendering: CISourceOverCompositing (big rings + small ring + text)
        └── Game over: onGameOver → main queue callback
```

Physics runs entirely in **screen-normalized coordinates** to be resolution-independent:

- `x ∈ [0, 1]` = horizontal position within the corridor between the two large rings
- `y ∈ [0, 1]` = vertical position (0 = top, 1 = bottom)
- Each wall bounce: reflects `vx`, applies an upward `vy` kick proportional to `|vx|`
- Every bounce increments `hitCount` → updates "I have X years to get married!" text

### Design System

Three token files keep the UI consistent:

| File | Purpose |
|---|---|
| `AppColors.swift` | Semantic color aliases (primary, background, text, paywall, splash) |
| `AppFonts.swift` | Named text styles (`title`, `headline`, `body`, `caption`) |
| `AppSpacing.swift` | Named spacing values (`sm`, `md`, `lg`, `xl`) |

### Project Structure

```
FilterCamera/
├── App/
│   ├── AppCoordinator.swift        Navigation state machine
│   └── AppRoute.swift              Enum of all screens
├── Core/
│   ├── Ads/                        AdMob interstitial + native ad wrappers
│   ├── DesignSystem/               AppColors, AppFonts, AppSpacing
│   ├── Permissions/                PermissionManager (camera + mic)
│   └── Storage/                    UserDefaultsService
├── Features/
│   ├── Splash/                     SplashView + ViewModel + Sticker model
│   ├── Onboarding/                 3-step tab-based onboarding
│   ├── Paywall/                    Subscription plan picker + benefits table
│   ├── Camera/
│   │   ├── Filters/
│   │   │   ├── StickerFilter.swift          Protocol
│   │   │   └── WeddingRingsFilter.swift     AR physics mini-game
│   │   ├── CameraSession.swift              AVCaptureSession wrapper
│   │   ├── FilterEngine.swift               GPU compositing orchestrator
│   │   ├── MetalCameraPreviewView.swift     MTKView live preview
│   │   ├── VideoRecorder.swift              AVAssetWriter filtered recording
│   │   ├── CameraViewModel.swift            Orchestrates session + recording
│   │   └── CameraView.swift                SwiftUI camera UI
│   └── Result/                     Video playback + save to Photos
└── Resources/
    ├── Assets.xcassets/            Images, colors, filter assets
    └── Info.plist
```

---

## Third-party Libraries

| Library | Version | Purpose |
|---|---|---|
| **Google Mobile Ads SDK** | 13.2.0 | Interstitial ad shown on splash transition; native ads embedded in Onboarding and Result screens |
| **Google User Messaging Platform (UMP)** | 3.1.0 | GDPR/ATT consent flow required for AdMob to serve personalized ads in EU markets |

Both are integrated via **Swift Package Manager**. No CocoaPods or Carthage.

**Why AdMob specifically?** The exercise brief implied ad monetization. AdMob offers the best iOS fill-rate in Vietnam / Southeast Asia markets and has a first-party SPM package. UMP is mandatory per Google's policy since iOS 14 ATT.

---

## Features

### Splash Screen
- Animated watermark tile background
- Hero card with random user photo + floating sticker accessories
- Progress bar loading animation (2 s)
- Loads interstitial ad in parallel; presents it on transition

### Onboarding
- 3-step swipeable `TabView` with page dots
- Each step: illustration + title + subtitle
- Native ad slot embedded on each page
- "Next / Get Started" CTA advances the flow

### Paywall
- Hero banner image
- 3 subscription plans: Weekly / Monthly / Yearly (best-offer badge on yearly)
- Free vs Premium comparison table with icon indicators
- Gradient CTA button
- Close button appears after a 2-second delay (common paywall UX pattern)
- Footer: Privacy Policy | Restore | Terms of Use links

### Camera + AR Filter
- Full-screen Metal-rendered live preview (portrait, scale-to-fill)
- Flip camera (front ↔ back)
- Duration picker: 15 s / 60 s / 3 min
- Animated record button (circle → rounded square transition)
- REC timer badge while recording
- **WeddingRings mini-game:**
  - Two large gold rings fixed at left/right edges (half off-screen)
  - Small ring pair + diamond falls under gravity from the top
  - Bounces elastically between the two large rings
  - Each bounce = +1 year shown in text: "I have **X** years to get married!"
  - When the small ring falls past the bottom boundary → recording stops automatically
  - 2-second delay → filter resets for next take

### Result Screen
- Full `AVPlayer` video playback
- "Save" button → saves `.mov` to Photos library
- "Retry" button → navigates back to Camera

---

## What's Done / Not Done

### Done ✅

| Feature | Status |
|---|---|
| Splash screen with animated assets | ✅ |
| Onboarding (3 steps, swipeable) | ✅ |
| Paywall with plan picker + comparison table | ✅ |
| Camera permission request | ✅ |
| Live camera preview (Metal GPU, portrait) | ✅ |
| Landscape pixel-buffer rotation fix | ✅ |
| CIImage extent clamp (no overflow) | ✅ |
| MTLCommandQueue stored as property (no leak) | ✅ |
| AR WeddingRings filter (physics + text overlay) | ✅ |
| Filtered video recording (AVAssetWriter) | ✅ |
| Audio track in recorded video | ✅ |
| Auto-stop recording on game over | ✅ |
| Flip camera (front/back) | ✅ |
| Duration picker (15 s / 60 s / 3 min) | ✅ |
| Result screen (playback + save) | ✅ |
| AdMob interstitial (splash) | ✅ |
| Native ad slots (onboarding, result) | ✅ |
| Design system (colors, fonts, spacing) | ✅ |

### Not Done / Mocked ⚠️

| Feature | Notes |
|---|---|
| Real in-app purchase (IAP) | `PaywallViewModel.continueAsPremium()` is a mock; no `StoreKit` integration |
| Paywall footer links | Privacy Policy / Terms / Restore are stub buttons (no URL or StoreKit restore) |
| UMP consent dialog | `GoogleUMP` package is integrated but `UMPConsentInformation` is not invoked at launch |
| Onboarding "seen" persistence | `UserDefaultsService` is wired but the splash doesn't skip onboarding on second launch |
| Multiple filter types | Only `WeddingRingsFilter`; `StickerFilter` protocol is designed to support additional filters |
| Unit / UI tests | No test targets added |

---

## Improvements Given More Time

### 1. Real StoreKit 2 Integration
Replace the mock `continueAsPremium()` with `StoreKit.Product.purchase()`, receipt validation, and entitlement checks. The `UserDefaultsService` key `isPremium` is already in place — just needs the purchase flow wired.

### 2. Multiple AR Filters
The `StickerFilter` protocol and `FilterEngine.current` property were intentionally designed for this. Adding a second filter is:
1. Create `XxxFilter: StickerFilter`
2. Set `filterEngine.current = XxxFilter()`
A filter carousel on the Camera screen (swipe to switch) could be added in ~1 day.

### 3. Unit Tests for Physics
`WeddingRingsFilter.advancePhysics()` is a pure function mutating a value-type struct — perfect for deterministic unit tests (given `time`, assert `x / y / hitCount / isGameOver`).

### 4. Smoother MetalPreviewView
Currently `render(image:)` posts to `renderQueue` then back to `main` — two queue hops per frame. A single `CADisplayLink`-driven pull model (check for a new `latestImage` every vsync) would reduce jitter at high frame rates.

### 5. UMP Consent Flow
Call `UMPConsentInformation.sharedInstance.requestConsentInfoUpdate(with:completionHandler:)` at app launch before loading ads. Required for GDPR compliance in EU markets.

### 6. Onboarding Skip on Relaunch
Persist `hasSeenOnboarding` in `UserDefaultsService`. On splash completion, jump directly to Camera if already seen. Currently every launch walks through Onboarding + Paywall.

### 7. Error Handling UI
`VideoRecorder` and `PhotoLibrarySaver` propagate errors via `Result<_, Error>` but the UI only shows a generic "Save failed" alert. Per-error messages (permission denied, disk full) would improve UX.

### 8. Accessibility
The camera overlay (ring filter, text) has no `accessibilityLabel`. The record button has no `accessibilityValue` for its recording state. A pass with VoiceOver would catch several issues.

---

## License

This project was created as a technical exercise and is not intended for App Store distribution.
