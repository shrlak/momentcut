import MomentFeatures
import MomentServices
import SwiftUI

// The windows around the account: 로그인, 계정 삭제 and 소식 받기. Windows.swift shows and closes them.

struct LoginView: View {
    let model: AccountModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    VStack(spacing: 6) {
                        Title(L("로그인"))
                        Text(model.loginReason).type(.body).foregroundStyle(Tokens.Colors.ink2)
                    }
                    .padding(.bottom, 28)
                    VStack(spacing: 10) {
                        ForEach(model.providers, id: \.self) { ProviderButton(model: model, provider: $0) }
                    }
                    if let error = model.loginError {
                        Text(error).type(.small).foregroundStyle(Tokens.Colors.danger).padding(.top, Tokens.Space.m)
                    }
                    terms
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Tokens.Space.xl)
                .padding(.bottom, Tokens.Space.l)
                .animation(Tokens.Motion.fade, value: model.loginError)
            }
            .scrollBounceBehavior(.basedOnSize)
            .sheetBar("") { model.closeLogin() }
        }
        .modifier(AccountSheet())
    }

    private var terms: some View {
        VStack(spacing: 0) {
            Text(L("로그인하면 이용약관과 개인정보처리방침에 동의하는 거예요")).type(.small).foregroundStyle(Tokens.Colors.ink2).padding(.top, 18)
            HStack(spacing: Tokens.Space.xl) {
                Button(L("이용약관")) { model.openTerms() }
                Button(L("개인정보처리방침")) { model.openPrivacy() }
            }
            .buttonStyle(.quiet)
        }
    }
}

/// Google and Kakao ask for their own colours.
private struct ProviderButton: View {
    let model: AccountModel
    let provider: LoginProvider
    @Environment(\.place) private var place

    var body: some View {
        Button { Task { await model.signIn(provider) } } label: {
            HStack(spacing: 10) {
                if model.signingIn == provider { ProgressView().controlSize(.small) } else { mark.frame(width: 20, height: 20) }
                Text(AccountModel.buttonText(provider)).type(.headline)
            }
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity, minHeight: place.button)
            .background(ground, in: Capsule())
            .overlay { if provider == .google { Capsule().strokeBorder(Color(hex: "#747775"), lineWidth: 1) } }
            .contentShape(Capsule())
        }
        .buttonStyle(SettingsPress())
        .disabled(model.signingIn != nil)
        .opacity(model.signingIn == nil || model.signingIn == provider ? 1 : 0.35)
    }

    @ViewBuilder private var mark: some View {
        switch provider {
        case .google: Image("google").resizable().scaledToFit()
        case .kakao: Image("kakao").resizable().scaledToFit()
        case .apple: Image(systemName: "apple.logo")
        }
    }
    private var ink: Color {
        switch provider {
        case .google: Color(hex: "#1f1f1f")
        case .kakao: Color(hex: "#191600")
        case .apple: .white
        }
    }
    private var ground: Color {
        switch provider {
        case .google: .white
        case .kakao: Color(hex: "#fee500")
        case .apple: .black
        }
    }
}

// MARK: - 계정 삭제

struct AccountDeletionView: View {
    let model: AccountModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Space.xl) {
                if let step = model.deletion { words(step) }
                if let error = model.deletionError { Text(error).type(.small).foregroundStyle(Tokens.Colors.danger) }
                VStack(spacing: Tokens.Space.s) {
                    if let step = model.deletion { action(step) }
                }
                .disabled(model.isDeleting)
                if model.isDeleting { ProgressView().frame(maxWidth: .infinity) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Tokens.Space.xl)
            .animation(Tokens.Motion.fade, value: model.deletion)
        }
        .scrollBounceBehavior(.basedOnSize)
        .interactiveDismissDisabled(model.isDeleting)
        .modifier(AccountSheet(height: 460))
    }

    @ViewBuilder private func words(_ step: AccountModel.Deletion) -> some View {
        switch step {
        case .warning(let points): text(L("계정을 삭제할까요?"), points)
        case .confirmIdentity(let provider): text(L("본인인지 확인할게요"), [L("{0}로 한 번 더 로그인하면 계정을 지워요.", AccountModel.name(provider))])
        case .endSubscriptionFirst: text(L("구독을 먼저 해지해 주세요"), [L("웹사이트에서 시작한 구독이 남아 있어요. 해지한 뒤 다시 삭제하거나 고객 지원에 알려 주세요.")])
        case .done(let complete): text(L("계정을 삭제했어요"), [AccountModel.doneText(complete: complete)])
        }
    }
    private func text(_ head: String, _ points: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(head).type(.headline).accessibilityAddTraits(.isHeader)
            ForEach(points, id: \.self) { Text($0).type(.body).foregroundStyle(Tokens.Colors.ink2).fixedSize(horizontal: false, vertical: true) }
        }
    }

    @ViewBuilder private func action(_ step: AccountModel.Deletion) -> some View {
        switch step {
        case .warning:
            Button(L("계정 삭제")) { Task { await model.confirmDeletion() } }.buttonStyle(.main(.risk))
            close(L("취소"))
        case .confirmIdentity(let provider):
            Button(AccountModel.buttonText(provider)) { Task { await model.confirmIdentity() } }.buttonStyle(.main(.risk))
            close(L("취소"))
        case .endSubscriptionFirst:
            Button(L("고객 지원")) { model.openSupport() }.buttonStyle(.main)
            close(L("닫기"))
        case .done(let complete):
            if !complete { Button(L("고객 지원")) { model.openSupport() }.buttonStyle(.main) }
            close(L("닫기"))
        }
    }
    private func close(_ name: String) -> some View { Button(name) { model.closeDeletion() }.buttonStyle(.main(.plain)).keyboardShortcut(.cancelAction) }
}

// MARK: - 소식 받기, once after the first login

struct NewsSheet: View {
    @Bindable var model: NewsModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Space.m) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("소식을 받아 볼까요?")).type(.headline).accessibilityAddTraits(.isHeader)
                    Text(L("새 프레임과 혜택을 알려 드려요. 받지 않아도 모든 기능을 쓸 수 있어요.")).type(.body).foregroundStyle(Tokens.Colors.ink2)
                }
                SettingsRows {
                    SettingsToggle(name: NewsWords.name(.sms), note: NewsModel.name(.sms), isOn: $model.wantsSMS)
                    SettingsToggle(name: NewsWords.name(.email), note: NewsModel.name(.email), isOn: $model.wantsEmail)
                }
                SettingsNote(model.sheetError)
                VStack(spacing: Tokens.Space.s) {
                    Button(L("선택 저장")) { Task { await model.saveSheet() } }.buttonStyle(.main)
                    Button(L("받지 않기")) { model.skipSheet() }.buttonStyle(.main(.plain)).keyboardShortcut(.cancelAction)
                }
                .disabled(model.isSavingSheet)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Tokens.Space.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .interactiveDismissDisabled(model.isSavingSheet)
        .modifier(AccountSheet())
    }
}

/// Half the screen on iPhone, higher with large text; one small window on iPad and Mac.
private struct AccountSheet: ViewModifier {
    var height: CGFloat = 400

    func body(content: Content) -> some View {
        content
            .modifier(SheetSize(width: 420, height: height))
            #if os(iOS)
            .presentationDetents([.medium, .large])
            #endif
    }
}
