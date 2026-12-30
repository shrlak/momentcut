import MomentServices
import SwiftUI

// The shared controls. Their texts arrive translated: L("…"). A screen is built from these and from the system's own parts (List, Toggle, Picker, Menu, sheet, toolbar).
// They are the same parts as in design/source/kit.mjs, where the designer's files come from.

extension EnvironmentValues {
    /// Beside the words of a main button. A button that stands alone in the middle needs more.
    @Entry var buttonSide: CGFloat = Tokens.Space.l
}

/// The one main button of a screen. `.plain` stands beside it, `.risk` deletes something.
struct MainButton: ButtonStyle {
    enum Kind { case main, plain, risk }
    var kind = Kind.main
    @Environment(\.buttonSide) private var side
    @Environment(\.place) private var place
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .type(.headline)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, side)
            .frame(maxWidth: .infinity, minHeight: place.button)
            .foregroundStyle(ink)
            .background(fill, in: Capsule())
            .contentShape(Capsule())
            .opacity(isEnabled ? 1 : 0.35)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .brightness(configuration.isPressed ? -0.04 : 0)
            .animation(Tokens.Motion.press, value: configuration.isPressed)
    }

    private var ink: Color {
        switch kind {
        case .main: Tokens.Colors.onAccent
        case .plain: Tokens.Colors.ink
        case .risk: .white
        }
    }

    private var fill: Color {
        switch kind {
        case .main: Tokens.Colors.accent
        case .plain: Tokens.Colors.fill
        case .risk: Tokens.Colors.danger
        }
    }
}

extension ButtonStyle where Self == MainButton {
    static var main: MainButton { MainButton() }
    static func main(_ kind: MainButton.Kind) -> MainButton { MainButton(kind: kind) }
}

/// A button without a shape: words, or a symbol and words.
struct QuietButton: ButtonStyle {
    /// Only its symbol; the words are for VoiceOver.
    var isIcon = false
    @Environment(\.place) private var place
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Group { if isIcon { configuration.label.labelStyle(.iconOnly) } else { configuration.label.labelStyle(QuietLabel()) } }
            .type(.label)
            .lineLimit(1)
            .frame(minWidth: place.control, minHeight: place.control)
            .contentShape(Rectangle())
            .opacity(!isEnabled ? 0.35 : configuration.isPressed ? 0.5 : 1)
            .animation(Tokens.Motion.press, value: configuration.isPressed)
    }

    private struct QuietLabel: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: Tokens.Space.s) { configuration.icon; configuration.title }
        }
    }
}

extension ButtonStyle where Self == QuietButton {
    static var quiet: QuietButton { QuietButton() }
    static var quietIcon: QuietButton { QuietButton(isIcon: true) }
}

/// Two or three quiet buttons with symbols beside each other, from edge to edge. In a language with long words each word stands small under its symbol;
/// very large words stand below each other.
struct Ways<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Group(subviews: content) { parts in
                HStack(spacing: 0) {
                    ForEach(parts) { part in
                        if part.id != parts.first?.id { Spacer(minLength: Tokens.Space.l) }
                        part
                    }
                }
            }
            .buttonStyle(.quiet)
            if size.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 0) { content }.buttonStyle(.quiet)
            } else {
                Group(subviews: content) { parts in
                    HStack(alignment: .top, spacing: Tokens.Space.s) { ForEach(parts) { $0.frame(maxWidth: .infinity) } }
                }
                .buttonStyle(UnderSymbol())
            }
        }
    }

    private struct UnderSymbol: ButtonStyle {
        @Environment(\.isEnabled) private var isEnabled

        func makeBody(configuration: Configuration) -> some View {
            configuration.label.labelStyle(Below())
                .contentShape(Rectangle())
                .opacity(!isEnabled ? 0.35 : configuration.isPressed ? 0.5 : 1)
                .animation(Tokens.Motion.press, value: configuration.isPressed)
        }
    }
    private struct Below: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            VStack(spacing: Tokens.Space.xs) {
                configuration.icon.type(.label).frame(height: 24)
                configuration.title.type(.small).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
            }
            .padding(.vertical, Tokens.Space.xs)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .top)
        }
    }
}

