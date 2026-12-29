import Foundation

/// What the tools of the frame studio change in a frame, how a new frame starts and which name it gets
/// (js/studio.js and the logic of js/frametab.js). Nothing here knows a screen: questions and messages belong to the caller.

/// What a new frame starts from.
public enum FrameStart: Equatable, Sendable {
    /// An empty frame: one colour, white photo borders, no texts.
    case blank
    /// The frame of the next shoot.
    case current(FrameConfig)
    /// A finished design.
    case preset(String)
}

/// The first version of a new frame. `edition` is the edition in use, `layout` the layout of the next shoot.
public func newFrame(_ start: FrameStart, edition ed: String, layout: String) -> FrameConfig {
    var cfg: FrameConfig
    switch start {
    case .current(let live): cfg = live.sanitized()
    case .preset(let id) where PRESETS.contains { $0.id == id }: cfg = cfgFromPreset(id, nil, edition: ed).sanitized()
    case .blank, .preset: cfg = blankCfg(ed)
    }
    cfg.layout = isLayout(layout) ? layout : "strip"
    return cfg
}

public func blankCfg(_ ed: String) -> FrameConfig {
    let ed = edOk(ed)
    var c = cfgFromPreset(edition(ed).first, ed)
    c.bg = "studio"
    var fx = FrameConfig.BackgroundFx()
    fx.mode = "solid"
    fx.c1 = "#f7f1e6"
    fx.c2 = "#e8d9c4"
    c.bgFx = fx
    c.top = []
    c.corner = "none"
    c.bottom = "none"
    c.border = "white"
    c.borderColor = "#ffffff"
    c.titleText = ""
    c.message = ""
    c.dateOn = false
    c.brandOn = false
    c.titleColor = "#3b2a1a"
    c.textColor = "#5a4a3a"
    return c.sanitized()
}

// MARK: names

/// The name a new frame has until the person types one: "새 프레임 3", "아이보리 3". `count`: frames saved so far.
public func startName(_ start: FrameStart, _ cfg: FrameConfig, count: Int) -> String {
    var name = ""
    switch start {
    case .blank: break
    case .preset(let id): name = PRESETS.first { $0.id == id }?.name ?? ""
    case .current: break
    }
    if name.isEmpty && start != .blank { name = jsSlice(jsTrim(cfg.titleText), 20) }
    return jsTrim("\(name.isEmpty ? "새 프레임" : name) \(count + 1)")
}
/// The name a frame is saved with.
public func resolvedName(_ typed: String, startName: String = "") -> String {
    let name = jsTrim(typed)
    return jsSlice(!name.isEmpty ? name : !startName.isEmpty ? startName : "내 프레임", 30)
}
/// The name for "save as a new frame" when the person did not change it: "이름 사본".
public func copyName(_ name: String) -> String { jsTrim(jsSlice(name, 26) + " 사본") }
/// The name of a design that is saved, or shared as a code (`fallback` "공유 프레임"), without typing one.
public func designName(_ typed: String, _ cfg: FrameConfig, fallback: String) -> String {
    let own = jsTrim(typed), title = jsTrim(cfg.titleText)
    return jsSlice(!own.isEmpty ? own : !title.isEmpty ? title : fallback, 30)
}

// MARK: theme, edition, background

extension FrameConfig {
    /// Another finished design; own texts, date, brand and everything from the studio stay.
    public mutating func applyTheme(_ id: String, edition ed: String) {
        let old = self
        var c = cfgFromPreset(id, nil, edition: ed)
        c.layout = old.layout
        c.titleText = old.titleText
        c.message = old.message
        c.dateOn = old.dateOn
        c.dateFmt = old.dateFmt
        c.brandOn = old.brandOn
        c.brandText = old.brandText
        c.filter = old.filter
        c.bgColor = old.bgColor
        c.bdayName = old.bdayName ?? c.bdayName
        c.bdayAge = old.bdayAge ?? c.bdayAge
        c.keepStudio(of: old)
        self = c
    }
    /// The start frame of another edition; layout and everything from the studio stay.
    public mutating func changeEdition(_ ed: String) {
        let ed = edOk(ed)
        if edition == ed { return }
        var c = cfgFromPreset(MomentEngine.edition(ed).first, ed)
        c.layout = layout
        c.keepStudio(of: self)
        self = c
    }
    private mutating func keepStudio(of old: FrameConfig) {
        logo = old.logo
        overlay = old.overlay
        bgFx = old.bgFx
        texts = old.texts
        frameStickers = old.frameStickers
        layers = old.layers
        slotRadius = old.slotRadius
        slotGap = old.slotGap
        slotMargin = old.slotMargin
        slotBorder = old.slotBorder
        slotShadow = old.slotShadow
    }

