import Foundation

/// The layers of a frame: their order, eye, lock and names, and everything the layer panel can do with them (js/studio.js, "layer ops").
/// Keys: "logo", "t_<id>" for free texts and "p_<id>" for pinned stickers can move; "overlay" goes over or under the photos;
/// "bg", "photos", "deco", "title", "msg", "date" and "brand" have a fixed place.

// MARK: reading

/// The movable layers in their original order: logo, texts, stickers.
func freeKeys(_ cfg: FrameConfig) -> [String] {
    (cfg.logo == nil ? [] : ["logo"]) + (cfg.texts ?? []).map { "t_" + $0.id } + (cfg.frameStickers ?? []).map { "p_" + $0.id }
}
/// The movable layers from bottom to top. What has no place yet (new elements) is on top.
public func layerOrder(_ cfg: FrameConfig) -> [String] {
    let all = freeKeys(cfg)
    var out: [String] = []
    for k in (cfg.layers?.order ?? []) + all where all.contains(k) && !out.contains(k) { out.append(k) }
    return out
}
public func isHidden(_ cfg: FrameConfig, _ k: String) -> Bool { cfg.layers?.hide?.contains(k) ?? false }
public func isLocked(_ cfg: FrameConfig, _ k: String) -> Bool { cfg.layers?.lock?.contains(k) ?? false }
func textByKey(_ cfg: FrameConfig, _ k: String) -> FrameConfig.FreeText? { cfg.texts?.first { "t_" + $0.id == k } }
func pinByKey(_ cfg: FrameConfig, _ k: String) -> FrameConfig.Pin? { cfg.frameStickers?.first { "p_" + $0.id == k } }

func decoOn(_ c: FrameConfig) -> Bool {
    !c.top.isEmpty || (!c.corner.isEmpty && c.corner != "none") || (!c.bottom.isEmpty && c.bottom != "none")
}

private let SYS_NAME = [
    "bg": "배경", "photos": "사진 칸", "overlay": "프레임 그림", "deco": "장식", "title": "제목", "msg": "문구", "date": "날짜",
    "brand": "작은 글씨", "logo": "로고",
]
/// The Korean name of a layer nobody renamed.
public func defaultName(_ c: FrameConfig, _ k: String) -> String {
    if let name = SYS_NAME[k] { return name }
    if k.hasPrefix("t") {
        let text = jsTrim(textByKey(c, k)?.t ?? "")
        return text.isEmpty ? "글자" : jsSlice(text, 20)
    }
    guard let p = pinByKey(c, k) else { return "스티커" }
    if p.t == "text" { return "스티커 " + (p.e ?? "") }
    if let a = p.a, !a.isEmpty { return "스티커 " + (ART_NAMES[a] ?? "그림 스티커") }
    return "스티커 " + (p.e ?? "스티커")
}
private func ownName(_ c: FrameConfig, _ k: String) -> String? { c.layers?.names?.first { $0.k == k }?.n }

/// One line of the layer panel.
public struct LayerRow: Identifiable, Equatable, Sendable {
    public enum Kind: String, Sendable { case logo, text, pin, core, overlay, photos, bg }
    public var id: String { key }
    public let key: String
    public let kind: Kind
    /// The person's own name for it, or the Korean default name.
    public let name: String
    public var hidden = false
    public var locked = false
    public var canHide = false
    public var canLock = false
    public var canMove = false
    /// It can go one step up or down.
    public var up = false
    public var down = false
    public var canDup = false
    public var canDel = false
    /// Always there: photo windows and background.
    public var fixed = false
}

