import Foundation
import MomentEngine
import MomentServices
import Observation

/// 꾸미기. Five tools around one strip, and one history over everything they do (`StripWork`).
///
/// Values that a finger drags (`adjust`, stickers, `titleColor` …) are set as often as the view likes; `endStep()` when the finger leaves makes one
/// step of undo out of them. Fields need no such call: a rest of a second ends the step.
@MainActor @Observable public final class EditModel: WorkModel {
    public enum Tool: CaseIterable, Sendable {
        case frame, photo, text, sticker, doodle
        public var name: String {
            switch self {
            case .frame: L("프레임")
            case .photo: L("사진")
            case .text: L("글자")
            case .sticker: L("스티커")
            case .doodle: L("낙서")
            }
        }
    }
    public enum FramePart: CaseIterable, Sendable {
        case frame, background, decoration, mine
        public var name: String {
            switch self {
            case .frame: L("프레임")
            case .background: L("배경")
            case .decoration: L("장식")
            case .mine: L("내 프레임")
            }
        }
    }
    public enum PhotoPart: CaseIterable, Sendable {
        case filter, adjust, background
        public var name: String {
            switch self {
            case .filter: L("필터")
            case .adjust: L("보정")
            case .background: L("배경")
            }
        }
    }
    public enum StickerPart: CaseIterable, Sendable {
        case art, emoji, text
        public var name: String {
            switch self {
            case .art: L("그림")
            case .emoji: L("이모지")
            case .text: L("글자")
            }
        }
    }
    /// One choice in a row: a decoration, a filter, a font …
    public struct Option: Identifiable, Equatable, Sendable {
        public let id: String
        public let name: String
        public let isOn: Bool
    }

    // MARK: tools

    public var tool = Tool.frame {
        didSet {
            guard tool != oldValue else { return }
            work.endStep(); cancelStroke()
            if tool != .sticker { selectedSticker = nil }
            if tool == .doodle { beforeDoodle = oldValue }
        }
    }
    public var framePart = FramePart.frame { didSet { work.endStep() } }
    public var photoPart = PhotoPart.filter { didSet { work.endStep() } }
    public var stickerPart = StickerPart.art { didSet { work.endStep() } }
    /// 일반 and 크리스마스 have no drawn stickers of their own.
    public var stickerParts: [StickerPart] { stickerArt.isEmpty ? [.emoji, .text] : StickerPart.allCases }

    public let work: StripWork
    public var session: ShootSession { work.session }
    public var stamp: StampModel { work.stamp }
    /// Frames, shapes and numbers of photos: the same choices as on the home screen.
    public let home: HomeModel
    @ObservationIgnored let shoot: ShootModel
    @ObservationIgnored let plans: any PlanGate
    @ObservationIgnored let talk: any Announcer
    @ObservationIgnored let images: any ImageTools
    @ObservationIgnored let store: any KeyValueStore
    @ObservationIgnored let art: StickerArt
    @ObservationIgnored let now: () -> Date
    @ObservationIgnored let frames: () -> FramesModel
    @ObservationIgnored let random: () -> Double

    init(work: StripWork, shoot: ShootModel, frames: @escaping () -> FramesModel, plans: any PlanGate, announcer: any Announcer, store: any KeyValueStore, art: StickerArt, now: @escaping () -> Date = Date.init,
         random: @escaping () -> Double = { Double.random(in: 0..<1) }) {
        self.work = work; self.shoot = shoot; self.frames = frames; self.plans = plans; talk = announcer; images = work.images; self.store = store; self.art = art; self.now = now; self.random = random
        home = shoot.home
        doodle = store.value(DoodleOptions.self, DoodleOptions.key) ?? DoodleOptions()
    }
    /// The screen appeared, for the first time or again.
    func opened() {
        work.settle(); work.endStep(); work.rest()
        cancelStroke()
        if let i = selectedPhoto, i >= session.needed { selectedPhoto = 0 }
    }

    var frame: FrameConfig { session.frame }
    /// One change of the frame.
    func edit(_ key: String? = nil, pause: Double = .infinity, _ body: (inout FrameConfig) -> Void) {
        work.change(key, pause: pause) { var f = session.frame; body(&f); session.frame = f }
    }
    /// The finger left a slider, a sticker or a colour.
    public func endStep() { work.endStep() }

    // MARK: picture

