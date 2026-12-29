import Foundation
import MomentEngine

/// What a person decided for an event frame. The engine draws the frame pictures from it.
public struct EventSpec: Equatable, Sendable {
    public var kind: EventKind
    /// Frame title, at most 22 long.
    public var name: String
    /// "2026-12-25" or ""
    public var date = ""
    public var phrase = ""
    /// Without #.
    public var hashtag = ""
    /// Weddings only, at most 7 long.
    public var monogram = ""
    public var background: String
    public var accent: String
    /// A data URL (png or jpeg).
    public var logo: String?
    public init(kind: EventKind, name: String) {
        self.kind = kind; self.name = name
        background = kind.colors.background; accent = kind.colors.accent
    }
}

/// Turns an event into a frame. The website makes the same frame from the same words (js/eventkit.js, `buildCfg`), so a frame file
/// opens in both.
public enum EventFrame {
    /// The frame without its drawn pictures; whoever stores the pictures fills in `overlay`.
    ///
    /// An event frame belongs to 설날 only when it is made there, otherwise to 일반. The website turns 생일, 발렌타인 and 졸업 into
    /// 크리스마스 here, which then switched the whole app to 크리스마스.
    public static func config(_ spec: EventSpec, edition: String, layout: String) -> FrameConfig {
        var cfg = FrameConfig()
        let newYear = edition == "ny", line = brandLine(spec), text = textColors(background: spec.background, accent: spec.accent)
        cfg.edition = newYear ? "ny" : "basic"; cfg.v = newYear ? 2 : 3
        cfg.layout = layout; cfg.preset = ""
        cfg.bg = "studio"; cfg.bgFx = background(spec)
        cfg.borderColor = spec.accent
        cfg.titleText = EventText.cut(spec.name, 22); cfg.titleFont = spec.kind.font
        cfg.titleColor = text.title; cfg.textColor = text.text
        cfg.message = EventText.cut(spec.phrase, 28); cfg.dateOn = false
        cfg.brandText = line; cfg.brandOn = !line.isEmpty
        cfg.mood = spec.kind.mood
        switch spec.kind {
        case .wedding: cfg.slotRadius = 6; cfg.slotShadow = 0.25; cfg.slotBorder = .init(w: 2, c: spec.accent)
        case .church: cfg.slotRadius = 14; cfg.slotShadow = 0.35
        case .company: cfg.slotRadius = 0; cfg.slotShadow = 0
        case .birthday: cfg.slotRadius = 18; cfg.slotShadow = 0.3; cfg.slotBorder = .init(w: 3, c: "#ffffff")
        case .club: cfg.slotRadius = 4; cfg.slotShadow = 0.2; cfg.slotBorder = .init(w: 2, c: spec.accent)
        case .other: cfg.slotRadius = 8; cfg.slotShadow = 0.3
        }
        if let src = spec.logo {
            var logo = FrameConfig.Logo(src: src)
            logo.pos = spec.kind == .company ? "tc" : "bc"
            logo.size = spec.kind == .company ? 1 : 0.9
            cfg.logo = logo
            if spec.kind != .company {
                // The logo takes the place of the small line; as much of it as fits moves up to the phrase.
                cfg.brandOn = false
                if !line.isEmpty {
                    let date = EventText.dotted(spec.date), tag = spec.hashtag.isEmpty ? "" : "#" + spec.hashtag
                    let tries = [[spec.phrase, date, tag], [spec.phrase, date], [spec.phrase, tag], [spec.phrase]].map(joined)
                    cfg.message = EventText.cut(tries.first { $0.utf16.count <= 28 } ?? spec.phrase, 28)
                }
            }
        }
        return cfg
    }

    /// "2026.12.25  ·  #우리의날", at most 30 long.
    static func brandLine(_ spec: EventSpec) -> String {
        EventText.cut(joined([EventText.dotted(spec.date), spec.hashtag.isEmpty ? "" : "#" + spec.hashtag]), 30)
    }
    private static func joined(_ parts: [String]) -> String { parts.filter { !$0.isEmpty }.joined(separator: "  ·  ") }

    private static func background(_ spec: EventSpec) -> FrameConfig.BackgroundFx {
        let bg = spec.background, accent = spec.accent
        var fx = FrameConfig.BackgroundFx()
        fx.on = true; fx.c1 = bg
        switch spec.kind {
        case .wedding: fx.mode = "grad"; fx.c2 = mix(bg, accent, 0.1)
        case .church: fx.mode = "grad"; fx.c1 = mix(bg, "#ffffff", 0.5); fx.c2 = mix(bg, accent, 0.14)
        case .company: fx.mode = "solid"; fx.c2 = bg
        case .birthday: fx.mode = "dots"; fx.c2 = mix(bg, accent, 0.14); fx.angle = 0; fx.size = 34
        case .club: fx.mode = "stripes"; fx.c2 = mix(bg, accent, 0.08); fx.angle = 45; fx.size = 44
        case .other: fx.mode = "grad"; fx.c2 = mix(bg, accent, 0.22); fx.angle = 160
        }
        return fx
    }

    /// Title and text colours that stay readable on the background.
    static func textColors(background bg: String, accent: String) -> (title: String, text: String) {
        let dark = lum(bg) < 0.5
        let title = dark ? (lum(accent) > 0.5 ? accent : "#ffffff") : (lum(accent) < 0.62 ? accent : mix(accent, "#000000", 0.45))
        return (title, dark ? mix("#ffffff", bg, 0.18) : mix("#3a3a48", bg, 0.1))
    }

    /// The colour `t` of the way from a to b.
    static func mix(_ a: String, _ b: String, _ t: Double) -> String {
        func parts(_ hex: String) -> [Double] {
            let n = Int(hex.dropFirst(), radix: 16) ?? 0
            return [n >> 16 & 255, n >> 8 & 255, n & 255].map(Double.init)
        }
        return "#" + zip(parts(a), parts(b)).map { String(format: "%02x", Int(($0 + ($1 - $0) * t + 0.5).rounded(.down))) }.joined()
    }
}
