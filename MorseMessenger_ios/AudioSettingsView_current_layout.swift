import SwiftUI

struct AudioSettingsView: View {
    @ObservedObject var audioEngine: AudioEngine
    @Binding var morseSpeed: Double
    @Binding var volume: Float
    @Binding var frequency: Float
    
    // Debouncing state
    @State private var lastParameterChangeTime = Date()
    @State private var debounceTimer: Timer?
    
    var body: some View {
        // Compact horizontal sliders
        VStack(spacing: 12) {
                // Speed slider - compact
                VStack(spacing: 4) {
                    HStack {
                        Text("Speed")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Spacer()
                        Text("\(Int(morseSpeed)) WPM")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Slider(value: $morseSpeed, in: 5...30, step: 1)
                        .tint(.blue)
                        .onChange(of: morseSpeed) { _, _ in
                            debounceParameterChange()
                        }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(.quaternary, lineWidth: 0.5)
                )
                
                // Volume slider - compact
                VStack(spacing: 4) {
                    HStack {
                        Text("Volume")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Spacer()
                        Text("\(Int(volume * 100))%")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Slider(value: $volume, in: 0...1, step: 0.1)
                        .tint(.green)
                        .onChange(of: volume) { _, _ in
                            debounceParameterChange()
                        }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(.quaternary, lineWidth: 0.5)
                )
                
                // Frequency slider - compact
                VStack(spacing: 4) {
                    HStack {
                        Text("Frequency")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Spacer()
                        Text("\(Int(frequency)) Hz")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Slider(value: $frequency, in: 300...1200, step: 50)
                        .tint(.orange)
                        .onChange(of: frequency) { _, _ in
                            debounceParameterChange()
                        }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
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