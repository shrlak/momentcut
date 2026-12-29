import Foundation
import MomentEngine
import MomentServices

// What the five tools change. Lists come from the engine; names in them are Korean keys, `StudioModel.name(_:)` gives the text.

extension StudioModel {
    /// The text for a name in one of the engine's lists.
    public static func name(_ korean: String) -> String { L(korean) }

    // MARK: 배경 › 테마

    /// Changing the edition starts from its first theme. Own texts, stickers, logo, picture and photo windows stay.
    public var edition: FrameEdition { FrameEdition(rawValue: cfg.edition) ?? .basic }
    public func choose(_ edition: FrameEdition) { change { $0.changeEdition(edition.rawValue) } }
    public var themes: [Preset] { forEd(PRESETS, cfg.edition) }
    /// Keeps the shape, all texts and everything that was added.
    public func choose(_ theme: Preset) { change { $0.applyTheme(theme.id, edition: $0.edition) } }
    /// An empty frame carries the name of the first theme too, but not its background.
    public func isChosen(_ theme: Preset) -> Bool { cfg.preset == theme.id && cfg.bg == theme.bg }
    /// "기본 장식·글자 끄기"
    public func clearDecoration() {
        change { $0.plainFrame() }
        talk.say(L("기본 장식과 글자를 껐어요"))
    }

    // MARK: 배경 › 배경·색

    public var backgrounds: [Background] { forEd(BGS, cfg.edition).filter { $0.listed && !$0.hidden && $0.id != "studio" } }
    /// The colours of title and line change to ones that can be read on it.
    public func choose(_ background: Background) { change { $0.setBg(background.id) } }
    /// Patterns of the own background: 단색, 그라데이션, 물방울, 줄무늬, 체크
    public static let patterns: [(id: String, name: String)] = [("solid", "단색"), ("grad", "그라데이션"), ("dots", "물방울"), ("stripes", "줄무늬"), ("check", "체크")]
    /// nil while one of the finished backgrounds is used
    public var pattern: String? { cfg.bg == "studio" ? background.mode : nil }
    public func choose(pattern: String) { change { $0.setFx { $0.mode = pattern } } }
    private var background: FrameConfig.BackgroundFx { cfg.bgFx ?? DEF_FX }

    // MARK: 사진 칸

    public func choose(border: String) { change { $0.border = border; $0.preset = "" } }
    public func resetSlots() {
        change { $0.resetSlots() }
        talk.say(L("사진 칸을 처음대로 되돌렸어요"))
    }

    // MARK: 글자 › 제목·문구

    public enum Field: String, Sendable {
        case title, line, brand, text
        public var limit: Int { switch self { case .title: 22; case .line: 28; case .brand: 30; case .text: 40 } }
        public var placeholder: String {
            switch self { case .title: L("제목 (비우면 없어요)"); case .line: L("문구 (비우면 없어요)"); case .brand: "MOMENT CUT"; case .text: L("넣을 글자") }
        }
    }
    public func text(_ field: Field) -> String {
        switch field { case .title: cfg.titleText; case .line: cfg.message; case .brand: cfg.brandText; case .text: selectedText?.t ?? "" }
    }
    /// Longer texts are cut at the limit.
    public func write(_ text: String, in field: Field) {
        let text = text.limited(field.limit)
        change("write " + field.rawValue + (selection ?? "")) {
            switch field {
            case .title: $0.titleText = text; $0.preset = ""
            case .line: $0.message = text; $0.preset = ""
            case .brand: $0.brandText = text; $0.preset = ""
            case .text: if let id = selectedText?.id { $0.setTxt(id) { $0.t = text } }
            }
        }
    }
    /// The bottom decoration "Moment Cut 로고·날짜만" takes the place of title, line and small text.
    public var hidesTitle: Bool { cfg.bottom == "mcbrand" }

