import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// 움직이는 네컷
struct MotionMakerPage: View {
    let model: MotionModel
    let finish: FinishModel
    @State private var file = MadeFile.film
    @Environment(\.place) private var place

    var body: some View {
        MakerPage(head: L("움직이는 네컷")) { preview.paper() } tray: { tray } action: { action }
            .toolbar {
                if model.reason == nil {
                    BarEnd { PauseButton(isPlaying: model.isPlaying) { model.togglePlaying() } }
                }
            }
    }

    @ViewBuilder private var preview: some View {
        if model.reason == nil { MovingStrip(model: model, frame: finish.session.frame) } else { FinishedStrip(model: finish) }
    }

    @ViewBuilder private var tray: some View {
        if let reason = model.reason {
            Text(reason).type(.body).fixedSize(horizontal: false, vertical: true)
        } else {
            MadeFileLine(file: $file)
            if place != .phone {
                Line(name: L("QR로 보내기")) {
                    Button(L("보내기"), systemImage: "qrcode") { Task { await finish.openQR() } }.buttonStyle(.quiet)
                }
            }
            MadeFileStatus(text: model.statusText, film: model.film, gif: model.gif)
        }
    }

    @ViewBuilder private var action: some View {
        if model.reason == nil {
            MadeFileButton(file: file, film: model.film, gif: model.gif) { if file == .film { await model.saveFilm() } else { await model.saveGif() } }
        } else if model.canSwitchOn {
            Button(L("움직이는 네컷 켜기")) { model.switchOn() }.buttonStyle(.main)
        } else {
            Button(L("완성으로")) { finish.closeSheet() }.buttonStyle(.main(.plain))
        }
    }
}

private struct MovingStrip: View {
    let model: MotionModel
    let frame: FrameConfig
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let isPlaying = model.isPlaying
        GeometryReader { space in
            // The moving pictures are small; more pixels than this only cost time.
            let scale = frame.drawingScale(space.size.height * displayScale, most: 0.6)
            TimelineView(.animation(minimumInterval: 1 / Double(Motion.FPS), paused: !isPlaying)) { time in
                MadePicture(image: model.picture(step: step(time.date, isPlaying), scale: scale)?.bitmap)
            }
        }
        .aspectRatio(DrawingRoom.ratio(frame), contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(L("움직이는 네컷"))
        .accessibilityAddTraits(.isImage)
    }

    /// Waiting shows the moment of the photo.
    private func step(_ date: Date, _ isPlaying: Bool) -> Int {
        guard isPlaying else { return MotionModel.firstStep }
        let seconds: Double = date.timeIntervalSinceReferenceDate
        return Int(seconds * Double(Motion.FPS)) % MotionModel.steps
    }
}

/// 플립북
struct FlipbookMakerPage: View {
    let model: FlipbookModel
    let finish: FinishModel
    @State private var file = MadeFile.film

    var body: some View {
        MakerPage(head: L("플립북"), isBroad: true) { preview } tray: { tray } action: { action }
            .toolbar {
                if model.reason == nil {
                    BarEnd { PauseButton(isPlaying: model.isPlaying) { model.togglePlaying() } }
                }
            }
    }

    @ViewBuilder private var preview: some View {
        if let scene = model.scene {
            TurningBook(scene: scene, isPlaying: model.isPlaying).transition(.opacity)
        } else if model.reason != nil {
            FinishedStrip(model: finish).paper()
        } else {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder private var tray: some View {
        if let reason = model.reason {
            Text(reason).type(.body).fixedSize(horizontal: false, vertical: true)
        } else {
            MadeFileLine(file: $file)
            MadeFileStatus(text: model.statusText, film: model.film, gif: model.gif)
        }
    }

    @ViewBuilder private var action: some View {
        if model.reason == nil {
            MadeFileButton(file: file, film: model.film, gif: model.gif) { if file == .film { await model.saveFilm() } else { await model.saveGif() } }
        } else {
            Button(L("완성으로")) { finish.closeSheet() }.buttonStyle(.main(.plain))
        }
    }
}

private struct TurningBook: View {
    let scene: FlipbookScene
    let isPlaying: Bool
    @State private var began = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isPlaying)) { time in
            let at = isPlaying ? max(0, time.date.timeIntervalSince(began)) : 0
            VStack(spacing: 20) {
                MadePicture(image: picture(at))
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.cell))
                    .accessibilityElement()
                    .accessibilityLabel(L("플립북"))
                    .accessibilityAddTraits(.isImage)
                Text(verbatim: page(at)).type(.label).monospacedDigit().accessibilityHidden(true)
            }
        }
        .onChange(of: isPlaying) { began = Date() }
    }

    /// "4 / 8", without the cover and the strip at the end
    private func page(_ at: Double) -> String {
        let total = scene.count - 2
        return "\(min(total, max(1, scene.page(at: at)))) / \(total)"
    }
    private func picture(_ at: Double) -> CGImage? {
        let canvas = Engine.makeCanvas(scene.side, scene.side)
        scene.draw(canvas, at)
        return canvas.bitmap
    }
}

/// 입체 사진
struct TiltMakerPage: View {
    let model: TiltModel
    let finish: FinishModel

    var body: some View {
        MakerPage(head: L("입체 사진")) { TiltingStrip(model: model, frame: finish.session.frame) } tray: {
            MakerNote(text: model.hint)
            if model.sensor == .on { Button(L("가운데 맞추기"), systemImage: "scope") { model.recenter() }.buttonStyle(.quiet) }
            MadeFileStatus(text: model.statusText, film: model.film, gif: nil)
        } action: {
            MadeFileButton(file: .film, film: model.film, gif: model.film) { await model.saveFilm() }
        }
    }
}

/// Follows the device, the finger or the mouse.
private struct TiltingStrip: View {
    let model: TiltModel
    let frame: FrameConfig
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { space in
            let scale = frame.drawingScale(space.size.height * displayScale, most: 0.8)
            TimelineView(.animation) { time in
                TiltedPicture(model: model, scale: scale)
                    .onChange(of: time.date) { old, new in model.step(new.timeIntervalSince(old)) }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let place): point(place, space.size)
                case .ended: model.pointLeft()
                }
            }
            .gesture(DragGesture(minimumDistance: 0).onChanged { point($0.location, space.size) }.onEnded { _ in model.pointLeft() })
        }
        .aspectRatio(DrawingRoom.ratio(frame), contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(L("입체 사진"))
        .accessibilityAddTraits(.isImage)
    }

    private func point(_ place: CGPoint, _ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        model.point(at: Double(place.x / size.width), Double(place.y / size.height))
    }
}

/// Drawn again only when the tilt has changed.
private struct TiltedPicture: View {
    let model: TiltModel
    let scale: Double
    @State private var canvas = Engine.makeCanvas(1, 1)

    var body: some View {
        let angles = model.angles
        MadePicture(image: picture)
            .paper()
            .rotation3DEffect(.degrees(angles.aroundX), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
            .rotation3DEffect(.degrees(angles.aroundY), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
    }

    private var picture: CGImage? {
        model.draw(on: canvas, scale: scale)
        return canvas.bitmap
    }
}