/// Equal columns: as many as leave every view its words, `most` at best and `least` in any case. Without a given width it asks for the room of `most`.
struct EvenColumns: Layout {
    let most: Int
    var least = 2
    var gap = Tokens.Space.s, above = Tokens.Space.xs

    private func measured(_ width: CGFloat?, _ parts: Subviews) -> (count: Int, cell: CGFloat, rows: [CGFloat], width: CGFloat) {
        let widest = parts.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let width = width.flatMap { $0.isFinite ? $0 : nil } ?? widest * CGFloat(most) + gap * CGFloat(most - 1)
        func cell(_ count: Int) -> CGFloat { max(0, (width - gap * CGFloat(count - 1)) / CGFloat(count)) }
        let count = (least...most).last { widest <= cell($0) + 0.5 } ?? least
        let heights = parts.map { $0.sizeThatFits(.init(width: cell(count), height: nil)).height }
        return (count, cell(count), stride(from: 0, to: heights.count, by: count).map { heights[$0..<min($0 + count, heights.count)].max() ?? 0 }, width)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews parts: Subviews, cache: inout ()) -> CGSize {
        guard !parts.isEmpty else { return .zero }
        let grid = measured(proposal.width, parts)
        return CGSize(width: grid.width, height: grid.rows.reduce(0, +) + above * CGFloat(grid.rows.count - 1))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews parts: Subviews, cache: inout ()) {
        guard !parts.isEmpty else { return }
        let grid = measured(bounds.width, parts)
        var top = bounds.minY
        for (row, height) in grid.rows.enumerated() {
            for (column, part) in parts.dropFirst(row * grid.count).prefix(grid.count).enumerated() {
                part.place(at: CGPoint(x: bounds.minX + CGFloat(column) * (grid.cell + gap), y: top + height / 2), anchor: .leading, proposal: .init(width: grid.cell, height: height))
            }
            top += height + above
        }
    }
}

/// One line of words that gets a little smaller before it is cut, and stands as high as its neighbours all the same.
struct SteadyLine: View {
    let text: String
    let type: Tokens.TypeStyle
    init(_ text: String, _ type: Tokens.TypeStyle) { self.text = text; self.type = type }

    var body: some View {
        Text(verbatim: " ").type(type).frame(maxWidth: .infinity, alignment: .leading).accessibilityHidden(true)
            .overlay(alignment: .leading) { Text(text).type(type).lineLimit(1).minimumScaleFactor(0.8) }
    }
}

/// A button that floats over a picture or beside the shutter. Buttons in a toolbar get this look from the system.
struct FloatingButton: ButtonStyle {
    @Environment(\.place) private var place
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .type(.label)
            .padding(.horizontal, Tokens.Space.m)
            .frame(minWidth: place.control, minHeight: place.control)
            .glass()
            .contentShape(Capsule())
            .opacity(isEnabled ? 1 : 0.35)
    }
}

extension ButtonStyle where Self == FloatingButton {
    static var floating: FloatingButton { FloatingButton() }
}

/// Two to four values side by side, one is on, as wide as its words unless `full`. On iPhone and iPad this is the system's segmented control.
/// The one of a Mac is small, does not grow with its place and takes the accent colour, so there it is drawn like on the other two.
struct Segments<Value: Hashable>: View {
    let name: String
    let values: [(Value, String)]
    @Binding var value: Value
    var full = false

    init(_ name: String, _ values: [(Value, String)], value: Binding<Value>, full: Bool = false) {
        self.name = name; self.values = values; _value = value; self.full = full
    }

