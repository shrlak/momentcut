import MomentEngine
import MomentFeatures
import MomentPlatform
import SwiftUI

/// The frame in work. One finger chooses and moves a text or sticker, or moves the enlarged frame; two fingers change its size.
struct StudioPreview: View {
    private enum Grip { case thing, view(CGSize) }
    let model: StudioModel
    @State private var grip: Grip?
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { space in
            print
                .position(x: space.size.width / 2 + CGFloat(model.offset.x), y: space.size.height / 2 + CGFloat(model.offset.y))
                .frame(width: space.size.width, height: space.size.height)
                .contentShape(Rectangle())
                .gesture(move(in: space.size))
                .simultaneousGesture(pinch)
                .onChange(of: space.size, initial: true) { model.hasRoom(width: space.size.width, height: space.size.height, pixelsPerPoint: displayScale) }
        }
        // Enlarged, the frame stays in its place; at its usual size the shadow may leave it.
        .clipShape(Rectangle().inset(by: model.zoom > 1 ? 0 : -60))
        .overlay(alignment: .topTrailing) {
            if model.zoom != 1 {
                Button(model.zoomText) { withAnimation(reduceMotion ? Tokens.Motion.fade : Tokens.Motion.spring) { model.zoomToFit() } }.buttonStyle(.floating).monospacedDigit().accessibilityLabel(model.zoomLabel)
            }
        }
    }

    private var print: some View {
        let size = model.size
        return ZStack {
            if let image = model.picture.bitmap { Image(decorative: image, scale: 1).resizable().interpolation(.high) }
        }
        .frame(width: size.width, height: size.height)
        .overlay { mark(size.width, size.height) }
        .paper()
        .accessibilityElement()
        .accessibilityLabel(model.pictureLabel)
        .accessibilityAddTraits(.isImage)
    }

    /// Around the chosen text or sticker.
    @ViewBuilder private func mark(_ width: Double, _ height: Double) -> some View {
        if let box = model.selectionBox {
            Rectangle().stroke(Tokens.Colors.accent, lineWidth: 1.5)
                .frame(width: box.width * width, height: box.height * height)
                .rotationEffect(.degrees(box.degrees))
                .position(x: box.x * width, y: box.y * height)
                .allowsHitTesting(false)
        }
    }

    // MARK: fingers

    private func move(in room: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                switch grip {
                case nil:
                    let start = place(value.startLocation, in: room)
                    grip = model.press(x: start.x, y: start.y) ? .thing : .view(.zero)
                case .thing:
                    // A finger that only rests on a text does not move it.
                    guard abs(value.translation.width) + abs(value.translation.height) > 3 else { return }
                    let now = place(value.location, in: room)
                    model.drag(x: now.x, y: now.y)
                case .view(let before):
                    model.pan(x: value.translation.width - before.width, y: value.translation.height - before.height)
                    grip = .view(value.translation)
                }
            }
            .onEnded { _ in letGo() }
    }
    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { model.pinch($0.magnification) }
            .onEnded { _ in model.pinchEnded(); letGo() }
    }
    private func letGo() { model.release(); grip = nil }

    /// A point of the view as a part of the frame, 0…1.
    private func place(_ point: CGPoint, in room: CGSize) -> (x: Double, y: Double) {
        let size = model.size, offset = model.offset
        guard size.width > 0, size.height > 0 else { return (0, 0) }
        let left = Double(room.width) / 2 + offset.x - size.width / 2, top = Double(room.height) / 2 + offset.y - size.height / 2
        return ((Double(point.x) - left) / size.width, (Double(point.y) - top) / size.height)
    }
}

/// A small picture made by the studio: a theme, a background, a sticker.
struct StudioTile: View {
    let image: any CanvasImage
    var body: some View {
        if let bitmap = image.bitmap { Image(decorative: bitmap, scale: 1).resizable().interpolation(.high).aspectRatio(contentMode: .fit) }
    }
}
