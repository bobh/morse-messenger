# iOS MorseMessenger Refactoring Notes

## Overview
Refactoring ContentView.swift (1119 lines) into smaller, feature-based files for better maintainability.

## Refactoring Structure

### Original File
- **ContentView.swift** (1119 lines) - All functionality in one massive file

### New File Structure (Grouped by Feature)

1. **VerticalRangeSlider.swift**
   - Custom vertical range slider component
   - Extracted from ContentView.swift lines 12-190
   - Self-contained UI component with gesture handling

2. **AudioEngine.swift**
   - Audio processing and morse code generation
   - Extracted audio-related properties and functions
   - Includes: audio engine, player, format, tone generation, morse mapping

3. **StoryManager.swift**
   - Story loading, AI generation, and text processing
   - Handles both AI-generated and text file stories
   - Includes story source management and async loading

4. **AudioSettingsView.swift**
   - Audio control sliders (speed, volume, frequency, bandpass filter)
   - Compact horizontal sliders optimized for iOS
   - Right side vertical range slider integration

5. **StoryView.swift**
   - Story display with syntax highlighting
   - Progress tracking and character highlighting during playback
   - ScrollView management and text formatting

6. **MorsePlayerView.swift**
   - Main morse player controls (Play/Stop, Show/Hide Story, Load New Story, Exit)
   - Button animations and user interactions
   - Story source picker integration

7. **ContentView.swift** (Simplified)
   - Main app container and coordination
   - App lifecycle management
   - Integration of all feature components

## Files Modified/Created

### New Files Created:
- [ ] `VerticalRangeSlider.swift`
- [ ] `AudioEngine.swift`
- [ ] `StoryManager.swift`  
- [ ] `AudioSettingsView.swift`
- [ ] `StoryView.swift`
- [ ] `MorsePlayerView.swift`
- [ ] `REFACTORING_NOTES.md` (this file)

### Files Modified:
- [ ] `ContentView.swift` - Simplified to main container
- [ ] `MorseMessengerApp.xcodeproj` - Add new files to build target

## Key Extraction Details

### State Variables Distribution:
- **AudioEngine.swift**: Audio-related @State variables, audio engine properties
- **StoryManager.swift**: Story-related @State variables, AI generation state
- **MorsePlayerView.swift**: Button animation states, UI interaction states
- **ContentView.swift**: Top-level app state, lifecycle management

### Function Distribution:
- **AudioEngine.swift**: Audio init/shutdown, morse playback, tone generation
- **StoryManager.swift**: Story loading, AI generation, text processing
- **StoryView.swift**: Text styling, story line processing
- **MorsePlayerView.swift**: Button actions, user interactions
- **ContentView.swift**: App lifecycle, component coordination

## Compilation Requirements:
- All files must maintain existing imports (SwiftUI, AVFoundation, FoundationModels)
- @State variables properly distributed with @Binding connections where needed
- Function signatures preserved for compatibility
- No breaking changes to functionality

## Testing Checklist:
- [ ] App builds without errors/warnings
- [ ] Foundation Models integration still works
- [ ] "Load New Story" button functions correctly
- [ ] Audio playback and controls work
- [ ] Story display and highlighting work
- [ ] All UI animations preserved
- [ ] App lifecycle management intact

## Notes for macOS Version:
- Apply identical file structure to macOS version
- Platform-specific differences: `macOS 26.0` instead of `iOS 26.0`
- UI differences: macOS-specific controls vs iOS touch interfaces
- All functionality must remain identical between platforms

---
**Refactoring Date**: 2025-01-09
**Target**: iOS MorseMessenger (/Users/bobh/Desktop/MorseMessengerNew/MorseMessenger_ios)
**Next**: Apply same structure to macOS version