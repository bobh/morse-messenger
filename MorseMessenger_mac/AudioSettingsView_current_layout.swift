import SwiftUI

struct AudioSettingsView: View {
    @Binding var wpm: Double
    @Binding var volume: Float
    @Binding var frequency: Float
    @ObservedObject var audioEngine: AudioEngine
    
    // Debouncing state
    @State private var lastParameterChangeTime = Date()
    @State private var debounceTimer: Timer?
    
    var body: some View {
        HStack(spacing: 15) {
            // Speed slider - compact
            VStack(spacing: 4) {
                HStack {
                    Text("Speed")
                        .font(.caption)
                        .fontWeight(.medium)
                    Spacer()
                    Text("\(Int(wpm)) WPM")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(.blue)
                }
                Slider(value: $wpm, in: 5...30)
                    .tint(.blue)
                    .onChange(of: wpm) { _, _ in
                        debounceParameterChange()
                    }
            }
            .frame(width: 125)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 6))
            
            // Volume slider - compact
            VStack(spacing: 4) {
                HStack {
                    Text("Volume")
                        .font(.caption)
                        .fontWeight(.medium)
                    Spacer()
                    Text(String(format: "%.0f%%", volume * 100))
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(.green)
                }
                Slider(value: $volume, in: 0...1)
                    .tint(.green)
                    .onChange(of: volume) { _, _ in
                        debounceParameterChange()
                    }
            }
            .frame(width: 125)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 6))
            
            // Frequency slider - compact
            VStack(spacing: 4) {
                HStack {
                    Text("Frequency")
                        .font(.caption)
                        .fontWeight(.medium)
                    Spacer()
                    Text("\(Int(frequency)) Hz")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(.orange)
                }
                Slider(value: $frequency, in: 600...1000)
                    .tint(.orange)
                    .onChange(of: frequency) { _, _ in
                        debounceParameterChange()
                    }
            }
            .frame(width: 125)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 6))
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