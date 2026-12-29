import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

/// 릴레이 만들기: a frame, a title and a link; friends fill one place each.
struct NewRelayView: View {
    let model: RelayModel
    @Environment(AppModel.self) private var app

    var body: some View {
        StepPage(title: L("릴레이 만들기")) {
            StripView(frame: model.frame).paper().accessibilityHidden(true)
        } tray: { form } action: {
            Button(model.isCreating ? L("만드는 중…") : L("릴레이 만들기")) { Task { await app.createRelay() } }.buttonStyle(.main).disabled(model.isCreating)
            Button(L("이 기기로 돌아가며 찍기")) { app.show(.passAround) }.buttonStyle(.quiet)
        }
        .toolbar {
            BarEnd {
                if !model.rows.isEmpty { Menu(L("내 릴레이"), systemImage: "list.bullet") { mine } }
            }
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.m) {
            FormField(L("제목 (예: 우리 반)"), text: Bindable(model).title)
            Line(name: L("컷 수")) {
                Segments(L("컷 수"), Self.counts.map { ($0, L("{0}컷", $0)) }, value: Binding(get: { RelayService.slots[model.shape] ?? 4 }, set: { count in if let first = shapes(count).first { model.shape = first.id } }))
            }
            if shapes(RelayService.slots[model.shape] ?? 4).count > 1 {
                Line(name: L("모양")) {
                    ValueMenu(text: model.shapeChoices.first { $0.id == model.shape }?.name ?? "") {
                        Picker(L("모양"), selection: Bindable(model).shape) { ForEach(shapes(RelayService.slots[model.shape] ?? 4)) { Text($0.name).tag($0.id) } }.pickerStyle(.inline)
                    }
                }
            }
            Line(name: L("프레임")) {
                ValueMenu(text: model.frameChoices.first { $0.id == model.chosenFrame }?.name ?? "") {
                    Picker(L("프레임"), selection: Bindable(model).chosenFrame) { ForEach(model.frameChoices) { Text($0.name).tag($0.id) } }.pickerStyle(.inline)
                }
            }
            Line(name: L("한 사람이 여러 칸 채우기")) { Toggle(L("한 사람이 여러 칸 채우기"), isOn: Bindable(model).allowsMany).labelsHidden().toggleStyle(.switch) }
            if model.losesPicture { Text(L("이 프레임에 넣은 그림은 친구 화면에 나오지 않아요.")).type(.small).foregroundStyle(Tokens.Colors.ink2) }
            if let problem = model.problem ?? model.listProblem { Text(problem).type(.small).foregroundStyle(Tokens.Colors.danger) }
        }
    }
    private static let counts = [4, 6, 9]
    private func shapes(_ count: Int) -> [RelayModel.ShapeChoice] { model.shapeChoices.filter { RelayService.slots[$0.id] == count } }

    private var mine: some View {
        ForEach(model.rows) { row in
            Button { app.open(relay: row.id) } label: { Text(row.title); Text(row.detail) }
        }
    }
}

/// 릴레이 네컷 for the person who made it: who has filled a place, the link, and closing it. `RelayPageView` loads the relay and shows this.
struct RelayHostView: View {
    let model: RelayPageModel
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        NavigationStack {
            ZStack { if let relay = model.content.value { page(relay) } }
                .background(Tokens.Colors.paper)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(L("닫기"), systemImage: "chevron.left") { Task { await app.closeCover() } }.labelStyle(.iconOnly) }
                    BarEnd { Menu(L("더 보기"), systemImage: "ellipsis") { menu }.disabled(model.isWorking) }
                }
        }
        .sheet(isPresented: Binding(get: { model.cut != nil }, set: { if !$0 { Task { await model.cutClosed() } } })) {
            if let cut = model.cut { CutSheet(cut: cut, name: Bindable(model).name).environment(app) }
        }
    }

    private func page(_ relay: RelayView) -> some View {
        StepPage(title: model.title) {
            EnginePicture(image: model.strip(large: true)).paper().accessibilityElement().accessibilityLabel(model.subtitle)
        } tray: {
            VStack(alignment: .leading, spacing: Tokens.Space.s) {
                HStack {
                    Text(model.isFinished ? L("완성됐어요") : L("{0}칸이 남았어요", model.openSlots)).type(.label).fontWeight(.semibold).contentTransition(.numericText())
                    Spacer(minLength: Tokens.Space.s)
                    if !model.isFinished { Text(L("{0}까지", AppText.numbers(relay.relay.expires))).type(.small).foregroundStyle(Tokens.Colors.ink2) }
                }
                ForEach(model.slots.filter { $0.isFilled }) { slot in filled(slot, name: relay.cuts.first { $0.slot == slot.id }?.name ?? "") }
                if let free = model.slots.first(where: \.canShoot) {
                    Button(L("나도 한 컷 찍기"), systemImage: "camera") { model.shoot(free.id) }.buttonStyle(.quiet)
                }
            }
            .animation(Tokens.Motion.spring, value: model.slots)
        } action: {
            if model.isFinished {
                Button(L("사진 저장")) { Task { await model.save() } }.buttonStyle(.main).disabled(model.isWorking)
                Button(L("꾸미기")) { _ = model.decorate() }.buttonStyle(.main(.plain))
            } else {
                ShareLink(item: model.link, subject: Text(model.shareTitle), message: Text(model.shareText)) { Text(L("링크 보내기")) }.buttonStyle(.main)
            }
        }
    }

    private func filled(_ slot: RelayPageModel.Slot, name: String) -> some View {
        HStack(spacing: Tokens.Space.m) {
            Circle().fill(Tokens.Colors.fill)
                .overlay { if let picture = model.picture(slot.id) { PhotoView(image: picture) } }
                .clipShape(Circle()).frame(width: 36, height: 36).accessibilityHidden(true)
            Text(name.isEmpty ? L("이름 없음") : name).type(.body)
            Spacer(minLength: Tokens.Space.s)
            Text(L("{0}번째 칸", slot.id + 1)).type(.body).foregroundStyle(Tokens.Colors.ink2)
        }
        .frame(minHeight: place == .mac ? 40 : 48)
        .contentShape(Rectangle())
        .contextMenu { if slot.canRemove { Button(slot.isMine ? L("내 컷 빼기") : L("이 컷 빼기"), systemImage: "trash", role: .destructive) { Task { await model.remove(slot.id) } } } }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var menu: some View {
        Button(L("링크 복사"), systemImage: "doc.on.doc") { model.copyLink() }
        if !model.isFinished {
            ShareLink(item: model.link, message: Text(model.reminder)) { Label(L("다시 알리기"), systemImage: "bell") }
            Toggle(L("한 사람이 여러 칸 채우기"), isOn: Binding(get: { model.allowsMany }, set: { on in Task { await model.allowMany(on) } }))
        }
        if model.canClose { Button(L("마감하기"), systemImage: "checkmark") { Task { await model.close() } } }
        if model.canReopen { Button(L("다시 열기"), systemImage: "arrow.counterclockwise") { Task { await model.reopen() } } }
        Divider()
        Button(L("릴레이 지우기"), systemImage: "trash", role: .destructive) { Task { if await model.delete() { await app.closeCover() } } }
    }
}
