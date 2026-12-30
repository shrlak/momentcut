import MomentFeatures
import MomentServices
import SwiftUI

/// 폰을 리모컨으로: the QR code that makes a phone the shutter of this device.
struct RemoteHostSheet: View {
    let model: RemoteHostModel
    @Environment(AppModel.self) private var app

    var body: some View {
        NavigationStack {
            StepPage(title: L("폰을 리모컨으로"), isSheet: true) {
                VStack(spacing: Tokens.Space.l) { picture }
            } tray: { EmptyView() } action: { actions }
                .sheetBar(L("폰을 리모컨으로")) { app.closeSheet() } end: {
                    if model.isConnected { Button(L("연결 끊기")) { model.disconnect(); app.closeSheet() } }
                }
                .animation(Tokens.Motion.fade, value: model.state)
        }
        .modifier(SheetSize(width: 480, height: 640))
        .onDisappear { model.isShown = false }
    }

    @ViewBuilder private var picture: some View {
        switch model.state {
        case .connected:
            Image(systemName: "iphone.radiowaves.left.and.right").font(.system(size: 88, weight: .light)).frame(maxHeight: .infinity).accessibilityHidden(true)
            note(model.status)
        case .failed:
            Nothing(head: L("연결하지 못했어요"), text: model.status) { Button(L("다시 시도")) { Task { await model.open() } }.buttonStyle(.main(.plain)) }
        case .off, .preparing, .waiting:
            if let link = model.link {
                QRPicture(text: link.absoluteString).frame(maxWidth: 280)
                    .contextMenu { Button(L("링크 복사"), systemImage: "doc.on.doc") { model.copyLink() } }
                if !model.code.isEmpty {
                    Text(model.spacedCode).font(.custom(Tokens.Fonts.family, size: 28, relativeTo: .title).weight(.semibold)).tracking(3).monospacedDigit().textSelection(.enabled)
                }
                note(L("리모컨으로 쓸 폰의 카메라로 비춰 주세요"))
            } else {
                ProgressView().controlSize(.large).frame(maxHeight: .infinity)
                note(model.status)
            }
        }
    }
    private func note(_ text: String) -> some View { Text(text).type(.body).foregroundStyle(Tokens.Colors.ink2).multilineTextAlignment(.center) }

    @ViewBuilder private var actions: some View {
        Button(L("카메라 열기")) {
            app.closeSheet()
            app.openCamera()
        }
        .buttonStyle(.main)
        Button(Self.other) { Task { await app.open(TogetherCard.remote) } }.buttonStyle(.main(.plain))
    }
    private static var other: String {
        #if os(iOS)
        if UIDevice.current.userInterfaceIdiom == .phone { return L("이 폰을 리모컨으로 쓰기") }
        #endif
        return L("이 기기를 리모컨으로 쓰기")
    }
}

extension AppModel {
    /// To the camera from a page of 함께. A shoot that is under way goes on where it is.
    @MainActor func openCamera() {
        if section != .shoot { select(.shoot) }
        if let shoot = shooting as? ShootModel, shoot.place == .start { Task { await shoot.start() } }
    }
}
