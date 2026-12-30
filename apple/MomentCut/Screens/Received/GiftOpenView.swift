import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// 받은 선물: the photo lies under a cover that is scratched away.
struct GiftOpenView: View {
    @Bindable var model: GiftOpenModel
    @Environment(AppModel.self) private var app

    var body: some View {
        Group {
            if case .failed(let title, let text, let canRetry) = model.state {
                ReceivedProblem(title: canRetry ? title : L("링크를 열 수 없어요"), text: text, retry: canRetry ? { Task { await model.load() } } : nil)
            } else {
                ReceivedPage(title: title) { picture } note: { note } actions: { actions }
            }
        }
        .animation(Tokens.Motion.fade, value: model.state)
        .task { if model.state == .loading { await model.load() } }
    }

    private var title: String {
        guard let from = model.gift?.from, !from.isEmpty else { return model.titleText }
        return L("{0}님이 보낸 선물", from)
    }

    private var picture: some View {
        ZStack {
            if let gift = model.gift, let data = model.picture, model.state != .loading {
                ScratchPicture(model: model, data: data, cover: gift.cover).aspectRatio(CGFloat(gift.w) / CGFloat(gift.h), contentMode: .fit).paper()
            } else {
                Rectangle().fill(Tokens.Colors.fill).aspectRatio(1 / 3, contentMode: .fit).overlay { ProgressView() }
            }
        }
        .toolbar {
            BarEnd {
                Button(model.sound ? L("소리 끄기") : L("소리 켜기"), systemImage: model.sound ? "speaker.wave.2" : "speaker.slash") { model.sound.toggle() }.labelStyle(.iconOnly)
            }
        }
    }

    @ViewBuilder private var note: some View {
        if model.state == .covered {
            #if os(macOS)
            NoteText(L("마우스로 긁어 보세요"))
            #else
            NoteText(L("손가락으로 긁어 보세요"))
            #endif
        } else if model.state == .revealed {
            if !model.note.isEmpty { Text(model.note).type(.body).fixedSize(horizontal: false, vertical: true) }
            if !model.signature.isEmpty { NoteText(model.signature) }
            Text(model.untilText).type(.small).foregroundStyle(Tokens.Colors.ink2)
        }
    }

    @ViewBuilder private var actions: some View {
        if model.state == .covered {
            Button(L("한 번에 열기")) { model.reveal() }.buttonStyle(.main(.plain))
        } else if model.state == .revealed {
            Button { Task { await model.savePhoto() } } label: {
                HStack(spacing: Tokens.Space.s) {
                    if model.isSaved { Image(systemName: "checkmark") }
                    Text(model.isSaved ? L("저장했어요") : L("사진 저장"))
                }
            }
            .buttonStyle(.main)
            .disabled(app.saver.isSaving)
        }
    }
}

private struct ScratchPicture: View {
    let model: GiftOpenModel
    let data: Data
    let cover: GiftCover
    @State private var paint: CGImage?
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { room in
            ZStack {
                StoredPicture(key: "gift \(model.id)") { [data] in data }
                if model.state == .covered { coverView(room.size).transition(.opacity) }
            }
            .task(id: room.size) { draw(room.size) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.state == .covered ? L("아직 열지 않은 선물") : L("선물로 받은 네컷"))
        .accessibilityAddTraits(.isImage)
        .sensoryFeedback(.success, trigger: model.state) { _, now in now == .revealed }
    }

    /// The strokes of the finger take the cover away where they are.
    private func coverView(_ size: CGSize) -> some View {
        let strokes = model.card.strokes
        return Canvas { context, area in
            let whole = CGRect(origin: .zero, size: area)
            if let paint { context.draw(Image(decorative: paint, scale: 1), in: whole) } else { context.fill(Path(whole), with: .color(Tokens.Colors.accent)) }
            context.blendMode = .destinationOut
            let style = StrokeStyle(lineWidth: area.width * ScratchCard.brush, lineCap: .round, lineJoin: .round)
            for stroke in strokes { context.stroke(path(stroke, in: area), with: .color(.black), style: style) }
        }
        .compositingGroup()
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { model.rub(x: Double($0.location.x / max(1, size.width)), y: Double($0.location.y / max(1, size.height))) }
                .onEnded { _ in model.lift() }
        )
    }

    private func path(_ stroke: [ScratchCard.Point], in area: CGSize) -> Path {
        var path = Path()
        for (i, point) in stroke.enumerated() {
            let place = CGPoint(x: CGFloat(point.x) * area.width, y: CGFloat(point.y) * area.height)
            // A tap is a very short line, so that its round ends make a dot.
            if i == 0 { path.move(to: place); path.addLine(to: CGPoint(x: place.x + 0.1, y: place.y)) } else { path.addLine(to: place) }
        }
        return path
    }

    /// The cover the sender chose, once for each size.
    private func draw(_ size: CGSize) {
        guard size.width > 1, size.height > 1 else { return }
        let look = ScratchCover.Look(rawValue: cover.rawValue) ?? .gold
        let made = ScratchCover(width: Double(size.width), height: Double(size.height), photo: (w: Double(size.width), h: Double(size.height)), scale: Double(displayScale), cover: look, title: "")
        paint = made.canvas.bitmap
    }
}