    /// The strip on the screen. Without the drawing while 낙서 is open: the view puts `doodle(width:height:)` over it, so a stroke costs little.
    public func picture(scale: Double) -> any CanvasImage { work.strip(scale: scale, doodle: tool != .doodle) }
    /// Units of the strip; the picture on the screen has these proportions.
    public var layout: StripLayout { getLayout(frame.layout, frame) }
    /// "완료"
    public func finish() { work.endStep(); selectedSticker = nil; shoot.openFinish() }

    // MARK: undo

    public var canUndo: Bool { work.canUndo }
    public var canRedo: Bool { work.canRedo }
    public func undo() { cancelStroke(); if work.undo() { tidy() } }
    public func redo() { cancelStroke(); if work.redo() { tidy() } }
    private func tidy() {
        if let id = selectedSticker, !session.stickers.contains(where: { $0.id == id }) { selectedSticker = nil }
        if let i = selectedPhoto, i >= session.needed { selectedPhoto = 0 }
    }
    /// 꾸미기 초기화: the frame as it comes, without stickers, drawings and retouching. Photos, their order and the shape stay. Undo brings all of it back.
    public func reset() {
        selectedSticker = nil
        work.change {
            var frame = EDDEF(session.edition)
            frame.layout = session.frame.layout
            session.frame = frame
            session.stickers = []; work.edits = [:]; work.strokes = []
        }
        talk.say(L("처음 모양으로 되돌렸어요. 되돌리기로 다시 가져올 수 있어요"))
    }

    // MARK: keys

    public func mayClose() async -> Bool { true }
    public func closed() { work.endStep(); cancelStroke() }
    public var hasSelection: Bool { selectedSticker != nil }
    /// 저장 and 인쇄 also work here, with what 완성 does (`FinishModel`).
    @ObservationIgnored var hand: (KeyCommand) -> Void = { _ in }
    public func perform(_ command: KeyCommand) {
        switch command {
        case .undo: undo()
        case .redo: redo()
        case .move(let direction, let far): nudge(direction, far: far)
        case .delete: deleteSticker()
        case .cancel: if tool == .doodle { finishDrawing() } else { selectedSticker = nil }
        case .save, .print: work.endStep(); hand(command)
        default: break
        }
    }

    // MARK: 프레임

    /// 4, 6 or 9 photos. More photos take the unused shots in their order; when too few were taken, it asks to take the missing ones.
    public func choose(count: Int) async {
        guard count != session.needed, PHOTO_COUNTS.contains(count) else { return }
        let taken = session.shots.count
        if taken < count {
            guard await talk.ask(Question(L("사진이 {0}장 더 필요해요", count - taken), message: L("찍은 사진은 그대로 두고 모자란 사진만 더 찍어요."), action: L("더 찍기"), destructive: false)) else { return }
            work.endStep()
            session.use(count: count)
            session.choose(Array(session.shots.indices))
            await shoot.backToCamera()
            return
        }
        work.change {
            session.use(count: count)
            session.choose(session.chosen + session.shots.indices.filter { !session.chosen.contains($0) })
        }
        tidy()
    }
    public func choose(shape: LayoutOption) { work.change { session.use(layout: shape.id) }; tidy() }
    /// A theme or one of 내 프레임. Asks for the plan when it is locked. Texts, filter and stickers stay with a theme.
    public func choose(_ choice: HomeModel.Choice) async {
        work.endStep()
        _ = await home.choose(choice)
        work.endStep(); work.rest()
        tidy()
    }
    /// The theme that is on; nil after changing a part of it.
    public var theme: String? { frame.preset.isEmpty ? nil : frame.preset }
    /// 내 프레임으로 저장. An empty name becomes the title.
    public func saveFrame(name: String = "") async { _ = await frames().saveCurrent(name: name) }

    // MARK: 배경

