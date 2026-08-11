import SwiftUI

// BUG (fixed 2026-03-07): The Play button was unreliable on macOS — clicking the menu bar
// would "unstall" it, suggesting the main actor was being starved. Instruments Time Profiler
// showed MorseMessengerApp consuming 93% of all CPU cycles, with the heaviest stack trace
// dominated by SwiftUICore DisplayList updates cascading through the full view tree.
//
// ROOT CAUSE: `.animation(.repeatForever, value:)` was applied directly inside MorsePlayerView.
// SwiftUI re-evaluates body() on every animation frame for the entire subtree that owns the
// animated @State. With two such animations running, the main actor was flooded with layout
// and render work, leaving no time for playMorse() to execute.
//
// FIX: Moved each animated icon into its own private leaf subview (BeatingIcon, SpinningIcon)
// with local @State. SwiftUI now scopes DisplayList re-renders to just that tiny view;
// MorsePlayerView's body() is no longer invalidated on every animation frame.
//
// LESSON: For SwiftUI performance/responsiveness bugs, open Instruments Time Profiler first.
// It immediately shows whether the main actor is being flooded by rendering work.

// Isolated subview so .repeatForever only re-renders this icon, not the full parent hierarchy.
private struct BeatingIcon: View {
    let isPlaying: Bool
    let morseBeating: Bool
    @State private var beating = false

    var body: some View {
        Image(systemName: isPlaying ? "stop.fill" : "play.fill")
            .font(.title2)
            .scaleEffect(beating ? 1.2 : 1.0)
            .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: beating)
            .onAppear { beating = morseBeating }
            .onChange(of: morseBeating) { _, newValue in beating = newValue }
    }
}

// Isolated subview for the spinning arrow during story generation.
private struct SpinningIcon: View {
    let isGeneratingStory: Bool
    @State private var spinning = false

    var body: some View {
        Image(systemName: isGeneratingStory ? "arrow.clockwise" : "doc.text.below.ecg")
            .font(.title3)
            .rotationEffect(.degrees(spinning ? 360 : 0))
            .animation(spinning ? .linear(duration: 1.0).repeatForever(autoreverses: false) : .default, value: spinning)
            .onAppear { spinning = isGeneratingStory }
            .onChange(of: isGeneratingStory) { _, newValue in spinning = newValue }
    }
}

struct MorsePlayerView: View {
    @Binding var isPlaying: Bool
    @Binding var showStory: Bool
    @Binding var isGeneratingStory: Bool
    @Binding var playTask: Task<Void, Never>?
    @Binding var morseBeating: Bool
    @Binding var playButtonPressed: Bool
    @Binding var storyButtonPressed: Bool
    @Binding var loadNewStoryButtonPressed: Bool
    @Binding var exitButtonPressed: Bool
    
    let isAIModelAvailable: Bool
    
    // Button debouncing
    @State private var lastPlayButtonPress = Date.distantPast
    @State private var playButtonDebounceInterval: TimeInterval = 0.5
    let onPlayStop: () -> Void
    let onToggleStory: () -> Void
    let onLoadNewStory: () -> Void
    let onExit: () -> Void
    
    @Bindable var storyManager: StoryManager
    
