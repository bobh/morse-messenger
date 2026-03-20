import SwiftUI
import AVFoundation
#if canImport(FoundationModels)
import FoundationModels
#endif

struct VerticalRangeSlider: View {
    @Binding var range: ClosedRange<Float>
    let bounds: ClosedRange<Float>
    let onEditingChanged: (Bool) -> Void
    
    @State private var lowThumbOffset: CGFloat = 0
    @State private var highThumbOffset: CGFloat = 0
    @State private var isDraggingLow = false
    @State private var isDraggingHigh = false
    @State private var lowThumbPressed = false
    @State private var highThumbPressed = false
    
    private let thumbSize: CGFloat = 24
    private let trackWidth: CGFloat = 6
    
    init(range: Binding<ClosedRange<Float>>, in bounds: ClosedRange<Float>, onEditingChanged: @escaping (Bool) -> Void = { _ in }) {
        self._range = range
        self.bounds = bounds
        self.onEditingChanged = onEditingChanged
    }
    
    var body: some View {
        GeometryReader { geometry in
            let height = geometry.size.height
            let centerX = geometry.size.width / 2
            
            ZStack {
                trackBackground(height: height)
                activeRangeTrack(centerX: centerX)
                lowThumb(centerX: centerX, height: height)
                highThumb(centerX: centerX, height: height)
            }
            .onAppear {
                updateThumbPositions(height: height)
            }
            .onChange(of: range) {
                updateThumbPositions(height: height)
            }
        }
    }
    
