import MomentFeatures
import SwiftUI

/// Confetti, snow or hearts behind the home screen, by kind of frame. 일반 has none, and none falls with "움직임 줄이기".
struct Falling: View {
    let ambience: AmbienceModel

    var body: some View {
        if ambience.particles != nil {
            TimelineView(.animation(minimumInterval: 1 / 60)) { time in
                Canvas { canvas, size in
                    for item in ambience.particleFrame(after: 1 / 60) { draw(item, on: canvas, size) }
                    _ = time.date
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .transition(.opacity)
        }
    }

    private func draw(_ item: Particles.Item, on canvas: GraphicsContext, _ size: CGSize) {
        var canvas = canvas
        canvas.translateBy(x: item.x * size.width, y: item.y * size.height)
        canvas.rotate(by: .radians(item.angle))
        canvas.opacity = item.opacity
        canvas.fill(path(item), with: .color(Color(hex: item.color)))
    }

    private func path(_ item: Particles.Item) -> Path {
        let r = item.size
        switch item.shape {
        case .circle: return Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
        case .petal: return Path(ellipseIn: CGRect(x: -r, y: -0.6 * r, width: 2 * r, height: 1.2 * r))
        case .paper(let height): return Path(CGRect(x: -r / 2, y: -height / 2, width: r, height: height))
        case .heart:
            return Path { p in
                p.move(to: CGPoint(x: 0, y: r * 0.4))
                p.addCurve(to: CGPoint(x: 0, y: -r * 0.2), control1: CGPoint(x: -r * 0.8, y: -r * 0.1), control2: CGPoint(x: -r * 0.3, y: -r * 0.6))
                p.addCurve(to: CGPoint(x: 0, y: r * 0.4), control1: CGPoint(x: r * 0.3, y: -r * 0.6), control2: CGPoint(x: r * 0.8, y: -r * 0.1))
            }
        case .star:
            return Path { p in
                for n in 0..<8 {
                    let way = Double(n) * .pi / 4, far = n % 2 == 0 ? r : r / 4
                    let point = CGPoint(x: sin(way) * far, y: -cos(way) * far)
                    if n == 0 { p.move(to: point) } else { p.addLine(to: point) }
                }
                p.closeSubpath()
            }
        }
    }
}
