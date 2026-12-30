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

/// A line in the middle of the bar, where a page has no title of its own. The bar of a Mac window gives it only the room it asks for.
struct BarName: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).type(.label).lineLimit(1)
            #if os(macOS)
            .fixedSize().padding(.horizontal, 12)
            #endif
    }
}

/// A button in the bar above the black of a camera.
struct FilmBarButton: ToolbarContent {
    let title: String, symbol: String
    var isAtEnd = false, isEnabled = true
    let action: () -> Void

    var body: some ToolbarContent {
        #if os(macOS)
        // The bar of a Mac window keeps the look of the window, light on a light Mac. So the button brings its own dark circle.
        if isAtEnd { if #available(macOS 26, *) { ToolbarSpacer(.flexible) } else { ToolbarItem { Spacer() } } }
        if #available(macOS 26, *) { ToolbarItem(placement: isAtEnd ? .automatic : .navigation) { round }.sharedBackgroundVisibility(.hidden) } else {
            ToolbarItem(placement: isAtEnd ? .automatic : .navigation) { round }
        }
        #else
        if isAtEnd { BarEnd { plain } } else { BarStart { plain } }
        #endif
    }
    #if os(macOS)
    private var round: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(Tokens.Colors.filmInk.opacity(isEnabled ? 1 : 0.35))
                .frame(width: 34, height: 34).background(Tokens.Colors.filmCell, in: Circle()).contentShape(Circle())
        }
        .buttonStyle(.plain).disabled(!isEnabled).help(title).accessibilityLabel(title)
    }
    #else
    private var plain: some View { Button(title, systemImage: symbol, action: action).labelStyle(.iconOnly).disabled(!isEnabled) }
    #endif
}

/// The line in the middle of that bar.
struct FilmBarName: ToolbarContent {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some ToolbarContent {
        #if os(macOS)
        if #available(macOS 26, *) { ToolbarItem(placement: .principal) { name }.sharedBackgroundVisibility(.hidden) } else { ToolbarItem(placement: .principal) { name } }
        #else
        ToolbarItem(placement: .principal) { name }
        #endif
    }
    private var name: some View { BarName(text).foregroundStyle(Tokens.Colors.filmInk) }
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
                if back != nil { BarStart { backButton } } else if Lead.self != EmptyView.self { BarLead(lead: lead) } else if End.self != EmptyView.self { BarStart { closeButton } }
                BarEnd { if End.self != EmptyView.self { end } else if back == nil { closeButton } }
            }
        #endif
    }
    private var backButton: some View { Button(L("뒤로"), systemImage: "chevron.left") { back?() }.labelStyle(.iconOnly) }
    private var closeButton: some View { Button(L("닫기"), systemImage: "xmark", action: close).labelStyle(.iconOnly) }
}

// MARK: - The tabs

/// Pages that need the whole screen of an iPhone. While there is one, the tabs of the app are away.
@MainActor @Observable final class TabRoom {
    private(set) var pages: Set<UUID> = []
    func set(_ page: UUID, _ isOpen: Bool) { if isOpen { pages.insert(page) } else { pages.remove(page) } }
}

extension EnvironmentValues {
    @Entry var tabRoom: TabRoom?
}

extension View {
    /// This page has one main button at the bottom, where the tabs would be.
    func coversTabs(_ isOn: Bool = true) -> some View { modifier(CoversTabs(isOn: isOn)) }
}
private struct CoversTabs: ViewModifier {
    let isOn: Bool
    @State private var id = UUID()
    @State private var isThere = false
    @Environment(\.tabRoom) private var room
    @Environment(\.place) private var place
    func body(content: Content) -> some View {
        content
            .onAppear { isThere = true }
            .onDisappear { isThere = false }
            .onChange(of: isThere && isOn && place == .phone, initial: true) { _, now in room?.set(id, now) }
            .onDisappear { room?.set(id, false) }
    }
}

/// The space between two groups of buttons at the start of the bar.
struct BarGap: ToolbarContent {
    var body: some ToolbarContent {
        #if os(iOS)
        if #available(iOS 26, *) { ToolbarSpacer(.fixed, placement: .topBarLeading) }
        #else
        if #available(macOS 26, *) { ToolbarSpacer(.fixed, placement: .navigation) }
        #endif
    }
}

#if os(iOS)
/// A choice at the start of a sheet's bar. It has a ground of its own and needs none from the bar.
private struct BarLead<Lead: View>: ToolbarContent {
    let lead: Lead
    var body: some ToolbarContent {
        if #available(iOS 26, *) { ToolbarItem(placement: .topBarLeading) { lead }.sharedBackgroundVisibility(.hidden) } else { ToolbarItem(placement: .topBarLeading) { lead } }
    }
}
#endif