    private func trackBackground(height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: trackWidth / 2)
            .fill(.ultraThinMaterial)
            .frame(width: trackWidth, height: height)
            .overlay(
                RoundedRectangle(cornerRadius: trackWidth / 2)
                    .stroke(.quaternary, lineWidth: 0.5)
            )
    }
    
    private func activeRangeTrack(centerX: CGFloat) -> some View {
        let trackHeight = abs(highThumbOffset - lowThumbOffset)
        let centerY = (lowThumbOffset + highThumbOffset) / 2
        
        return RoundedRectangle(cornerRadius: trackWidth / 2)
            .fill(.blue.gradient)
            .frame(width: trackWidth, height: trackHeight)
            .position(x: centerX, y: centerY)
            .animation(.easeInOut(duration: 0.1), value: lowThumbOffset)
            .animation(.easeInOut(duration: 0.1), value: highThumbOffset)
    }
    
    private func lowThumb(centerX: CGFloat, height: CGFloat) -> some View {
        thumbView(color: .blue, pressed: lowThumbPressed)
            .position(x: centerX, y: lowThumbOffset)
            .gesture(lowThumbGesture(height: height))
    }
    
    private func highThumb(centerX: CGFloat, height: CGFloat) -> some View {
        thumbView(color: .orange, pressed: highThumbPressed)
            .position(x: centerX, y: highThumbOffset)
            .gesture(highThumbGesture(height: height))
    }
    
    private func thumbView(color: Color, pressed: Bool) -> some View {
        Circle()
            .fill(.regularMaterial)
            .frame(width: thumbSize, height: thumbSize)
            .overlay(
                Circle()
                    .stroke(color, lineWidth: 2)
                    .scaleEffect(pressed ? 1.2 : 1.0)
            )
            .overlay(
                Circle()
                    .fill(color)
                    .frame(width: 6, height: 6)
                    .scaleEffect(pressed ? 1.3 : 1.0)
            )
            .scaleEffect(pressed ? 1.1 : 1.0)
            .shadow(color: color.opacity(pressed ? 0.4 : 0.2), radius: pressed ? 6 : 3)
            .animation(.easeInOut(duration: 0.1), value: pressed)
    }
    
    private func lowThumbGesture(height: CGFloat) -> some Gesture {
        DragGesture()
            .onChanged { value in
                handleLowThumbDrag(value: value, height: height)
            }
            .onEnded { _ in
                isDraggingLow = false
                lowThumbPressed = false
                onEditingChanged(false)
            }
    }
    
    private func highThumbGesture(height: CGFloat) -> some Gesture {
        DragGesture()
            .onChanged { value in
                handleHighThumbDrag(value: value, height: height)
            }
            .onEnded { _ in
                isDraggingHigh = false
                highThumbPressed = false
                onEditingChanged(false)
            }
    }
    
    private func handleLowThumbDrag(value: DragGesture.Value, height: CGFloat) {
        if !isDraggingLow {
            isDraggingLow = true
            lowThumbPressed = true
            onEditingChanged(true)
        }
        
        let newOffset = value.location.y
        let minOffset = thumbSize / 2
        let maxOffset = highThumbOffset - thumbSize
        let clampedOffset = max(minOffset, min(maxOffset, newOffset))
        lowThumbOffset = clampedOffset
        
        let normalizedValue = (height - clampedOffset - thumbSize/2) / (height - thumbSize)
        let logMin = log10(bounds.lowerBound)
        let logMax = log10(bounds.upperBound)
        let logValue = pow(10, logMin + Float(normalizedValue) * (logMax - logMin))
        
        // Ensure valid range bounds
        let newLowerBound = min(logValue, range.upperBound)
        let newUpperBound = max(logValue, range.upperBound)
        if newLowerBound <= newUpperBound {
            range = newLowerBound...newUpperBound
        }
    }
    
    private func handleHighThumbDrag(value: DragGesture.Value, height: CGFloat) {
        if !isDraggingHigh {
            isDraggingHigh = true
            highThumbPressed = true
            onEditingChanged(true)
        }
        
        let newOffset = value.location.y
        let minOffset = max(thumbSize/2, lowThumbOffset + thumbSize)
        let maxOffset = height - thumbSize/2
        let clampedOffset = max(minOffset, min(maxOffset, newOffset))
        highThumbOffset = clampedOffset
        
        let normalizedValue = (height - clampedOffset - thumbSize/2) / (height - thumbSize)
        let logMin = log10(bounds.lowerBound)
        let logMax = log10(bounds.upperBound)
        let logValue = pow(10, logMin + Float(normalizedValue) * (logMax - logMin))
        
        // Ensure valid range bounds
        let newLowerBound = min(range.lowerBound, logValue)
        let newUpperBound = max(range.lowerBound, logValue)
        if newLowerBound <= newUpperBound {
            range = newLowerBound...newUpperBound
        }
    }
    
    private func updateThumbPositions(height: CGFloat) {
        let logLow = log10(range.lowerBound)
        let logHigh = log10(range.upperBound)
        let logBoundsLow = log10(bounds.lowerBound)
        let logBoundsHigh = log10(bounds.upperBound)
        let logRange = logBoundsHigh - logBoundsLow
        
        let lowNormalized = (logLow - logBoundsLow) / logRange
        let highNormalized = (logHigh - logBoundsLow) / logRange
        
        let availableHeight = height - thumbSize
        let halfThumb = thumbSize / 2
        
        lowThumbOffset = height - (CGFloat(lowNormalized) * availableHeight) - halfThumb
        highThumbOffset = height - (CGFloat(highNormalized) * availableHeight) - halfThumb
    }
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
    
    // Bandpass frequency range (20 Hz to 5000 Hz, default 200-2500 Hz)
    @State private var bandpassRange: ClosedRange<Float> = 200.0...2500.0
    
    // Dynamic bandpass filter coefficients
    @State private var a0: Float = 1.0
    @State private var a1: Float = -1.7347
    @State private var a2: Float = 0.7660
    @State private var b0: Float = 0.1170
    @State private var b1: Float = 0.0
    @State private var b2: Float = -0.1170
    
    // Animation states
    @State private var playButtonPressed = false
    @State private var storyButtonPressed = false
    @State private var loadNewStoryButtonPressed = false
    @State private var exitButtonPressed = false
    @State private var morseBeating = false
    
    // Audio route change monitoring
    @State private var audioRouteObserver: NSObjectProtocol?
    
    private var isAIModelAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            // Only check availability on macOS 26+ where FoundationModels exists
            return SystemLanguageModel.default.isAvailable
        }
        #endif
        // Foundation Models never available on macOS < 26
        return false
    }
    
    private let sampleRate: Float = 44100.0
    private let reciprocalSampleRate: Float = 1.0 / 44100.0
    private var format: AVAudioFormat? {
        return AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 2)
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
                        loadStoryTask = Task {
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
                        .stroke(Color(.quaternaryLabelColor), lineWidth: 0.5)
                )
                .padding(.horizontal)
                
                VStack(spacing: 15) {
                    // Play/Stop Button with animations
                    Button {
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
                        
                        loadNewStory()
                    } label: {
                        HStack {
                            Image(systemName: isGeneratingStory ? "arrow.clockwise" : "doc.text.below.ecg")
                                .font(.title3)
                                .rotationEffect(.degrees(isGeneratingStory ? 360 : 0))
                                .animation(.linear(duration: 1.0).repeatForever(autoreverses: false), value: isGeneratingStory)
                            
                            Text(isGeneratingStory ? "Generating..." : "Load New Story")
                                .fontWeight(.medium)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                    .scaleEffect(loadNewStoryButtonPressed ? 0.95 : 1.0)
                    .tint(.green)
                    .disabled(isGeneratingStory || !isAIModelAvailable)
                    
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
                .padding(.vertical, 20)
                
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
                                        .stroke(Color(.quaternaryLabelColor), lineWidth: 1)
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
                                .stroke(Color(.quaternaryLabelColor), lineWidth: 1)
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
                
                HStack(spacing: 15) {
                    // Left side: Compact horizontal sliders
                    VStack(spacing: 12) {
                        // Speed slider - compact
                        VStack(spacing: 4) {
                            HStack {
                                Text("Speed")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                Spacer()
                                Text("\(Int(wpm)) WPM")
                                    .font(.headline)
                                    .fontWeight(.bold)
                                    .foregroundColor(.blue)
                            }
                            Slider(value: $wpm, in: 5...30)
                                .tint(.blue)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color(.quaternaryLabelColor), lineWidth: 0.5)
                        )
                        
                        // Volume slider - compact
                        VStack(spacing: 4) {
                            HStack {
                                Text("Volume")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                Spacer()
                                Text(String(format: "%.0f%%", volume * 100))
                                    .font(.headline)
                                    .fontWeight(.bold)
                                    .foregroundColor(.green)
                            }
                            Slider(value: $volume, in: 0...1)
                                .tint(.green)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color(.quaternaryLabelColor), lineWidth: 0.5)
                        )
                        
                        // Frequency slider - compact
                        VStack(spacing: 4) {
                            HStack {
                                Text("Frequency")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                Spacer()
                                Text("\(Int(frequency)) Hz")
                                    .font(.headline)
                                    .fontWeight(.bold)
                                    .foregroundColor(.orange)
                            }
                            Slider(value: $frequency, in: 600...1000)
                                .tint(.orange)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color(.quaternaryLabelColor), lineWidth: 0.5)
                        )
                    }
                    
                    // Right side: Vertical range slider for bandpass filter
                    VStack(spacing: 8) {
                        Text("Bandpass Filter")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .multilineTextAlignment(.center)
                        
                        HStack(spacing: 8) {
                            VStack(spacing: 4) {
                                Text("\(Int(bandpassRange.upperBound))")
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundColor(.orange)
                                Text("Hz")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            
                            VerticalRangeSlider(
                                range: $bandpassRange,
                                in: 20.0...5000.0,
                                onEditingChanged: { editing in
                                    if editing && bandpassRange.lowerBound <= bandpassRange.upperBound {
                                        calculateBiquadCoefficients(
                                            lowFreq: bandpassRange.lowerBound,
                                            highFreq: bandpassRange.upperBound
                                        )
                                    }
                                }
                            )
                            .frame(width: 40, height: 140)
                            
                            VStack(spacing: 4) {
                                Text("\(Int(bandpassRange.lowerBound))")
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundColor(.blue)
                                Text("Hz")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color(.quaternaryLabelColor), lineWidth: 0.5)
                    )
                }
                .padding()
                .onChange(of: bandpassRange) {
                    // Validate range before calculating coefficients
                    if bandpassRange.lowerBound <= bandpassRange.upperBound {
                        calculateBiquadCoefficients(
                            lowFreq: bandpassRange.lowerBound,
                            highFreq: bandpassRange.upperBound
                        )
                    } else {
                        print("Invalid bandpass range: \(bandpassRange)")
                    }
                }
            }
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                if !didExit {
                    initializeAudio()
                    if storyText.isEmpty && !isGeneratingStory {
                        loadStoryTask = Task { await loadStoryForSource() }
                    }
                }
            } else if scenePhase == .background || scenePhase == .inactive {
                shutdownAudio()
            }
        }
        .task {
            // Initialize filter coefficients with default range
            if bandpassRange.lowerBound <= bandpassRange.upperBound {
                calculateBiquadCoefficients(
                    lowFreq: bandpassRange.lowerBound,
                    highFreq: bandpassRange.upperBound
                )
            }
            
            // Always prefer AI-generated stories if available
            if isAIModelAvailable {
                storySource = .aiGenerated
            } else {
                storySource = .textFiles
            }
            
            if storyText.isEmpty && !didExit && !isGeneratingStory {
                initializeAudio()
                loadStoryTask = Task { await loadStoryForSource() }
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
        guard let audioFormat = format else {
            print("❌ Failed to create audio format")
            return
        }
        
        print("🔧 Initializing audio engine for macOS")
        print("📊 Audio format: \(audioFormat)")
        
        // Check for available audio devices first
        if !checkAudioDeviceAvailability() {
            print("❌ No audio output devices available")
            return
        }
        
        let newEngine = AVAudioEngine()
        let newPlayer = AVAudioPlayerNode()
        
        // Check if main mixer node exists and is accessible
        let mixer = newEngine.mainMixerNode
        print("🎛️ Main mixer node: \(mixer)")
        print("📊 Main mixer output format: \(mixer.outputFormat(forBus: 0))")
        
        newEngine.attach(newPlayer)
        newEngine.connect(newPlayer, to: mixer, format: audioFormat)
        
        // Set mixer volume to ensure audio output
        mixer.outputVolume = 1.0
        print("🔊 Set mixer output volume to: \(mixer.outputVolume)")
        
        // Connect mixer to output and validate output device
        let outputNode = newEngine.outputNode
        print("🔌 Connected to output node: \(outputNode)")
        print("📊 Output node input format: \(outputNode.inputFormat(forBus: 0))")
        
        // Check output device details
        checkOutputDeviceDetails(outputNode)
        
        do {
            try newEngine.start()
            engine = newEngine
            player = newPlayer
            print("✅ Audio engine started successfully")
            
            // Test if player node is ready
            print("🎵 Player node ready: \(newPlayer)")
            print("▶️ Engine is running: \(newEngine.isRunning)")
            
            // Set up audio route change monitoring
            setupAudioRouteChangeMonitoring()
            
            // Verify audio routing
            if validateAudioRouting(newEngine) {
                print("✅ Audio routing validated")
                // Play a brief test tone to verify audio output
                // playTestTone() // COMMENTED OUT: Removing spurious startup audio
            } else {
                print("⚠️ Audio routing validation failed")
            }
        } catch {
            handleAudioEngineError(error)
        }
    }
    
    func checkAudioDeviceAvailability() -> Bool {
        // Check if any audio output devices are available
        let audioObjectID = AudioObjectID(kAudioObjectSystemObject)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var deviceID: AudioDeviceID = 0
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        
        let status = AudioObjectGetPropertyData(audioObjectID, &address, 0, nil, &size, &deviceID)
        
        if status != noErr {
            print("❌ Failed to get default output device: OSStatus \(status)")
            return false
        }
        
        if deviceID == kAudioDeviceUnknown {
            print("❌ No default output device available")
            return false
        }
        
        // Get device name for logging
        if let deviceName = getAudioDeviceName(deviceID) {
            print("🔊 Default output device: \(deviceName) (ID: \(deviceID))")
        } else {
            print("🔊 Default output device ID: \(deviceID)")
        }
        
        return true
    }
    
    func getAudioDeviceName(_ deviceID: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceNameCFString,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>>.size)
        
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &name)
        
        if status == noErr, let name = name {
            return name.takeRetainedValue() as String
        }
        
        return nil
    }
    
    func checkOutputDeviceDetails(_ outputNode: AVAudioOutputNode) {
        if let audioUnit = outputNode.audioUnit {
            print("🎛️ Output AudioUnit: \(audioUnit)")
        }
        
        // Check if we can get more details about the current device
        print("📊 Output node channel count: \(outputNode.inputFormat(forBus: 0).channelCount)")
        print("📊 Output node sample rate: \(outputNode.inputFormat(forBus: 0).sampleRate)")
    }
    
    func setupAudioRouteChangeMonitoring() {
        // Remove existing observer
        if let observer = audioRouteObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        
        // Add observer for audio device changes (macOS uses different notifications than iOS)
        audioRouteObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { _ in
            // Handle audio route change - check device availability
            print("🔄 Audio route change detected")
            
            // Check if audio devices are still available
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                let audioObjectID = AudioObjectID(kAudioObjectSystemObject)
                var address = AudioObjectPropertyAddress(
                    mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                    mScope: kAudioObjectPropertyScopeGlobal,
                    mElement: kAudioObjectPropertyElementMain
                )
                
                var deviceID: AudioDeviceID = 0
                var size = UInt32(MemoryLayout<AudioDeviceID>.size)
                
                let status = AudioObjectGetPropertyData(audioObjectID, &address, 0, nil, &size, &deviceID)
                
                if status != noErr || deviceID == kAudioDeviceUnknown {
                    print("⚠️ No audio devices available after route change")
                } else {
                    print("✅ Audio devices still available after route change")
                }
            }
        }
        
        print("✅ Audio route change monitoring enabled")
    }
    
    
    func validateAudioRouting(_ engine: AVAudioEngine) -> Bool {
        let outputNode = engine.outputNode
        let mixer = engine.mainMixerNode
        
        // Basic validation - ensure nodes are connected
        guard outputNode.inputFormat(forBus: 0).channelCount > 0 else {
            print("❌ Output node has no input channels")
            return false
        }
        
        guard mixer.outputFormat(forBus: 0).channelCount > 0 else {
            print("❌ Mixer node has no output channels")
            return false
        }
        
        print("✅ Audio routing appears valid")
        return true
    }
    
    func handleAudioEngineError(_ error: Error) {
        print("❌ Failed to start audio engine: \(error)")
        
        let nsError = error as NSError
        
        switch OSStatus(nsError.code) {
        case kAudioUnitErr_NoConnection:
            print("💡 Suggestion: Check audio device connections")
        case kAudioUnitErr_FailedInitialization:
            print("💡 Suggestion: Audio device may be in use by another application")
        case kAudioUnitErr_FormatNotSupported:
            print("💡 Suggestion: Audio format not supported by current device")
        case kAudioUnitErr_InvalidProperty:
            print("💡 Suggestion: Invalid audio property configuration")
        default:
            print("💡 Audio engine error code: \(nsError.code)")
            if let description = nsError.localizedDescription as String? {
                print("💡 Error description: \(description)")
            }
        }
    }
    
    func playTestTone() {
        guard let _ = engine, let player = player, let audioFormat = format else {
            print("Cannot play test tone - audio not initialized")
            return
        }
        
        print("Playing test tone...")
        
        // Create simple 0.1 second 440Hz tone
        let testFrames = Int(sampleRate * 0.1)
        guard let testBuffer = AVAudioPCMBuffer(pcmFormat: audioFormat, frameCapacity: AVAudioFrameCount(testFrames)) else {
            print("Failed to create test buffer")
            return
        }
        testBuffer.frameLength = AVAudioFrameCount(testFrames)
        
        guard let testChannelData = testBuffer.floatChannelData else {
            print("Failed to get test buffer data")
            return
        }
        
        // Generate simple 440Hz sine wave at moderate volume for both channels
        let testTheta = 2.0 * Float.pi * 440.0 / sampleRate
        for i in 0..<testFrames {
            let sample = 0.3 * sinf(testTheta * Float(i))
            testChannelData[0][i] = sample  // Left channel
            testChannelData[1][i] = sample  // Right channel
        }
        
        player.scheduleBuffer(testBuffer) {
            print("Test tone completed")
        }
        
        if !player.isPlaying {
            player.play()
        }
        
        print("Test tone scheduled and player started")
    }
    
    func shutdownAudio() {
        stopPlayback()
        player?.stop()
        engine?.stop()
        
        // Remove audio route change observer
        if let observer = audioRouteObserver {
            NotificationCenter.default.removeObserver(observer)
            audioRouteObserver = nil
        }
        
        player = nil
        engine = nil
    }
    
    func exitApp() {
        stopPlayback()
        shutdownAudio()
        storyText = "App has been shut down."
        didExit = true
    }
    
    func calculateBiquadCoefficients(lowFreq: Float, highFreq: Float) {
        // Validate frequency range to prevent crashes
        guard lowFreq > 0, highFreq > 0, lowFreq <= highFreq else {
            print("Invalid frequency range: \(lowFreq) - \(highFreq)")
            return
        }
        
        // Calculate biquad IIR bandpass filter coefficients for given frequency range
        let centerFreq = sqrt(lowFreq * highFreq)
        let bandwidth = max(highFreq - lowFreq, 1.0) // Ensure minimum bandwidth
        
        let omega = 2.0 * Float.pi * centerFreq / sampleRate
        let sinOmega = sin(omega)
        let cosOmega = cos(omega)
        let alpha = sinOmega * sinh(log(2.0) / 2.0 * bandwidth * omega / sinOmega)
        
        // Bandpass coefficients
        let norm = 1.0 + alpha
        a0 = 1.0
        a1 = -2.0 * cosOmega / norm
        a2 = (1.0 - alpha) / norm
        b0 = alpha / norm
        b1 = 0.0
        b2 = -alpha / norm
        
        // Reset filter state when coefficients change
        x1 = 0.0
        x2 = 0.0
        y1 = 0.0
        y2 = 0.0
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
        guard let currentEngine = engine, let player = player, let audioFormat = format else { 
            print("Audio components not available for tone playback")
            print("Engine: \(engine != nil), Player: \(player != nil), Format: \(format != nil)")
            return 
        }
        
        print("Playing tone: duration=\(duration)s, frequency=\(frequency)Hz, volume=\(volume)")
        
        let frames = Int(sampleRate * Float(duration))
        print("Creating buffer with \(frames) frames")
        
        guard let buffer = AVAudioPCMBuffer(pcmFormat: audioFormat, frameCapacity: AVAudioFrameCount(frames)) else { 
            print("Failed to create audio buffer with format: \(audioFormat)")
            return 
        }
        buffer.frameLength = AVAudioFrameCount(frames)
        
        guard let channelData = buffer.floatChannelData else { 
            print("Failed to get audio buffer data - channels: \(buffer.format.channelCount)")
            return 
        }
        
        let theta = 2.0 * Float.pi * frequency * reciprocalSampleRate
        let ramp = Int(min(0.003 * sampleRate, Float(frames) / 2.0))
        
        print("Generating tone with theta=\(theta), ramp=\(ramp)")
        
        var maxSample: Float = 0
        for i in 0..<frames {
            let fade: Float = i < ramp ? Float(i)/Float(ramp) : (i > frames - ramp ? Float(frames - i)/Float(ramp) : 1.0)
            let rawSample = sinf(theta * Float(i)) * volume * fade
            
            // TEMPORARY: Bypass filter to test audio output
            let finalSample = rawSample  // Skip: applyBandpassFilter(rawSample)
            
            // Fill both stereo channels with the same data
            channelData[0][i] = finalSample  // Left channel
            channelData[1][i] = finalSample  // Right channel
            
            maxSample = max(maxSample, abs(finalSample))
        }
        
        print("Audio buffer generated - max sample value: \(maxSample)")
        print("Engine running: \(currentEngine.isRunning)")
        
        // Schedule buffer and start playback
        player.scheduleBuffer(buffer) {
            print("Buffer playback completed")
        }
        
        if !player.isPlaying {
            player.play()
            print("Started audio player - now playing: \(player.isPlaying)")
        } else {
            print("Player was already playing")
        }
        
        // Use simple timing without blocking main thread
        usleep(UInt32(duration * 1_000_000))
        print("Tone playback timing completed")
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
                storyText = "Unable to load story. Please try again."
            }
        }
    }
    
    func loadAIGeneratedStory() async {
        if Task.isCancelled { return }
        
        await MainActor.run {
            isGeneratingStory = true
            storyText = ""
        }
        
        if Task.isCancelled { 
            await MainActor.run { isGeneratingStory = false }
            return 
        }
        
        if #available(macOS 26.0, *) {
            do {
                // Always generate a new Foundation Model story at startup
                let aiStory = try await AIStoryGenerator.shared.generateStory()
                
                if !Task.isCancelled {
                    await MainActor.run {
                        generatedStory = aiStory
                        storyText = aiStory
                        isGeneratingStory = false
                    }
                }
            } catch {
                if !Task.isCancelled {
                    await MainActor.run {
                        isGeneratingStory = false
                    }
                    await loadRandomStory()
                }
            }
        } else {
            await MainActor.run {
                isGeneratingStory = false
            }
            if !Task.isCancelled {
                await loadRandomStory()
            }
        }
    }
    
    
    func loadNewStory() {
        // Stop any current morse code playback
        if isPlaying {
            stopPlayback()
        }
        
        // Debug logging - Foundation Model request
        print("🤖 DEBUG: Foundation Model story request initiated")
        print("🤖 DEBUG: AI Model Available: \(isAIModelAvailable)")
        
        // Only proceed if Foundation Model is available
        guard isAIModelAvailable else {
            print("🤖 DEBUG: Foundation Model not available - request cancelled")
            return
        }
        
        // Start the AI story generation process
        Task {
            await requestNewAIStory()
        }
    }
    
    private func requestNewAIStory() async {
        await MainActor.run {
            isGeneratingStory = true
        }
        
        print("🤖 DEBUG: Starting AI story generation...")
        
        if #available(macOS 26.0, *) {
            do {
                let newStory = try await AIStoryGenerator.shared.generateStory()
                
                // Debug logging - story returned
                print("🤖 DEBUG: AI story returned successfully")
                print("🤖 DEBUG: Story length: \(newStory.count) characters")
                print("🤖 DEBUG: Story preview (first 100 chars): \(String(newStory.prefix(100)))...")
                
                await MainActor.run {
                    // Update the story text with the new AI-generated story
                    generatedStory = newStory
                    storyText = newStory
                    isGeneratingStory = false
                }
                
            } catch {
                print("🤖 DEBUG: AI story generation failed with error: \(error)")
                
                await MainActor.run {
                    isGeneratingStory = false
                }
            }
        } else {
            print("🤖 DEBUG: macOS 26.0+ required for AI story generation")
            await MainActor.run {
                isGeneratingStory = false
            }
        }
    }
}