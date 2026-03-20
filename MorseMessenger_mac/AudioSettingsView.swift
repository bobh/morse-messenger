import SwiftUI

struct AudioSettingsView: View {
    @Binding var wpm: Double
    @Binding var volume: Float
    @Binding var frequency: Float
    var audioEngine: AudioEngine
    
    // Debouncing state
    @State private var lastParameterChangeTime = Date()
    @State private var debounceTask: Task<Void, Never>?
    
    var body: some View {
        HStack(spacing: 16) {
            // Speed slider - compact
            VStack(spacing: 4) {
                HStack {
                    Text("Speed")
                        .font(.caption)
                        .fontWeight(.medium)
                    Spacer()
                    Text("\(Int(wpm)) WPM")
                        .font(.subheadline)
                        .bold()
                        .foregroundStyle(.blue)
                }
                Slider(value: $wpm, in: 5...30)
                    .tint(.blue)
                    .onChange(of: wpm) { _, _ in
                        debounceParameterChange()
                    }
                    .accessibilityLabel("Morse code speed")
                    .accessibilityValue("\(Int(wpm)) words per minute")
                    .accessibilityHint("Adjusts the playback speed of morse code from 5 to 30 words per minute")
            }
            .frame(width: 125)
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
            
            // Volume slider - compact
            VStack(spacing: 4) {
                HStack {
                    Text("Volume")
                        .font(.caption)
                        .fontWeight(.medium)
                    Spacer()
                    Text(String(format: "%.0f%%", volume * 100))
                        .font(.subheadline)
                        .bold()
                        .foregroundStyle(.green)
                }
                Slider(value: $volume, in: 0...1)
                    .tint(.green)
                    .onChange(of: volume) { _, _ in
                        debounceParameterChange()
                    }
                    .accessibilityLabel("Audio volume")
                    .accessibilityValue("\(Int(volume * 100)) percent")
                    .accessibilityHint("Controls the volume level of morse code audio playback")
            }
            .frame(width: 125)
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
            
            // Frequency slider - compact
            VStack(spacing: 4) {
                HStack {
                    Text("Tone")
                        .font(.caption)
                        .fontWeight(.medium)
                    Spacer()
                    Text("\(Int(frequency)) Hz")
                        .font(.subheadline)
                        .bold()
                        .foregroundStyle(.orange)
                }
                Slider(value: $frequency, in: 600...1000)
                    .tint(.orange)
                    .onChange(of: frequency) { _, _ in
                        debounceParameterChange()
                    }
                    .accessibilityLabel("Morse code frequency")
                    .accessibilityValue("\(Int(frequency)) hertz")
                    .accessibilityHint("Adjusts the tone frequency of morse code beeps from 600 to 1000 hertz")
            }
            .frame(width: 125)
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
        }
    }
    
    // Debounce parameter changes to prevent audio glitches
    private func debounceParameterChange() {
        debounceTask?.cancel()
        debounceTask = Task {
            try? await Task.sleep(for: .seconds(0.1))
            guard !Task.isCancelled else { return }
            lastParameterChangeTime = Date()
            // Trigger any additional parameter stabilization logic here if needed
        }
    }
}