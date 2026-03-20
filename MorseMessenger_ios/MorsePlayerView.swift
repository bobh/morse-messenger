import SwiftUI

struct StorySourcePicker: View {
    @Binding var selection: StorySource
    let isAIGeneratedAvailable: Bool
    let onSelectionChange: (StorySource) -> Void

    var body: some View {
        Picker("Story Source", selection: $selection) {
            ForEach(StorySource.allCases, id: \.self) { source in
                Text(source.rawValue)
                    .tag(source)
                    .foregroundStyle(labelColor(for: source))
            }
        }
        .pickerStyle(.segmented)
        .onChange(of: selection) { _, newValue in
            onSelectionChange(newValue)
        }
    }

    private func labelColor(for source: StorySource) -> Color {
        (source == .aiGenerated && !isAIGeneratedAvailable) ? .secondary : .primary
    }
}

struct MorsePlayerView: View {
    @Bindable var storyManager: StoryManager
    var audioEngine: AudioEngine
    @Binding var showStory: Bool
    @Binding var isPlaying: Bool
    @Binding var morseSpeed: Double
    @Binding var frequency: Float
    @Binding var volume: Float
    @Binding var morseBeating: Bool
    
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    
    let onPlayStop: () -> Void
    let onExit: () -> Void
    
    // Animation states
    @State private var playButtonPressed = false
    @State private var storyButtonPressed = false
    @State private var loadNewStoryButtonPressed = false
    @State private var exitButtonPressed = false
    @State private var helpButtonPressed = false
    
    // Help system
    @State private var showingHelp = false
    
    // Button debouncing
    @State private var lastPlayButtonPress = Date.distantPast
    @State private var playButtonDebounceInterval: TimeInterval = 0.5
    
    var body: some View {
        VStack(spacing: 16) {
            // Story Source Picker with Help button in top-right
            HStack {
                VStack(spacing: 16) {
                    StorySourcePicker(
                        selection: $storyManager.storySource,
                        isAIGeneratedAvailable: storyManager.aiModelAvailable,
                        onSelectionChange: { newSource in
                            if newSource == .aiGenerated && !storyManager.aiModelAvailable {
                                let impactFeedback = UIImpactFeedbackGenerator(style: .soft)
                                impactFeedback.impactOccurred()
                                storyManager.storySource = .textFiles
                            } else {
                                storyManager.onStorySourceChanged()
                            }
                        }
                    )
                    .disabled(storyManager.isGeneratingStory)
                    .accessibilityLabel("Story source selection")
                    .accessibilityHint("Choose between loading text files or generating AI stories")
                    
                    if storyManager.aiStoryLoadFailed {
                        Text("AI Story load failure")
                            .font(.caption)
                            .foregroundStyle(.red)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                    } else if storyManager.aiModelAvailable {
                        Text("AI Model Available")
                            .font(.caption)
                            .foregroundStyle(.green)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                    } else {
                        VStack(spacing: 8) {
                            Text("AI Model Unavailable")
                                .font(.caption)
                                .foregroundStyle(.red)
                                .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                            Text(storyManager.aiModelStatusMessage ?? "AI models not available on this system version")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                        }
                    }
                }
                
                Spacer()
                
                // Help Button in top-right corner
                Button {
                    let impactFeedback = UIImpactFeedbackGenerator(style: .light)
                    impactFeedback.impactOccurred()
                    
                    withAnimation(.easeInOut(duration: 0.1)) {
                        helpButtonPressed = true
                    }
                    
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        withAnimation(.easeInOut(duration: 0.1)) {
                            helpButtonPressed = false
                        }
                    }
                    
                    showingHelp = true
                } label: {
                    Image(systemName: "questionmark.circle")
                        .font(.title2)
                        .foregroundColor(.orange)
                }
                .buttonStyle(.plain)
                .scaleEffect(helpButtonPressed ? 0.9 : 1.0)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel("Help and information")
                .accessibilityHint("Opens help screen with information about character filtering")
            }
            .padding()
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(.quaternary, lineWidth: 0.5)
            )
            
