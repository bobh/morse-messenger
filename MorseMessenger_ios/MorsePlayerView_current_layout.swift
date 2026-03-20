import SwiftUI

struct MorsePlayerView: View {
    @ObservedObject var storyManager: StoryManager
    @ObservedObject var audioEngine: AudioEngine
    @Binding var showStory: Bool
    @Binding var isPlaying: Bool
    @Binding var morseSpeed: Double
    @Binding var frequency: Float
    @Binding var volume: Float
    @Binding var morseBeating: Bool
    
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
        VStack(spacing: 10) {
            // Story Source Picker with Help button in top-right
            HStack {
                VStack(spacing: 10) {
                    Picker("Story Source", selection: $storyManager.storySource) {
                        ForEach(StorySource.allCases, id: \.self) { source in
                            Text(source.rawValue).tag(source)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(storyManager.isGeneratingStory)
                    .onChange(of: storyManager.storySource) {
                        storyManager.onStorySourceChanged()
                    }
                    
                    if storyManager.aiModelAvailable {
                        Text("AI Model Available")
                            .font(.caption)
                            .foregroundStyle(.green)
                    } else {
                        VStack(spacing: 4) {
                            Text("AI Model Unavailable")
                                .font(.caption)
                                .foregroundStyle(.red)
                            Text("AI models not available on this system version")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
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
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .scaleEffect(playButtonPressed ? 0.95 : 1.0)
                .tint(isPlaying ? .red : .blue)
                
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
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .scaleEffect(storyButtonPressed ? 0.95 : 1.0)
                .tint(.indigo)
                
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
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .scaleEffect(loadNewStoryButtonPressed ? 0.95 : 1.0)
                .tint(.green)
                .disabled(storyManager.isGeneratingStory || !storyManager.aiModelAvailable)
                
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
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .scaleEffect(exitButtonPressed ? 0.95 : 1.0)
                .tint(.red)
            }
            .padding(.horizontal, 16)
        }
        .sheet(isPresented: $showingHelp) {
            CharacterFilteringHelpView()
        }
    }
}

struct CharacterFilteringHelpView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Character Filtering in Morse Messenger")
                        .font(.title2)
                        .fontWeight(.bold)
                        .padding(.bottom, 8)
                    
                    Text("To keep practice realistic, Morse Messenger AI filters out characters that are rarely sent over the air, such as quotation marks. However, apostrophes are included in the generated stories (e.g., we're, they're) and are converted to Morse.")
                        .font(.body)
                    
                    Text("While many operators may not encounter apostrophes often during real contacts, this app includes them so learners can become familiar with the sound and rhythm. Think of it as an extra skill that makes you more confident when unusual characters appear in messages.")
                        .font(.body)
                    
                    Divider()
                        .padding(.vertical, 8)
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Filtered Characters:")
                            .font(.headline)
                        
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
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("• Colon (:) → Dash (-) for amateur radio clarity")
                        }
                        .font(.body)
                        .foregroundStyle(.secondary)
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
                }
            }
        }
    }
}