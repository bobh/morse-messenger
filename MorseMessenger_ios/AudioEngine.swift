import SwiftUI
import AVFoundation

@MainActor
@Observable
final class AudioEngine {
    // Audio components
    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?
    private var audioRouteObserver: NSObjectProtocol?

    // Audio properties
    private let sampleRate: Float = 44100.0
    private let reciprocalSampleRate: Float = 1.0 / 44100.0

    // Audio format
    private var format: AVAudioFormat {
        return AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 2)!
    }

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
    
    // Morse code mapping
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
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
            
            let newEngine = AVAudioEngine()
            let newPlayer = AVAudioPlayerNode()
            
            newEngine.attach(newPlayer)
            newEngine.connect(newPlayer, to: newEngine.outputNode, format: format)
            
            try newEngine.start()
            
            engine = newEngine
            player = newPlayer
            
            setupAudioRouteChangeMonitoring()
            
            _ = validateAudioRouting(newEngine)
        } catch {
            handleAudioEngineError(error)
        }
    }
    
    func shutdownAudio() {
        audioRouteObserver.map(NotificationCenter.default.removeObserver)
        audioRouteObserver = nil
        
        engine?.stop()
        engine = nil
        player = nil
    }
    
    private func setupAudioRouteChangeMonitoring() {
        audioRouteObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleAudioRouteChange()
            }
        }
    }
    
    private func handleAudioRouteChange() {
        guard let currentEngine = engine else { return }
        
        if !validateAudioRouting(currentEngine) {
            shutdownAudio()
            initializeAudio()
        }
    }
    
    private func validateAudioRouting(_ audioEngine: AVAudioEngine) -> Bool {
        guard audioEngine.isRunning,
              player != nil,
              let outputNode = audioEngine.outputNode as AVAudioNode?,
              outputNode.engine == audioEngine else {
            return false
        }
        
        return true
    }
    
    private func handleAudioEngineError(_ error: Error) {
        // Audio engine error occurred
    }
    
    func playTone(duration: Double, frequency: Float, volume: Float) {
        guard engine != nil, let player = player else {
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
