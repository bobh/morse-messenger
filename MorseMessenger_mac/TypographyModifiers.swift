import SwiftUI

// Custom view modifier for enhanced typography
struct EnhancedTypography: ViewModifier {
    let baseSize: CGFloat
    let lineHeightMultiple: CGFloat
    
    init(baseSize: CGFloat = 17, lineHeightMultiple: CGFloat = 1.6) {
        self.baseSize = baseSize
        self.lineHeightMultiple = lineHeightMultiple
    }
    
    func body(content: Content) -> some View {
        content
            .font(.custom("Avenir Next", size: baseSize))
            .lineSpacing(baseSize * (lineHeightMultiple - 1.0))
            .kerning(0.2) // Slight letter spacing for better readability
    }
}

// Custom view modifier for typewriter/old-school typography
struct TypewriterTypography: ViewModifier {
    let baseSize: CGFloat
    let lineHeightMultiple: CGFloat
    
    init(baseSize: CGFloat = 16, lineHeightMultiple: CGFloat = 1.8) {
        self.baseSize = baseSize
        self.lineHeightMultiple = lineHeightMultiple
    }
    
    func body(content: Content) -> some View {
        content
            .font(.custom("Courier New", size: baseSize))
            .lineSpacing(baseSize * (lineHeightMultiple - 1.0))
            .kerning(0.5) // Slightly more spacing for monospace clarity
    }
}

// Extension to make it easier to use
extension View {
    func enhancedTypography(size: CGFloat = 17, lineHeight: CGFloat = 1.6) -> some View {
        self.modifier(EnhancedTypography(baseSize: size, lineHeightMultiple: lineHeight))
    }
    
    func typewriterTypography(size: CGFloat = 16, lineHeight: CGFloat = 1.8) -> some View {
        self.modifier(TypewriterTypography(baseSize: size, lineHeightMultiple: lineHeight))
    }
}

// Custom paragraph style for better text flow
struct ParagraphStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    func paragraphStyle() -> some View {
        self.modifier(ParagraphStyle())
    }
}