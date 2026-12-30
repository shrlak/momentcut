import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// The drawing over the strip while 낙서 is open, and the surface that takes the finger or the pencil.
struct EditDrawing: View {
    let model: EditModel
    let size: CGSize
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        // Two pixels per point are enough for a stroke, and a third fewer to draw at every move.
        let scale = min(2, displayScale)
        let picture = model.doodle(width: Int(size.width * scale), height: Int(size.height * scale)).bitmap
        ZStack {
            if let picture { Image(decorative: picture, scale: 1).resizable().interpolation(.high) }
            pad
        }
        .frame(width: size.width, height: size.height)
    }

    #if os(iOS)
    private var pad: some View { DrawingPad(model: model) }
    #else
    private var pad: some View {
        Color.clear.contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let from = part(value.startLocation), at = part(value.location), time = value.time.timeIntervalSinceReferenceDate
                    if !isDrawing { isDrawing = true; model.startStroke(finger: 0, x: from.x, y: from.y, time: time) }
                    model.moveStroke(finger: 0, x: at.x, y: at.y, time: time)
                }
                .onEnded { _ in isDrawing = false; model.endStroke(finger: 0) })
            .accessibilityElement()
            .accessibilityLabel(L("그리는 곳"))
    }
    @State private var isDrawing = false
    private func part(_ point: CGPoint) -> (x: Double, y: Double) { (Double(point.x / max(1, size.width)), Double(point.y / max(1, size.height))) }
    #endif
}

#if os(iOS)
/// SwiftUI's gestures know neither the pressure of the pencil nor the points between two frames.
private struct DrawingPad: UIViewRepresentable {
    let model: EditModel
    func makeUIView(context: Context) -> PadView { PadView(model: model) }
    func updateUIView(_ view: PadView, context: Context) { view.model = model }

    final class PadView: UIView {
        var model: EditModel

        init(model: EditModel) {
            self.model = model
            super.init(frame: .zero)
            backgroundColor = .clear
            isMultipleTouchEnabled = true
            isAccessibilityElement = true
            accessibilityLabel = L("그리는 곳")
            accessibilityTraits = .allowsDirectInteraction
        }
        required init?(coder: NSCoder) { return nil }

        private func part(_ touch: UITouch) -> (x: Double, y: Double) {
            let point = touch.preciseLocation(in: self)
            return (Double(point.x / max(1, bounds.width)), Double(point.y / max(1, bounds.height)))
        }
        private func pressure(_ touch: UITouch) -> Double? {
            touch.type == .pencil && touch.maximumPossibleForce > 0 ? Double(touch.force / touch.maximumPossibleForce) : nil
        }
        private func name(_ touch: UITouch) -> Int { ObjectIdentifier(touch).hashValue }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches {
                let at = part(touch)
                model.startStroke(finger: name(touch), x: at.x, y: at.y, time: touch.timestamp, pressure: pressure(touch), isPencil: touch.type == .pencil)
            }
        }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches {
                for moment in event?.coalescedTouches(for: touch) ?? [touch] {
                    let at = part(moment)
                    model.moveStroke(finger: name(touch), x: at.x, y: at.y, time: moment.timestamp, pressure: pressure(moment), isPencil: touch.type == .pencil)
                }
            }
        }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { for touch in touches { model.endStroke(finger: name(touch)) } }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { for touch in touches { model.endStroke(finger: name(touch), cancelled: true) } }
    }
}
#endif

/// The wheel of a mouse over the strip: a chosen sticker gets bigger or smaller, with Shift it turns.
struct EditWheel: ViewModifier {
    let isOn: Bool
    let move: @MainActor (_ up: Bool, _ turns: Bool) -> Void
    #if os(macOS)
    @State private var isInside = false
    @State private var monitor: Any?
    @State private var way = 0.0

    func body(content: Content) -> some View {
        content
            .onHover { isInside = $0 }
            .onChange(of: isOn && isInside) { _, listens in listens ? start() : stop() }
            .onDisappear { stop() }
    }
    private func start() {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            // With Shift the system reports the wheel sideways.
            let delta = Double(event.scrollingDeltaY != 0 ? event.scrollingDeltaY : event.scrollingDeltaX)
            let turns = event.modifierFlags.contains(.shift), isFine = event.hasPreciseScrollingDeltas
            MainActor.assumeIsolated { take(delta, turns: turns, isFine: isFine) }
            return nil
        }
    }
    /// A trackpad sends many small steps; twelve points of them are one step of a wheel.
    private func take(_ delta: Double, turns: Bool, isFine: Bool) {
        way += delta
        guard abs(way) >= (isFine ? 12 : 0.1) else { return }
        move(way > 0, turns)
        way = 0
    }
    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil; way = 0
    }
    #else
    func body(content: Content) -> some View { content }
    #endif
}
