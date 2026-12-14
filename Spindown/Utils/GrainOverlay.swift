import SwiftUI

struct GrainOverlay: ViewModifier {
    let opacity: Double

    init(opacity: Double = 0.01) {
        self.opacity = opacity
    }

    func body(content: Content) -> some View {
        content.overlay(
            Canvas { context, size in
                // Simple noise using small rectangles
                let step: CGFloat = 1.0
                for x in stride(from: 0, to: size.width, by: step) {
                    for y in stride(from: 0, to: size.height, by: step) {
                        let brightness = Double.random(in: 0...1)
                        context.fill(
                            Path(CGRect(x: x, y: y, width: step, height: step)),
                            with: .color(Color.white.opacity(brightness))
                        )
                    }
                }
            }
            .opacity(opacity)
            .allowsHitTesting(false)
            .drawingGroup()
        )
    }
}

extension View {
    func grainOverlay(opacity: Double = 0.01) -> some View {
        modifier(GrainOverlay(opacity: opacity))
    }
}
