import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// The strip in work. Everything on it is touched directly: a tap chooses, a finger moves, two fingers size and turn, 낙서 draws.
struct EditStrip: View {
    let model: EditModel

    var body: some View {
        let layout = model.layout
        GeometryReader { space in EditSurface(model: model, size: space.size) }
            .aspectRatio(layout.W / layout.H, contentMode: .fit)
            .paper()
    }
}

private struct EditSurface: View {
    let model: EditModel
    let size: CGSize
    @Environment(\.displayScale) private var displayScale

    /// `rest`: one of two fingers left; the other one moves nothing any more.
    private enum Touch { case none, sticker, empty, transform, rest }
    @State private var touch = Touch.none
    @GestureState private var isTouching = false
    /// A photo on its way to another place.
    @State private var carried: (from: Int, at: CGPoint)?
    @State private var zoom = 1.0
    @State private var turn = 0.0
    /// Zoom and turn when the sticker began to follow them.
    @State private var start = (zoom: 1.0, turn: 0.0)

    var body: some View {
        ZStack(alignment: .topLeading) {
            EditPicture(model: model, scale: scale)
            if model.tool == .doodle {
                EditDrawing(model: model, size: size)
            } else {
                photos
                stickers
                if model.sticker != nil { EditStickerBox(model: model, size: size) }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .contentShape(Rectangle())
        .coordinateSpace(.named(EditStickerBox.space))
        .gesture(drag, including: hands)
        .simultaneousGesture(pinch, including: hands)
        .simultaneousGesture(rotation, including: hands)
        .onChange(of: isTouching) { if !isTouching { letGo() } }
        .modifier(EditWheel(isOn: model.sticker != nil) { up, turns in model.wheel(up: up, turns: turns) })
    }

    /// Pixels per unit of the strip in steps of 1/20, so that a small change of the window does not draw everything again.
    private var scale: Double {
        let pixels = Double(size.height * displayScale), wanted = pixels / model.layout.H
        return min(1.2, max(0.05, (wanted * 20).rounded(.up) / 20))
    }
    private var hands: GestureMask { model.tool == .doodle ? .subviews : .all }

    // MARK: photos

    private func rect(_ place: Int) -> CGRect {
        let layout = model.layout, k = Double(size.width) / layout.W
        guard layout.slots.indices.contains(place) else { return .zero }
        let slot = layout.slots[place]
        return CGRect(x: slot.x * k, y: slot.y * k, width: slot.w * k, height: slot.h * k)
    }
    private func place(at point: CGPoint) -> Int? { model.layout.slots.indices.first { rect($0).contains(point) } }

    @ViewBuilder private var photos: some View {
        if model.tool == .photo {
            ForEach(model.layout.slots.indices, id: \.self) { i in edge(i) }
            if let carried {
                EditTile(key: "\(carried.from)") { model.photo(carried.from) }
                    .frame(width: rect(carried.from).width * 0.7, height: rect(carried.from).height * 0.7)
                    .shadow(color: .black.opacity(0.3), radius: 10, y: 6)
                    .position(carried.at)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
    private func isFramed(_ i: Int) -> Bool {
        if let carried { return place(at: carried.at) == i }
        return model.selectedPhoto == nil || model.selectedPhoto == i
    }
    private func edge(_ i: Int) -> some View {
        let spot = rect(i), isOn = model.selectedPhoto == nil || model.selectedPhoto == i
        return RoundedRectangle(cornerRadius: 2)
            .strokeBorder(isFramed(i) ? Tokens.Colors.accent : .clear, lineWidth: 3)
            .frame(width: spot.width, height: spot.height)
            .position(x: spot.midX, y: spot.midY)
            .allowsHitTesting(false)
            .animation(Tokens.Motion.fade, value: isFramed(i))
            .accessibilityElement()
            .accessibilityLabel(EditModel.name(photo: i))
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { choosePhoto(i) }
    }
    /// The chosen photo touched once more: all photos.
    private func choosePhoto(_ i: Int) { model.selectedPhoto = model.selectedPhoto == i ? nil : i }

    // MARK: stickers

    /// Nothing to see: names and places of the stickers for VoiceOver.
    private var stickers: some View {
        ForEach(model.stickers) { sticker in
            let box = model.box(sticker), k = Double(size.width)
            Color.clear
                .frame(width: box.halfWidth * 2 * k, height: box.halfHeight * 2 * k)
                .position(x: box.x * k, y: box.y * k)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel(EditStickerBox.name(sticker, model))
                .accessibilityAddTraits(sticker.id == model.selectedSticker ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { model.tap(at: sticker.x, sticker.y) }
        }
    }

    // MARK: fingers

    private func part(_ point: CGPoint) -> (x: Double, y: Double) { (Double(point.x / max(1, size.width)), Double(point.y / max(1, size.height))) }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { _, isTouching, _ in isTouching = true }
            .onChanged { value in
                let at = part(value.location), from = part(value.startLocation), way = hypot(value.translation.width, value.translation.height)
                switch touch {
                case .none:
                    // An empty place lets go of the sticker only when the finger leaves: it may be the first of two that size it.
                    if model.sticker(at: from.x, from.y) != nil { touch = model.startDrag(at: from.x, from.y) ? .sticker : .empty } else { touch = .empty }
                case .sticker: if way > 2 { model.drag(to: at.x, at.y) }
                case .empty: if model.tool == .photo, way > 12, let i = carried?.from ?? place(at: value.startLocation) { carried = (i, value.location) }
                case .transform, .rest: break
                }
            }
            .onEnded { value in
                if let carried, touch == .empty {
                    if let target = place(at: value.location) { model.swapPhotos(carried.from, target) }
                } else if touch == .empty, hypot(value.translation.width, value.translation.height) < 12 {
                    tap(value.location)
                }
                letGo()
            }
    }
    private func tap(_ point: CGPoint) {
        let at = part(point)
        model.tap(at: at.x, at.y)
        if model.tool == .photo, let i = place(at: point) { choosePhoto(i) }
    }
    private func letGo() {
        carried = nil
        if touch != .none { model.endStep(); touch = .none }
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { zoom = Double($0.magnification); follow() }
            .onEnded { _ in zoom = 1; twoFingersLeft() }
    }
    private var rotation: some Gesture {
        RotateGesture()
            .onChanged { turn = $0.rotation.degrees; follow() }
            .onEnded { _ in turn = 0; twoFingersLeft() }
    }
    private func follow() {
        guard model.sticker != nil else { return }
        if touch != .transform {
            touch = .transform; carried = nil
            start = (zoom, turn)
            model.startTransform()
        }
        model.transform(scale: zoom / max(0.01, start.zoom), turn: turn - start.turn)
    }
    /// On a trackpad there is no finger on the picture that could leave later.
    private func twoFingersLeft() {
        model.endStep()
        touch = isTouching ? .rest : .none
    }
}

/// The strip as the model draws it, in the size it is shown.
private struct EditPicture: View {
    let model: EditModel
    let scale: Double

    var body: some View {
        if let image = model.picture(scale: scale).bitmap {
            Image(image, scale: 1, label: Text(L("꾸미는 네컷"))).resizable().interpolation(.high)
        }
    }
}

/// The frame around the chosen sticker with its handles: delete, size and turn, more.
struct EditStickerBox: View {
    static let space = "strip"
    let model: EditModel
    let size: CGSize
    @State private var start: (distance: Double, angle: Double)?
    @Environment(\.place) private var place

    var body: some View {
        if let sticker = model.sticker {
            let box = model.box(sticker), k = Double(size.width)
            let center = CGPoint(x: box.x * k, y: box.y * k)
            let half = CGSize(width: box.halfWidth * k, height: box.halfHeight * k)
            ZStack(alignment: .topLeading) {
                Rectangle().stroke(Tokens.Colors.accent, lineWidth: 1.5)
                    .frame(width: half.width * 2, height: half.height * 2)
                    .rotationEffect(.degrees(box.angle))
                    .position(center)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                Menu { more } label: { knob("ellipsis") }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                    .accessibilityLabel(L("스티커 더 보기"))
                    .position(corner(-1, 1, center, half, box.angle))
                Button { model.deleteSticker() } label: { knob("xmark") }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("스티커 지우기"))
                    .position(corner(1, -1, center, half, box.angle))
                knob("arrow.counterclockwise")
                    .gesture(turning(center))
                    .accessibilityElement()
                    .accessibilityLabel(L("크기와 방향"))
                    .accessibilityAdjustableAction { if $0 == .increment { model.enlarge() } else { model.shrink() } }
                    .position(corner(1, 1, center, half, box.angle))
            }
        }
    }

    /// A small round button; the place that can be touched is larger.
    private func knob(_ symbol: String) -> some View {
        Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(Tokens.Colors.ink)
            .frame(width: 28, height: 28)
            .background(Tokens.Colors.raised, in: Circle())
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
            .frame(width: place.control, height: place.control)
            .contentShape(Circle())
    }
    /// A corner of the turned box. Small stickers keep their handles apart.
    private func corner(_ x: Double, _ y: Double, _ center: CGPoint, _ half: CGSize, _ angle: Double) -> CGPoint {
        let w = max(26, Double(half.width)) * x, h = max(26, Double(half.height)) * y, a = angle * .pi / 180
        return CGPoint(x: Double(center.x) + w * cos(a) - h * sin(a), y: Double(center.y) + w * sin(a) + h * cos(a))
    }

    private func turning(_ center: CGPoint) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named(Self.space))
            .onChanged { value in
                if start == nil { model.startTransform(); start = polar(value.startLocation, center) }
                guard let start else { return }
                let now = polar(value.location, center)
                model.transform(scale: now.distance / start.distance, turn: now.angle - start.angle)
            }
            .onEnded { _ in start = nil; model.endStep() }
    }
    private func polar(_ point: CGPoint, _ center: CGPoint) -> (distance: Double, angle: Double) {
        let dx = Double(point.x - center.x), dy = Double(point.y - center.y)
        return (max(1, hypot(dx, dy)), atan2(dy, dx) * 180 / .pi)
    }

    @ViewBuilder private var more: some View {
        Button(L("복제"), systemImage: "plus.square.on.square") { model.duplicateSticker() }
        Button(L("맨 앞으로"), systemImage: "square.3.layers.3d.top.filled") { model.bringToFront() }
        Divider()
        Button(L("더 크게"), systemImage: "plus") { model.enlarge() }
        Button(L("더 작게"), systemImage: "minus") { model.shrink() }
        Button(L("왼쪽으로 돌리기"), systemImage: "rotate.left") { model.turn(left: true) }
        Button(L("오른쪽으로 돌리기"), systemImage: "rotate.right") { model.turn(left: false) }
        Divider()
        Button(L("스티커 모두 지우기"), systemImage: "trash", role: .destructive) { model.clearStickers() }
    }

    static func name(_ sticker: Sticker, _ model: EditModel) -> String {
        if let text = sticker.e { return text }
        return model.stickerArt.first { $0.id == sticker.a }?.name ?? L("스티커")
    }
}
