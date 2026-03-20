import SwiftUI

struct AudioSettingsView: View {
    var audioEngine: AudioEngine
    @Binding var morseSpeed: Double
    @Binding var volume: Float
    @Binding var frequency: Float
    
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    
    // Debouncing state
    @State private var lastParameterChangeTime = Date()
    @State private var debounceTimer: Timer?
    
    var body: some View {
        // Compact horizontal sliders
        VStack(spacing: 16) {
                // Speed slider - compact
                VStack(spacing: 8) {
                    HStack {
                        Text("Speed")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                        Spacer()
                        Text("\(Int(morseSpeed)) WPM")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                    }
                    
                    Slider(value: $morseSpeed, in: 5...30, step: 1)
                        .tint(.blue)
                        .onChange(of: morseSpeed) { _, _ in
                            debounceParameterChange()
                        }
                        .accessibilityLabel("Morse code speed")
                        .accessibilityValue("\(Int(morseSpeed)) words per minute")
                        .accessibilityHint("Adjusts the playback speed of morse code from 5 to 30 words per minute")
                }
                .padding(.horizontal)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(.quaternary, lineWidth: 0.5)
                )
                
                // Volume slider - compact
                VStack(spacing: 8) {
                    HStack {
                        Text("Volume")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                        Spacer()
                        Text("\(Int(volume * 100))%")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                    }
                    
                    Slider(value: $volume, in: 0...1, step: 0.1)
                        .tint(.green)
                        .onChange(of: volume) { _, _ in
                            debounceParameterChange()
                        }
                        .accessibilityLabel("Audio volume")
                        .accessibilityValue("\(Int(volume * 100)) percent")
                        .accessibilityHint("Controls the volume level of morse code audio playback")
                }
                .padding(.horizontal)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(.quaternary, lineWidth: 0.5)
                )
                
                // Frequency slider - compact
                VStack(spacing: 8) {
                    HStack {
                        Text("Tone")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                        Spacer()
                        Text("\(Int(frequency)) Hz")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                    }
                    
                    Slider(value: $frequency, in: 300...1200, step: 50)
                        .tint(.orange)
                        .onChange(of: frequency) { _, _ in
                            debounceParameterChange()
                        }
                        .accessibilityLabel("Morse code frequency")
                        .accessibilityValue("\(Int(frequency)) hertz")
                        .accessibilityHint("Adjusts the tone frequency of morse code beeps from 300 to 1200 hertz")
                }
                .padding(.horizontal)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(.quaternary, lineWidth: 0.5)
                )
        }
    }
    
    // Debounce parameter changes to prevent audio glitches
    private func debounceParameterChange() {
        debounceTimer?.invalidate()
        debounceTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: false) { _ in
            lastParameterChangeTime = Date()
            // Trigger any additional parameter stabilization logic here if needed
        }
    }
}