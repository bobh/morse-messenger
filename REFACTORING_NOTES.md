# MorseMessenger iOS Refactoring Notes

## Overview
Successfully refactored the iOS MorseMessenger app from a monolithic `ContentView.swift` into modular, feature-based components while maintaining all functionality and fixing several critical issues discovered during the process.

## August 2026 Morse correctness architecture

Morse mapping and timing are now defined once in `Shared/MorseCore.swift` and compiled
into both the iOS and macOS targets. The core produces deterministic tone/silence
events; the platform `AudioEngine` types only render those events.

Boundary gaps are total gaps. A token ends with either a three-unit character gap or
a seven-unit word gap, never a three-unit gap followed by another seven units. Run
`Scripts/run-morse-correctness-loop.sh` after changing mappings, timing, filtering,
playback cancellation, or either audio renderer.

For bounded autonomous diagnosis and repair, run
`Scripts/run-morse-agentic-loop.sh`. Its controller owns the retry budget, file
allowlist, independent re-verification, audit trail, and human-escalation branches.

## Refactoring Process

### Initial Structure
- **Original**: Single 660-line `ContentView.swift` containing all UI, audio, story management, and morse code logic
- **Target**: Modular architecture with separate files for different concerns

### Files Created During Refactoring
1. **AudioEngine.swift** - Audio playback and morse code generation
2. **StoryManager.swift** - Story loading and AI generation management  
3. **MorsePlayerView.swift** - Main player controls and UI
4. **StoryView.swift** - Text display with character highlighting
5. **AudioSettingsView.swift** - Audio control sliders and settings
6. **VerticalRangeSlider.swift** - Custom bandpass filter slider component

### Key Architecture Changes
- **Separation of Concerns**: Audio, story, and UI logic properly isolated
- **ObservableObject Pattern**: Used `@StateObject` and `@ObservedObject` for proper state management
- **Binding Propagation**: UI state flows correctly between components using `@Binding`
- **Dependency Injection**: Components receive dependencies through initializer parameters

## Critical Issues Discovered & Fixed

### 1. Missing Morse Code Mappings
**Problem**: Characters `:`, `"`, `'` were unmapped, causing 3-second pauses instead of proper morse code.

**Root Cause**: Missing entries in `morseMap` dictionary caused fallthrough to "unknown character" handling.

**Solution**: Added mappings in `AudioEngine.swift`:
```swift
":": "---...", "\"": ".-..-.", "'": ".----."
```

### 2. Non-PARIS Timing Implementation
**Problem**: Morse code timing didn't follow international PARIS standard.

**Incorrect Timing**:
- Inter-character: 2 units (should be 3)
- Inter-word: 4 units (should be 7)

**Solution**: Updated to proper PARIS timing:
```swift
// AudioEngine.swift - Inter-character pause
let interCharPause = unit * 3  // Changed from 2 to 3

// ContentView.swift - Inter-word spacing  
try? await Task.sleep(nanoseconds: UInt64(unit * 7 * 1_000_000_000))  // Changed from 4 to 7
```

### 3. Text Display Corruption (MAJOR ISSUE)
**Problem**: Large erroneous spaces appeared in text display during refactoring.

**Root Cause**: Complex line-by-line `AttributedString` processing in `StoryView.swift` was corrupting text structure.

**Failed Approaches**:
- Line-by-line `ForEach` with `StoryLine` structs
- Complex character range calculations with `.components(separatedBy:)`
- Separated styling functions with range mapping

**Successful Solution**: Minimal single-character AttributedString styling:
```swift
private func createHighlightedText() -> AttributedString {
    var attributedText = AttributedString(storyManager.storyText)
    
    if let currentCharIndex = currentCharIndex, currentCharIndex < attributedText.characters.count {
        let startIndex = attributedText.index(attributedText.startIndex, offsetByCharacters: currentCharIndex)
        let endIndex = attributedText.index(startIndex, offsetByCharacters: 1)
        
        attributedText[startIndex..<endIndex].foregroundColor = .blue
        attributedText[startIndex..<endIndex].font = .system(size: 18, weight: .bold, design: .monospaced)
        attributedText[startIndex..<endIndex].backgroundColor = .yellow.opacity(0.3)
    }
    
    return attributedText
}
```

