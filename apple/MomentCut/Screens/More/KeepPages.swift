import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// 선물 링크: the strip under a cover that has to be scratched open.
struct GiftMakerPage: View {
    @Bindable var model: GiftMakerModel
    let finish: FinishModel

    var body: some View {
        MakerPage(head: L("선물 링크")) { CoveredStrip(model: finish, cover: model.cover).paper() } tray: { tray } action: { action }
            .animation(Tokens.Motion.fade, value: model.state)
            .toolbar {
                BarEnd {
                    Menu(L("더 보기"), systemImage: "ellipsis") {
                        Button(L("파일로 보내기"), systemImage: "doc") { Task { await model.sendFile() } }
                    }
                    .disabled(model.isBusy)
                }
            }
    }

    @ViewBuilder private var tray: some View {
        if case .ready(_, let url, let until) = model.state {
            HStack(spacing: 20) {
                FinishQRCode(text: url.absoluteString).frame(width: 112, height: 112)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("링크를 만들었어요")).type(.label).fontWeight(.semibold)
                    Text(until).type(.small).foregroundStyle(Tokens.Colors.ink2)
                    Button(L("링크 복사"), systemImage: "doc.on.doc") { model.copyLink() }.buttonStyle(.quiet)
                }
            }
        } else {
            MakerField(name: L("보내는 사람"), text: $model.from)
            MakerField(name: L("함께 보낼 말"), lines: 2, text: $model.note)
            Line(name: L("카드 무늬")) {
                Segments(L("카드 무늬"), GiftCover.allCases.map { ($0, $0.name) }, value: $model.cover)
            }
            if case .failed(let text) = model.state { MakerNote(text: text, isProblem: true) } else { MakerNote(text: model.infoText) }
        }
    }

    @ViewBuilder private var action: some View {
        if model.link != nil {
            Button(L("선물 보내기")) { Task { await model.shareLink() } }.buttonStyle(.main)
        } else {
            Button { Task { await model.createLink() } } label: {
                HStack(spacing: Tokens.Space.s) {
                    if model.isBusy { ProgressView().controlSize(.small) }
                    Text(L("선물 링크 만들기"))
                }
            }
            .buttonStyle(.main)
            .disabled(model.isBusy)
        }
    }
}

/// The strip under its cover, scratched open a little, as the other person will see it.
private struct CoveredStrip: View {
    let model: FinishModel
    let cover: GiftCover
    @State private var image: CGImage?
    @Environment(\.displayScale) private var displayScale

    private struct Order: Equatable { let cover: GiftCover, size: CGSize, scale: CGFloat }

    var body: some View {
        FinishedStrip(model: model)
            .overlay {
                GeometryReader { space in
                    ZStack { if let image { Image(decorative: image, scale: 1).resizable().interpolation(.high) } }
                        .task(id: Order(cover: cover, size: space.size, scale: displayScale)) { draw(space.size) }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("긁어서 열기"))
            .accessibilityAddTraits(.isImage)
    }

    private func draw(_ size: CGSize) {
        guard size.width > 1, size.height > 1 else { return }
        let w = Double(size.width), h = Double(size.height)
        let made = ScratchCover(width: w, height: h, photo: (w: w, h: h), scale: Double(displayScale), cover: ScratchCover.Look(rawValue: cover.rawValue) ?? .gold, title: L("긁어서 열기"))
        // The brush is .15 of the width; these strokes lie close enough to leave one opening.
        let top = min(h * 0.07, w * 0.2), step = w * 0.11
        for line in 0..<5 {
            let y = top + Double(line) * step
            made.scratch(from: (x: w * 0.2, y: y), to: (x: w * 0.8, y: y))
        }
        image = made.canvas.bitmap
    }
}

/// 타임캡슐
struct CapsuleMakerPage: View {
    @Bindable var model: CapsuleMakerModel
    let finish: FinishModel

    var body: some View {
        MakerPage(head: L("타임캡슐")) { FinishedStrip(model: finish).paper() } tray: { tray } action: { action }
            .animation(Tokens.Motion.fade, value: model.state)
    }

    private var isDone: Bool { if case .done = model.state { true } else { false } }

    @ViewBuilder private var tray: some View {
        Line(name: L("여는 날")) {
            Label(model.dayText, systemImage: "calendar").type(.label)
        }
        .accessibilityElement(children: .combine)
        if isDone {
            Text(model.doneText).type(.body).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 20) {
                Button(L("캘린더에 넣기"), systemImage: "calendar.badge.plus") { Task { await model.addToCalendar() } }
                Button(L("캘린더 파일"), systemImage: "doc") { Task { await model.shareCalendarFile() } }
            }
            .buttonStyle(.quiet)
        } else {
            MakerField(name: L("이름"), text: $model.title)
            MakerField(name: L("1년 뒤의 우리에게"), lines: 3, text: $model.note)
            if case .failed(let text) = model.state { MakerNote(text: text, isProblem: true) } else { MakerNote(text: model.introText + " " + model.placeText) }
        }
    }

    @ViewBuilder private var action: some View {
        if isDone {
            Button(L("완료")) { finish.closeSheet() }.buttonStyle(.main)
        } else {
            Button(L("타임캡슐에 넣기")) { Task { await model.create() } }.buttonStyle(.main).disabled(model.state == .saving)
        }
    }
}
