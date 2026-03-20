import SwiftUI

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
    
    @ObservedObject var storyManager: StoryManager
    
    var body: some View {
        HStack {
            VStack(spacing: 15) {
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
                    Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                        .font(.title2)
                        .scaleEffect(morseBeating ? 1.2 : 1.0)
                        .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: morseBeating)
                    
                    Text(isPlaying ? "Stop Morse" : "Play Morse")
                        .fontWeight(.semibold)
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 20)
            }
            .buttonStyle(.borderedProminent)
            .scaleEffect(playButtonPressed ? 0.95 : 1.0)
            .tint(.blue)
            .disabled(isGeneratingStory)
            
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
                        .fontWeight(.medium)
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 20)
            }
            .buttonStyle(.borderedProminent)
            .scaleEffect(storyButtonPressed ? 0.95 : 1.0)
            .tint(.indigo)
            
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
                        Image(systemName: isGeneratingStory ? "arrow.clockwise" : "doc.text.below.ecg")
                            .font(.title3)
                            .rotationEffect(.degrees(isGeneratingStory ? 360 : 0))
                            .animation(.linear(duration: 1.0).repeatForever(autoreverses: false), value: isGeneratingStory)
                        
                        Text(isGeneratingStory ? "Generating..." : "Load New Story")
                            .fontWeight(.medium)
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 20)
                }
                .buttonStyle(.borderedProminent)
                .scaleEffect(loadNewStoryButtonPressed ? 0.95 : 1.0)
                .tint(.green)
                .disabled(isGeneratingStory)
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
                        .fontWeight(.medium)
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 20)
            }
            .buttonStyle(.bordered)
            .scaleEffect(exitButtonPressed ? 0.95 : 1.0)
            .tint(.red)
            }
            .padding(.vertical, 20)
            .padding(.leading, 40)
            
            Spacer()
            
            // Story Source Picker on the right side
            VStack(spacing: 8) {
                if isAIModelAvailable {
                    Text("AI Model Available")
                        .font(.caption)
                        .foregroundStyle(.green)
                } else {
                    VStack(spacing: 4) {
                        Text("AI Model Unavailable")
                            .font(.caption)
                            .foregroundStyle(.red)
                        Text("FoundationModels not available")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                
                HStack(spacing: 8) {
                    Text("Source:")
                        .font(.caption)
                        .fontWeight(.medium)
                    
                    Picker("Story Source", selection: $storyManager.storySource) {
                        Text("Text").tag(StorySource.textFiles)
                        Text("AI").tag(StorySource.aiGenerated)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 100)
                    .disabled(isGeneratingStory)
                }
            }
            .padding(.trailing, 20)
        }
        .onChange(of: storyManager.storySource) {
            storyManager.onStorySourceChanged()
        }
    }
}