    /// The backgrounds of this edition.
    public var backgrounds: [Option] {
        forEd(BGS, session.edition).filter { $0.listed && !$0.hidden && $0.id != "custom" && $0.id != "studio" }.map { Option(id: $0.id, name: L($0.name), isOn: frame.bg == $0.id) }
    }
    public func choose(background id: String) { edit { $0.setBg(id) } }
    /// The strip with another background, small.
    public func tile(background id: String, scale: Double = 0.2) -> any CanvasImage {
        var f = frame
        f.setBg(id)
        let canvas = Engine.makeCanvas(1, 1)
        compose(canvas, f, work.photos, scale: scale, bgImage: session.background, layers: [StudioLayer()])
        return canvas
    }
    /// The eight paper colours; any other comes from the colour picker.
    public static let papers = ["#f6efe2", "#ffffff", "#1c1b29", "#7d1f2d", "#c8d3bd", "#cddcec", "#f3d3d6", "#f6e6b8"]
    /// nil while the background is a drawn one or a photo.
    public var paper: String? { frame.bg == "custom" ? frame.bgColor : frame.bg == "studio" ? frame.bgFx?.c1 : nil }
    /// One colour, with the pattern that is on. The colours of the texts follow.
    public func choose(paper color: String) {
        edit("paper", pause: 1) { f in
            f.bgColor = color
            if f.bg == "studio", pattern != .none { f.setFx { $0.c1 = color; $0.c2 = Self.shade(color) } } else { f.setBg("custom") }
        }
    }
    public enum Pattern: String, CaseIterable, Sendable {
        case none, dots, stripes, check
        public var name: String {
            switch self {
            case .none: L("없음")
            case .dots: L("점")
            case .stripes: L("줄")
            case .check: L("체크")
            }
        }
    }
    public var pattern: Pattern { frame.bg == "studio" ? Pattern(rawValue: frame.bgFx?.mode ?? "") ?? .none : .none }
    /// 무늬: a second tone of the paper colour on it. The strip then uses the frame studio's own background, which the website also draws.
    public func choose(pattern: Pattern) {
        edit { f in
            let color = paper ?? f.bgColor
            f.bgColor = color
            if pattern == .none { f.setBg("custom") } else { f.setFx { $0.mode = pattern.rawValue; $0.c1 = color; $0.c2 = Self.shade(color) } }
        }
    }
    /// A little darker, or lighter on a dark paper.
    static func shade(_ hex: String) -> String {
        guard let v = Int(hex.dropFirst(), radix: 16) else { return hex }
        let to = lum(hex) < 0.35 ? 255.0 : 0, by = lum(hex) < 0.35 ? 0.16 : 0.1
        return "#" + [16, 8, 0].map { shift in
            let c = Double(v >> shift & 255), mixed = Int((c + (to - c) * by).rounded())
            return (mixed < 16 ? "0" : "") + String(mixed, radix: 16)
        }.joined()
    }
    /// 내 사진으로. The photo stays on this device; a frame that is saved or shared gets a plain colour instead.
    public func useBackground(photo data: Data) {
        guard let photo = images.decode(data) else { return talk.say(L("이 사진은 열 수 없어요")) }
        work.change {
            session.setBackground(images.fitted(photo, side: 2000))
            var f = session.frame
            f.bg = "image"; f.titleColor = "#ffffff"; f.textColor = "#f3f3f3"; f.preset = ""
            session.frame = f
        }
    }
    public var usesOwnBackground: Bool { frame.bg == "image" }

    // MARK: 장식

    private func options(_ list: [FrameOption], _ on: (String) -> Bool) -> [Option] { forEd(list, session.edition).map { Option(id: $0.id, name: L($0.name), isOn: on($0.id)) } }
    /// 위쪽 장식, as many as wanted; the one chosen last lies on top.
    public var topDecorations: [Option] { options(TOPS) { frame.top.contains($0) } }
    public func toggle(top id: String) { edit { f in if let i = f.top.firstIndex(of: id) { f.top.remove(at: i) } else { f.top.append(id) }; f.preset = "" } }
    /// 모서리 그림
    public var corners: [Option] { options(CORNERS) { frame.corner == $0 } }
    public func choose(corner id: String) { edit { $0.corner = id; $0.preset = "" } }
    /// 아래쪽 장식. "mcbrand" prints only the name of the app and the date.
    public var bottoms: [Option] { options(BOTTOMS) { frame.bottom == $0 } }
    public func choose(bottom id: String) { edit { $0.bottom = id; $0.preset = "" } }
    /// 테두리 of the photos: 없음, 얇은 선, 두꺼운 테두리 …
    public var borders: [Option] { options(BORDERS) { frame.border == $0 } }
    public func choose(border id: String) { edit { $0.border = id; $0.preset = "" } }
    public var borderColor: String { get { frame.borderColor } set { edit("border colour", pause: 1) { $0.borderColor = newValue; if $0.border == "none" { $0.border = "line" }; $0.preset = "" } } }
    /// 사진 모서리: 각지게 or 둥글게
    public var hasRoundPhotos: Bool {
        get { frame.slotRadius.map { $0 > 0 } ?? (frame.border == "round") }
        set {
            guard newValue != hasRoundPhotos else { return }
            edit { f in
                if !newValue, f.border == "round" { f.border = "none" }
                f.slotRadius = newValue ? 14 : nil
                f.preset = ""
            }
        }
    }

