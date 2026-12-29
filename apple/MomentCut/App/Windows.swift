import MomentFeatures
import MomentServices
import SwiftUI

/// Notices, questions and windows of the app, in one place and on every screen the same.
struct Windows: ViewModifier {
    let app: AppModel

    func body(content: Content) -> some View {
        let news = app.announcements
        content
            .overlay(alignment: .top) { NoticeView(notice: news.notice) { news.hideNotice() } }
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
    }
}

/// A short sentence that goes away by itself.
struct NoticeView: View {
    let notice: Announcements.Notice?
    let hide: () -> Void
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
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    .id(notice.id)
            }
        }
        .padding(.top, 8)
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
                return app.press(key, shift: press.modifiers.contains(.shift)) ? .handled : .ignored
            }
    }
}
