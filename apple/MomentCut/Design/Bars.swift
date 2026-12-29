import MomentServices
import SwiftUI

// The bars of pages and sheets. iPhone and iPad use the system's bars. A Mac has one bar for the window, with the way back at its start
// and the actions at its end, and a sheet there has a small bar of its own: name in the middle, × right.

/// The action of a page, at the end of the bar.
struct BarEnd<Content: View>: ToolbarContent {
    @ViewBuilder let content: Content

    var body: some ToolbarContent {
        #if os(macOS)
        if #available(macOS 26, *) { ToolbarSpacer(.flexible) } else { ToolbarItem { Spacer() } }
        ToolbarItemGroup { content }
        #else
        ToolbarItemGroup(placement: .primaryAction) { content }
        #endif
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
                if Lead.self != EmptyView.self { ToolbarItem(placement: .principal) { lead } }
                if End.self != EmptyView.self { ToolbarItem(placement: .primaryAction) { end } }
                ToolbarItem(placement: .cancellationAction) { if back != nil { backButton } else { closeButton } }
            }
        #endif
    }
    private var backButton: some View { Button(L("뒤로"), systemImage: "chevron.left") { back?() }.labelStyle(.iconOnly) }
    private var closeButton: some View { Button(L("닫기"), systemImage: "xmark", action: close).labelStyle(.iconOnly) }
}