            // Four main buttons in single row
            HStack(spacing: 12) {
                // Play/Stop Button
                Button {
                    // Debounce protection
                    let now = Date()
                    guard now.timeIntervalSince(lastPlayButtonPress) >= playButtonDebounceInterval else {
                        return
                    }
                    lastPlayButtonPress = now
                    
                    let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
                    impactFeedback.impactOccurred()
                    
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
                    VStack(spacing: 4) {
                        Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                            .font(.title2)
                            .scaleEffect(morseBeating ? 1.2 : 1.0)
                            .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: morseBeating)
                        
                        Text(isPlaying ? "Stop" : "Play")
                            .font(.caption)
                            .fontWeight(.medium)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .scaleEffect(playButtonPressed ? 0.95 : 1.0)
                .tint(isPlaying ? .red : .blue)
                .accessibilityLabel(isPlaying ? "Stop morse code playback" : "Play morse code audio")
                .accessibilityHint(isPlaying ? "Stops the current morse code transmission" : "Starts playing the story text as morse code audio")
                .frame(minHeight: 44)
                
                // Show/Hide Story Button
                Button {
                    let impactFeedback = UIImpactFeedbackGenerator(style: .light)
                    impactFeedback.impactOccurred()
                    
                    withAnimation(.easeInOut(duration: 0.1)) {
                        storyButtonPressed = true
                    }
                    
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        withAnimation(.easeInOut(duration: 0.1)) {
                            storyButtonPressed = false
                        }
                    }
                    
                    withAnimation(.easeInOut(duration: 0.3)) {
                        showStory.toggle()
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: showStory ? "eye.slash.fill" : "eye.fill")
                            .font(.title2)
                        
                        Text(showStory ? "Hide" : "Show")
                            .font(.caption)
                            .fontWeight(.medium)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .scaleEffect(storyButtonPressed ? 0.95 : 1.0)
                .tint(.indigo)
                .accessibilityLabel(showStory ? "Hide story text" : "Show story text")
                .accessibilityHint(showStory ? "Hides the story text from view" : "Displays the story text that will be converted to morse code")
                .frame(minHeight: 44)
                
                // Load New Story Button
                Button {
                    withAnimation(.easeInOut(duration: 0.1)) {
                        loadNewStoryButtonPressed = true
                    }
                    
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        withAnimation(.easeInOut(duration: 0.1)) {
                            loadNewStoryButtonPressed = false
                        }
                    }
                    
                    // Stop any current playback
                    if isPlaying {
                        onPlayStop()
                    }
                    
                    storyManager.loadNewStory()
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: storyManager.isGeneratingStory ? "arrow.clockwise" : "doc.text.below.ecg")
                            .font(.title2)
                            .rotationEffect(.degrees(storyManager.isGeneratingStory ? 360 : 0))
                            .animation(.linear(duration: 1.0).repeatForever(autoreverses: false), value: storyManager.isGeneratingStory)
                        
                        Text(storyManager.isGeneratingStory ? "Gen..." : "New")
                            .font(.caption)
                            .fontWeight(.medium)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .scaleEffect(loadNewStoryButtonPressed ? 0.95 : 1.0)
                .tint(.green)
                .disabled(storyManager.isGeneratingStory || !storyManager.aiModelAvailable)
                .accessibilityLabel(storyManager.isGeneratingStory ? "Generating new story" : "Load new story")
                .accessibilityHint(storyManager.isGeneratingStory ? "Story generation is in progress, please wait" : "Generates a new story using AI or loads a random text file")
                .frame(minHeight: 44)
                
                // Exit Button
                Button {
                    let impactFeedback = UIImpactFeedbackGenerator(style: .heavy)
                    impactFeedback.impactOccurred()
                    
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
                    VStack(spacing: 4) {
                        Image(systemName: "power")
                            .font(.title2)
                        
                        Text("Exit")
                            .font(.caption)
                            .fontWeight(.medium)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .scaleEffect(exitButtonPressed ? 0.95 : 1.0)
                .tint(.red)
                .accessibilityLabel("Exit application")
                .accessibilityHint("Closes the Morse Messenger application")
                .frame(minHeight: 44)
            }
            .padding(.horizontal)
        }
        .sheet(isPresented: $showingHelp) {
            CharacterFilteringHelpView()
        }
    }
}

