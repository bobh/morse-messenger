import SwiftUI

/// The control column shown alongside the story on regular-width layouts (iPad).
///
/// It reuses `MorsePlayerView` and `AudioSettingsView` unchanged — only the button
/// arrangement differs, which the player exposes as `buttonColumns`. Keeping one
/// implementation for both size classes means iPhone and iPad can't drift apart.
struct ControlRail: View {
    @Bindable var storyManager: StoryManager
    var audioEngine: AudioEngine
    @Binding var showStory: Bool
    @Binding var isPlaying: Bool
    @Binding var morseSpeed: Double
    @Binding var frequency: Float
    @Binding var volume: Float
    @Binding var morseBeating: Bool

    let onPlayStop: () -> Void
    let onExit: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                MorsePlayerView(
                    storyManager: storyManager,
                    audioEngine: audioEngine,
                    showStory: $showStory,
                    isPlaying: $isPlaying,
                    morseSpeed: $morseSpeed,
                    frequency: $frequency,
                    volume: $volume,
                    morseBeating: $morseBeating,
                    buttonColumns: 2,
                    onPlayStop: onPlayStop,
                    onExit: onExit
                )

                AudioSettingsView(
                    audioEngine: audioEngine,
                    morseSpeed: $morseSpeed,
                    volume: $volume,
                    frequency: $frequency
                )
            }
            .padding(.bottom, 8)
        }
        .scrollIndicators(.hidden)
    }
}