    /// Chooses a background and the text colours that go with it.
    public mutating func setBg(_ id: String) {
        if id == "studio" {
            setFx { _ in }
            return
        }
        guard let B = BGS.first(where: { $0.id == id }) else { return }
        bg = id
        preset = ""
        if let title = B.title, let text = B.text {
            titleColor = title
            textColor = text
        } else {
            setTextColors(dark: lum(bgColor) < 0.55)
        }
    }
    /// Changes the own background and switches to it. The text colours follow when it comes on or turns from light to dark.
    public mutating func setFx(_ change: (inout BackgroundFx) -> Void) {
        let was = bg == "studio" ? fxLum(fxOf(self)) < 0.55 : nil
        var fx = fxOf(self)
        change(&fx)
        fx.c1 = hexOr(fx.c1, DEF_FX.c1)
        fx.c2 = hexOr(fx.c2, DEF_FX.c2)
        fx.on = true
        bgFx = fx
        bg = "studio"
        preset = ""
        let isDark = fxLum(fx) < 0.55
        if was != isDark { setTextColors(dark: isDark) }
    }
    private mutating func setTextColors(dark: Bool) {
        titleColor = dark ? "#ffffff" : "#b3263a"
        textColor = dark ? "#e8eefc" : "#3b4a66"
    }

    /// Takes decorations, texts, date and brand off, for a frame that is one finished picture.
    public mutating func plainFrame() {
        top = []
        corner = "none"
        bottom = "none"
        titleText = ""
        message = ""
        dateOn = false
        brandOn = false
        preset = ""
    }

    // MARK: photo windows

    /// The line around the photos; width 0 takes it away. Values that are nil stay as they are.
    public mutating func setSlotBorder(w: Double? = nil, c: String? = nil) {
        let old = slotBorder ?? SlotBorder(w: 0, c: "#ffffff")
        let new = SlotBorder(w: w ?? (old.w > 0 ? old.w : 2), c: hexOr(c, old.c))
        slotBorder = new.w > 0 ? new : nil
    }
    public mutating func resetSlots() {
        slotRadius = nil
        slotGap = nil
        slotMargin = nil
        slotBorder = nil
        slotShadow = nil
    }

    // MARK: free texts

    /// Adds a text and returns its id, nil when there are five already.
    @discardableResult
    public mutating func addText(_ t: String = "여기에 글자") -> String? {
        let list = texts ?? []
        if list.count >= MAX_TEXTS { return nil }
        var new = FreeText(id: sid(), t: t)
        new.size = 26
        new.c = hexOr(titleColor, "#ffffff")
        new.y = 0.45 + 0.05 * Double(list.count)
        new = sanitizeText(new)
        texts = list + [new]
        return new.id
    }
    /// Changes a text; values out of range are pulled back.
    public mutating func setTxt(_ id: String, _ change: (inout FreeText) -> Void) {
        guard var list = texts, let i = list.firstIndex(where: { $0.id == id }) else { return }
        change(&list[i])
        list[i] = sanitizeText(list[i])
        list[i].id = id
        texts = list
    }
    private func sanitizeText(_ t: FreeText) -> FreeText {
        var c = FrameConfig()
        c.texts = [t]
        return c.json["texts"]?.array?.first.flatMap(MomentEngine.sanitizeText) ?? t
    }
    /// Copies a text a little down to the right. Returns the new id, nil when there is no room.
    @discardableResult
    public mutating func dupText(_ id: String) -> String? {
        guard let list = texts, var t = list.first(where: { $0.id == id }), list.count < MAX_TEXTS else { return nil }
        t.id = sid()
        t.x = min(1, t.x + 0.04)
        t.y = min(1, t.y + 0.03)
        texts = list + [t]
        return t.id
    }
    public mutating func delText(_ id: String) {
        let left = (texts ?? []).filter { $0.id != id }
        texts = left.isEmpty ? nil : left
    }

    // MARK: stickers of the frame

