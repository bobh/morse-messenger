import SwiftUI
import AVFoundation
#if canImport(FoundationModels)
import FoundationModels
#endif

enum StorySource: String, CaseIterable {
    case textFiles = "Text Files"
    case aiGenerated = "AI Generated"
}

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    
    @State private var storyText = ""
    @State private var showStory = true
    @State private var currentCharIndex: Int? = nil
    @State private var wpm: Double = 15
    @State private var volume: Float = 0.5
    @State private var frequency: Float = 800.0
    @State private var isPlaying = false
    @State private var didExit = false
    @State private var playTask: Task<Void, Never>? = nil
    @State private var loadStoryTask: Task<Void, Never>? = nil
    @State private var isLoadingStory = false
    /// Default is aiGenerated unless unavailable
    @State private var storySource: StorySource = .aiGenerated
    @State private var generatedStory: String? = nil
    @State private var isGeneratingStory = false
    
    @State private var engine: AVAudioEngine? = nil
    @State private var player: AVAudioPlayerNode? = nil
    
    // Biquad IIR bandpass filter state variables
    @State private var x1: Float = 0.0
    @State private var x2: Float = 0.0
    @State private var y1: Float = 0.0
    @State private var y2: Float = 0.0
    
    // Bandpass filter coefficients (200-2500 Hz at 44.1kHz sample rate)
    private let a0: Float = 1.0
    private let a1: Float = -1.7347
    private let a2: Float = 0.7660
    private let b0: Float = 0.1170
    private let b1: Float = 0.0
    private let b2: Float = -0.1170
    
    // Animation states
    @State private var playButtonPressed = false
    @State private var storyButtonPressed = false
    @State private var exitButtonPressed = false
    @State private var morseBeating = false
    
    private var isAIModelAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return SystemLanguageModel.default.isAvailable
        } else {
            return false
        }
        #else
        return false
        #endif
    }
    
    private let sampleRate: Float = 44100.0
    private let reciprocalSampleRate: Float = 1.0 / 44100.0
    private var format: AVAudioFormat {
        AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 1)!
    }
    
    private let morseMap: [Character: String] = [
        "A": ".-", "B": "-...", "C": "-.-.", "D": "-..",
        "E": ".", "F": "..-.", "G": "--.", "H": "....",
        "I": "..", "J": ".---", "K": "-.-", "L": ".-..",
        "M": "--", "N": "-.", "O": "---", "P": ".--.",
        "Q": "--.-", "R": ".-.", "S": "...", "T": "-",
        "U": "..-", "V": "...-", "W": ".--", "X": "-..-",
        "Y": "-.--", "Z": "--..",
        "1": ".----", "2": "..---", "3": "...--", "4": "....-",
        "5": ".....", "6": "-....", "7": "--...", "8": "---..",
        "9": "----.", "0": "-----",
        ".": ".-.-.-", ",": "--..--", "?": "..--..", " ": " "
    ]
    
    var body: some View {
        VStack(spacing: 20) {
            if didExit {
                Text("App has been shut down.\nPlease close the app manually.")
                    .multilineTextAlignment(.center)
                    .font(.title2)
                    .padding()
            } else {
                VStack(spacing: 15) {
                    Picker("Story Source", selection: $storySource) {
                        ForEach(StorySource.allCases, id: \.self) { source in
                            Text(source.rawValue).tag(source)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: storySource) {
                        Task {
                            await loadStoryForSource()
                        }
                    }
                    
                    if isAIModelAvailable {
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
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(.quaternary, lineWidth: 0.5)
                )
                .padding(.horizontal)
                
                VStack(spacing: 15) {
                    // Play/Stop Button with animations
                    Button {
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
                        
                        if isPlaying {
                            stopPlayback()
                            morseBeating = false
                        } else {
                            morseBeating = true
                            playTask = Task {
                                await playMorse()
                            }
                        }
                    } label: {
                        HStack {
                            Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                                .font(.title2)
                                .scaleEffect(morseBeating ? 1.2 : 1.0)
                                .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: morseBeating)
                            
                            Text(isPlaying ? "Stop Morse" : "Play Morse")
                                .fontWeight(.semibold)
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
                        HStack {
                            Image(systemName: showStory ? "eye.slash.fill" : "eye.fill")
                                .font(.title3)
                            
                            Text(showStory ? "Hide Story" : "Show Story")
                                .fontWeight(.medium)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                    .scaleEffect(storyButtonPressed ? 0.95 : 1.0)
                    .tint(.indigo)
                    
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
                        
                        exitApp()
                    } label: {
                        HStack {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                            
                            Text("Exit App")
                                .fontWeight(.medium)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                    .scaleEffect(exitButtonPressed ? 0.95 : 1.0)
                    .tint(.red)
                }
                .padding(.horizontal)
                .padding(.vertical, 20) // ← This line doubles top/bottom 
                
                if showStory {
                    ScrollViewReader { proxy in
                        ScrollView {
                            if isGeneratingStory {
                                VStack(spacing: 20) {
                                    ProgressView()
                                        .progressViewStyle(CircularProgressViewStyle(tint: .blue))
                                        .scaleEffect(1.2)
                                    
                                    VStack(spacing: 8) {
                                        Text("Generating AI story...")
                                            .font(.headline)
                                            .fontWeight(.medium)
                                            .foregroundStyle(.primary)
                                        
                                        Text("Creating personalized Morse code practice content")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .multilineTextAlignment(.center)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .padding(40)
                                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(.quaternary, lineWidth: 1)
                                )
                                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
                                .padding(.horizontal)
                                .transition(.scale.combined(with: .opacity))
                            } else {
                                LazyVStack(alignment: .leading, spacing: 2) {
                                    ForEach(storyLines(), id: \.id) { line in
                                        Text(line.styledText)
                                            .font(.system(size: 18, design: .monospaced))
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .id(line.id)
                                    }
                                }
                                .padding()
                            }
                        }
                        .frame(maxHeight: 300)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(.quaternary, lineWidth: 1)
                        )
                        .onChange(of: currentCharIndex) {
                            if let charIndex = currentCharIndex {
                                // Find which line contains the current character
                                let lines = storyLines()
                                for line in lines {
                                    if line.range.contains(charIndex) {
                                        withAnimation(.easeInOut(duration: 0.3)) {
                                            proxy.scrollTo(line.id, anchor: .center)
                                        }
                                        break
                                    }
                                }
                            }
                        }
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                VStack(spacing: 20) {
                    VStack(spacing: 8) {
                        HStack {
                            Text("Speed")
                                .font(.headline)
                                .fontWeight(.medium)
                            Spacer()
                            Text("\(Int(wpm)) WPM")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.blue)
                        }
                        Slider(value: $wpm, in: 5...30)
                            .tint(.blue)
                    }
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(.quaternary, lineWidth: 0.5)
                    )
                    
                    VStack(spacing: 8) {
                        HStack {
                            Text("Volume")
                                .font(.headline)
                                .fontWeight(.medium)
                            Spacer()
                            Text(String(format: "%.0f%%", volume * 100))
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.green)
                        }
                        Slider(value: $volume, in: 0...1)
                            .tint(.green)
                    }
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(.quaternary, lineWidth: 0.5)
                    )
                    
                    VStack(spacing: 8) {
                        HStack {
                            Text("Frequency")
                                .font(.headline)
                                .fontWeight(.medium)
                            Spacer()
                            Text("\(Int(frequency)) Hz")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.orange)
                        }
                        Slider(value: $frequency, in: 600...1000)
                            .tint(.orange)
                    }
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(.quaternary, lineWidth: 0.5)
                    )
                }
                .padding()
            }
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                if !didExit {
                    initializeAudio()
                    if storyText.isEmpty && !isGeneratingStory {
                        Task { await loadStoryForSource() }
                    }
                }
            } else if scenePhase == .background || scenePhase == .inactive {
                shutdownAudio()
            }
        }
        .task {
            if storyText.isEmpty && !didExit {
                initializeAudio()
                await loadStoryForSource()
            }
        }
    }
    
    func styledStoryText() -> AttributedString {
        var result = AttributedString(storyText)
        if let i = currentCharIndex, i < result.characters.count {
            let index = result.index(result.startIndex, offsetByCharacters: i)
            
            // Style the current character
            result[index...index].font = .system(size: 18, weight: .bold, design: .monospaced)
            result[index...index].foregroundColor = .blue
            result[index...index].backgroundColor = .yellow.opacity(0.3)
            
            // Style upcoming characters (next 10) in a lighter color
            let endOffset = min(i + 10, result.characters.count - 1)
            if endOffset > i {
                let endIndex = result.index(result.startIndex, offsetByCharacters: endOffset)
                let nextIndex = result.index(afterCharacter: index)
                if nextIndex <= endIndex {
                    result[nextIndex...endIndex].foregroundColor = .secondary
                }
            }
        }
        return result
    }
    
    struct StoryLine {
        let id: String
        let styledText: AttributedString
        let range: Range<Int>
    }
    
    func storyLines() -> [StoryLine] {
        let lines = storyText.components(separatedBy: .newlines)
        var result: [StoryLine] = []
        var currentPosition = 0
        
        for (lineIndex, line) in lines.enumerated() {
            let lineRange = currentPosition..<(currentPosition + line.count)
            var styledLine = AttributedString(line)
            
            // Style current character if it's in this line
            if let charIndex = currentCharIndex, lineRange.contains(charIndex) {
                let relativeIndex = charIndex - currentPosition
                if relativeIndex < styledLine.characters.count {
                    let index = styledLine.index(styledLine.startIndex, offsetByCharacters: relativeIndex)
                    
                    // Style the current character
                    styledLine[index...index].font = .system(size: 18, weight: .bold, design: .monospaced)
                    styledLine[index...index].foregroundColor = .blue
                    styledLine[index...index].backgroundColor = .yellow.opacity(0.3)
                    
                    // Style upcoming characters in this line
                    let endOffset = min(relativeIndex + 10, styledLine.characters.count - 1)
                    if endOffset > relativeIndex {
                        let endIndex = styledLine.index(styledLine.startIndex, offsetByCharacters: endOffset)
                        let nextIndex = styledLine.index(afterCharacter: index)
                        if nextIndex <= endIndex {
                            styledLine[nextIndex...endIndex].foregroundColor = .secondary
                        }
                    }
                }
            }
            
            result.append(StoryLine(
                id: "line-\(lineIndex)",
                styledText: styledLine,
                range: lineRange
            ))
            
            currentPosition += line.count + 1 // +1 for newline
        }
        
        return result
    }
    
    func stopPlayback() {
        playTask?.cancel()
        playTask = nil
        isPlaying = false
        currentCharIndex = nil
    }
    
    func initializeAudio() {
        let newEngine = AVAudioEngine()
        let newPlayer = AVAudioPlayerNode()
        newEngine.attach(newPlayer)
        newEngine.connect(newPlayer, to: newEngine.mainMixerNode, format: format)
        
        do {
            try newEngine.start()
            engine = newEngine
            player = newPlayer
        } catch {
            print("Failed to start engine: \(error)")
        }
    }
    
    func shutdownAudio() {
        stopPlayback()
        player?.stop()
        engine?.stop()
        player = nil
        engine = nil
    }
    
    func exitApp() {
        stopPlayback()
        shutdownAudio()
        storyText = "App has been shut down."
        didExit = true
    }
    
    func applyBandpassFilter(_ input: Float) -> Float {
        // Biquad IIR bandpass filter: y[n] = b0*x[n] + b1*x[n-1] + b2*x[n-2] - a1*y[n-1] - a2*y[n-2]
        let output = b0 * input + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        
        // Update delay line
        x2 = x1
        x1 = input
        y2 = y1
        y1 = output
        
        return output
    }
    
    func playTone(duration: Double) {
        guard engine != nil, let player = player else { return }
        let frames = Int(sampleRate * Float(duration))
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buffer.frameLength = AVAudioFrameCount(frames)
        let data = buffer.floatChannelData![0]
        
        let theta = 2.0 * Float.pi * frequency * reciprocalSampleRate
        let ramp = Int(min(0.003 * sampleRate, Float(frames) / 2.0))
        
        for i in 0..<frames {
            let fade: Float = i < ramp ? Float(i)/Float(ramp) : (i > frames - ramp ? Float(frames - i)/Float(ramp) : 1.0)
            let rawSample = sinf(theta * Float(i)) * volume * fade
            data[i] = applyBandpassFilter(rawSample)
        }
        
        let semaphore = DispatchSemaphore(value: 0)
        player.scheduleBuffer(buffer, completionHandler: {
            semaphore.signal()
        })
        if !player.isPlaying {
            player.play()
        }
        semaphore.wait()
    }
    
    func playMorseCharacter(_ c: Character) async {
        let unit = 1.2 / wpm
        guard let code = morseMap[c.uppercased().first ?? " "] else {
            try? await Task.sleep(nanoseconds: UInt64(unit * 3 * 1_000_000_000))
            return
        }
        for symbol in code {
            if Task.isCancelled { return }
            if symbol == "." {
                playTone(duration: unit)
            } else if symbol == "-" {
                playTone(duration: unit * 3)
            }
            try? await Task.sleep(nanoseconds: UInt64(unit * 1_000_000_000))
        }
        try? await Task.sleep(nanoseconds: UInt64(unit * 2 * 1_000_000_000))
    }
    
    func playMorse() async {
        guard !isGeneratingStory else { return }
        isPlaying = true
        for (index, char) in storyText.enumerated() {
            if Task.isCancelled { break }
            currentCharIndex = index
            await playMorseCharacter(char)
        }
        currentCharIndex = nil
        isPlaying = false
    }
    
    func loadStoryForSource() async {
        // Prevent concurrent loading
        await MainActor.run {
            if isLoadingStory {
                return
            }
            isLoadingStory = true
            loadStoryTask?.cancel()
        }
        
        defer {
            Task { @MainActor in
                isLoadingStory = false
            }
        }
        
        // Early return if this task was cancelled
        if Task.isCancelled { return }
        
        switch storySource {
        case .textFiles:
            await loadRandomStory()
        case .aiGenerated:
            await loadAIGeneratedStory()
        }
    }
    
    func loadRandomStory() async {
        let files = ["story", "Allentown", "ColdHarbor"]
        guard let name = files.randomElement(),
              let url = Bundle.main.url(forResource: name, withExtension: "txt") else {
            await MainActor.run { storyText = "Missing story file." }
            return
        }
        do {
            let content = try String(contentsOf: url, encoding: .utf8)
            await MainActor.run {
                storyText = content
            }
        } catch {
            await MainActor.run {
                storyText = "Error loading story: \(error.localizedDescription)"
            }
        }
    }
    
    func loadAIGeneratedStory() async {
        if let cachedStory = generatedStory {
            await MainActor.run {
                storyText = cachedStory
            }
            return
        }
        
        await MainActor.run {
            isGeneratingStory = true
            storyText = ""
        }
        
        if #available(iOS 26.0, *) {
            if isAIModelAvailable {
                do {
                    let aiStory = try await AIStoryGenerator.shared.generateStory()
                
                await MainActor.run {
                    generatedStory = aiStory
                    storyText = aiStory
                    isGeneratingStory = false
                }
                } catch {
                    await MainActor.run {
                        isGeneratingStory = false
                    }
                    await loadRandomStory()
                }
            } else {
                await MainActor.run {
                    isGeneratingStory = false
                }
                await loadRandomStory()
            }
        } else {
            await MainActor.run {
                isGeneratingStory = false
            }
            await loadRandomStory()
        }
    }
}
