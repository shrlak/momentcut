import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

/// The page of a relay link. The person who made the relay sees who has taken part; everybody else fills one place of the strip.
struct RelayPageView: View {
    let model: RelayPageModel

    var body: some View {
        ZStack {
            switch model.content {
            case .loading: ReceivedPage(title: "") { ProgressView().controlSize(.large).frame(maxWidth: .infinity, maxHeight: .infinity) } note: {} actions: {}
            case .failed(let text, _):
                if model.isGone { ReceivedProblem(title: L("링크를 열 수 없어요"), text: text) } else {
                    ReceivedProblem(title: L("릴레이를 열지 못했어요"), text: text) { Task { await model.reload() } }
                }
            case .ready(let view):
                if view.host { RelayHostView(model: model) } else { RelayGuestView(model: model, view: view) }
            }
        }
        .task { await model.appeared() }
        .onDisappear { model.disappeared() }
    }
}

private struct RelayGuestView: View {
    @Bindable var model: RelayPageModel
    let view: RelayView
    @Environment(AppModel.self) private var app

    var body: some View {
        ReceivedPage(title: model.title) { strip } note: { note } actions: { actions }
            .sheet(isPresented: Binding(get: { model.cut != nil }, set: { if !$0 { Task { await model.cutClosed() } } })) {
                if let cut = model.cut { CutSheet(cut: cut).environment(app) }
            }
            .animation(Tokens.Motion.fade, value: model.slots)
    }

    private var strip: some View {
        ZStack {
            if let frame = view.relay.cfg {
                StripView(frame: frame, photos: (0..<view.relay.slots).map { model.picture($0) as? Picture }, photosKey: view.cuts.map(\.id).joined(separator: " "))
            } else {
                Rectangle().fill(Tokens.Colors.fill).aspectRatio(1 / 3, contentMode: .fit)
            }
        }
        .paper()
        .toolbar { BarEnd { Menu(L("더 보기"), systemImage: "ellipsis") { menu }.disabled(model.isWorking) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.slots.map { $0.title + ", " + $0.detail }.joined(separator: ". "))
        .accessibilityAddTraits(.isImage)
    }

    @ViewBuilder private var note: some View {
        if model.isFinished {
            NoteText(model.credits)
        } else if model.canTakePart {
            FormField(L("사진과 함께 보일 이름"), text: $model.name).submitLabel(.done)
        } else {
            NoteText(L("한 컷을 채웠어요. 모든 칸이 차면 여기에서 완성된 사진을 볼 수 있어요."))
        }
        if !model.isFinished { Text(model.subtitle).type(.small).foregroundStyle(Tokens.Colors.ink2) }
    }

    @ViewBuilder private var actions: some View {
        if model.isFinished {
            Button(L("사진 저장")) { Task { await model.save() } }.buttonStyle(.main).disabled(model.isWorking)
            Button(L("꾸미기")) { _ = model.decorate() }.buttonStyle(.main(.plain))
        } else if let slot = model.nextSlot {
            Button(L("{0}번 칸 찍기", slot + 1)) { model.shoot(slot) }.buttonStyle(.main).disabled(model.isWorking)
        }
    }

    /// Another place than the first free one, and taking my cut back.
    @ViewBuilder private var menu: some View {
        ForEach(model.slots.filter(\.canShoot).dropFirst()) { slot in
            Button(L("{0}번 칸 찍기", slot.id + 1), systemImage: "camera") { model.shoot(slot.id) }
        }
        Button(L("링크 복사"), systemImage: "link") { model.copyLink() }
        Button(L("새로고침"), systemImage: "arrow.clockwise") { Task { await model.reload() } }
        ForEach(model.slots.filter(\.canRemove)) { slot in
            Button(L("내 컷 빼기"), systemImage: "trash", role: .destructive) { Task { await model.remove(slot.id) } }
        }
    }
}