    public func choose(titleFont: String) { change { $0.titleFont = titleFont; $0.preset = "" } }
    public var dateFormats: [FrameOption] { forEd(DATE_FMTS, cfg.edition) }
    /// The day of drawing, not of saving.
    public var showsDate: Bool { get { cfg.dateOn } set { change { $0.dateOn = newValue; $0.preset = "" } } }
    /// Also turns the date on.
    public func choose(dateFormat: String) { change { $0.dateFmt = dateFormat; $0.dateOn = true } }
    public var showsBrand: Bool { get { cfg.brandOn } set { change { $0.brandOn = newValue; $0.preset = "" } } }

    // MARK: 글자 › 글자 더 넣기

    public var texts: [FrameConfig.FreeText] { cfg.texts ?? [] }
    public var canAddText: Bool { texts.count < MAX_TEXTS }
    public var selectedText: FrameConfig.FreeText? { selection.flatMap { key in texts.first { "t_" + $0.id == key } } }
    /// "여기에 글자", chosen, with the cursor in the field.
    public func addText() {
        guard canAddText else { return talk.say(L("글자는 {0}개까지 넣을 수 있어요", MAX_TEXTS)) }
        var id: String?
        change { id = $0.addText(L("여기에 글자")) }
        guard let id else { return }
        select("t_" + id)
        wantsKeyboard = true
    }
    public func choose(font: String) { if let id = selectedText?.id { change { $0.setTxt(id) { $0.font = font } } } }
    public var textNote: String { texts.isEmpty ? L("원하는 곳에 글자를 넣어요. 최대 {0}개까지예요.", MAX_TEXTS) : L("고칠 글자를 고르거나 미리보기에서 글자를 눌러요.") }

    // MARK: 스티커

    public var tops: [FrameOption] { forEd(TOPS, cfg.edition) }
    public var corners: [FrameOption] { forEd(CORNERS, cfg.edition) }
    public var bottoms: [FrameOption] { forEd(BOTTOMS, cfg.edition) }
    /// Several at once; they are drawn in the order they were turned on.
    public func toggle(top: String) {
        change {
            if let i = $0.top.firstIndex(of: top) { $0.top.remove(at: i) } else { $0.top.append(top) }
            $0.preset = ""
        }
    }
    public func choose(corner: String) { change { $0.corner = corner; $0.preset = "" } }
    public func choose(bottom: String) { change { $0.bottom = bottom; $0.preset = "" } }

    public var stickers: [FrameConfig.Pin] { cfg.frameStickers ?? [] }
    public var selectedSticker: FrameConfig.Pin? { selection.flatMap { key in stickers.first { "p_" + $0.id == key } } }
    /// Drawn stickers of the edition; 크리스마스 and 일반 have none.
    public var drawnStickers: [(id: String, name: String)] { art.list(cfg.edition).map { ($0.id, L($0.name)) } }
    public var emojiStickers: [String] { MomentEngine.edition(cfg.edition).stickers }
    /// Lands somewhere in the middle and is chosen.
    public func add(sticker: String) { addPin { $0.addPin(a: sticker) } }
    public func add(emoji: String) { addPin { $0.addPin(e: emoji) } }
    private func addPin(_ add: (inout FrameConfig) -> String?) {
        guard stickers.count < MAX_PINS else { return talk.say(L("프레임 스티커는 {0}개까지 붙일 수 있어요", MAX_PINS)) }
        var id: String?
        change { id = add(&$0) }
        if let id { select("p_" + id) }
    }
    public var stickerNote: String {
        selectedSticker == nil ? L("프레임 스티커 {0}/{1} · 누르면 붙고, 미리보기에서 눌러 고쳐요.", stickers.count, MAX_PINS) : L("미리보기에서 끌어 옮기고, 방향키로 조금씩 움직여요.")
    }
    public func clearStickers() async {
        guard !stickers.isEmpty, await talk.ask(Question(L("프레임 스티커를 모두 지울까요?"), action: L("모두 지우기"))) else { return }
        change { $0.frameStickers = nil; $0.tidyLayers() }
    }