    /// Adds a drawn sticker (`a`), an emoji (`e`) or a text (`e` with `color`) near the middle. Returns the id, nil when there is no room.
    @discardableResult
    public mutating func addPin(a: String? = nil, e: String? = nil, color: String? = nil) -> String? {
        let list = frameStickers ?? []
        if list.count >= MAX_PINS { return nil }
        let k = clamp(getLayout(layout, self).k, 0.5, 3)
        let x = 0.35 + Double.random(in: 0..<1) * 0.3
        let y = 0.3 + Double.random(in: 0..<1) * 0.4
        let st = Sticker(x: x, y: y, s: (a == nil ? 70 : 110) * k, t: color == nil ? nil : "text", a: a, e: e, c: color)
        guard let pin = sanitizePin(st.json(k)) else { return nil }
        frameStickers = list + [pin]
        return pin.id
    }
    /// Makes stickers of a finished strip part of the frame. Returns those that had to stay outside: unknown drawings, or no room.
    public mutating func pinStickers(_ stickers: [Sticker]) -> [Sticker] {
        let k = getLayout(layout, self).k
        var pins = frameStickers ?? []
        var left: [Sticker] = []
        for s in stickers {
            let isUnknown = s.a.map { !$0.isEmpty && ART[$0] == nil && PET_ART[$0] == nil } ?? false
            if !isUnknown, pins.count < MAX_PINS, let pin = sanitizePin(s.json(k)) { pins.append(pin) } else { left.append(s) }
        }
        if left.count < stickers.count { frameStickers = pins }
        return left
    }
    /// Takes all stickers out of the frame and returns them as stickers of the strip.
    public mutating func unpinStickers() -> [Sticker] {
        let k = getLayout(layout, self).k
        let out = (frameStickers ?? []).map { p in
            let s = p.s * k / (p.k == 0 ? 1 : p.k)
            if p.t == "text" { return Sticker(x: p.x, y: p.y, s: s, r: p.r, t: "text", e: p.e, c: p.c) }
            if let a = p.a, !a.isEmpty { return Sticker(x: p.x, y: p.y, s: s, r: p.r, a: a) }
            return Sticker(x: p.x, y: p.y, s: s, r: p.r, e: p.e)
        }
        frameStickers = nil
        return out
    }

    // MARK: logo and frame picture

    /// Puts a logo in, or another picture in its place. `src` is a data URL, see `logoSize`.
    public mutating func setLogo(src: String) {
        var new = logo ?? Logo(src: src)
        new.src = src
        logo = new
    }
    /// Moves the logo. At the bottom middle it takes the place of the brand text; true says that the brand text was switched off.
    @discardableResult
    public mutating func setPos(_ pos: String) -> Bool {
        guard logo != nil, POS_IDS.contains(pos) else { return false }
        logo?.pos = pos
        if pos != "bc" || !brandOn { return false }
        brandOn = false
        return true
    }
    /// Uses a stored picture for the current layout. `clearShare` is `slotClearShare` of the picture: without see-through photo
    /// windows it goes under the photos, and the answer is true. Tell the person then.
    @discardableResult
    public mutating func setOverlay(_ id: String, clearShare: Double) -> Bool {
        var ov = overlay ?? Overlay()
        ov.pictures[layout] = id
        let goesUnder = ov.pos != "under" && clearShare < 0.3
        if goesUnder { ov.pos = "under" }
        overlay = ov
        return goesUnder
    }
    /// Takes the picture of the current layout out. false: there was none.
    @discardableResult
    public mutating func removeOverlay() -> Bool {
        guard overlay?.pictures[layout] != nil else { return false }
        overlay?.pictures[layout] = nil
        if overlay?.pictures.isEmpty == true { overlay = nil }
        return true
    }
}

/// Distance of the photos in a layout without own settings: where the slider for the gap starts.
public func baseGap(_ layout: String) -> Double {
    let L = baseLayout(layout), S = L.slots
    return jsRound((layout == "strip" ? S[1].y - S[0].y - S[0].h : S[1].x - S[0].x - S[0].w) / L.k)
}

private extension Sticker {
    /// The sticker as the frame stores it; `k` is the drawing scale of its layout.
    func json(_ k: Double) -> FrameJSON {
        let place: [(String, FrameJSON?)] = [("x", .number(x)), ("y", .number(y)), ("s", .number(s)), ("r", .number(r)), ("k", .number(k))]
        return .members(place + [("t", t), ("a", a), ("e", e), ("c", c)].map { ($0.0, $0.1.map(FrameJSON.string)) })
    }
}

// MARK: undo

/// The steps back and forward while a frame is edited: at most 60, and quick changes in a row (a slider) are one step.
public struct FrameHistory: Equatable, Sendable {
    private var back: [FrameConfig] = []
    private var forward: [FrameConfig] = []
    private var last = Date.distantPast
    public init() {}
    public var canUndo: Bool { !back.isEmpty }
    public var canRedo: Bool { !forward.isEmpty }

    /// Call before each change. `force`: always a step of its own (layers, adding and deleting).
    public mutating func willChange(_ cfg: FrameConfig, force: Bool = false, at now: Date = Date()) {
        let isSameGesture = !force && now.timeIntervalSince(last) < 0.6
        last = now
        if isSameGesture { return }
        back.append(cfg)
        if back.count > 60 { back.removeFirst() }
        forward = []
    }
    /// The frame before the last step; `cfg` is the current one.
    public mutating func undo(_ cfg: FrameConfig) -> FrameConfig? {
        guard let old = back.popLast() else { return nil }
        forward.append(cfg)
        last = .distantPast
        return old
    }
    public mutating func redo(_ cfg: FrameConfig) -> FrameConfig? {
        guard let new = forward.popLast() else { return nil }
        back.append(cfg)
        last = .distantPast
        return new
    }
}
