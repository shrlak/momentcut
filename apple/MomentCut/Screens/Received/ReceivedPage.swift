import MomentFeatures
import MomentServices
import SwiftUI

/// Every page that a link opens: × and a title, the picture in the middle, one line about it, and what can be done.
/// The picture stands where the strip stands on home.
struct ReceivedPage<Middle: View, Note: View, Actions: View>: View {
    let title: String
    /// The page of a guest stands inside 촬영, which has its own navigation.
    var isInside = false
    @ViewBuilder let middle: Middle
    @ViewBuilder let note: Note
    @ViewBuilder let actions: Actions
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        if isInside { page } else { NavigationStack { page.background(Tokens.Colors.paper) } }
    }

    private var page: some View {
        Group { if place == .phone { phone } else { wide } }
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Button(L("닫기"), systemImage: "xmark") { Task { if isInside { await app.goHome() } else { await app.closeCover() } } }.labelStyle(.iconOnly)
                }
            }
            #if os(iOS)
            .navigationTitle(place == .phone ? title : "")
            #endif
            .toolbarTitleDisplayMode(.inline)
    }

    private var phone: some View {
        VStack(spacing: Tokens.Space.m) {
            middle.frame(maxWidth: .infinity, maxHeight: .infinity).padding(.bottom, Tokens.Space.xl)
            VStack(alignment: .leading, spacing: Tokens.Space.m) { note }.frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: Tokens.Space.s) { actions }
        }
        .padding(.horizontal, place.margin)
        .padding(.top, Tokens.Space.l)
        .padding(.bottom, Tokens.Space.m)
    }

    private var wide: some View {
        Stage { Title(title).animation(Tokens.Motion.fade, value: title) } middle: { middle } trail: {
            VStack(alignment: .leading, spacing: Tokens.Space.l) {
                note
                Spacer(minLength: 0)
                VStack(spacing: Tokens.Space.s) { actions }
            }
            .padding(.top, Tokens.Space.xs)
        }
    }
}

/// The link cannot be opened, or not now. Without a way to try again the only thing left is home.
struct ReceivedProblem: View {
    let title: String
    let text: String
    var retry: (() -> Void)?
    @Environment(AppModel.self) private var app

    private var isOffline: Bool { retry != nil && !app.isOnline }

    var body: some View {
        NavigationStack {
            Nothing(head: isOffline ? L("인터넷에 연결되어 있지 않아요") : title, text: isOffline ? L("연결한 뒤 다시 열어 주세요.") : text) {
                Button(retry == nil ? L("홈으로 가기") : L("다시 열기")) { if let retry { retry() } else { goHome() } }.buttonStyle(.main)
            }
            .background(Tokens.Colors.paper)
            .toolbar {
                ToolbarItem(placement: .navigation) { Button(L("닫기"), systemImage: "xmark") { Task { await app.closeCover() } }.labelStyle(.iconOnly) }
            }
            .toolbarTitleDisplayMode(.inline)
        }
    }

    private func goHome() {
        Task {
            await app.closeCover()
            if app.section != .shoot { app.select(.shoot) }
        }
    }
}

/// Second text beside a picture.
struct NoteText: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { if !text.isEmpty { Text(text).type(.body).foregroundStyle(Tokens.Colors.ink2).fixedSize(horizontal: false, vertical: true).contentTransition(.opacity) } }
}
