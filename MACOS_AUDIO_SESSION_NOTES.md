# macOS Audio Engine — Session Notes
## Feb 27, 2026

---

## What Was Fixed This Session

### 1. Dark Mode Invisible Text Bug (Both Platforms — FIXED ✅)
`StoryView.swift` on both iOS and macOS had `.background(Color.white)` hardcoded.
In dark mode, `.primary` text is white, so white text on white background = invisible.

- **iOS fix:** `Color.white` → `Color(UIColor.systemBackground)` (adaptive)
- **macOS fix:** `Color.white` → `Color(NSColor.windowBackgroundColor)` (adaptive)

### 2. iOS Version (WORKING ✅)
Deployed to iPhone 15 Pro Max. Working correctly every time:
- AI story generation works
- Morse code plays on first button press
- Stop/Start behaves correctly

### 3. Agents.md Gap Analysis (Stored ✅)
Full compliance gap analysis written to `AGENTS_MD_IMPROVEMENTS.md`.
Deferred to when iOS/macOS 26.4 is released.

### 4. macOS ContentView.swift Bugs (Fixed, but audio still unreliable)
Three bugs fixed:
- Race condition: `isPlaying = true` moved before `Task {}` creation
- `stopPlayback()` now calls `audioEngine.stopPlayback()` (was missing)
- `scenePhase == .inactive` removed from shutdown trigger (macOS fires this constantly)

---

## macOS Audio — Current State

Audio **does work** but requires multiple Start/Stop button presses before reliably starting.
Once started, it plays correctly with clean pure Morse tones.
iOS version has no audio issues.

---

## macOS Audio — Root Cause Theory

### The Core Problem: `AVAudioEngineConfigurationChange`

On macOS, when an app creates an `AVAudioEngine` and starts it, the OS fires
`AVAudioEngineConfigurationChange` — which **stops the engine** — as part of
registering the new audio client with the hardware. This is a one-time macOS
audio system initialization event.

On macOS 26.3 (Sequoia beta / Tahoe beta) with M4 hardware, this notification
appears to fire more aggressively or with different timing than expected.

### The Timeline

```
T=0    App starts, splash screen shown
T=2s   mainAppView appears → .task fires → initializeAudio() #1 → engine starts
T=2+   macOS fires AVAudioEngineConfigurationChange → engine STOPPED
T=X    AI story generation completes, Play button enabled
       User presses Play → initializeAudio() again
       (engine was stopped — each attempt may start engine briefly before
        another config change stops it again)
       Eventually the audio system settles and engine stays running
```

### Why Reconnect+Restart Matters

Apple's documentation states that after `AVAudioEngineConfigurationChange`, apps
must **reconnect nodes** before restarting — a bare `engine.start()` on a
disconnected graph fails silently (`try?` swallows the error).

The last code revision in this session adds the observer back with proper
reconnect (`engine.connect(player, to: mainMixerNode)` before `engine.start()`).

### Why @MainActor Matters

`playMorseCharacter()` is a non-isolated `async` function on `AudioEngine`.
When called with `await` from `@MainActor` context (`ContentView.playMorse()`),
Swift hops execution off the main actor after the first `await Task.sleep`.
This means `playTone()` calls 2, 3, 4… run on background threads, while
`initializeAudio()` writes `engine` and `player` on the main thread.

**Data race on every Morse tone after the first one.**

The last revision adds `@MainActor` to `AudioEngine` to eliminate this race.

### Outstanding Question

Despite the fixes, the first-press reliability hasn't improved noticeably.
It's unclear whether:
1. The `AVAudioEngineConfigurationChange` reconnect is still not working as expected on macOS 26.3 beta
2. There's a remaining timing window between engine start and the Play button press
3. This is a macOS 26.3 beta-specific behavior that will resolve in a stable release

---

## Files Modified This Session

| File | Change |
|---|---|
| `MorseMessenger_ios/StoryView.swift` | Dark mode fix: `Color.white` → `Color(UIColor.systemBackground)` |
| `MorseMessenger_mac/StoryView.swift` | Dark mode fix: `Color.white` → `Color(NSColor.windowBackgroundColor)` |
| `MorseMessenger_mac/ContentView.swift` | 3 bugs fixed (race condition, stopPlayback, scenePhase); added `audioEngine.initializeAudio()` to Play branch |
| `MorseMessenger_mac/AudioEngine.swift` | Multiple iterations; current state: `@MainActor`, `engine.prepare()`, reconnect+restart config-change handler |
| `AGENTS_MD_IMPROVEMENTS.md` | Created — full Agents.md gap analysis |

---

## Recommended Next Steps (When iOS/macOS 26.4 is Released)

1. **Implement Agents.md Category 1 first** — migrate `AudioEngine` and `StoryManager`
   from `ObservableObject`/`@Published` to `@MainActor @Observable`. This migration
   naturally forces all audio engine access to the main actor and eliminates the
   thread-safety issue structurally (not as a band-aid `@MainActor` annotation on
   an `ObservableObject`).

2. **Re-test macOS audio** after the Observable migration on 26.4.
   If the config-change behavior has stabilized in the new OS, audio should work
   on the first press.

3. **If still unreliable**, consider initializing `AVAudioEngine` during the splash
   screen (T=0) rather than after (T=2s), giving the system 2+ seconds to complete
   its initialization config-change cycle before the user can press Play.

4. **Proceed with Categories 2–7** of AGENTS_MD_IMPROVEMENTS.md in order.

---

## Current AudioEngine.swift State Summary

```swift
@MainActor                              // pins all methods to main actor
class AudioEngine: ObservableObject {
    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?
    private var configChangeObserver: NSObjectProtocol?
    private let format = AVAudioFormat(...)!  // stored, not computed

    func initializeAudio() {
        // 1. No-op if running
        // 2. If stopped: reconnect node + try restart (proper post-config-change sequence)
        // 3. Fallback: full teardown and rebuild with new engine + observer
    }

    // Config-change observer: reconnects node + restarts (same engine, no new config change)

    func playTone() {
        guard engine.isRunning else { return }
        // generate sine wave buffer, scheduleBuffer, player.play()
    }
}
```
