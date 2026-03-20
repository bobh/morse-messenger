import SwiftUI

struct PaperBackgroundView: View {
    var body: some View {
        // Simple solid background - no effects that might interfere with text visibility
        Color.white
    }
}

// Custom noise texture view to create paper-like texture - iOS version
struct NoiseTextureView: UIViewRepresentable {
    func makeUIView(context: Context) -> NoiseView {
        return NoiseView()
    }
    
    func updateUIView(_ uiView: NoiseView, context: Context) {
        uiView.setNeedsDisplay()
    }
    
    class NoiseView: UIView {
        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear
            isOpaque = false
        }
        
        required init?(coder: NSCoder) {
            super.init(coder: coder)
            backgroundColor = .clear
            isOpaque = false
        }
        
        override func draw(_ rect: CGRect) {
            super.draw(rect)
            
            guard let context = UIGraphicsGetCurrentContext() else { return }
            
            // Create noise pattern
            let width = Int(bounds.width)
            let height = Int(bounds.height)
            
            context.saveGState()
            
            // Generate random noise pattern for paper texture
            for _ in 0..<(width * height / 50) { // Adjust density as needed
                let x = CGFloat.random(in: 0..<bounds.width)
                let y = CGFloat.random(in: 0..<bounds.height)
                let brightness = CGFloat.random(in: 0.3...0.7)
                let size = CGFloat.random(in: 0.5...1.5)
                
                context.setFillColor(UIColor(white: brightness, alpha: 1.0).cgColor)
                context.fillEllipse(in: CGRect(x: x, y: y, width: size, height: size))
            }
            
            // Add some fiber-like strokes for paper texture
            for _ in 0..<20 {
                let startX = CGFloat.random(in: 0..<bounds.width)
                let startY = CGFloat.random(in: 0..<bounds.height)
                let endX = startX + CGFloat.random(in: -30...30)
                let endY = startY + CGFloat.random(in: -30...30)
                let brightness = CGFloat.random(in: 0.4...0.6)
                
                context.setStrokeColor(UIColor(white: brightness, alpha: 0.1).cgColor)
                context.setLineWidth(0.5)
                context.move(to: CGPoint(x: startX, y: startY))
                context.addLine(to: CGPoint(x: endX, y: endY))
                context.strokePath()
            }
            
            context.restoreGState()
        }
    }
}

// Preview
struct PaperBackgroundView_Previews: PreviewProvider {
    static var previews: some View {
        PaperBackgroundView()
            .frame(width: 350, height: 600)
            .cornerRadius(16)
            .shadow(radius: 10)
            .previewLayout(.sizeThatFits)
    }
}