    var body: some View {
        HStack {
            VStack(spacing: 16) {
            // Play/Stop Button with animations
            Button {
                // Debounce protection
                let now = Date()
                guard now.timeIntervalSince(lastPlayButtonPress) >= playButtonDebounceInterval else {
                    return
                }
                lastPlayButtonPress = now
                
                withAnimation(.easeInOut(duration: 0.1)) {
                    playButtonPressed = true
                }
                
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    withAnimation(.easeInOut(duration: 0.1)) {
                        playButtonPressed = false
                    }
                }
                
                onPlayStop()
            } label: {
                HStack {
                    BeatingIcon(isPlaying: isPlaying, morseBeating: morseBeating)
                    
                    Text(isPlaying ? "Stop Morse" : "Play Morse")
                        .font(.body)
                        .fontWeight(.semibold)
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 24)
            }
            .buttonStyle(.borderedProminent)
            .scaleEffect(playButtonPressed ? 0.95 : 1.0)
            .tint(.blue)
            .disabled(isGeneratingStory)
            .accessibilityLabel(isPlaying ? "Stop morse code playback" : "Play morse code audio")
            .accessibilityHint(isPlaying ? "Stops the current morse code transmission" : "Starts playing the story text as morse code audio")
            
            // Toggle Story Button
            Button {
                withAnimation(.easeInOut(duration: 0.1)) {
                    storyButtonPressed = true
                }
                
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    withAnimation(.easeInOut(duration: 0.1)) {
                        storyButtonPressed = false
                    }
                }
                
                onToggleStory()
            } label: {
                HStack {
                    Image(systemName: showStory ? "eye.slash.fill" : "eye.fill")
                        .font(.title3)
                    
                    Text(showStory ? "Hide Story" : "Show Story")
                        .font(.body)
                        .fontWeight(.medium)
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 24)
            }
            .buttonStyle(.borderedProminent)
            .scaleEffect(storyButtonPressed ? 0.95 : 1.0)
            .tint(.indigo)
            .accessibilityLabel(showStory ? "Hide story text" : "Show story text")
            .accessibilityHint(showStory ? "Hides the story text from view" : "Displays the story text that will be converted to morse code")
            
            // Load New Story Button (only show if AI is available)
            if isAIModelAvailable {
                Button {
                    withAnimation(.easeInOut(duration: 0.1)) {
                        loadNewStoryButtonPressed = true
                    }
                    
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        withAnimation(.easeInOut(duration: 0.1)) {
                            loadNewStoryButtonPressed = false
                        }
                    }
                    
                    onLoadNewStory()
                } label: {
                    HStack {
                        SpinningIcon(isGeneratingStory: isGeneratingStory)
                        
                        Text(isGeneratingStory ? "Generating..." : "Load New Story")
                            .font(.body)
                            .fontWeight(.medium)
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 24)
                }
                .buttonStyle(.borderedProminent)
                .scaleEffect(loadNewStoryButtonPressed ? 0.95 : 1.0)
                .tint(.green)
                .disabled(isGeneratingStory)
                .accessibilityLabel(isGeneratingStory ? "Generating new story" : "Load new story")
                .accessibilityHint(isGeneratingStory ? "Story generation is in progress, please wait" : "Generates a new story using AI or loads a random text file")
            }
            
            // Exit Button
            Button {
                withAnimation(.easeInOut(duration: 0.1)) {
                    exitButtonPressed = true
                }
                
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    withAnimation(.easeInOut(duration: 0.1)) {
                        exitButtonPressed = false
                    }
                }
                
                onExit()
            } label: {
                HStack {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                    
                    Text("Exit App")
                        .font(.body)
                        .fontWeight(.medium)
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 24)
            }
            .buttonStyle(.bordered)
            .scaleEffect(exitButtonPressed ? 0.95 : 1.0)
            .tint(.red)
            .accessibilityLabel("Exit application")
            .accessibilityHint("Closes the Morse Messenger application")
            }
            .padding(.vertical, 24)
            .padding(.leading, 32)
            
            Spacer()
            
            // Story Source Picker on the right side
            VStack(spacing: 8) {
                if isGeneratingStory && storyManager.aiIsTakingLongerThanExpected {
                    Text("AI is taking longer than expected. Please continue to wait.")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(.orange)
                } else if storyManager.aiStoryLoadOutcome != .none {
                    switch storyManager.aiStoryLoadOutcome {
                    case .cancelled:
                        Text("AI request cancelled")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundStyle(.orange)
                    case .timedOut:
                        Text("AI request timed out, loaded text story")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundStyle(.orange)
                    case .failed:
                        Text("AI generation failed, loaded text story")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundStyle(.red)
                    case .none:
                        EmptyView()
                    }
                } else if isAIModelAvailable {
                    Text("AI Model Available")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(.green)
                } else {
                    VStack(spacing: 4) {
                        Text("AI Model Unavailable")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundStyle(.red)
                        Text(storyManager.aiModelStatusMessage ?? "FoundationModels not available")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                
                HStack(spacing: 8) {
                    Text("Source:")
                        .font(.caption)
                        .fontWeight(.semibold)

                    Picker("", selection: $storyManager.storySource) {
                        Text("Text").tag(StorySource.textFiles)
                        Text("AI")
                            .foregroundStyle(isAIModelAvailable ? .primary : .secondary)
                            .tag(StorySource.aiGenerated)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 100)
                    .disabled(isGeneratingStory)
                    .accessibilityLabel("Story source selection")
                    .accessibilityHint("Choose between loading text files or generating AI stories")
                }
            }
            .padding(.trailing, 20)
        }
        .onChange(of: storyManager.storySource) {
            if storyManager.storySource == .aiGenerated && !isAIModelAvailable {
                // Optional: Provide feedback here (e.g., sound, haptic)
                storyManager.storySource = .textFiles
                return
            }
            storyManager.onStorySourceChanged()
        }
    }
}
