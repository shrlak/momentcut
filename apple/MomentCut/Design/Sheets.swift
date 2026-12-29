import MomentServices
import SwiftUI

// Sheets. A sheet is as high as what it shows, on iPhone, iPad and Mac: no empty half below four lines, and no scrolling before the screen is full.
// `SheetScroll` measures its content and `SheetSize` around the sheet takes that height. A sheet with a picture that takes the space that is left
// (StepPage) keeps the height it asks for.

/// What the content of a sheet needs. It goes up through the environment, because a NavigationStack stands in between.
@MainActor @Observable final class SheetFit {
    var content: CGFloat = 0
    var foot: CGFloat = 0
}

extension EnvironmentValues {
    @Entry var sheetFit: SheetFit?
}

/// Around a sheet: its width on iPad and Mac, and its height.
struct SheetSize: ViewModifier {
    var width: CGFloat = 520
    /// Until the content has been measured, and always when nothing is measured.
    var height: CGFloat = 620
    /// On iPhone when nothing is measured.
    var phone: Set<PresentationDetent> = [.large]
    /// A sheet without a bar has no name and no × above its content.
    var hasBar = true
    @State private var fit = SheetFit()
    @Environment(\.place) private var place
    @Environment(\.isUpright) private var isUpright

    private var needed: CGFloat? { fit.content > 0 ? (fit.content + fit.foot + (hasBar ? Self.bar : 0)).rounded(.up) : nil }

    #if os(macOS)
    private static let bar: CGFloat = 64
    func body(content: Content) -> some View {
        let high = min(needed ?? height, 720)
        // Never higher than its window: otherwise the bar would stand above the edge until the window has grown.
        content.environment(\.sheetFit, fit).frame(width: width).frame(minHeight: 160, idealHeight: high, maxHeight: high)
            .background(SheetWindow(height: high)).presentationBackground(Tokens.Colors.paper)
    }
    #else
    private static let bar: CGFloat = 72
    @ViewBuilder func body(content: Content) -> some View {
        if place == .phone {
            content.environment(\.sheetFit, fit)
                .presentationDetents(needed.map { [.height($0), .large] } ?? phone)
                .presentationDragIndicator(.visible)
                // Words are read on it, so nothing shines through.
                .presentationBackground(Tokens.Colors.raised)
        } else {
            // The sheet gets the size, not its content: what is in it always begins at the top.
            content.environment(\.sheetFit, fit).presentationSizing(SheetExtent(width: isUpright ? min(width, 640) : width, height: min(needed ?? height, 760))).presentationBackground(Tokens.Colors.raised)
        }
    }
    #endif
}

#if os(iOS)
private struct SheetExtent: PresentationSizing {
    let width: CGFloat, height: CGFloat
    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize { ProposedViewSize(width: width, height: height) }
}
#endif

#if os(macOS)
/// The window of a sheet takes its size once, when it opens. This lets it grow and shrink with what it shows, around its middle.
private struct SheetWindow: NSViewRepresentable {
    let height: CGFloat
    func makeNSView(context: Context) -> NSView { NSView() }
    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { [height] in
            guard let window = view.window, window.sheetParent != nil, let shown = window.contentView?.frame.height, abs(shown - height) > 1 else { return }
            var frame = window.frame
            frame.origin.y -= ((height - shown) / 2).rounded(); frame.size.height += height - shown
            window.setFrame(frame, display: true, animate: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        }
    }
}
#endif

extension View {
    /// On what scrolls in a sheet: the sheet becomes as high as this is.
    func fitsSheet() -> some View { modifier(FitsSheet()) }
}
private struct FitsSheet: ViewModifier {
    @Environment(\.sheetFit) private var fit
    func body(content: Content) -> some View { content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fit?.content = $0 } }
}

/// The content of a sheet, and below it the one main button, which stays when the content scrolls.
struct SheetScroll<Content: View, Foot: View>: View {
    var space: CGFloat
    let content: Content
    let foot: Foot
    @Environment(\.sheetFit) private var fit
    @Environment(\.place) private var place

    init(space: CGFloat = 0, @ViewBuilder content: () -> Content, @ViewBuilder foot: () -> Foot) { self.space = space; self.content = content(); self.foot = foot() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: space) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, side)
                .padding(.top, Tokens.Space.xs)
                .padding(.bottom, Foot.self == EmptyView.self ? 20 : Tokens.Space.s)
                .fitsSheet()
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if Foot.self != EmptyView.self {
                VStack(spacing: Tokens.Space.s) { foot }
                    .padding(.horizontal, side).padding(.top, Tokens.Space.m).padding(.bottom, place == .phone ? Tokens.Space.m : side)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fit?.foot = $0 }
            }
        }
    }
    private var side: CGFloat { place == .phone ? Tokens.Margin.phone : Tokens.Space.xl }
}

extension SheetScroll where Foot == EmptyView {
    init(space: CGFloat = 0, @ViewBuilder content: () -> Content) { self.init(space: space, content: content) { EmptyView() } }
}

/// One thing to do in a sheet: a picture, a name, and at the end what follows or what is chosen.
struct SheetRow<Lead: View, End: View>: View {
    let name: String
    let note: String?
    let lead: Lead
    let end: End
    @Environment(\.place) private var place

    init(_ name: String, note: String? = nil, @ViewBuilder lead: () -> Lead, @ViewBuilder end: () -> End) { self.name = name; self.note = note; self.lead = lead(); self.end = end() }

    var body: some View {
        HStack(spacing: Tokens.Space.l) {
            lead.rowSymbol().accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                if let note, !note.isEmpty { Text(note).type(.small).foregroundStyle(Tokens.Colors.ink2).contentTransition(.numericText()) }
            }
            Spacer(minLength: 0)
            end
        }
        .type(.body)
        .frame(minHeight: place == .mac ? 44 : 50)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

extension SheetRow where Lead == Image, End == EmptyView {
    init(_ name: String, symbol: String, note: String? = nil) { self.init(name, note: note) { Image(systemName: symbol) } end: { EmptyView() } }
}

/// Another page or window follows.
struct Onward: View {
    var body: some View { Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(Tokens.Colors.ink2).accessibilityHidden(true) }
}

/// A row that can be pressed: it only becomes lighter, the way rows of the system do.
struct RowPress: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(!isEnabled ? 0.35 : configuration.isPressed ? 0.5 : 1).animation(Tokens.Motion.press, value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == RowPress {
    static var row: RowPress { RowPress() }
}
