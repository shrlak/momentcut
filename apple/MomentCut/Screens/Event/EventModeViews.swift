import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

/// 행사 모드: how long to wait, which frame, and the number that ends it.
struct EventSetupView: View {
    let model: EventModeModel
    @Environment(AppModel.self) private var app

    var body: some View {
        NavigationStack {
            StepPage(title: L("행사 모드"), isSheet: true) {
                StripView(frame: app.shooting.frame, background: app.shooting.framePhoto as? Picture).paper().accessibilityHidden(true)
            } tray: { choices } action: {
                Button(L("행사 시작")) { model.turnOn() }.buttonStyle(.main).disabled((model.setup?.pin.count ?? 0) < 4)
            }
            .sheetBar(L("행사 모드")) { model.cancelSetup() }
        }
        .modifier(SheetSize(width: 480, height: 720))
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.m) {
            Line(name: L("찍은 뒤 처음으로")) {
                Segments(L("찍은 뒤 처음으로"), model.idleChoices.map { ($0, $0 < 60 ? L("{0}초", $0) : L("{0}분", $0 / 60)) }, value: Binding(get: { model.setup?.idle ?? 60 }, set: { model.setup?.idle = $0 }))
            }
            Line(name: L("지금 프레임으로 고정")) {
                Toggle(L("지금 프레임으로 고정"), isOn: Binding(get: { model.setup?.lock ?? false }, set: { model.setup?.lock = $0 })).labelsHidden().toggleStyle(.switch)
            }
            Line(name: L("잠금 번호"), note: L("행사 모드를 끌 때 필요해요")) {
                FormField(L("네 자리"), text: Binding(get: { model.setup?.pin ?? "" }, set: { model.setup?.pin = String($0.prefix(4)) }), isPin: true).frame(width: 130)
            }
            if model.setup?.pin.count == 4 {
                Line(name: L("한 번 더")) {
                    FormField(L("네 자리"), text: Binding(get: { model.setup?.again ?? "" }, set: { model.setup?.again = String($0.prefix(4)) }), isPin: true).frame(width: 130)
                }
                .transition(.opacity)
            }
            if let error = model.setup?.error { Text(error).type(.small).foregroundStyle(Tokens.Colors.danger) }
            if model.suggestsGuidedAccess {
                #if os(iOS)
                Text(L("손님이 다른 앱으로 못 가게 하려면 아이폰·아이패드 설정의 ‘사용법 유도’도 켜 주세요.")).type(.small).foregroundStyle(Tokens.Colors.ink2)
                #endif
            }
        }
        .animation(Tokens.Motion.fade, value: model.setup)
    }
}

/// The number of the host, asked before something only the host may do.
struct EventPinView: View {
    let model: EventModeModel

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Tokens.Space.l) {
                Text(model.pinPrompt?.message ?? "").type(.body)
                FormField(L("잠금 번호"), text: Binding(get: { model.pinPrompt?.pin ?? "" }, set: { model.pinPrompt?.pin = String($0.prefix(4)) }), isPin: true).onSubmit { model.confirmPin() }
                if let error = model.pinPrompt?.error { Text(error).type(.small).foregroundStyle(Tokens.Colors.danger) }
                Button(L("번호를 잊었어요")) { Task { await model.unlockAsOwner() } }.buttonStyle(.quiet)
                Spacer(minLength: 0)
            }
            .padding(Tokens.Space.xl)
            .sheetBar(model.pinPrompt?.title ?? "") { model.cancelPin() } end: {
                Button(L("확인")) { model.confirmPin() }.disabled((model.pinPrompt?.pin.count ?? 0) < 4)
            }
        }
        #if os(macOS)
        .frame(width: 400, height: 300).presentationBackground(Tokens.Colors.paper)
        #else
        .presentationDetents([.medium])
        #endif
    }
}

/// The first screen of a guest: the frame, what is celebrated, and a touch to begin. `ShootView` shows it instead of home while 행사 모드 is on.
struct EventStartView: View {
    let shoot: ShootModel
    let model: EventModeModel
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        VStack(spacing: Tokens.Space.xl) {
            Button { Task { await shoot.start() } } label: {
                VStack(spacing: 28) {
                    StripView(frame: shoot.home.shownFrame, background: shoot.session.background as? Picture).frame(maxHeight: place == .phone ? 420 : 480).paper()
                    VStack(spacing: 6) {
                        Title(name)
                        Text(L("화면을 누르면 시작해요")).type(.body).foregroundStyle(Tokens.Colors.ink2)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .accessibilityHint(L("화면을 누르면 시작해요"))
            .accessibilityAddTraits(.isButton)
            if !model.isFrameLocked { FrameRow(home: shoot.home, height: place == .phone ? 72 : 96).frame(maxWidth: 720) }
        }
        .padding(.horizontal, place.margin)
        .padding(.vertical, Tokens.Space.xl)
        .toolbar {
            BarEnd {
                Button(L("행사 끝내기"), systemImage: "lock") { Task { await app.tapEventBadge() } }.labelStyle(.iconOnly)
            }
        }
    }

    private var name: String {
        let title = shoot.home.shownFrame.titleText
        return app.events.collecting?.name ?? (title.isEmpty ? L("네컷을 찍어 볼까요?") : title)
    }
}

/// "The next guest is waiting": ten seconds in which the one before can say that they are still here. Lies over the whole app.
struct EventCountdownView: View {
    let model: EventModeModel

    var body: some View {
        ZStack {
            if let left = model.countdown {
                Tokens.Colors.paper.opacity(0.94).ignoresSafeArea()
                VStack(spacing: Tokens.Space.l) {
                    Text(verbatim: "\(left)").font(.custom(Tokens.Fonts.family, fixedSize: 120).weight(.bold)).monospacedDigit().contentTransition(.numericText(countsDown: true))
                    Text(L("다음 분을 위해 처음 화면으로 돌아가요")).type(.headline).multilineTextAlignment(.center)
                    Button(L("더 할게요")) { model.moreTime() }.buttonStyle(.main).frame(maxWidth: 260).padding(.top, Tokens.Space.s)
                }
                .padding(Tokens.Space.xl)
                .accessibilityAddTraits(.isModal)
            }
        }
        .animation(Tokens.Motion.fade, value: model.countdown)
    }
}
