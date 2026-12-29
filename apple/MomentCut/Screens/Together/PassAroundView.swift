import MomentFeatures
import MomentServices
import SwiftUI

/// 이 기기로 돌아가며 찍기: one device goes from hand to hand, all cuts are shown at the end.
struct PassAroundView: View {
    let model: PassAroundModel
    @Environment(AppModel.self) private var app

    var body: some View {
        StepPage(title: model.title) { picture } tray: {
            Text(model.text).type(.body).frame(maxWidth: .infinity, alignment: .leading)
            if case .turn = model.step { FormField(L("이름 (안 써도 돼요)"), text: Bindable(model).name) }
        } action: { actions }
            .animation(Tokens.Motion.fade, value: model.step)
            .navigationBarBackButtonHidden(model.wouldLoseCuts)
            .toolbar {
                if model.wouldLoseCuts {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L("뒤로"), systemImage: "chevron.left") { Task { if await model.startOver() { app.back() } } }.labelStyle(.iconOnly)
                    }
                }
            }
            .sheet(isPresented: Binding(get: { model.cut != nil }, set: { if !$0 { model.cutClosed() } })) {
                if let cut = model.cut { CutSheet(cut: cut).environment(app) }
            }
    }

    @ViewBuilder private var picture: some View {
        switch model.step {
        case .start, .turn: StripView(frame: model.frame).paper().accessibilityHidden(true)
        case .handover: Image(systemName: "arrow.right.circle").font(.system(size: 88, weight: .light)).frame(maxHeight: .infinity).accessibilityHidden(true)
        case .result: EnginePicture(image: model.strip()).paper().accessibilityElement().accessibilityLabel(model.text)
        }
    }

    @ViewBuilder private var actions: some View {
        switch model.step {
        case .start: Button(L("첫 번째 사람부터 시작")) { model.start() }.buttonStyle(.main)
        case .turn:
            Button(L("카메라 켜기")) { model.shoot() }.buttonStyle(.main)
            if model.canEndEarly { Button(L("여기서 끝내고 공개")) { model.endEarly() }.buttonStyle(.quiet) }
        case .handover: Button(L("다음 사람이 받았어요")) { model.next() }.buttonStyle(.main)
        case .result:
            Button(L("꾸미기")) { _ = model.decorate() }.buttonStyle(.main)
            Button(L("바로 저장")) { Task { await model.save() } }.buttonStyle(.main(.plain)).disabled(model.isSaving)
            Button(L("다시 하기")) { Task { await model.startOver() } }.buttonStyle(.quiet)
        }
    }
}