    // MARK: 사진

    /// The place in the frame that 보정, 배경, 다시 찍기 and 바꾸기 work on; nil means all photos.
    public var selectedPhoto: Int? = 0 { didSet { work.endStep(); if selectedPhoto != oldValue { backgroundStatus = nil } } }
    /// "첫 번째 사진"
    public static func name(photo index: Int?) -> String {
        guard let index else { return L("모든 사진") }
        let names = [L("첫 번째 사진"), L("두 번째 사진"), L("세 번째 사진"), L("네 번째 사진"), L("다섯 번째 사진"), L("여섯 번째 사진"), L("일곱 번째 사진"), L("여덟 번째 사진"), L("아홉 번째 사진")]
        return names.indices.contains(index) ? names[index] : ""
    }
    /// A photo as it is on the strip, for the row of photos.
    public func photo(_ place: Int) -> any CanvasImage { work.photo(session.chosen[place]) }
    /// The numbers of the shots that 보정 and 배경 change.
    private var targets: [Int] {
        guard let i = selectedPhoto else { return session.chosen }
        return session.chosen.indices.contains(i) ? [session.chosen[i]] : []
    }

    /// 필터, one for the whole strip.
    public var filters: [Option] { FILTERS.map { Option(id: $0.id, name: L($0.name), isOn: frame.filter == $0.id) } }
    public func choose(filter id: String) { edit { $0.filter = id } }
    /// The chosen photo with another filter, small.
    public func tile(filter id: String) -> any CanvasImage {
        let i = targets.first ?? 0
        guard session.shots.indices.contains(i) else { return Engine.makeCanvas(1, 1) }
        return filtered(images.fitted(work.photo(i, filter: "none"), side: 160), id)
    }

    /// 보정. 피부 is 0…100, 밝기 and 대비 are -40…40. Without a chosen photo it shows the first one's values and changes all.
    public static let skinRange = 0.0...100, lightRange = -40.0...40
    public var skin: Double { get { adjust.skin } set { adjust("skin") { $0.skin = min(100, max(0, newValue.rounded())) } } }
    public var brightness: Double { get { adjust.bright } set { adjust("bright") { $0.bright = min(40, max(-40, newValue.rounded())) } } }
    public var contrast: Double { get { adjust.contrast } set { adjust("contrast") { $0.contrast = min(40, max(-40, newValue.rounded())) } } }
    private var adjust: PhotoEdit { targets.first.flatMap { work.edits[$0] } ?? PhotoEdit() }
    private func adjust(_ key: String, _ body: (inout PhotoEdit) -> Void) {
        work.change("\(key) \(selectedPhoto ?? -1)") { for i in targets { body(&work.edits[i, default: PhotoEdit()]) } }
        if key == "skin" { lookForPeople() }
    }
    public var isAdjusted: Bool { targets.contains { !(work.edits[$0] ?? PhotoEdit()).neutral } }
    /// 보정 처음으로. The background stays.
    public func resetAdjust() { work.change { for i in targets { work.edits[i] = PhotoEdit(background: work.edits[i]?.background ?? "none") } } }
    /// 피부 is smoother on the person only when the person is known; without, the whole photo gets it.
    private func lookForPeople() {
        let shots = targets.map { session.shots[$0] }.filter { work.masks[$0.id] == nil && looking.insert($0.id).inserted }
        guard !shots.isEmpty else { return }
        Task {
            for shot in shots { _ = try? await work.findPerson(shot); looking.remove(shot.id) }
            work.rest()
        }
    }
    @ObservationIgnored private var looking: Set<UUID> = []

    // MARK: 사진 배경

