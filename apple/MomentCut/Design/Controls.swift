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
    @Environment(\.place) private var place
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(QuietLabel())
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
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        guard isOn else { return view.sizeThatFits(proposal) }
        let own = view.sizeThatFits(.unspecified)
        return CGSize(width: min(own.width + more, max(own.width, proposal.width ?? .infinity)), height: own.height)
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
                .padding(.horizontal, 14)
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

    var body: some View {
        HStack(spacing: Tokens.Space.l) {
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                if let note { Text(note).type(.small).foregroundStyle(Tokens.Colors.ink2) }
            }
            Spacer(minLength: 0)
            control
        }
        .type(.body)
        // Lines keep their distance on a Mac too, where the controls themselves are smaller.
        .frame(minHeight: 44)
    }
}

/// A value you set by sliding. `editing` is true while the finger is down, so that one drag is one step to undo.
struct ValueSlider: View {
    let name: String
    @Binding var value: Double
    var range: ClosedRange<Double> = 0...1
    var editing: (Bool) -> Void = { _ in }
    @ScaledMetric private var width = 76.0

    var body: some View {
        HStack(spacing: Tokens.Space.l) {
            Text(name).type(.body).frame(width: width, alignment: .leading)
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
