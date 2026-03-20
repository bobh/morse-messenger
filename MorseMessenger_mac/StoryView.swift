import SwiftUI

struct StoryView: View {
    @Binding var storyText: String
    @Binding var currentCharIndex: Int?
    @Binding var isGeneratingStory: Bool
    @Binding var showStory: Bool
    
    @State private var debugDisplayMode: Int = 0
    
    var body: some View {
        if showStory {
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
                    VStack(alignment: .leading, spacing: 15) {
                        // Story information
                        if !storyText.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("Story Length:")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text("\(storyText.count) characters")
                                        .font(.caption)
                                        .foregroundStyle(.primary)
                                        .fontWeight(.medium)
                                    Spacer()
                                    if let currentIndex = currentCharIndex {
                                        Text("Position: \(currentIndex)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }

                                if storyText.count > 50 {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Preview:")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text(String(storyText.prefix(80)) + "...")
                                            .font(.caption)
                                            .foregroundStyle(.primary)
                                            .italic()
                                    }
                                }
                            }
                            .padding(.bottom, 8)
                        }

                        // Main text with minimal bold highlighting for current character
                        if storyText.isEmpty {
                            Text("Loading story...")
                                .foregroundStyle(.gray)
                                .frame(maxWidth: .infinity, alignment: .center)
                        } else {
                            Text(createBoldText())
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(30) // Comfortable margins (30pt) inside the container
                    .background(Color(NSColor.windowBackgroundColor))
                    .clipShape(.rect(cornerRadius: 8))
                    .padding(8) // Outer padding
                }
            }
            .frame(minHeight: 200, maxHeight: .infinity)
            .background(Color(NSColor.controlBackgroundColor)) // SIMPLIFIED: System background color
            .clipShape(.rect(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
            )
        }
    }

    // Minimal bold highlighting - only bold attribute, no custom fonts or colors
    private func createBoldText() -> AttributedString {
        var attributedText = AttributedString(storyText)
        if !storyText.isEmpty {
            attributedText.foregroundColor = .primary
            attributedText.font = .body
        }
        if let currentCharIndex = currentCharIndex,
           currentCharIndex < attributedText.characters.count {
            let startIndex = attributedText.index(attributedText.startIndex, offsetByCharacters: currentCharIndex)
            let endIndex = attributedText.index(startIndex, offsetByCharacters: 1)

            // Only bold - no custom fonts, colors, or backgrounds
            attributedText[startIndex..<endIndex].inlinePresentationIntent = .stronglyEmphasized
        }

        return attributedText
    }
}