/// The lines of the layer panel, top layer first.
public func layerList(_ c: FrameConfig) -> [LayerRow] {
    var rows: [LayerRow] = []
    func row(_ key: String, _ kind: LayerRow.Kind, _ set: (inout LayerRow) -> Void) {
        var r = LayerRow(key: key, kind: kind, name: ownName(c, key) ?? defaultName(c, key))
        set(&r)
        rows.append(r)
    }
    let free = layerOrder(c)
    for (i, k) in free.reversed().enumerated() {
        let kind: LayerRow.Kind = k == "logo" ? .logo : k.hasPrefix("t") ? .text : .pin
        let hasRoom = switch kind {
        case .text: (c.texts ?? []).count < MAX_TEXTS
        case .pin: (c.frameStickers ?? []).count < MAX_PINS
        default: false
        }
        row(k, kind) {
            $0.hidden = isHidden(c, k)
            $0.locked = isLocked(c, k)
            $0.canHide = true
            $0.canLock = true
            $0.canMove = free.count > 1
            $0.up = i > 0
            $0.down = i < free.count - 1
            $0.canDup = !$0.locked && hasRoom
            $0.canDel = !$0.locked
        }
    }
    func core(_ key: String, isOn: Bool, canDel: Bool = true) {
        row(key, .core) {
            $0.hidden = !isOn
            $0.canHide = true
            $0.canDel = canDel
        }
    }
    let stash = c.layers?.stash
    let hasTitle = !jsTrim(c.titleText).isEmpty, hasLine = !jsTrim(c.message).isEmpty
    core("brand", isOn: c.brandOn, canDel: c.brandOn)
    core("date", isOn: c.dateOn, canDel: c.dateOn)
    if hasLine || stash?.msg?.isEmpty == false { core("msg", isOn: hasLine) }
    if hasTitle || stash?.title?.isEmpty == false { core("title", isOn: hasTitle) }
    if decoOn(c) || stash?.deco != nil { core("deco", isOn: decoOn(c)) }

    let ov = overlayIds(c).isEmpty ? nil : c.overlay
    let isUnder = ov?.pos == "under"
    func overlay() {
        row("overlay", .overlay) {
            $0.hidden = isHidden(c, "overlay")
            $0.locked = isLocked(c, "overlay")
            $0.canHide = true
            $0.canLock = true
            $0.canMove = true
            $0.up = isUnder
            $0.down = !isUnder
            $0.canDel = !$0.locked && ov?.pictures[c.layout] != nil
        }
    }
    func fixed(_ key: String, _ kind: LayerRow.Kind) {
        row(key, kind) {
            $0.locked = true
            $0.fixed = true
        }
    }
    if ov != nil && !isUnder { overlay() }
    fixed("photos", .photos)
    if isUnder { overlay() }
    fixed("bg", .bg)
    return rows
}

/// Ids of the frame pictures, in the order of the layouts.
public func overlayIds(_ cfg: FrameConfig) -> [String] {
    LAYOUTS.compactMap { cfg.overlay?.pictures[$0.id] }.filter(isOverlayID)
}

/// The top text or sticker at a point (0…1 of the strip); hidden and locked ones are skipped.
public func hitLayer(_ x: Double, _ y: Double, _ c: FrameConfig) -> String? {
    let L = getLayout(c.layout, c)
    let measure = Engine.makeCanvas(1, 1)
    for k in layerOrder(c).reversed() where k != "logo" && !isHidden(c, k) && !isLocked(c, k) {
        let at: (x: Double, y: Double)
        let w: Double, h: Double, r: Double
        if let t = textByKey(c, k) {
            if jsTrim(t.t).isEmpty { continue }
            let m = textMetrics(t, L, measure)
            at = (t.x, t.y)
            w = m.w / 2 + 8 * L.k
            h = m.px * 0.62
            r = -t.r * .pi / 180
        } else if let p = pinByKey(c, k) {
            at = (p.x, p.y)
            w = pinSize(p, L) * 0.62
            h = w
            r = -p.r
        } else {
            continue
        }
        let dx = (x - at.x) * L.W, dy = (y - at.y) * L.H
        let lx = dx * cos(r) - dy * sin(r), ly = dx * sin(r) + dy * cos(r)
        if abs(lx) < w && abs(ly) < h { return k }
    }
    return nil
}

