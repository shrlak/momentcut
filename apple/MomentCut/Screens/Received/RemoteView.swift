import MomentFeatures
import MomentServices
import SwiftUI

/// 폰을 리모컨으로, on the phone: one very large shutter on black.
struct RemoteView: View {
    let model: RemoteModel
    @Environment(AppModel.self) private var app

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.Colors.film.ignoresSafeArea()
                switch model.state {
                case .entry: RemoteEntry(model: model)
                case .lost(let retries): lost(retries)
                case .connecting, .connected: RemoteShutter(model: model)
                }
            }
            .foregroundStyle(Tokens.Colors.filmInk)
            .animation(Tokens.Motion.fade, value: model.state)
            .toolbar {
                BarStart { Button(L("연결 끊기"), systemImage: "xmark") { Task { await app.closeCover() } }.labelStyle(.iconOnly) }
                ToolbarItem(placement: .principal) { Text(model.state == .entry ? L("리모컨") : model.pill).type(.label).foregroundStyle(Tokens.Colors.filmInk) }
            }
            .toolbarTitleDisplayMode(.inline)
            #if os(iOS)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            #else
            .background(DarkWindow())
            #endif
        }
        .environment(\.colorScheme, .dark)
    }

    private func lost(_ retries: Bool) -> some View {
        Nothing(head: model.pill, text: retries ? L("저절로 다시 연결하고 있어요.") : L("촬영 기기의 화면을 켜고 다시 연결해 주세요.")) {
            VStack(spacing: Tokens.Space.l) {
                if retries { ProgressView() }
                Button(L("다시 연결")) { model.reconnect() }.buttonStyle(.main)
            }
        }
    }
}

private struct RemoteShutter: View {
    let model: RemoteModel
    @State private var flash = 0.0
    @Environment(\.place) private var place
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 36) {
            shutter
            VStack(spacing: Tokens.Space.xs) {
                Text(model.hint).type(.headline).multilineTextAlignment(.center).contentTransition(.opacity)
                if model.taken > 0 {
                    Text(L("{0}장 중 {1}장을 찍었어요", model.total, model.taken)).type(.small).foregroundStyle(Tokens.Colors.filmInk2).contentTransition(.numericText())
                }
            }
            controls.frame(minHeight: 44)
        }
        .padding(place.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay { Color.white.opacity(flash).ignoresSafeArea().allowsHitTesting(false) }
        .animation(Tokens.Motion.fade, value: model.hint)
        .onChange(of: model.flashes) {
            guard !reduceMotion else { return }
            flash = 1
            withAnimation(.easeOut(duration: 0.45)) { flash = 0 }
        }
    }

    private var shutter: some View {
        Button { model.shoot() } label: {
            ZStack {
                Circle().strokeBorder(Tokens.Colors.filmInk, lineWidth: 6)
                Circle().fill(Tokens.Colors.filmInk).padding(16)
                if model.count > 0 {
                    Text(verbatim: "\(model.count)").font(.custom(Tokens.Fonts.family, fixedSize: 120).weight(.bold)).monospacedDigit()
                        .foregroundStyle(Tokens.Colors.film).contentTransition(.numericText(countsDown: true))
                } else if model.state == .connecting {
                    ProgressView().tint(Tokens.Colors.film).controlSize(.large).environment(\.colorScheme, .light)
                }
            }
            .frame(maxWidth: 236, maxHeight: 236)
            .aspectRatio(1, contentMode: .fit)
            .contentShape(Circle())
        }
        .buttonStyle(ShutterPress())
        .disabled(!model.canShoot)
        .opacity(model.canShoot || model.count > 0 ? 1 : 0.4)
        .animation(Tokens.Motion.spring, value: model.count)
        .accessibilityLabel(model.shutterText)
        .accessibilityValue(model.count > 0 ? "\(model.count)" : "")
    }

    private struct ShutterPress: ButtonStyle {
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
                .opacity(configuration.isPressed ? 0.85 : 1)
                .animation(Tokens.Motion.press, value: configuration.isPressed)
        }
    }

    /// The timer before the photos, 멈추기 while they are taken.
    @ViewBuilder private var controls: some View {
        if model.canStop {
            Button(L("멈추기")) { model.stop() }.buttonStyle(.floating)
        } else {
            VStack(spacing: Tokens.Space.l) {
                if let timer = model.timer, model.canSetTimer {
                    Segments(L("타이머"), Preferences.timers.map { ($0, SettingsModel.timerText($0)) }, value: Binding(get: { timer }, set: { model.setTimer($0) }))
                }
                if model.canRetake { Button(L("마지막 컷 다시")) { model.retake() }.buttonStyle(.floating) }
            }
        }
    }
}

/// The code of the other screen, or its QR code.
private struct RemoteEntry: View {
    @Bindable var model: RemoteModel
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        VStack(spacing: Tokens.Space.l) {
            Text(L("촬영 기기에 보이는 여섯 자리 숫자를 적어 주세요")).type(.headline).multilineTextAlignment(.center)
            FormField(L("여섯 자리 코드"), text: $model.typedCode)
                .multilineTextAlignment(.center)
                .monospacedDigit()
                #if os(iOS)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                #endif
                .onSubmit(join)
            if !model.codeProblem.isEmpty { Text(model.codeProblem).type(.small).foregroundStyle(Tokens.Colors.filmAccent).multilineTextAlignment(.center) }
            Button(action: join) { if model.isLookingUp { ProgressView() } else { Text(L("연결하기")) } }.buttonStyle(.main).disabled(model.isLookingUp || model.typedCode.isEmpty)
            Button(L("QR 비추기"), systemImage: "qrcode.viewfinder") { app.open(.scanner) }.buttonStyle(.quiet)
        }
        .frame(maxWidth: 360)
        .padding(place.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func join() { Task { await model.join() } }
}
