import SwiftUI

struct VerticalRangeSlider: View {
    @Binding var range: ClosedRange<Float>
    let bounds: ClosedRange<Float>
    let onEditingChanged: (Bool) -> Void
    
    @State private var lowThumbOffset: CGFloat = 0
    @State private var highThumbOffset: CGFloat = 0
    @State private var isDraggingLow = false
    @State private var isDraggingHigh = false
    @State private var lowThumbPressed = false
    @State private var highThumbPressed = false
    
    private let thumbSize: CGFloat = 24
    private let trackWidth: CGFloat = 6
    
    init(range: Binding<ClosedRange<Float>>, in bounds: ClosedRange<Float>, onEditingChanged: @escaping (Bool) -> Void = { _ in }) {
        self._range = range
        self.bounds = bounds
        self.onEditingChanged = onEditingChanged
    }
    
    var body: some View {
        GeometryReader { geometry in
            let height = geometry.size.height
            let centerX = geometry.size.width / 2
            
            ZStack {
                trackBackground(height: height)
                activeRangeTrack(centerX: centerX)
                lowThumb(centerX: centerX, height: height)
                highThumb(centerX: centerX, height: height)
            }
            .onAppear {
                updateThumbPositions(height: height)
            }
            .onChange(of: range) {
                updateThumbPositions(height: height)
            }
        }
    }
    
    private func trackBackground(height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: trackWidth / 2)
            .fill(.ultraThinMaterial)
            .frame(width: trackWidth, height: height)
            .overlay(
                RoundedRectangle(cornerRadius: trackWidth / 2)
                    .stroke(.quaternary, lineWidth: 0.5)
            )
    }
    
    private func activeRangeTrack(centerX: CGFloat) -> some View {
        let trackHeight = abs(highThumbOffset - lowThumbOffset)
        let centerY = (lowThumbOffset + highThumbOffset) / 2
        
        return RoundedRectangle(cornerRadius: trackWidth / 2)
            .fill(.blue.gradient)
            .frame(width: trackWidth, height: trackHeight)
            .position(x: centerX, y: centerY)
            .animation(.easeInOut(duration: 0.1), value: lowThumbOffset)
            .animation(.easeInOut(duration: 0.1), value: highThumbOffset)
    }
    
    private func lowThumb(centerX: CGFloat, height: CGFloat) -> some View {
        thumbView(color: .blue, pressed: lowThumbPressed)
            .position(x: centerX, y: lowThumbOffset)
            .gesture(lowThumbGesture(height: height))
    }
    
    private func highThumb(centerX: CGFloat, height: CGFloat) -> some View {
        thumbView(color: .orange, pressed: highThumbPressed)
            .position(x: centerX, y: highThumbOffset)
            .gesture(highThumbGesture(height: height))
    }
    
    private func thumbView(color: Color, pressed: Bool) -> some View {
        Circle()
            .fill(.regularMaterial)
            .frame(width: thumbSize, height: thumbSize)
            .overlay(
                Circle()
                    .stroke(color, lineWidth: 2)
                    .scaleEffect(pressed ? 1.2 : 1.0)
            )
            .overlay(
                Circle()
                    .fill(color)
                    .frame(width: 6, height: 6)
                    .scaleEffect(pressed ? 1.3 : 1.0)
            )
            .scaleEffect(pressed ? 1.1 : 1.0)
            .shadow(color: color.opacity(pressed ? 0.4 : 0.2), radius: pressed ? 6 : 3)
            .animation(.easeInOut(duration: 0.1), value: pressed)
    }
    
    private func lowThumbGesture(height: CGFloat) -> some Gesture {
        DragGesture()
            .onChanged { value in
                handleLowThumbDrag(value: value, height: height)
            }
            .onEnded { _ in
                isDraggingLow = false
                lowThumbPressed = false
                onEditingChanged(false)
            }
    }
    
    private func highThumbGesture(height: CGFloat) -> some Gesture {
        DragGesture()
            .onChanged { value in
                handleHighThumbDrag(value: value, height: height)
            }
            .onEnded { _ in
                isDraggingHigh = false
                highThumbPressed = false
                onEditingChanged(false)
            }
    }
    
    private func handleLowThumbDrag(value: DragGesture.Value, height: CGFloat) {
        if !isDraggingLow {
            isDraggingLow = true
            lowThumbPressed = true
            onEditingChanged(true)
        }
        
        let newOffset = value.location.y
        let minOffset = thumbSize / 2
        let maxOffset = highThumbOffset - thumbSize
        let clampedOffset = max(minOffset, min(maxOffset, newOffset))
        lowThumbOffset = clampedOffset
        
        let normalizedValue = (height - clampedOffset - thumbSize/2) / (height - thumbSize)
        let logMin = log10(bounds.lowerBound)
        let logMax = log10(bounds.upperBound)
        let logValue = pow(10, logMin + Float(normalizedValue) * (logMax - logMin))
        
        // Ensure valid range bounds
        let newLowerBound = min(logValue, range.upperBound)
        let newUpperBound = max(logValue, range.upperBound)
        if newLowerBound <= newUpperBound {
            range = newLowerBound...newUpperBound
        }
    }
    
    private func handleHighThumbDrag(value: DragGesture.Value, height: CGFloat) {
        if !isDraggingHigh {
            isDraggingHigh = true
            highThumbPressed = true
            onEditingChanged(true)
        }
        
        let newOffset = value.location.y
        let minOffset = max(thumbSize/2, lowThumbOffset + thumbSize)
        let maxOffset = height - thumbSize/2
        let clampedOffset = max(minOffset, min(maxOffset, newOffset))
        highThumbOffset = clampedOffset
        
        let normalizedValue = (height - clampedOffset - thumbSize/2) / (height - thumbSize)
        let logMin = log10(bounds.lowerBound)
        let logMax = log10(bounds.upperBound)
        let logValue = pow(10, logMin + Float(normalizedValue) * (logMax - logMin))
        
        // Ensure valid range bounds
        let newLowerBound = min(range.lowerBound, logValue)
        let newUpperBound = max(range.lowerBound, logValue)
        if newLowerBound <= newUpperBound {
            range = newLowerBound...newUpperBound
        }
    }
    
    private func updateThumbPositions(height: CGFloat) {
        let logLow = log10(range.lowerBound)
        let logHigh = log10(range.upperBound)
        let logBoundsLow = log10(bounds.lowerBound)
        let logBoundsHigh = log10(bounds.upperBound)
        let logRange = logBoundsHigh - logBoundsLow
        
        let lowNormalized = (logLow - logBoundsLow) / logRange
        let highNormalized = (logHigh - logBoundsLow) / logRange
        
        let availableHeight = height - thumbSize
        let halfThumb = thumbSize / 2
        
        lowThumbOffset = height - (CGFloat(lowNormalized) * availableHeight) - halfThumb
        highThumbOffset = height - (CGFloat(highNormalized) * availableHeight) - halfThumb
    }
}