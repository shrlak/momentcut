import CoreText
import MomentServices
import SwiftUI

// The look of the app in code. Values come from Tokens.swift; screens use only what is in this folder.

extension Color {
    /// A colour that follows the light or dark appearance of the system. `(0xRRGGBB, alpha)`
    init(light: (UInt32, Double), dark: (UInt32, Double)) {
        #if os(macOS)
        self.init(nsColor: NSColor(name: nil) { look in
            let c = look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: Color.part(c.0, 16), green: Color.part(c.0, 8), blue: Color.part(c.0, 0), alpha: c.1)
        })
        #else
        self.init(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: Color.part(c.0, 16), green: Color.part(c.0, 8), blue: Color.part(c.0, 0), alpha: c.1)
        })
        #endif
    }

    private static func part(_ hex: UInt32, _ shift: UInt32) -> CGFloat { CGFloat((hex >> shift) & 0xFF) / 255 }
}

/// The kind of place a screen is drawn in. It decides margins, text sizes and where things stand.
enum Place {
    case phone, wide, mac

    var margin: CGFloat { self == .phone ? Tokens.Margin.phone : Tokens.Margin.wide }
    var gutter: CGFloat { self == .phone ? Tokens.Gutter.phone : Tokens.Gutter.wide }
    var control: CGFloat { self == .mac ? Tokens.Size.touchMac : Tokens.Size.touch }
    var button: CGFloat { self == .mac ? Tokens.Size.buttonMac : Tokens.Size.button }
    var row: CGFloat { self == .mac ? Tokens.Size.rowMac : Tokens.Size.row }
}

extension EnvironmentValues {
    @Entry var place: Place = .phone
    /// The place of the whole window. `place` can be a phone in one column of an upright iPad; a sheet stands over all of them and asks this.
    @Entry var screen: Place = .phone
    /// An iPad held upright, or a window that is as narrow: too little width for three columns.
    @Entry var isUpright = false
}

/// Reads the size class once, at the top of the app, and hands the place down. Not in a sheet: on iPad a sheet is as narrow as a phone.
struct PlaceReader: ViewModifier {
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var width
    @State private var isTall = false
    #endif

    func body(content: Content) -> some View {
        #if os(macOS)
        content.environment(\.place, .mac).environment(\.screen, .mac)
        #else
        content.environment(\.place, width == .regular ? .wide : .phone).environment(\.screen, width == .regular ? .wide : .phone)
            .environment(\.isUpright, width == .regular && isTall)
            // Measured behind the keyboard, which must not turn the page around.
            .background { Color.clear.ignoresSafeArea().onGeometryChange(for: Bool.self) { $0.size.width < max(950, $0.size.height) } action: { isTall = $0 } }
        #endif
    }
}

private struct TypeModifier: ViewModifier {
    let type: Tokens.TypeStyle
    let scale: CGFloat
    /// How much 100 points have grown with the text size.
    @ScaledMetric private var grown: CGFloat
    @Environment(\.place) private var place

    init(type: Tokens.TypeStyle, scale: CGFloat) { self.type = type; self.scale = scale; _grown = ScaledMetric(wrappedValue: 100, relativeTo: type.values.style) }

    func body(content: Content) -> some View {
        let v = type.values, size = (place == .phone ? v.phone : place == .wide ? v.wide : v.mac) * scale
        // Our font has Korean and plain Latin letters. The other languages would get theirs from here and there; the system's font has them all.
        content.font(AppFonts.hasLetters ? Font.custom(Tokens.Fonts.family, size: size, relativeTo: v.style).weight(v.weight) : Font.system(size: size * grown / 100, weight: v.weight))
    }
}

extension View {
    /// One of the six text styles. The size grows with the text size the person chose in the system.
    /// `scale` is for a group of labels that all get a little smaller together, where one of them has a long word.
    func type(_ type: Tokens.TypeStyle, scale: CGFloat = 1) -> some View { modifier(TypeModifier(type: type, scale: scale)) }

    /// The layer of controls that floats above content: Liquid Glass where the system has it, a blur before that.
    @ViewBuilder func glass(in shape: some Shape = Capsule()) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            glassEffect(.regular.interactive(), in: shape)
        } else {
            background(.regularMaterial, in: shape).overlay(shape.stroke(Tokens.Colors.line, lineWidth: 0.5))
        }
    }
}

enum AppFonts {
    /// Whether our font has the letters of the app's language.
    static var hasLetters: Bool { Localizer.shared.language.printed == Localizer.shared.language }

    #if os(iOS)
    /// The system draws the titles of its bars and its segmented controls itself and has to be told the typeface. Before the first screen, and again for
    /// another language.
    @MainActor static func dressBars() {
        func font(_ size: CGFloat, _ weight: UIFont.Weight, _ style: UIFont.TextStyle) -> UIFont {
            let face = UIFontDescriptor(fontAttributes: [.family: Tokens.Fonts.family, .traits: [UIFontDescriptor.TraitKey.weight: weight]])
            return UIFontMetrics(forTextStyle: style).scaledFont(for: hasLetters ? UIFont(descriptor: face, size: size) : .systemFont(ofSize: size, weight: weight))
        }
        let words = font(15, .medium, .callout)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: words, .foregroundColor: UIColor(Tokens.Colors.ink2)], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: words, .foregroundColor: UIColor(Tokens.Colors.ink)], for: .selected)
        UINavigationBar.appearance().titleTextAttributes = [.font: font(17, .semibold, .headline)]
    }
    #endif

    /// Makes the fonts in the app available to SwiftUI and to the code that draws the strips. Call once, before the first screen.
    static func register() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        CTFontManagerRegisterFontURLs(urls as CFArray, .process, true, nil)
    }
}
