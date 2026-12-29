import MomentFeatures
import MomentServices
import SwiftUI

/// The app also has a time capsule with this name; in views the word means the shape.
typealias Capsule = SwiftUI.Capsule

/// 타임캡슐: blurred until its day, then the photo and the way back to its frame.
struct CapsuleView: View {
    let model: CapsuleModel
    @Environment(AppModel.self) private var app

    var body: some View {
        if model.state == .gone {
            ReceivedProblem(title: L("타임캡슐을 찾지 못했어요"), text: L("이 기기에서 지운 타임캡슐이에요."))
        } else {
            ReceivedPage(title: model.title) { picture } note: { note } actions: { actions }
        }
    }

    private var isClosed: Bool { model.state == .closed }

    private var picture: some View {
        ZStack {
            if let url = model.pictureURL {
                StoredPicture(file: url, ratio: ratio).blur(radius: isClosed ? 22 : 0).clipped().paper()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.pictureLabel)
        .accessibilityAddTraits(.isImage)
        .toolbar {
            BarEnd {
                Menu(L("더 보기"), systemImage: "ellipsis") {
                    if isClosed {
                        Button(L("캘린더에 넣기"), systemImage: "calendar.badge.plus") { Task { await model.addToCalendar() } }
                        Button(L("캘린더 파일 보내기"), systemImage: "square.and.arrow.up") { Task { await model.shareCalendarFile() } }
                    }
                    Button(L("타임캡슐 지우기"), systemImage: "trash", role: .destructive) { Task { if await model.delete() { await app.closeCover() } } }
                }
            }
        }
    }
    private var ratio: CGFloat { model.capsule.map { CGFloat(max(1, $0.w)) / CGFloat(max(1, $0.h)) } ?? 1 / 3 }

    @ViewBuilder private var note: some View {
        Text(model.stateText).type(.headline)
        NoteText(model.keptText)
        if !model.note.isEmpty { Text(model.note).type(.body).fixedSize(horizontal: false, vertical: true) }
    }

    @ViewBuilder private var actions: some View {
        switch model.state {
        case .open: Button(model.redoText) { model.redo() }.buttonStyle(.main)
        case .done: Button(model.redoText) { model.redo() }.buttonStyle(.main(.plain))
        case .closed: Button(L("캘린더에 넣기")) { Task { await model.addToCalendar() } }.buttonStyle(.main(.plain))
        case .gone: EmptyView()
        }
    }
}
