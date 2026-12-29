import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

/// 손님으로 찍기: the first page of a guest's phone, with the frame of the event. `ShootView` shows it in place of home while this phone is a guest.
struct GuestView: View {
    let shoot: ShootModel
    let model: GuestModel

    var body: some View {
        ReceivedPage(title: title, isInside: true) {
            StripView(frame: frame, background: model.framePhoto as? Picture).paper()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L("행사 프레임"))
                .accessibilityAddTraits(.isImage)
        } note: {
            if model.state == .connected { NoteText(L("{0}컷을 찍으면 행사 화면으로 보낼 수 있어요.", photoCount(frame.layout))) } else { NoteText(model.banner) }
        } actions: {
            Button(L("촬영 시작")) { Task { await shoot.start() } }.buttonStyle(.main).disabled(model.state == .connecting)
            if case .apart = model.state { Button(L("다시 시도")) { model.retry() }.buttonStyle(.main(.plain)) }
        }
        .animation(Tokens.Motion.fade, value: model.state)
    }

    private var frame: FrameConfig { model.frame ?? shoot.frame }
    private var title: String { model.frame.map(\.titleText).flatMap { $0.isEmpty ? nil : $0 } ?? L("행사 사진 찍기") }
}
