# Agents.md Compliance Improvements — MorseMessenger iOS & macOS

Deferred until iOS/macOS 26.4. Analysis based on
`/Users/bobh/Desktop/Projects/MorseMessengerRelease_0/Agents.md`.

---

## Category 1 — State Management (HIGH · Major Refactor)

Replace `ObservableObject` + `@Published` + `@StateObject`/`@ObservedObject` with
`@MainActor @Observable` + `@State`/`@Environment` throughout.

| File | Violation |
|---|---|
| `StoryManager.swift` | `class StoryManager: ObservableObject`, six `@Published` properties |
| `AudioEngine.swift` | `class AudioEngine: ObservableObject`, five `@Published` properties |
| `ContentView.swift` | `@StateObject` for both managers |
| `MorsePlayerView.swift` | `@ObservedObject` for both managers |
| `AudioSettingsView.swift` | `@ObservedObject var audioEngine` |
| `StoryView.swift` (iOS) | `@ObservedObject var storyManager` |

**Cascade benefit**: Once `StoryManager` is `@MainActor @Observable`, all
`await MainActor.run { }` wrapper blocks inside it become unnecessary and can
be removed — the class is always on the main actor. Simplifies
`loadAIGeneratedStory`, `loadRandomStory`, `performAIStoryGeneration`, and
`handleAIStoryLoadFailure`.

---

## Category 2 — Swift Concurrency Violations (HIGH · Targeted Fixes)

### `Task.sleep(nanoseconds:)` → `Task.sleep(for: .seconds(x))`

`AudioEngine.swift` — 5 instances in `playMorseCharacter()`.
`ContentView.swift` — 1 instance in `startPlayback()` word-space pause.
Same pattern in macOS versions. ~12 total across both apps.

```swift
// Current (banned):
try? await Task.sleep(nanoseconds: UInt64(unit * 1_000_000_000))
// Required:
try? await Task.sleep(for: .seconds(unit))
```

### `DispatchQueue` → Swift Concurrency equivalents

| File | Location | Count |
|---|---|---|
| `ContentView.swift` | Splash screen 2-second delay | 1 |
| `MorsePlayerView.swift` | Button press animation resets (5 buttons) | 5 |
| `AIStoryGenerator.swift` | Guardrail alert dispatch | 1 |

~7 per platform, ~14 total. Replace each with:
```swift
Task {
    try? await Task.sleep(for: .seconds(0.1))
    // animation reset
}
```

### `Task.isCancelled` → `try Task.checkCancellation()`

`AudioEngine.swift` line 212 and multiple sites in `StoryManager.swift`.
Use the throwing form for cooperative cancellation propagation.

---

## Category 3 — UIKit Usage (MEDIUM · Two Files, iOS Only)

### `AIStoryGenerator.swift`
Guardrail violation handler uses `UIAlertController`, `UIApplication.shared.connectedScenes`,
`UIWindowScene`, and `UIWindow`. Replace with a SwiftUI `.alert()` driven by
an `@Observable` error state on the model.

### `PaperBackgroundView.swift`
Contains a `UIViewRepresentable` (`NoiseTextureView` / `NoiseView: UIView`).
Currently unused — `PaperBackgroundView.body` just returns `Color.white`.
**Note**: `Color.white` here is a latent dark-mode invisible-text risk if this
view is ever wired into the story text container. Fix: delete dead UIKit code;
use `Canvas {}` if texture is ever needed.

---

## Category 4 — SwiftUI API Violations (MEDIUM · Mechanical)

### `foregroundColor()` → `foregroundStyle()`
~9 instances iOS, ~9 macOS across `StoryView`, `ContentView`, `MorsePlayerView`.

### `.cornerRadius()` → `.clipShape(.rect(cornerRadius:))`
~7 instances iOS, ~4 macOS.
Note: `.background(.material, in: RoundedRectangle(...))` already used in
several places is the correct modern pattern — no change needed there.

### `NavigationView` → `NavigationStack`
1 instance each — `CharacterFilteringHelpView` help sheet in `MorsePlayerView.swift`.

### `fontWeight(.bold)` → `.bold()`
A few instances in `ContentView.swift` and `MorsePlayerView.swift`.
`.fontWeight(.medium)` and `.fontWeight(.semibold)` are fine — no single-modifier
equivalent exists for those weights.

---

## Category 5 — File Organization (LOW · No Logic Changes)

Split multi-type files — one type per file.

| File | Types to Extract |
|---|---|
| `StoryManager.swift` | `ContentFilterType`, `ContentFilter`, `StorySource`, `StoryLine` → own files |
| `MorsePlayerView.swift` | `StorySourcePicker`, `CharacterFilteringHelpView` → own files |
| `PaperBackgroundView.swift` | `NoiseTextureView` → own file (or delete if unused) |
| `TypographyModifiers.swift` | `ConditionalKerning`, `EnhancedTypography`, `TypewriterTypography`, `ParagraphStyle` → own files |

---

## Category 6 — Code Style (LOW · Mechanical)

- **`replacingOccurrences(of:with:)` → `replacing(_:with:)`** — ~15–20 instances
  in `StoryManager.swift` and `AIStoryGenerator.swift` across both apps.
- **Force unwrap in `AudioEngine.swift` line 16** — `AVAudioFormat(...)!` →
  `guard let` with graceful fallback.
- **`if #available(iOS 16.0, *)` in `TypographyModifiers.swift`** — App targets
  iOS 26; check is always true. Remove and use `.kerning()` unconditionally.
- **Missing `///` doc comments** on public-facing APIs.

---

## Category 7 — No Tests Exist (LOW · New Work)

No test target present. Agents.md requires Swift Testing (`@Test`, `#expect`).
Good candidates for unit tests:
- `ContentFilter.filterContent()`
- `AudioEngine.textToMorse()`
- Morse timing math (unit duration calculation)
- `StoryManager.withTimeout` helper

---

## Effort Summary

| Category | Scope | Files Touched |
|---|---|---|
| 1 · `@Observable` migration | Large — cascading changes | All model-consuming files × 2 platforms |
| 2 · Concurrency (`Task.sleep`, `DispatchQueue`) | Medium — ~21 targeted edits | `AudioEngine`, `ContentView`, `MorsePlayerView`, `AIStoryGenerator` × 2 |
| 3 · UIKit removal | Medium — 2 files, one needs SwiftUI rework | `AIStoryGenerator`, `PaperBackgroundView` (iOS only) |
| 4 · SwiftUI API (`foregroundStyle`, `clipShape`, `NavigationStack`) | Small — ~30 mechanical substitutions | All view files × 2 |
| 5 · File organization | Small — no logic, just file splits | 4 files × 2 |
| 6 · Code style | Trivial — ~20 substitutions | `StoryManager`, `AIStoryGenerator`, `AudioEngine` × 2 |
| 7 · Tests | New work | New test target |

## Dark Mode / Invisible Text Note

None of these improvements affect the invisible-text bug already fixed
(`Color.white` → `Color(UIColor.systemBackground)` iOS,
`Color(NSColor.windowBackgroundColor)` macOS). The `PaperBackgroundView`
`Color.white` in Category 3 is a latent risk only if that view is ever reused.