    public enum BackgroundStatus: Equatable, Sendable { case searching, done(String), failed(String)
        public var text: String {
            switch self {
            case .searching: L("사람을 찾고 있어요…")
            case .done(let text), .failed(let text): text
            }
        }
    }
    public private(set) var backgroundStatus: BackgroundStatus?
    /// 원본, 흐리게, colours and places. `isOn` for the chosen photo.
    public var photoBackgrounds: [Option] {
        let on = adjust.background
        return MomentEngine.photoBackgrounds(session.edition).filter { $0.id != "upload" }.map { Option(id: $0.id, name: L($0.name), isOn: on == $0.id) }
    }
    public var usesBackdrop: Bool { adjust.background == "upload" }
    /// The own picture behind the person, when one was chosen.
    public var backdrop: (any CanvasImage)? { work.backdrop?.image }
    @ObservationIgnored private var search = 0
    /// Puts something else behind the person. Photos without a person keep their background, and the text says how many.
    public func choose(photoBackground id: String) async { await setBackground(id, backdrop: nil) }
    /// 내 사진 behind the person.
    public func choose(backdrop data: Data) async {
        guard let picture = images.decode(data) else { return talk.say(L("이 사진은 열 수 없어요")) }
        await setBackground("upload", backdrop: images.fitted(picture, side: 2000))
    }
    private func setBackground(_ id: String, backdrop: (any CanvasImage)?) async {
        search += 1
        let mine = search, targets = targets, shoot = session.id
        guard !targets.isEmpty else { return }
        if id == "none" {
            work.change { for i in targets { work.edits[i, default: PhotoEdit()].background = "none" } }
            backgroundStatus = .done(L("원래 배경으로 돌렸어요."))
            return
        }
        if targets.contains(where: { work.masks[session.shots[$0].id] == nil }) { backgroundStatus = .searching }
        var found: [Int] = []
        do {
            for i in targets {
                let has = try await work.findPerson(session.shots[i]) != nil
                // Something else was chosen, or the photos are gone.
                guard mine == search, session.id == shoot else { return }
                if has { found.append(i) }
            }
        } catch {
            if mine == search { backgroundStatus = .failed(L("배경을 바꾸지 못했어요. 다시 해 주세요.")) }
            return
        }
        guard !found.isEmpty else {
            backgroundStatus = .failed(L("사진에서 사람을 찾지 못했어요. 얼굴이 잘 보이는 사진에서 해 보세요."))
            return
        }
        work.change {
            if let backdrop { work.backdrop = .init(image: backdrop) }
            for i in found { work.edits[i, default: PhotoEdit()].background = id }
        }
        let missing = targets.count - found.count
        backgroundStatus = .done(missing > 0 ? L("{0}장에서는 사람을 찾지 못해서 원래 배경을 뒀어요.", missing) : id == "blur" ? L("배경을 흐리게 했어요.") : L("배경을 바꿨어요."))
    }

    // MARK: 다시 찍기, 바꾸기, 순서