### 4. Inappropriate Auto-Scrolling
**Problem**: Text jumped to wrong position when first character started playing.

**Solution**: Temporarily disabled auto-scrolling to focus on text corruption fix. Can be re-implemented later if needed.

### 5. Compiler Warnings
**Problem**: Two warnings in `AudioEngine.swift`:
- Unused `elementStart` variable
- Unused `self` capture in completion handler

**Solution**: 
```swift
// Removed unused variable
// let elementStart = CFAbsoluteTimeGetCurrent()  // REMOVED

// Simplified completion handler
player.scheduleBuffer(buffer, completionHandler: nil)  // Changed from { [weak self] in }
```

## Testing & Verification Process

### Build Verification
- All builds completed successfully without errors
- No compiler warnings remaining
- iOS Simulator deployment successful

### Functionality Testing
1. **Morse Code Audio**: Proper timing with PARIS standard
2. **Character Highlighting**: Current character highlighted during playback
3. **Text Display**: Complete story visible without erroneous spaces
4. **Story Loading**: AI-generated and text file stories load correctly
5. **Audio Settings**: All controls functional (speed, volume, frequency, bandpass)

## Key Lessons for Mac Version Refactoring

### 1. Text Display Strategy
- **AVOID**: Complex line-by-line AttributedString processing
- **USE**: Single AttributedString with minimal single-character styling
- **VERIFY**: Test with plain text first to isolate styling issues

### 2. Morse Code Implementation Checklist
- [ ] Verify all punctuation characters are mapped (especially `:`, `"`, `'`)
- [ ] Implement proper PARIS timing (1:3:1:3:7 ratio)
- [ ] Test timing with debug logging to confirm actual vs. expected durations
- [ ] Ensure unknown characters don't cause excessive pauses

### 3. Architecture Guidelines
- **State Management**: Use `@StateObject` for owned objects, `@ObservedObject` for injected
- **Bindings**: Pass UI state as `@Binding` parameters, not through environment
- **Separation**: Keep audio, story, and UI concerns in separate files
- **Initialization**: Be careful with async operations in `.task` vs `.onAppear`

### 4. Debug Strategy
- Add comprehensive logging for morse timing
- Test each refactored component individually
- Verify character index tracking matches audio playback
- Build frequently to catch issues early

## Expected Mac-Specific Considerations

### Potential Differences
1. **Audio Framework**: macOS may use different AVAudioEngine configuration
2. **UI Framework**: AppKit vs UIKit differences in text rendering
3. **File Loading**: Different bundle resource access patterns
4. **Window Management**: macOS window lifecycle vs iOS scene management

### Pre-Refactoring Checklist for Mac Version
1. Document current working state with screenshots/recordings
2. Identify Mac-specific audio code differences
3. Note any AppKit-specific UI implementations
4. Verify PARIS timing is working correctly before refactoring
5. Test all punctuation characters in morse output
6. Create backup of working version

## Critical Success Factors
1. **Incremental Changes**: Refactor one component at a time
2. **Frequent Testing**: Build and test after each major change  
3. **Preserve Functionality**: Never break working features during refactoring
4. **Debug Logging**: Add extensive logging for timing and character tracking
5. **Simple Solutions**: Prefer minimal implementations over complex ones

## Final Architecture Summary

### Component Responsibilities
- **ContentView.swift**: Main coordinator, handles playback flow
- **AudioEngine.swift**: Morse code generation, audio playback, timing
- **StoryManager.swift**: Story loading, AI generation, content management
- **StoryView.swift**: Text display with character highlighting
- **MorsePlayerView.swift**: Play controls, story source selection
- **AudioSettingsView.swift**: Audio parameter controls

### State Flow
```
ContentView (coordinator)
├── StoryManager (story content)
├── AudioEngine (morse generation)  
├── MorsePlayerView (user controls)
├── StoryView (text display)
└── AudioSettingsView (audio params)
```

This refactoring successfully modernized the codebase while fixing critical timing and display issues. The same systematic approach should work for the Mac version with appropriate platform-specific adaptations.