    var body: some View {
        #if os(macOS)
        MacSegments(values: values, value: $value, full: full).accessibilityRepresentation { picker }
        #else
        Roomy(isOn: !full, more: CGFloat(values.count) * 14) { picker.controlSize(.large).labelsHidden() }
        #endif
    }

    private var picker: some View {
        Picker(name, selection: $value) {
            ForEach(values, id: \.0) { Text($0.1).tag($0.0) }
        }
        .pickerStyle(.segmented)
    }
}

#if os(iOS)
/// As wide as it wants to be and a little more, so that the words of a segmented control do not touch its ends.
private struct Roomy: Layout {
    let isOn: Bool, more: CGFloat
    /// With very large text or in a language with long words it may need more than the screen has; then its words are cut and not the page.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        guard isOn else { return view.sizeThatFits(proposal) }
        let own = view.sizeThatFits(.unspecified)
        let room = proposal.width ?? .infinity
        return CGSize(width: min(own.width + more, room > 0 ? room : own.width), height: own.height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
#endif

#if os(macOS)
private struct MacSegments<Value: Hashable>: View {
    let values: [(Value, String)]
    @Binding var value: Value
    let full: Bool
    @Namespace private var space
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) { ForEach(values, id: \.0) { part($0.0, $0.1) } }
            .padding(2)
            .background(Tokens.Colors.fill, in: Capsule())
            .fixedSize(horizontal: !full, vertical: true)
            .opacity(isEnabled ? 1 : 0.35)
            .animation(reduceMotion ? nil : Tokens.Motion.spring, value: value)
    }