// MARK: changing

extension FrameConfig {
    private mutating func editLayers(_ change: (inout Layers) -> Void) {
        var ly = layers ?? Layers()
        change(&ly)
        layers = ly
    }

    /// Drops references to elements that are gone and empty parts, so that an untouched frame has no layer data.
    public mutating func tidyLayers() {
        guard var ly = layers else { return }
        let free = Set(freeKeys(self))
        func keep(_ k: String) -> Bool { !isFreeKey(k) || free.contains(k) }
        func tidy(_ list: [String]?) -> [String]? {
            let left = (list ?? []).filter(keep)
            return left.isEmpty ? nil : left
        }
        ly.order = tidy(ly.order)
        ly.hide = tidy(ly.hide)
        ly.lock = tidy(ly.lock)
        let names = (ly.names ?? []).filter { keep($0.k) }
        ly.names = names.isEmpty ? nil : names
        // A part that is shown again, or typed anew, needs no hidden copy.
        if !jsTrim(titleText).isEmpty { ly.stash?.title = nil }
        if !jsTrim(message).isEmpty { ly.stash?.msg = nil }
        if decoOn(self) { ly.stash?.deco = nil }
        if ly.stash == Layers.Stash() { ly.stash = nil }
        layers = ly == Layers() ? nil : ly
    }

    /// Hides a layer or shows it again; `on` nil switches. Hidden decorations, title and line are kept in `layers.stash`.
    public mutating func layerHide(_ key: String, _ on: Bool? = nil) {
        switch key {
        case "date":
            dateOn = on.map { !$0 } ?? !dateOn
            preset = ""
        case "brand":
            brandOn = on.map { !$0 } ?? !brandOn
            preset = ""
        case "deco": stashDeco(on)
        case "title": stashText(\.titleText, \.title, on)
        case "msg": stashText(\.message, \.msg, on)
        default:
            guard canHideKey(key) else { return }
            editLayers { Self.mark(key, on, in: &$0.hide) }
        }
        tidyLayers()
    }
    private mutating func stashDeco(_ on: Bool?) {
        let hidden = layers?.stash?.deco
        let hide = on ?? (hidden == nil)
        if hide && hidden == nil {
            let deco = Layers.Deco(top: top, corner: corner.isEmpty ? "none" : corner, bottom: bottom.isEmpty ? "none" : bottom)
            editStash { $0.deco = deco }
            top = []
            corner = "none"
            bottom = "none"
        } else if !hide, let hidden {
            top = hidden.top
            corner = hidden.corner
            bottom = hidden.bottom
            editStash { $0.deco = nil }
        }
        preset = ""
    }
    private mutating func stashText(_ text: WritableKeyPath<FrameConfig, String>, _ copy: WritableKeyPath<Layers.Stash, String?>, _ on: Bool?) {
        let hidden = layers?.stash?[keyPath: copy]
        let hide = on ?? (hidden == nil)
        let shown = self[keyPath: text]
        if hide && hidden == nil {
            if jsTrim(shown).isEmpty { return }
            editStash { $0[keyPath: copy] = shown }
            self[keyPath: text] = ""
        } else if !hide, let hidden {
            if jsTrim(shown).isEmpty { self[keyPath: text] = hidden }
            editStash { $0[keyPath: copy] = nil }
        }
        preset = ""
    }
    private mutating func editStash(_ change: (inout Layers.Stash) -> Void) {
        editLayers {
            var stash = $0.stash ?? Layers.Stash()
            change(&stash)
            $0.stash = stash
        }
    }
    /// Puts the key in the list or takes it out.
    private static func mark(_ key: String, _ on: Bool?, in list: inout [String]?) {
        var keys = list ?? []
        let isIn = keys.contains(key)
        let want = on ?? !isIn
        if want && !isIn { keys.append(key) } else if !want { keys.removeAll { $0 == key } }
        list = keys
    }