    /// Stickers on the photos that are not part of the frame yet.
    public var photoStickers: [Sticker] { canUseOnPhotos ? own.stickers().filter { sticker in !stickers.contains { $0.id == pinnedStickers[sticker.id] } } : [] }
    /// "붙인 스티커 고정하기": makes them part of the frame, so that they are there on the next photos too. They leave the photos with `useOnPhotos()`.
    public func pinPhotoStickers() {
        let loose = photoStickers
        guard !loose.isEmpty else { return talk.say(L("스티커 탭에서 먼저 스티커를 붙여 주세요")) }
        let before = stickers.count
        var left: [Sticker] = []
        change { left = $0.pinStickers(loose) }
        let pinned = loose.filter { sticker in !left.contains { $0.id == sticker.id } }
        for (sticker, pin) in zip(pinned, stickers.dropFirst(before)) { pinnedStickers[sticker.id] = pin.id }
        talk.say(pinned.isEmpty ? L("고정할 수 있는 스티커가 없어요") : left.isEmpty ? L("스티커 {0}개를 프레임에 고정했어요", pinned.count)
            : L("스티커 {0}개를 고정했어요 ({1}개는 고정할 수 없어요)", pinned.count, left.count))
    }

    // MARK: sliders

    public enum Slider: String, CaseIterable, Sendable {
        case angle, pattern, radius, gap, margin, shadow, slotLine, textSize, outline, textTilt, stickerSize, stickerTilt, logoSize, logoOpacity
        public var name: String {
            switch self {
            case .angle: L("방향")
            case .pattern: L("무늬 크기")
            case .radius: L("모서리")
            case .gap: L("사진 간격")
            case .margin: L("바깥 여백")
            case .shadow: L("그림자")
            case .slotLine: L("사진 선")
            case .outline: L("외곽선")
            case .textTilt, .stickerTilt: L("기울기")
            case .textSize, .stickerSize, .logoSize: L("크기")
            case .logoOpacity: L("투명도")
            }
        }
        public var range: ClosedRange<Double> {
            switch self {
            case .angle: 0...360
            case .pattern: 8...80
            case .radius, .gap: 0...60
            case .margin: -50...60
            case .shadow: 0...100
            case .slotLine, .outline: 0...12
            case .textSize: 8...120
            case .textTilt: -90...90
            case .stickerSize: 20...320
            case .stickerTilt: -45...45
            case .logoSize: 30...100
            case .logoOpacity: 20...100
            }
        }
        public var step: Double { switch self { case .angle, .shadow, .logoSize, .logoOpacity: 5; case .stickerSize: 2; default: 1 } }
        var unit: String { switch self { case .angle, .textTilt, .stickerTilt: "°"; case .shadow, .logoSize, .logoOpacity: "%"; default: "" } }
    }
    /// The sliders of the open page, in order.
    public var sliders: [Slider] {
        switch part {
        case .colour: switch pattern { case "grad": [.angle]; case "stripes": [.angle, .pattern]; case "dots", "check": [.pattern]; default: [] }
        case .slots: [.gap, .radius, .margin, .shadow, .slotLine]
        case .more: selectedText == nil ? [] : [.textSize, .outline, .textTilt]
        case .stickers: selectedSticker == nil ? [] : [.stickerSize, .stickerTilt]
        case .logo: cfg.logo == nil ? [] : [.logoSize, .logoOpacity]
        default: []
        }
    }
    public func value(_ slider: Slider) -> Double {
        let v: Double = switch slider {
        case .angle: background.angle
        case .pattern: background.size
        case .radius: cfg.slotRadius ?? (cfg.border == "round" ? 11 : 0)
        case .gap: cfg.slotGap ?? baseGap(cfg.layout)
        case .margin: cfg.slotMargin ?? 0
        case .shadow: (cfg.slotShadow ?? 0) * 100
        case .slotLine: cfg.slotBorder?.w ?? 0
        case .textSize: selectedText?.size ?? 24
        case .outline: selectedText?.ow ?? 0
        case .textTilt: selectedText?.r ?? 0
        case .stickerSize: selectedSticker?.s ?? 70
        case .stickerTilt: (selectedSticker?.r ?? 0) * 180 / .pi
        case .logoSize: (cfg.logo?.size ?? 0.7) * 100
        case .logoOpacity: (cfg.logo?.opacity ?? 1) * 100
        }
        return min(slider.range.upperBound, max(slider.range.lowerBound, v.rounded()))
    }
    /// "70%", "15°", "28"
    public func valueText(_ slider: Slider) -> String { "\(Int(value(slider)))\(slider.unit)" }
    public func set(_ slider: Slider, to value: Double) {
        let v = min(slider.range.upperBound, max(slider.range.lowerBound, (value / slider.step).rounded() * slider.step))
        let text = selectedText?.id, sticker = stickers.firstIndex { $0.id == selectedSticker?.id }
        change(slider.rawValue + (selection ?? "")) {
            switch slider {
            case .angle: $0.setFx { $0.angle = v }
            case .pattern: $0.setFx { $0.size = v }
            case .radius: $0.slotRadius = v
            case .gap: $0.slotGap = v
            case .margin: $0.slotMargin = v
            case .shadow: $0.slotShadow = v / 100
            case .slotLine: $0.setSlotBorder(w: v)
            case .textSize: if let text { $0.setTxt(text) { $0.size = v } }
            case .outline: if let text { $0.setTxt(text) { $0.ow = v } }
            case .textTilt: if let text { $0.setTxt(text) { $0.r = v } }
            case .stickerSize: if let sticker { $0.frameStickers?[sticker].s = v }
            case .stickerTilt: if let sticker { $0.frameStickers?[sticker].r = v * .pi / 180 }
            case .logoSize: $0.logo?.size = v / 100
            case .logoOpacity: $0.logo?.opacity = v / 100
            }
        }
    }

