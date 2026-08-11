import SwiftUI
@preconcurrency import AVFoundation

// @MainActor pins every method to the main actor.
// playMorseCharacter() is async and called from @MainActor (ContentView.playMorse).
// Without this, Swift hops playTone() off the main thread after the first sleep,
// causing a data race against initializeAudio() which writes engine/player on main.
@MainActor
@Observable
final class AudioEngine {
    // Audio components
    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?

    // Observer token for AVAudioEngineConfigurationChange
    private var configChangeObserver: NSObjectProtocol?

    // Pending auto-retry task when AVAudioEngine.start() fails at launch
    @ObservationIgnored private var pendingInitTask: Task<Void, Never>?

    // Audio properties
    private let sampleRate: Float = 44100.0
    private let reciprocalSampleRate: Float = 1.0 / 44100.0

    // Audio format - stored once; computed property was creating a new object on every call
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100.0, channels: 2)!

    // Bandpass filter coefficients
    var a1: Float = 1.23974
    var a2: Float = -0.53948
    var b0: Float = 0.1170
    var b1: Float = 0.0
    var b2: Float = -0.1170

    // Filter state
    private var x1: Float = 0.0
    private var x2: Float = 0.0
    private var y1: Float = 0.0
    private var y2: Float = 0.0
    
    // Morse code mapping - includes missing punctuation from iOS refactoring
    private let morseMap: [Character: String] = [
        "A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".", "F": "..-.",
        "G": "--.", "H": "....", "I": "..", "J": ".---", "K": "-.-", "L": ".-..",
        "M": "--", "N": "-.", "O": "---", "P": ".--.", "Q": "--.-", "R": ".-.",
        "S": "...", "T": "-", "U": "..-", "V": "...-", "W": ".--", "X": "-..-",
        "Y": "-.--", "Z": "--..",
        "1": ".----", "2": "..---", "3": "...--", "4": "....-", "5": ".....",
        "6": "-....", "7": "--...", "8": "---..", "9": "----.", "0": "-----",
        ".": ".-.-.-", ",": "--..--", "?": "..--..", " ": " ",
        ":": "---...", "\"": ".-..-.", "'": ".----.",
        "-": "-....-", "/": "-..-.", "(": "-.--.", ")": "-.--.-"
    ]
    
    init() {}
    
    func initializeAudio() {
        if let engine, engine.isRunning { return }

        // If the engine exists but stopped, reconnect its node and restart in place.
        // Apple requires reconnecting nodes after AVAudioEngineConfigurationChange;
        // reusing the same engine object avoids triggering a fresh config change.
        if let engine, let player {
            engine.connect(player, to: engine.mainMixerNode, format: format)
            engine.prepare()
            try? engine.start()
            if engine.isRunning { return }
        }

        // Full reinitialization: previous engine missing or restart failed.
        if let obs = configChangeObserver {
            NotificationCenter.default.removeObserver(obs)
            configChangeObserver = nil
        }
        engine?.stop()
        engine = nil
        player = nil

        let newEngine = AVAudioEngine()
        let newPlayer = AVAudioPlayerNode()
        newEngine.attach(newPlayer)
        newEngine.connect(newPlayer, to: newEngine.mainMixerNode, format: format)
        newEngine.prepare()

        do {
            try newEngine.start()
        } catch {
            // CoreAudio may not be ready immediately after app launch.
            // Schedule one auto-retry so the engine comes up without user intervention.
            pendingInitTask?.cancel()
            pendingInitTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(1))
                self?.pendingInitTask = nil
                self?.initializeAudio()
            }
            return
        }

        engine = newEngine
        player = newPlayer

        // When macOS changes audio hardware the engine stops automatically.
        // Reconnect and restart so playback recovers without user intervention.
        configChangeObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: newEngine,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.recoverAudioEngine()
            }
        }
    }

    private func recoverAudioEngine() {
        guard let engine, !engine.isRunning, let player else { return }
        engine.connect(player, to: engine.mainMixerNode, format: format)
        engine.prepare()
        try? engine.start()
    }

    func shutdownAudio() {
        pendingInitTask?.cancel()
        pendingInitTask = nil
        if let obs = configChangeObserver {
            NotificationCenter.default.removeObserver(obs)
            configChangeObserver = nil
        }
        engine?.stop()
        engine = nil
        player = nil
    }
    
    func playTone(duration: Double, frequency: Float, volume: Float) {
        guard let engine = engine, engine.isRunning, let player = player else {
            return
        }

        let frames = Int(sampleRate * Float(duration))
        
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)) else {
            return
        }
        
        buffer.frameLength = AVAudioFrameCount(frames)
        
        guard let channelData = buffer.floatChannelData else {
            return
        }

        let theta = 2.0 * Float.pi * frequency * reciprocalSampleRate
        let riseSamples = Int(0.005 * sampleRate) // 5 ms rise
        let fallSamples = Int(0.008 * sampleRate) // 8 ms fall

        for i in 0..<frames {
            let envelope = raisedCosineEnvelope(index: i, totalFrames: frames, rise: riseSamples, fall: fallSamples)
            let rawSample = sinf(theta * Float(i)) * volume * envelope
            let filteredSample = applyBandpassFilter(input: rawSample)

            channelData[0][i] = filteredSample
            channelData[1][i] = filteredSample
        }

        player.scheduleBuffer(buffer, completionHandler: nil)

        if !player.isPlaying {
            player.play()
        }
    }

    private func raisedCosineEnvelope(index: Int, totalFrames: Int, rise: Int, fall: Int) -> Float {
        let pi: Float = .pi // Single-precision π
        if index < rise {
            let phase = Float(index) / Float(rise)
            return 0.5 * (1 - cosf(pi * phase))
        } else if index >= totalFrames - fall {
            let phase = Float(totalFrames - index) / Float(fall)
            return 0.5 * (1 - cosf(pi * phase))
        } else {
            return 1.0
        }
    }
    
    private func applyBandpassFilter(input: Float) -> Float {
        return input
    }

    // Schedule a silent buffer so the player queue stays continuous between tones.
    private func scheduleSilence(duration: Double) {
        guard let player = player else { return }
        let frames = max(1, Int(sampleRate * Float(duration)))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)) else { return }
        buffer.frameLength = AVAudioFrameCount(frames)
        if let channelData = buffer.floatChannelData {
            for ch in 0..<Int(format.channelCount) {
                channelData[ch].update(repeating: 0, count: frames)
            }
        }
        player.scheduleBuffer(buffer, completionHandler: nil)
    }
    
    
    func calculateBiquadCoefficients(lowFreq: Float, highFreq: Float) {
        /*
        let fs = sampleRate
        let f0 = sqrt(lowFreq * highFreq)
        let Q = f0 / (highFreq - lowFreq)
        
        let omega = 2.0 * Float.pi * f0 / fs
        let cosOmega = cos(omega)
        let sinOmega = sin(omega)
        let alpha = sinOmega / (2.0 * Q)
        
        let a0 = 1.0 + alpha
        
        a1 = -2.0 * cosOmega / a0
        a2 = (1.0 - alpha) / a0
        b0 = alpha / a0
        b1 = 0.0
        b2 = -alpha / a0
        */
    }
    
    
    
    func stopPlayback() {
        player?.stop()
    }
    
    // Convert text to morse code
    func textToMorse(_ text: String) -> String {
        return text.uppercased().compactMap { morseMap[$0] }.joined(separator: " ")
    }
    
    // Play morse code for a character - implements proper PARIS timing.
    // All tone and silence buffers are scheduled synchronously so AVAudioPlayerNode's
    // audio thread handles precise element-level timing without per-element Task.sleep jitter.
    // A single sleep for the total character duration paces the main actor between characters.
    func playMorseCharacter(_ character: String, unit: Double, frequency: Float, volume: Float) async {
        let char = character.uppercased().first ?? " "

        guard let code = morseMap[char] else {
            // Unknown character - pause for 3 units
            try? await Task.sleep(nanoseconds: UInt64(unit * 3 * 1_000_000_000))
            return
        }

        if Task.isCancelled { return }

        var totalDuration: Double = 0

        for (index, symbol) in code.enumerated() {
            if Task.isCancelled { return }

            if symbol == "." {
                playTone(duration: unit, frequency: frequency, volume: volume)
                totalDuration += unit
            } else if symbol == "-" {
                playTone(duration: unit * 3, frequency: frequency, volume: volume)
                totalDuration += unit * 3
            } else {
                continue
            }

            // Inter-element silence buffer (1 unit) - not after the last element
            if index < code.count - 1 {
                scheduleSilence(duration: unit)
                totalDuration += unit
            }
        }

        // Inter-character pause as silence buffer (3 units per PARIS standard)
        scheduleSilence(duration: unit * 3)
        totalDuration += unit * 3

        // Single sleep for the full character duration
        try? await Task.sleep(nanoseconds: UInt64(totalDuration * 1_000_000_000))
    }
}
