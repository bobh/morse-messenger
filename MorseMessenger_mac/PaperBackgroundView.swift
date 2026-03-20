import SwiftUI

struct PaperBackgroundView: View {
    var body: some View {
        ZStack {
            // Base paper color - subtle off-white/cream
            Color(red: 253/255, green: 253/255, blue: 248/255) // #FDFDF8
            
            // Gentle gradient mimicking natural light on paper
            LinearGradient(
                gradient: Gradient(colors: [
                    Color(red: 255/255, green: 255/255, blue: 250/255).opacity(0.8),
                    Color(red: 250/255, green: 249/255, blue: 245/255).opacity(0.4)
                ]),
                startPoint: .top,
                endPoint: .bottom
            )
            
            // Paper texture overlay using noise pattern
            NoiseTextureView()
                .opacity(0.03)
                .blendMode(.multiply)
            
            // Optional aged/vintage paper effect - slight yellowing at edges
            RadialGradient(
                gradient: Gradient(colors: [
                    Color.clear,
                    Color(red: 240/255, green: 230/255, blue: 200/255).opacity(0.05)
                ]),
                center: .center,
                startRadius: 100,
                endRadius: 400
            )
            
            // Subtle vignette effect for depth
            RadialGradient(
                gradient: Gradient(colors: [
                    Color.clear,
                    Color.black.opacity(0.02)
                ]),
                center: .center,
                startRadius: 200,
                endRadius: 500
            )
        }
    }
}

// Custom noise texture view to create paper-like texture
struct NoiseTextureView: NSViewRepresentable {
    func makeNSView(context: Context) -> NoiseView {
        return NoiseView()
    }
    
    func updateNSView(_ nsView: NoiseView, context: Context) {
        nsView.setNeedsDisplay(nsView.bounds)
    }
    
    class NoiseView: NSView {
        override init(frame frameRect: NSRect) {
            super.init(frame: frameRect)
            wantsLayer = true
        }
        
        required init?(coder: NSCoder) {
            super.init(coder: coder)
            wantsLayer = true
        }
        
        override func draw(_ dirtyRect: NSRect) {
            super.draw(dirtyRect)
            
            guard let context = NSGraphicsContext.current?.cgContext else { return }
            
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
                
                context.setFillColor(NSColor(white: brightness, alpha: 1.0).cgColor)
                context.fillEllipse(in: CGRect(x: x, y: y, width: size, height: size))
            }
            
            // Add some fiber-like strokes for paper texture
            for _ in 0..<20 {
                let startX = CGFloat.random(in: 0..<bounds.width)
                let startY = CGFloat.random(in: 0..<bounds.height)
                let endX = startX + CGFloat.random(in: -30...30)
                let endY = startY + CGFloat.random(in: -30...30)
                let brightness = CGFloat.random(in: 0.4...0.6)
                
                context.setStrokeColor(NSColor(white: brightness, alpha: 0.1).cgColor)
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
            .frame(width: 600, height: 400)
            .clipShape(.rect(cornerRadius: 16))
            .shadow(radius: 10)
    }
}