import SwiftUI

extension View {
    @ViewBuilder func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}

struct StoryLine {
    let id: String
    let styledText: AttributedString
    let range: Range<Int>
}

struct StoryView: View {
    var storyManager: StoryManager
    @Binding var showStory: Bool
    @Binding var currentCharIndex: Int?

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    /// Caps the text column at a readable measure. Left unbounded on iPhone, where
    /// the screen is already narrower than this.
    private var readableWidth: CGFloat? { isRegularWidth ? 760 : nil }

    var body: some View {
        if showStory {
            ScrollViewReader { proxy in
                ScrollView {
                    if storyManager.isGeneratingStory {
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
                                .stroke(.quaternary, lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
                        .padding(.horizontal)
                        .transition(.scale.combined(with: .opacity))
                    } else {
                        VStack(alignment: .leading, spacing: 15) {
                            // Story information
                            if !storyManager.storyText.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text("Story Length:")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                        Text("\(storyManager.storyText.count) characters")
                                            .font(.caption)
                                            .foregroundColor(.primary)
                                            .fontWeight(.medium)
                                        Spacer()
                                    }

                                    // Redundant on iPad, where the whole story is
                                    // already on screen right below this.
                                    if storyManager.storyText.count > 50 && !isRegularWidth {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Preview:")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                            Text(String(storyManager.storyText.prefix(80)) + "...")
                                                .font(.caption)
                                                .foregroundColor(.primary)
                                                .italic()
                                                .lineLimit(2)
                                        }
                                    }
                                }
                                .padding(.bottom, 8)
                            }

                            // Main text with minimal bold highlighting for current character
                            if storyManager.storyText.isEmpty {
                                Text("Loading story...")
                                    .foregroundColor(.gray)
                                    .frame(maxWidth: .infinity, alignment: .center)
                            } else {
                                Text(createBoldText())
                                    .font(isRegularWidth ? .title3 : .body)
                                    .lineSpacing(isRegularWidth ? 6 : 0)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(30)
                        .frame(maxWidth: readableWidth, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: isRegularWidth ? .center : .leading)
                        .background(Color(UIColor.systemBackground))
                        .cornerRadius(8)
                        .padding(8)
                    }
                }
                .frame(minHeight: 200, maxHeight: .infinity)
                .background(Color(UIColor.systemBackground)) // SIMPLIFIED: System background color
                .cornerRadius(16)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                )
                .padding(.horizontal)
                .onChange(of: currentCharIndex) { }
                .onAppear {
                    if storyManager.storySource == .aiGenerated && !storyManager.aiModelAvailable {
                        storyManager.storySource = .textFiles
                    }
                }
            }
        }
    }

    // Minimal bold highlighting - only bold attribute, no custom fonts or colors
    private func createBoldText() -> AttributedString {
        var attributedText = AttributedString(storyManager.storyText)

        // Apply bold to current character only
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