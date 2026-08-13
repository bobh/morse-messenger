import SwiftUI

/// One transport control in the player's button group.
///
/// The button owns its own press-animation state, so a tap invalidates only this
/// view rather than the whole player. The icon is supplied as a view builder so
/// that continuously animated icons can stay isolated leaf views — see the note
/// at the top of `MorsePlayerView.swift` for why that matters here.
struct MorseActionButton<Icon: View>: View {
    let title: String
    let tint: Color
    /// Haptic played on tap, or `nil` for a silent button.
    let feedback: SensoryFeedback?
    let accessibilityDescription: String
    let accessibilityGuidance: String
    @ViewBuilder let icon: () -> Icon
    let action: () -> Void

    @State private var isPressed = false
    @State private var pressCount = 0

    var body: some View {
        Button {
            pressCount += 1

            Task {
                withAnimation(.easeInOut(duration: 0.1)) { isPressed = true }
                try? await Task.sleep(for: .seconds(0.1))
                withAnimation(.easeInOut(duration: 0.1)) { isPressed = false }
            }

            action()
        } label: {
            VStack(spacing: 4) {
                icon()

                Text(title)
                    .font(.caption)
                    .fontWeight(.medium)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
        .buttonStyle(.borderedProminent)
        .tint(tint)
        .scaleEffect(isPressed ? 0.95 : 1.0)
        .frame(minHeight: 44)
        .sensoryFeedback(trigger: pressCount) { _, _ in feedback }
        .accessibilityLabel(accessibilityDescription)
        .accessibilityHint(accessibilityGuidance)
    }
}