    // MARK: colours

    public enum Colour: String, CaseIterable, Sendable {
        case first, second, plain, title, line, border, slotLine, text, outline
        public var name: String {
            switch self {
            case .first: L("색 1")
            case .second: L("색 2")
            case .plain: L("배경")
            case .title: L("제목 색")
            case .line: L("문구 색")
            case .border: L("테두리 색")
            case .slotLine: L("선 색")
            case .text: L("글자 색")
            case .outline: L("외곽선 색")
            }
        }
    }
    /// The sixteen ready colours; next to them stands the system's colour picker, without opacity.
    public static let swatches = ["#ffffff", "#f7f1e6", "#ffd6e0", "#f6e2b6", "#cfe8d4", "#c9dcef", "#b9a6e8", "#f2c14e", "#e8456b", "#c0283a", "#1f7048", "#2257b0", "#5a2558", "#3b4a66", "#1a1a1a", "#000000"]
    /// The colours of the open page, in order.
    public var colours: [Colour] {
        switch part {
        case .colour: (pattern.map { $0 == "solid" ? [.first] : [.first, .second] } ?? (cfg.bg == "custom" ? [.plain] : [])) + [.title, .line, .border]
        case .slots: [.border] + (cfg.slotBorder == nil ? [] : [.slotLine])
        case .title: [.title, .line]
        case .more: selectedText == nil ? [] : [.text, .outline]
        default: []
        }
    }
    /// "#rrggbb"
    public func value(_ colour: Colour) -> String {
        switch colour {
        case .first: background.c1
        case .second: background.c2
        case .plain: cfg.bgColor
        case .title: cfg.titleColor
        case .line: cfg.textColor
        case .border: cfg.borderColor
        case .slotLine: cfg.slotBorder?.c ?? "#ffffff"
        case .text: selectedText?.c ?? "#ffffff"
        case .outline: selectedText?.o ?? "#000000"
        }
    }
    /// Anything but "#rrggbb" is ignored.
    public func set(_ colour: Colour, to hex: String) {
        let hex = hex.lowercased()
        guard hex.wholeMatch(of: #/#[0-9a-f]{6}/#) != nil else { return }
        let text = selectedText?.id
        change(colour.rawValue + (selection ?? "")) {
            switch colour {
            case .first: $0.setFx { $0.c1 = hex }
            case .second: $0.setFx { $0.c2 = hex }
            case .plain: $0.bgColor = hex; $0.setBg("custom")
            case .title: $0.titleColor = hex; $0.preset = ""
            case .line: $0.textColor = hex; $0.preset = ""
            case .border: $0.borderColor = hex; $0.preset = ""
            case .slotLine: $0.setSlotBorder(c: hex)
            case .text: if let text { $0.setTxt(text) { $0.c = hex } }
            // An outline nobody sees would look like a button that does nothing.
            case .outline: if let text { $0.setTxt(text) { $0.o = hex; if $0.ow == 0 { $0.ow = 2 } } }
            }
        }
    }

    // MARK: 그림 › 로고

    /// Puts a logo in or another picture in its place. Every picture the device can open will do; transparency stays.
    public func addLogo(_ data: Data) async {
        guard data.count <= 20 * 1024 * 1024 else { return talk.say(L("파일이 너무 커요 (20MB까지)")) }
        guard !isWorking, await plan.require(.studio) else { return }
        isWorking = true
        defer { isWorking = false }
        guard let image = images.decode(data), let src = logo(image, isJPEG: PictureURL(bytes: data)?.type == "jpeg") else { return talk.say(L("이미지를 읽지 못했어요")) }
        change { $0.setLogo(src: src) }
        select("logo")
        talk.say(L("로고를 넣었어요"))
    }
    private func logo(_ image: any CanvasImage, isJPEG: Bool) -> String? {
        guard image.pixelWidth > 0, image.pixelHeight > 0 else { return nil }
        var text: String?
        for most in [512.0, 384, 256] {
            let size = logoSize(width: image.pixelWidth, height: image.pixelHeight, most: most), small = resized(image, size.width, size.height)
            text = (isJPEG ? images.jpeg(small, quality: 0.9) : images.png(small)).flatMap(PictureURL.init(bytes:))?.text
            if let text, text.utf8.count < 900_000 { break }
        }
        return text
    }
    private func resized(_ image: any CanvasImage, _ width: Int, _ height: Int, cuts: Bool = false) -> Canvas2D {
        let canvas = Engine.makeCanvas(width, height)
        canvas.imageSmoothingQuality = "high"
        let W = Double(width), H = Double(height), s = max(W / image.pixelWidth, H / image.pixelHeight)
        let w = cuts ? image.pixelWidth * s : W, h = cuts ? image.pixelHeight * s : H
        canvas.drawImage(image, (W - w) / 2, (H - h) / 2, w, h)
        return canvas
    }
    public func removeLogo() {
        guard cfg.logo != nil else { return }
        change { $0.logo = nil; $0.tidyLayers() }
        talk.say(L("로고를 뺐어요"))
    }
    public static let logoPlaces: [(id: String, name: String)] = [("bc", "아래 가운데"), ("bl", "아래 왼쪽"), ("br", "아래 오른쪽"), ("tc", "위 가운데")]
    public func choose(logoPlace: String) {
        var tookBrand = false
        change { tookBrand = $0.setPos(logoPlace) }
        if tookBrand { talk.say(L("로고가 맨 아래 작은 글씨 자리에 들어가서 작은 글씨는 껐어요")) }
    }
    public var logoNote: String {
        switch cfg.logo?.pos {
        case nil: L("PNG나 JPG를 올려 주세요. 배경이 투명한 PNG가 가장 깔끔해요.")
        case "bc": L("제목과 문구 아래, 맨 아래 작은 글씨 자리에 들어가요.")
        case "tc": L("맨 위 여백에 들어가요. 크게 하면 첫 사진에 살짝 겹쳐요.")
        default: L("제목 옆 빈 자리에 들어가서 글자를 가리지 않아요.")
        }
    }

    // MARK: 그림 › 프레임 그림

    public var hasPicture: Bool { cfg.overlay?.pictures[cfg.layout] != nil }
    /// Which shapes have a picture of their own: "세로 있음", "가로 없음".
    public var pictureShapes: [(shape: FrameShape, has: Bool)] { FrameShape.all.map { ($0, cfg.overlay?.pictures[$0.id] != nil) } }
    public var pictureNote: String { L("{0} 모양에 쓸 프레임 그림이에요. 미리보기 모양을 바꾸면 모양마다 따로 넣을 수 있어요.", shape.fullName) }
    /// The logo and the frame picture are in the frame but not drawn, because the plan that includes them is over.
    public var hiddenPicturesNote: String? { (cfg.logo != nil || cfg.overlay != nil) && !plan.isOpen(.studio) ? L("구독하면 프레임에 로고와 그림이 보여요.") : nil }

    /// Puts a picture into the frame, for the shape on screen. `asBackground`: it fills the frame behind the photos, cut and not stretched.
    public func addPicture(_ data: Data, asBackground: Bool = false) async {
        guard data.count <= 30 * 1024 * 1024 else { return talk.say(L("파일이 너무 커요 (30MB까지)")) }
        guard !isWorking, await plan.require(.studio) else { return }
        isWorking = true
        defer { isWorking = false }
        let shape = shape, layout = getLayout(cfg.layout, cfg)
        guard let image = images.decode(data), image.pixelWidth > 0, image.pixelHeight > 0 else { return talk.say(L("이미지를 읽지 못했어요")) }
        if !asBackground, isStretched(image, layout) {
            let message = L("그림 비율이 {0} 프레임({1}×{2})과 달라서 늘어나 보일 수 있어요.", shape.fullName, Int((layout.W * EXPORT_SCALE).rounded()), Int((layout.H * EXPORT_SCALE).rounded()))
            guard await talk.ask(Question(L("이 그림을 넣을까요?"), message: message, action: L("그림 넣기"), destructive: false)) else { return }
        }
        guard let picture = encoded(image, layout, cuts: asBackground) else { return talk.say(L("그림을 처리하지 못했어요. 더 작은 파일로 해 주세요.")) }
        let id: String
        do { id = try frames.store.addPicture(picture) } catch {
            return talk.say(error as? FrameStoreError == .noSpace ? L("저장 공간이 부족해요. 안 쓰는 프레임을 지운 뒤 다시 해 주세요.") : L("저장하지 못했어요."))
        }
        let clear = asBackground ? 0 : slotClearShare(image, layout)
        var wentUnder = false
        change { frame in
            frame.layout = shape.id
            wentUnder = frame.setOverlay(id, clearShare: clear)
        }
        talk.say(asBackground ? L("그림을 배경으로 깔았어요") : wentUnder ? L("사진 칸이 투명하지 않아서 그림을 사진 아래에 깔았어요") : L("{0} 프레임 그림을 넣었어요", shape.fullName))
    }
    /// In the shape of the frame, smaller until it is at most nine million characters as text, which the website and the market can take.
    private func encoded(_ image: any CanvasImage, _ layout: StripLayout, cuts: Bool) -> PictureURL? {
        // Cutting keeps the detail of the narrower side.
        let width = cuts ? max(image.pixelWidth, image.pixelHeight * layout.W / layout.H) : image.pixelWidth
        for attempt in 0..<4 {
            let size = overlaySize(imageWidth: width, layout, attempt: attempt), canvas = resized(image, size.width, size.height, cuts: cuts)
            guard let png = images.png(canvas) else { return nil }
            if png.count * 4 / 3 < 8_999_000 { return PictureURL(bytes: png) }
            // A photo without see-through parts is far smaller as JPEG. (The website uses WebP here, which Apple devices cannot write.)
            let pixels = images.pixels(canvas).data
            if stride(from: 3, to: pixels.count, by: 4).allSatisfy({ pixels[$0] == 255 }), let jpeg = images.jpeg(canvas, quality: 0.92), jpeg.count * 4 / 3 < 8_999_000 { return PictureURL(bytes: jpeg) }
        }
        return nil
    }
    /// Only for the shape on screen.
    public func removePicture() {
        guard hasPicture else { return }
        change { $0.removeOverlay(); $0.tidyLayers() }
        talk.say(L("프레임 그림을 뺐어요"))
    }
    /// One setting for the pictures of all shapes.
    public var pictureIsUnder: Bool { get { cfg.overlay?.pos == "under" } set { change { $0.overlay?.pos = newValue ? "under" : "over" } } }

    /// A guide picture for drawing a frame in another app, with the photo windows as they are now.
    public func saveTemplate() async {
        let canvas = makeTemplate(cfg.layout, cfg)
        guard let png = images.png(canvas) else { return talk.say(L("템플릿을 만들지 못했어요")) }
        do {
            guard try await sharing.keep([outbox.only(png, name: templateName(cfg.layout, canvas), type: "image/png")]) else { return }
            talk.say(L("{0} 템플릿을 받았어요", shape.fullName))
        } catch { talk.say(L("저장하지 못했어요.")) }
    }

    // MARK: small pictures

    /// A theme on a square print with sample photos, 72 pixels wide at the usual scale.
    public func tile(_ theme: Preset, scale: Double = 0.06) -> any CanvasImage {
        var frame = cfgFromPreset(theme.id, nil, edition: cfg.edition)
        frame.layout = "square"; frame.message = ""; frame.dateOn = false; frame.brandOn = false
        return tile("theme \(theme.id) \(scale)") { draw(frame, scale) }
    }
    /// "템플릿": a theme in the shape on screen; nil is the empty frame.
    public func templateTile(_ theme: Preset?, scale: Double = 0.1) -> any CanvasImage {
        var frame = newFrame(theme.map { .preset($0.id) } ?? .blank, edition: cfg.edition, layout: cfg.layout)
        frame.message = ""; frame.dateOn = false
        return tile("template \(theme?.id ?? "") \(cfg.edition) \(cfg.layout) \(scale)") { draw(frame, scale) }
    }
    /// A background on the same square print, without decoration
    public func tile(_ background: Background, scale: Double = 0.06) -> any CanvasImage {
        var frame = newFrame(.blank, edition: cfg.edition, layout: "square")
        frame.bgColor = cfg.bgColor
        frame.setBg(background.id)
        return tile("background \(background.id) \(background.id == "custom" ? cfg.bgColor : "") \(scale)") { draw(frame, scale) }
    }
    /// A drawn sticker on its own, see-through around it.
    public func tile(sticker id: String, side: Double = 120) -> any CanvasImage {
        tile("sticker \(id) \(side)") {
            let canvas = Engine.makeCanvas(Int(side), Int(side))
            canvas.translate(side / 2, side / 2)
            art.draw(canvas, id, side * 0.8)
            return canvas
        }
    }
    private func tile(_ key: String, _ draw: () -> any CanvasImage) -> any CanvasImage {
        if let ready = tiles[key] { return ready }
        let new = draw()
        tiles[key] = new
        return new
    }
    private func draw(_ frame: FrameConfig, _ scale: Double) -> any CanvasImage { frameCanvas(frame, photos: Self.samples, scale: scale) }
}
