import MomentServices
import SwiftUI

// The bars of pages and sheets. iPhone and iPad use the system's bars. A Mac has one bar for the window, with the way back at its start
// and the actions at its end, and a sheet there has a small bar of its own: name in the middle, × right. On iPhone and iPad × is right too, and only
// makes room when there is something to save.

/// The action of a page, at the end of the bar.
struct BarEnd<Content: View>: ToolbarContent {
    @ViewBuilder let content: Content

    var body: some ToolbarContent {
        #if os(macOS)
        if #available(macOS 26, *) { ToolbarSpacer(.flexible) } else { ToolbarItem { Spacer() } }
        ToolbarItemGroup { content.tint(Tokens.Colors.ink) }
        #else
        ToolbarItemGroup(placement: .primaryAction) { content.tint(Tokens.Colors.ink) }
        #endif
    }
}

/// The way back or out, at the start of the bar.
struct BarStart<Content: View>: ToolbarContent {
    @ViewBuilder let content: Content

    var body: some ToolbarContent {
        #if os(macOS)
        ToolbarItemGroup(placement: .navigation) { content.tint(Tokens.Colors.ink) }
        #else
        ToolbarItemGroup(placement: .topBarLeading) { content.tint(Tokens.Colors.ink) }
        #endif
    }
}

/// The main button of a page when it stands in the bar: 완료, 저장.
struct BarMain: View {
    let title: String
    let action: () -> Void
    init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }

    var body: some View {
        Button(action: action) {
            Text(title).fontWeight(.semibold).foregroundStyle(Tokens.Colors.onAccent)
                #if os(macOS)
                .fixedSize().padding(.horizontal, 10)
                #endif
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .tint(Tokens.Colors.accent)
    }
}

/// Words in the bar. A Mac draws its round ground close around them.
struct BarWords: View {
    let title: String
    let action: () -> Void
    init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }

    var body: some View {
        Button(action: action) {
            Text(title)
                #if os(macOS)
                .fixedSize().padding(.horizontal, 6)
                #endif
        }
    }
}

extension View {
    /// The bar of a sheet. `lead` stands where the name would be, for a sheet that begins with a choice.
    /// `back`: the step before, in place of ×.
    func sheetBar(_ title: String, back: (() -> Void)? = nil, close: @escaping () -> Void) -> some View { modifier(SheetBar(title: title, back: back, close: close, lead: EmptyView(), end: EmptyView())) }
    func sheetBar<Lead: View>(close: @escaping () -> Void, @ViewBuilder lead: () -> Lead) -> some View { modifier(SheetBar(title: "", close: close, lead: lead(), end: EmptyView())) }
    func sheetBar<End: View>(_ title: String, close: @escaping () -> Void, @ViewBuilder end: () -> End) -> some View { modifier(SheetBar(title: title, close: close, lead: EmptyView(), end: end())) }
}

private struct SheetBar<Lead: View, End: View>: ViewModifier {
    let title: String
    var back: (() -> Void)?
    let close: () -> Void
    let lead: Lead
    let end: End

    func body(content: Content) -> some View {
        #if os(macOS)
        content.safeAreaInset(edge: .top, spacing: 0) {
            ZStack {
                Text(title).type(.headline).lineLimit(1).padding(.horizontal, 90).accessibilityAddTraits(.isHeader)
                HStack(spacing: Tokens.Space.s) {
                    if back != nil { backButton.buttonStyle(.floating) }
                    lead
                    Spacer(minLength: 0)
                    end
                    closeButton.buttonStyle(.floating).keyboardShortcut(.cancelAction)
                }
            }
            .padding(.horizontal, 20).frame(height: 64).background(Tokens.Colors.paper)
        }
        #else
        content
            .navigationTitle(title).toolbarTitleDisplayMode(.inline)
            .toolbar {
                if back != nil { BarStart { backButton } } else if Lead.self != EmptyView.self { ToolbarItem(placement: .topBarLeading) { lead } } else if End.self != EmptyView.self { BarStart { closeButton } }
                BarEnd { if End.self != EmptyView.self { end } else if back == nil { closeButton } }
            }
        #endif
    }
    private var backButton: some View { Button(L("뒤로"), systemImage: "chevron.left") { back?() }.labelStyle(.iconOnly) }
    private var closeButton: some View { Button(L("닫기"), systemImage: "xmark", action: close).labelStyle(.iconOnly) }
}