    private func part(_ part: Value, _ name: String) -> some View {
        Button { value = part } label: {
            Text(name).type(.label).lineLimit(1)
                .foregroundStyle(part == value ? Tokens.Colors.ink : Tokens.Colors.ink2)
                .padding(.horizontal, full ? 6 : 14)
                .frame(maxWidth: full ? .infinity : nil, minHeight: 28)
                .background {
                    if part == value {
                        Capsule().fill(scheme == .dark ? Color.white.opacity(0.18) : .white).shadow(color: .black.opacity(scheme == .dark ? 0 : 0.12), radius: 2, y: 1)
                            .matchedGeometryEffect(id: "on", in: space)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
#endif

/// A value that opens a list of values: "4컷 ⌄".
struct ValueMenu<Content: View>: View {
    let text: String
    @ViewBuilder let content: Content
    @Environment(\.place) private var place

    var body: some View {
        Menu { content } label: {
            HStack(spacing: Tokens.Space.xs) {
                Text(text)
                Image(systemName: "chevron.down").imageScale(.small).foregroundStyle(Tokens.Colors.ink2)
            }
            .type(.label)
            .frame(minWidth: place.control, minHeight: place.control)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .fixedSize()
    }
}

/// The name of a control at the left, the control at the right.
struct Line<Control: View>: View {
    let name: String
    var note: String?
    @ViewBuilder let control: Control
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        Group {
            if size.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                    BesideOrBelow { Text(name); HStack(spacing: Tokens.Space.l) { control } }
                    remark
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Tokens.Space.xs)
            } else {
                NameAndControl { Text(name); HStack(spacing: Tokens.Space.l) { control }; remark }
            }
        }
        .type(.body)
        // Lines keep their distance on a Mac too, where the controls themselves are smaller.
        .frame(minHeight: 44)
    }
    @ViewBuilder private var remark: some View { if let note { Text(note).type(.small).foregroundStyle(Tokens.Colors.ink2) } }
}

/// Name, control and perhaps a note under the name. The control stands at the right, and below them when it would leave the name too little room:
/// a wide control in a language with long words.
private struct NameAndControl: Layout {
    private let gap = Tokens.Space.l, above: CGFloat = 8
    private struct Plan { let isBeside: Bool, words: CGFloat }

    private func arrange(_ width: CGFloat, _ parts: Subviews) -> Plan {
        let name = parts[0].sizeThatFits(.unspecified).width, room = width - gap - parts[1].sizeThatFits(.unspecified).width
        let words = max(name, parts.count > 2 ? parts[2].sizeThatFits(.unspecified).width : 0)
        return name <= room || room >= width * 0.4 ? Plan(isBeside: true, words: min(words, room)) : Plan(isBeside: false, words: width)
    }
    /// The name and its note, one point apart.
    private func height(_ width: CGFloat, _ parts: Subviews) -> CGFloat {
        let name = parts[0].sizeThatFits(.init(width: width, height: nil)).height
        return parts.count > 2 ? name + 1 + parts[2].sizeThatFits(.init(width: width, height: nil)).height : name
    }
    /// A note of two lines keeps its distance from the next name.
    private func margin(_ width: CGFloat, _ parts: Subviews) -> CGFloat {
        parts.count > 2 && parts[2].sizeThatFits(.init(width: width, height: nil)).height > parts[2].sizeThatFits(.unspecified).height + 1 ? 6 : 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews parts: Subviews, cache: inout ()) -> CGSize {
        guard parts.count > 1 else { return .zero }
        guard let width = proposal.width, width.isFinite else {
            let sizes = parts.map { $0.sizeThatFits(.unspecified) }
            return CGSize(width: max(sizes[0].width, parts.count > 2 ? sizes[2].width : 0) + gap + sizes[1].width, height: max(height(.infinity, parts), sizes[1].height))
        }
        let plan = arrange(width, parts), words = height(plan.words, parts)
        let control = parts[1].sizeThatFits(.init(width: plan.isBeside ? width - gap - plan.words : width, height: nil)).height
        return CGSize(width: width, height: plan.isBeside ? max(words + 2 * margin(plan.words, parts), control) : above + words + above + control)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews parts: Subviews, cache: inout ()) {
        guard parts.count > 1 else { return }
        let plan = arrange(bounds.width, parts), words = ProposedViewSize(width: plan.words, height: nil)
        let top = plan.isBeside ? bounds.midY - height(plan.words, parts) / 2 : bounds.minY + above
        parts[0].place(at: CGPoint(x: bounds.minX, y: top), proposal: words)
        if parts.count > 2 { parts[2].place(at: CGPoint(x: bounds.minX, y: top + parts[0].sizeThatFits(words).height + 1), proposal: words) }
        if plan.isBeside {
            parts[1].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: .init(width: bounds.width - gap - plan.words, height: nil))
        } else {
            parts[1].place(at: CGPoint(x: bounds.minX, y: bounds.maxY), anchor: .bottomLeading, proposal: .init(width: bounds.width, height: nil))
        }
    }
}

/// For very large text. The control stands beside its name while the name keeps enough room to be read, and below it otherwise.
private struct BesideOrBelow: Layout {
    private let gap: CGFloat = 16
    private func widths(_ width: CGFloat, _ parts: Subviews) -> (name: CGFloat, isBeside: Bool) {
        let name = parts[0].sizeThatFits(.unspecified).width, room = width - gap - parts[1].sizeThatFits(.unspecified).width
        return (min(name, room), name <= room || room >= width * 0.45)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews parts: Subviews, cache: inout ()) -> CGSize {
        guard parts.count == 2 else { return .zero }
        guard let width = proposal.width, width.isFinite else {
            let name = parts[0].sizeThatFits(.unspecified), control = parts[1].sizeThatFits(.unspecified)
            return CGSize(width: name.width + gap + control.width, height: max(name.height, control.height))
        }
        let (name, isBeside) = widths(width, parts)
        if isBeside {
            return CGSize(width: width, height: max(parts[0].sizeThatFits(.init(width: name, height: nil)).height, parts[1].sizeThatFits(.init(width: width - gap - name, height: nil)).height))
        }
        return CGSize(width: width, height: parts[0].sizeThatFits(.init(width: width, height: nil)).height + 8 + parts[1].sizeThatFits(.init(width: width, height: nil)).height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews parts: Subviews, cache: inout ()) {
        guard parts.count == 2 else { return }
        let (name, isBeside) = widths(bounds.width, parts)
        if isBeside {
            parts[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: .init(width: name, height: nil))
            parts[1].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: .init(width: bounds.width - gap - name, height: nil))
        } else {
            parts[0].place(at: bounds.origin, proposal: .init(width: bounds.width, height: nil))
            parts[1].place(at: CGPoint(x: bounds.minX, y: bounds.maxY), anchor: .bottomLeading, proposal: .init(width: bounds.width, height: nil))
        }
    }
}

extension View {
    /// The symbol in front of a line. The words behind it all begin at one edge, also when both are large.
    func rowSymbol() -> some View { modifier(RowSymbol()) }
}
private struct RowSymbol: ViewModifier {
    @ScaledMetric(relativeTo: .body) private var width = 24.0
    func body(content: Content) -> some View { content.frame(width: min(max(width, 24), 44)) }
}

/// A value you set by sliding. `editing` is true while the finger is down, so that one drag is one step to undo.
struct ValueSlider: View {
    let name: String
    @Binding var value: Double
    var range: ClosedRange<Double> = 0...1
    var editing: (Bool) -> Void = { _ in }
    /// The names of a group of sliders are equally wide. Korean ones are short.
    @ScaledMetric private var width = Localizer.shared.language == .ko ? 76.0 : 104

    var body: some View {
        HStack(spacing: Tokens.Space.l) {
            Text(name).type(.body).lineLimit(1).minimumScaleFactor(0.7).frame(width: width, alignment: .leading)
            Slider(value: $value, in: range, onEditingChanged: editing) { Text(name) }.labelsHidden().tint(Tokens.Colors.accent)
        }
        .frame(minHeight: 44)
    }
}

/// Round colours to choose from; the last place can open the system's colour picker.
struct Colours: View {
    let colours: [String]
    let chosen: String?
    var own: Binding<Color>?
    let choose: (String) -> Void
    @Environment(\.place) private var place

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(colours.enumerated()), id: \.offset) { index, hex in
                Button { choose(hex) } label: {
                    Circle().fill(Color(hex: hex)).overlay(Circle().stroke(Tokens.Colors.line, lineWidth: 0.5))
                        .padding(4)
                        .overlay(Circle().stroke(chosen == hex ? Tokens.Colors.accent : .clear, lineWidth: 2))
                        .frame(width: 40, height: 40)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("색 {0}", index + 1))
                .accessibilityAddTraits(chosen == hex ? .isSelected : [])
                if index < colours.count - 1 || own != nil { Spacer(minLength: 0) }
            }
            if let own { ColorPicker(L("다른 색"), selection: own, supportsOpacity: false).labelsHidden().frame(minWidth: 44, minHeight: 44) }
        }
    }
}

extension Color {
    /// "#rrggbb", the way the frames store colours.
    init(hex: String) {
        let v = UInt32(hex.dropFirst().prefix(6), radix: 16) ?? 0
        self.init(.sRGB, red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
    }
}

/// The title of a screen.
struct Title: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).type(.title).tracking(-1).lineLimit(1).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader).contentTransition(.opacity)
    }
}

/// Nothing here yet, or something went wrong: one sentence and one thing to do.
struct Nothing<Action: View>: View {
    let head: String
    var text: String?
    @ViewBuilder var action: Action

    var body: some View {
        VStack(spacing: 6) {
            Text(head).type(.headline).accessibilityAddTraits(.isHeader)
            if let text { Text(text).type(.body).foregroundStyle(Tokens.Colors.ink2).frame(maxWidth: 300) }
            action.environment(\.buttonSide, 28).fixedSize().padding(.top, 18)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