struct CharacterFilteringHelpView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Character Filtering in Morse Messenger")
                        .font(.title2)
                        .fontWeight(.bold)
                        .padding(.bottom, 8)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility5)
                    
                    Text("To keep practice realistic, Morse Messenger AI filters out characters that are rarely sent over the air, such as quotation marks. However, apostrophes are included in the generated stories (e.g., we're, they're) and are converted to Morse.")
                        .font(.body)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility5)
                    
                    Text("While many operators may not encounter apostrophes often during real contacts, this app includes them so learners can become familiar with the sound and rhythm. Think of it as an extra skill that makes you more confident when unusual characters appear in messages.")
                        .font(.body)
                    
                    Divider()
                        .padding(.vertical, 8)
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Filtered Characters:")
                            .font(.headline)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility4)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("• Quotation marks (\" \" \u{201C} \u{201D} \u{2018} \u{2019})")
                            Text("• Exclamation marks (!)")
                        }
                        .font(.body)
                        .foregroundStyle(.secondary)
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Character Substitutions:")
                            .font(.headline)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility4)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("• Colon (:) → Dash (-) for amateur radio clarity")
                        }
                        .font(.body)
                        .foregroundStyle(.secondary)
                    }
                    
                    Divider()
                        .padding(.vertical, 8)
                    
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Important Notice:")
                            .font(.headline)
                            .fontWeight(.semibold)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility4)
                        
                        Text("This app generates simulated Morse code contacts for practice only. Call signs are created by AI, not taken from FCC or other databases. Any resemblance to actual licensed amateur radio operators is purely coincidental.")
                            .font(.body)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 12)
                            .background(Color.blue.opacity(0.1))
                            .cornerRadius(8)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                    }
                    
                    Divider()
                        .padding(.vertical, 8)
                    
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            if let bundlePath = Bundle.main.resourcePath,
                               let image = UIImage(contentsOfFile: bundlePath + "/AI_Morse_robot.PNG") {
                                Image(uiImage: image)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 20, height: 20)
                            } else {
                                Image(systemName: "dot.radiowaves.left.and.right")
                                    .foregroundColor(.orange)
                            }
                            Text("Meet Queue Code")
                                .font(.headline)
                                .fontWeight(.semibold)
                        }
                        .dynamicTypeSize(...DynamicTypeSize.accessibility4)
                        
                        Text("Queue Code is the AI bot that generates amateur radio stories for your Morse code practice. Like any new amateur radio operator, Queue Code is still learning proper procedures and occasionally makes beginner mistakes.")
                            .font(.body)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                        
                        Text("Learning Opportunities:")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .padding(.top, 4)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility4)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("• Queue Code sometimes makes procedural errors that real beginners might make")
                            Text("• These mistakes provide learning opportunities about proper amateur radio operation")
                            Text("• Use these as teaching moments to reinforce correct amateur radio practices")
                            Text("• Remember: Stories are for Morse code practice, not amateur radio procedure reference")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                        
                        Text("Queue Code's beginner mistakes mirror the real amateur radio learning experience, creating realistic scenarios that help you develop both Morse code skills and amateur radio knowledge.")
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 8)
                            .background(Color.orange.opacity(0.1))
                            .cornerRadius(6)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                    }
                    
                    Divider()
                        .padding(.vertical, 8)
                    
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Model Availability")
                            .font(.headline)
                            .fontWeight(.semibold)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility4)
                        
                        Text("Infrequently, the AI model may be unavailable. The app recovers gracefully from this condition by defaulting to a story from a local file. This is evident by the \"Source\" tab switching to \"Text\" from \"AI\". Select the \"AI\" tab to initiate another AI story load cycle.")
                            .font(.body)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 12)
                            .background(Color.blue.opacity(0.1))
                            .cornerRadius(8)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                    }
                    
                    Spacer(minLength: 20)
                }
                .padding(20)
            }
            .navigationTitle("Help")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .accessibilityLabel("Close help")
                    .accessibilityHint("Returns to the main screen")
                }
            }
        }
    }
}