    /// Locks a layer or opens it; `on` nil switches.
    public mutating func layerLock(_ key: String, _ on: Bool? = nil) {
        guard canHideKey(key) else { return }
        editLayers { Self.mark(key, on, in: &$0.lock) }
        tidyLayers()
    }

    /// Gives a layer a name. An empty text or the default name takes the own name away.
    public mutating func layerRename(_ key: String, _ name: String) {
        guard isLayerKey(key) else { return }
        let n = jsTrim(cleanStr(.string(name), 30))
        let isOwn = !n.isEmpty && n != defaultName(self, key)
        editLayers {
            var names = ($0.names ?? []).filter { $0.k != key }
            if isOwn { names.append(.init(k: key, n: n)) }
            $0.names = names
        }
        tidyLayers()
    }

    /// One step up (`dir` 1, drawn later) or down (-1). The frame picture goes over or under the photos.
    @discardableResult
    public mutating func layerMove(_ key: String, _ dir: Int) -> Bool {
        if key == "overlay" {
            if overlay == nil { return false }
            overlay?.pos = dir > 0 ? "over" : "under"
            tidyLayers()
            return true
        }
        guard let i = layerOrder(self).firstIndex(of: key) else { return false }
        return layerMoveTo(key, i + (dir > 0 ? 1 : -1))
    }
    /// Puts a layer at a place in `layerOrder`, 0 is the bottom.
    @discardableResult
    public mutating func layerMoveTo(_ key: String, _ index: Int) -> Bool {
        var o = layerOrder(self)
        guard let i = o.firstIndex(of: key) else { return false }
        let j = max(0, min(o.count - 1, index))
        if j == i { return false }
        o.remove(at: i)
        o.insert(key, at: j)
        editLayers { $0.order = o }
        tidyLayers()
        return true
    }

    /// Copies a text or sticker to right above itself. Returns the key of the copy, nil when it is locked or there is no room.
    @discardableResult
    public mutating func layerDup(_ key: String) -> String? {
        if isLocked(self, key) { return nil }
        let copy: String
        if key.hasPrefix("t_") {
            guard let id = dupText(String(key.dropFirst(2))) else { return nil }
            copy = "t_" + id
        } else {
            guard var p = pinByKey(self, key), (frameStickers ?? []).count < MAX_PINS else { return nil }
            p.id = sid()
            p.x = min(1, p.x + 0.04)
            p.y = min(1, p.y + 0.03)
            frameStickers?.append(p)
            copy = "p_" + p.id
        }
        var o = layerOrder(self).filter { $0 != copy }
        o.insert(copy, at: (o.firstIndex(of: key) ?? -1) + 1)
        let name = ownName(self, key).map { jsTrim(jsSlice($0, 26) + " 사본") }
        editLayers {
            $0.order = o
            if let name { $0.names = ($0.names ?? []) + [.init(k: copy, n: name)] }
        }
        tidyLayers()
        return copy
    }

    /// Takes a layer away. false: it is locked or there is nothing to delete. After "overlay" delete the picture itself if nothing uses it.
    @discardableResult
    public mutating func layerDelete(_ key: String) -> Bool {
        if isLocked(self, key) { return false }
        switch key {
        case "logo":
            if logo == nil { return false }
            logo = nil
        case "overlay":
            if !removeOverlay() { return false }
        case "deco":
            top = []
            corner = "none"
            bottom = "none"
            layers?.stash?.deco = nil
            preset = ""
        case "title":
            titleText = ""
            layers?.stash?.title = nil
            preset = ""
        case "msg":
            message = ""
            layers?.stash?.msg = nil
            preset = ""
        case "date": dateOn = false
        case "brand": brandOn = false
        case _ where key.hasPrefix("t_"): delText(String(key.dropFirst(2)))
        case _ where key.hasPrefix("p_"):
            let left = (frameStickers ?? []).filter { "p_" + $0.id != key }
            frameStickers = left.isEmpty ? nil : left
        default: return false
        }
        tidyLayers()
        return true
    }
}