    /// 다시 찍기: only this photo, then back here. Its place, its 보정 and its background stay.
    public func retakePhoto() async {
        guard let i = selectedPhoto, session.chosen.indices.contains(i) else { return }
        work.endStep()
        comesBack = true
        watchPlace()
        await shoot.retake(session.chosen[i])
    }
    @ObservationIgnored private var comesBack = false
    /// After the photo 촬영 goes on to 고르기; from here it was asked for in 꾸미기.
    private func watchPlace() {
        withObservationTracking { _ = shoot.place } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, comesBack else { return }
                if shoot.place == .camera { return watchPlace() }
                comesBack = false
                if shoot.place == .choose { shoot.openEditor() }
            }
        }
    }
    /// 바꾸기: the shots that are not on the strip.
    public var spareShots: [Int] { session.shots.indices.filter { !session.chosen.contains($0) } }
    /// Puts one of them into the chosen place.
    public func replacePhoto(with shot: Int) {
        guard let i = selectedPhoto, session.chosen.indices.contains(i), spareShots.contains(shot) else { return }
        work.change { var list = session.chosen; list[i] = shot; session.choose(list) }
    }
    /// 다른 사진으로 다시 고르기, on the screen for it. The design stays.
    public func chooseAgain() { work.endStep(); shoot.openChoosing() }
    /// 순서: two photos change places.
    public func swapPhotos(_ a: Int, _ b: Int) {
        guard a != b, session.chosen.indices.contains(a), session.chosen.indices.contains(b) else { return }
        work.change { var list = session.chosen; list.swapAt(a, b); session.choose(list) }
        if selectedPhoto == a { selectedPhoto = b } else if selectedPhoto == b { selectedPhoto = a }
    }
    /// Dragging in the row: the others move up.
    public func movePhoto(from a: Int, to b: Int) {
        guard a != b, session.chosen.indices.contains(a), session.chosen.indices.contains(b) else { return }
        work.change { var list = session.chosen; list.insert(list.remove(at: a), at: b); session.choose(list) }
        selectedPhoto = b
    }

    // MARK: 글자

    public static let titleLength = 22, messageLength = 28, brandLength = 30, nameLength = 8
    public var title: String { get { frame.titleText } set { text("title") { $0.titleText = newValue.limited(Self.titleLength) } } }
    public var message: String { get { frame.message } set { text("message") { $0.message = newValue.limited(Self.messageLength) } } }
    private func text(_ key: String, _ body: (inout FrameConfig) -> Void) {
        edit(key, pause: 1) { f in
            let was = (f.titleText, f.message, f.brandText)
            body(&f)
            guard was != (f.titleText, f.message, f.brandText) else { return }
            // The plain frames print only the app's name; a typed text would not be seen.
            let typed = !f.titleText.isEmpty || !f.message.isEmpty
            if f.bottom == "mcbrand", typed || key == "brand" { f.bottom = "none" } else if key != "brand", f.bottom == "none", !typed, PRESETS.first(where: { $0.id == f.preset })?.bottom == "mcbrand" { f.bottom = "mcbrand" }
        }
    }
    /// 글꼴 of the title
    public var fonts: [Option] { TITLE_FONTS.map { Option(id: $0.id, name: L($0.name), isOn: frame.titleFont == $0.id) } }
    public func choose(font id: String) { edit { $0.titleFont = id; $0.preset = "" } }
    public var titleColor: String { get { frame.titleColor } set { edit("title colour", pause: 1) { $0.titleColor = newValue } } }
    public var textColor: String { get { frame.textColor } set { edit("text colour", pause: 1) { $0.textColor = newValue } } }
    public var showsDate: Bool { get { frame.dateOn } set { edit { $0.dateOn = newValue } } }
    /// The names are today's date as it will be printed.
    public var dateFormats: [Option] { forEd(DATE_FMTS, session.edition).map { Option(id: $0.id, name: dateStr($0.id), isOn: frame.dateOn && frame.dateFmt == $0.id) } }
    public func choose(dateFormat id: String) { edit { $0.dateFmt = id; $0.dateOn = true; $0.preset = "" } }
    /// 맨 아래 작은 글씨
    public var showsBrand: Bool { get { frame.brandOn } set { edit { $0.brandOn = newValue } } }
    public var brand: String { get { frame.brandText } set { text("brand") { $0.brandText = newValue.limited(Self.brandLength); $0.brandOn = true } } }
    /// Name and age are only asked in 생일 네컷.
    public var isBirthday: Bool { session.edition == "bday" }
    public var birthdayName: String { get { frame.bdayName ?? "" } set { birthday("birthday name") { $0.bdayName = newValue.limited(Self.nameLength) } } }
    /// Digits only, at most three
    public var birthdayAge: String { get { frame.bdayAge ?? "" } set { birthday("birthday age") { $0.bdayAge = String(newValue.filter { ("0"..."9").contains($0) }.prefix(3)) } } }
    /// Title and line follow the name and the age, as long as the person has not written own ones.
    private func birthday(_ key: String, _ body: (inout FrameConfig) -> Void) {
        edit(key, pause: 1) { f in
            let old = bdayTexts(f.bdayName, f.bdayAge)
            body(&f)
            let new = bdayTexts(f.bdayName, f.bdayAge)
            if f.titleText.isEmpty || f.titleText == old.titleText { f.titleText = new.titleText }
            if f.message.isEmpty || f.message == old.message { f.message = new.message }
            if f.bottom == "mcbrand" { f.bottom = "none" }
        }
    }

    // MARK: stickers (EditModel+Stickers.swift)

    public internal(set) var selectedSticker: UUID? { didSet { if selectedSticker != oldValue { work.endStep() } } }
    @ObservationIgnored var grip: (start: Sticker, x: Double, y: Double)?

    // MARK: drawing (EditModel+Doodle.swift)

    var doodle: DoodleOptions { didSet { if doodle != oldValue { store.store(doodle, DoodleOptions.key) } } }
    var live: DoodlePen?
    @ObservationIgnored var finger: Int?
    @ObservationIgnored var pencilAt = Date.distantPast
    @ObservationIgnored var beforeDoodle = Tool.frame
    @ObservationIgnored var drawnStrokes: (size: (Int, Int), strokes: [DoodleStroke], picture: Canvas2D)?
}
