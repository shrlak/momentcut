import MomentFeatures
import MomentServices
import SwiftUI

/// Notices, questions and windows of the app, in one place and on every screen the same.
struct Windows: ViewModifier {
    let app: AppModel
    @Environment(\.place) private var place

    func body(content: Content) -> some View {
        let news = app.announcements
        content
            .overlay(alignment: place == .wide ? .bottom : .top) { NoticeView(notice: news.notice) { news.hideNotice() } }
            .alert(news.question?.title ?? "", isPresented: Binding(get: { news.question != nil }, set: { if !$0 { news.answer(false) } }), presenting: news.question) { question in
                Button(question.action, role: question.destructive ? .destructive : nil) { news.answer(true) }
                Button(Announcements.cancel, role: .cancel) { news.answer(false) }
            } message: { question in
                if !question.message.isEmpty { Text(question.message) }
            }
            .alert(app.recovery.offer?.title ?? "", isPresented: Binding(get: { app.prompt == .recovery }, set: { _ in }), presenting: app.recovery.offer) { _ in
                Button(L("이어서 하기")) { app.resumeShoot() }
                Button(L("새로 시작"), role: .cancel) { app.recovery.discard() }
            } message: { Text($0.detail) }
            .sheet(item: Binding(get: { app.sheet }, set: { if $0 == nil { app.closeSheet() } })) { sheet in
                switch sheet {
                case .duo: DuoSheet(model: app.duo)
                case .remoteHost: RemoteHostSheet(model: app.remoteHost)
                case .scanner: ScannerSheet()
                }
            }
            .sheet(item: Binding(get: { window }, set: { if $0 == nil { close() } })) { prompt in
                switch prompt {
                case .eventPin: EventPinView(model: app.eventMode)
                case .login: LoginView(model: app.account.account)
                case .accountDeletion: AccountDeletionView(model: app.account.account)
                case .plans: PlansSheet(model: app.account.offers)
                case .eventSetup: EventSetupView(model: app.eventMode)
                case .news: NewsSheet(model: app.account.news)
                case .recovery: EmptyView()
                }
            }
    }

    /// The prompt that is a sheet; 이어서 하기 is an alert.
    private var window: AppPrompt? { app.prompt == .recovery ? nil : app.prompt }
    /// Swiped away, or closed with Esc.
    private func close() {
        switch app.prompt {
        case .eventPin: app.eventMode.cancelPin()
        case .login: app.account.account.closeLogin()
        case .accountDeletion: app.account.account.closeDeletion()
        case .plans: app.account.offers.close()
        case .eventSetup: app.eventMode.cancelSetup()
        case .news: app.account.news.skipSheet()
        case .recovery, nil: break
        }
    }
}

/// A short sentence that goes away by itself.
struct NoticeView: View {
    let notice: Announcements.Notice?
    let hide: () -> Void
    @Environment(\.place) private var place
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let notice {
                Text(notice.text)
                    .type(.label)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20).padding(.vertical, 12)
                    .glass(in: RoundedRectangle(cornerRadius: 24))
                    .frame(maxWidth: 440)
                    .padding(.horizontal, 20)
                    .onTapGesture(perform: hide)
                    .transition(reduceMotion ? .opacity : .move(edge: place == .wide ? .bottom : .top).combined(with: .opacity))
                    .id(notice.id)
            }
        }
        // Below on iPad, a little into the free edge: the strip above it stays whole.
        .padding(.top, place == .wide ? 0 : 8).padding(.bottom, place == .wide ? -6 : 0)
        .animation(Tokens.Motion.spring, value: notice)
        .onChange(of: notice) { if let text = notice?.text { AccessibilityNotification.Announcement(text).post() } }
    }
}

/// Keys without ⌘: Space, Return, Esc, delete and the arrows. ⌘ keys are in the menu bar.
struct Keys: ViewModifier {
    let app: AppModel
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        content
            .focusable()
            .focusEffectDisabled()
            .focused($isFocused)
            .onAppear { isFocused = true }
            .onKeyPress(keys: [.space, .return, .escape, .delete, .leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
                let key: KeyCommand.Key = switch press.key {
                case .space: .space
                case .return: .enter
                case .escape: .escape
                case .leftArrow: .left
                case .rightArrow: .right
                case .upArrow: .up
                case .downArrow: .down
                default: .delete
                }
                return app.press(key, shift: press.modifiers.contains(.shift), option: press.modifiers.contains(.option)) ? .handled : .ignored
            }
    }
}
