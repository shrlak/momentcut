import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import MomentEngine
@testable import MomentFeatures
@testable import MomentServices
import Testing

@MainActor final class EditWorld {
    let w: ShootWorld, person = PreviewPerson(), location = PreviewLocation(), stamp: StampModel, work: StripWork, edit: EditModel
    var rested = 0
    init(edition: String = "basic", shots: Int = 8) {
        w = ShootWorld()
        w.session.open(edition)
        let clock = w.clock
        stamp = StampModel(store: w.store, service: StampWeatherService(transport: FakeWeather()), location: location, system: w.sound, now: { clock.now })
        work = StripWork(session: w.session, images: w.images, plans: w.plans, person: person, stamp: stamp, now: { clock.now }, sleep: { _ in })
        let frames = w.frames
        let art = StickerArt(list: { $0 == "bday" ? [("b_cake", "생일 케이크"), ("b_hat", "고깔모자"), ("b_gift", "선물")] : [] }, draw: { _, _, _ in })
        edit = EditModel(work: work, shoot: w.shoot, frames: { frames }, plans: w.plans, announcer: w.say, store: w.store, art: art, now: { clock.now }, random: { 0.5 })
        for i in 0..<shots { w.session.add(Shot(image: StubImage("shot\(i)", 1280, 960))) }
        w.session.choose(Array(0..<w.session.needed))
        w.shoot.openEditor()
        edit.opened()
        work.onRest = { [weak self] in self?.rested += 1 }
    }
    var frame: FrameConfig { w.session.frame }
    var chosen: [Int] { w.session.chosen }
}
struct FakeWeather: HTTPTransport {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let json = request.url!.host == "api.met.no" ? #"{"properties":{"timeseries":[{"data":{"instant":{"details":{"air_temperature":3.2}},"next_1_hours":{"summary":{"symbol_code":"clearsky_day"}}}}]}}"# : #"{"city":"서울"}"#
        return (Data(json.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
    }
}

@Suite(.serialized) @MainActor struct EditTests {
    // MARK: undo

    @Test func oneHistoryOverEverything() async {
        let e = EditWorld(edition: "bday"), m = e.edit
        #expect(!m.canUndo && !m.canRedo)
        let start = e.work.state
        m.choose(filter: "mono")
        await m.add(m.stickerEmoji[0])
        m.tool = .doodle
        m.startStroke(finger: 1, x: 0.1, y: 0.1, time: 0); for i in 1..<6 { m.moveStroke(finger: 1, x: 0.1 + Double(i) * 0.05, y: 0.2, time: Double(i) * 0.02) }; m.endStroke(finger: 1)
        m.tool = .photo; m.brightness = 20; m.endStep()
        m.swapPhotos(0, 3)
        m.title = "우리"; m.endStep()
        await m.choose(count: 6)
        let end = e.work.state
        #expect(e.chosen == [3, 1, 2, 0, 4, 5] && end.strokes.count == 1 && end.stickers.count == 1 && end.edits == [0: PhotoEdit(bright: 20)] && end.frame.titleText == "우리")
        for _ in 0..<7 { #expect(m.canUndo); m.undo() }
        #expect(e.work.state == start && !m.canUndo && e.chosen == [0, 1, 2, 3])
        for _ in 0..<7 { m.redo() }
        #expect(e.work.state == end && !m.canRedo)
        m.undo(); m.choose(filter: "vivid")
        #expect(!m.canRedo)
    }
    @Test func aDragIsOneStepAndARestEndsTyping() {
        let e = EditWorld(), m = e.edit
        for i in 1...30 { m.skin = Double(i) }
        m.endStep()
        m.undo()
        #expect(m.skin == 0 && !m.canUndo)
        m.redo()
        #expect(m.skin == 30)
        for t in ["가", "가나", "가나다"] { m.title = t; e.w.clock.move(0.3) }
        e.w.clock.move(2)
        m.title = "가나다라"
        m.undo(); #expect(m.title == "가나다")
        m.undo(); #expect(m.title == e.frame.titleText && m.title != "가" && m.skin == 30)
    }
    @Test func keepsAHundredSteps() {
        let e = EditWorld(), m = e.edit
        for i in 0..<120 { m.add(text: "\(i)") }
        var n = 0
        while m.canUndo { m.undo(); n += 1 }
        #expect(n == StripWork.steps && n >= 50 && m.stickers.count == 20)
    }
    @Test func aNewShootStartsClean() {
        let e = EditWorld(), m = e.edit
        m.contrast = 10; m.endStep(); m.choose(filter: "mono")
        e.w.session.reset()
        for i in 0..<8 { e.w.session.add(Shot(image: StubImage("new\(i)", 1280, 960))) }
        e.w.session.choose([0, 1, 2, 3])
        m.opened()
        #expect(!m.canUndo && m.contrast == 0 && m.frame.filter == "mono")
    }
    @Test func undoAcrossEditionsAndChoosingAnew() async {
        let e = EditWorld(), m = e.edit
        m.add(text: "안녕")
        let before = e.work.state
        // A frame of 내 프레임 from another edition takes the stickers with it.
        e.work.change { e.w.session.use(cfgFromPreset("b_pink", "bday")) }
        #expect(m.stickers.isEmpty && e.w.session.edition == "bday")
        m.undo()
        #expect(e.work.state == before && e.w.session.edition == "basic")
        // 고르기 changes the photos outside of this screen; that is a step too.
        m.chooseAgain()
        #expect(e.w.shoot.place == .choose)
        e.w.session.choose([7, 6, 5, 4]); e.w.shoot.openEditor(); m.opened()
        m.undo()
        #expect(e.chosen == [0, 1, 2, 3])
    }
    @Test func resetCanBeUndone() {
        let e = EditWorld(), m = e.edit
        m.add(text: "안녕"); m.choose(corner: "stars"); m.brightness = 5; m.endStep()
        let before = e.work.state
        m.reset()
        #expect(m.stickers.isEmpty && e.frame.corner == EDDEF("basic").corner && m.brightness == 0 && e.frame.layout == "strip")
        m.undo()
        #expect(e.work.state == before)
    }

    // MARK: 프레임

    @Test func morePhotosThanTaken() async {
        let e = EditWorld(), m = e.edit
        await m.choose(count: 6)
        #expect(e.chosen == [0, 1, 2, 3, 4, 5] && e.w.say.asked.isEmpty)
        await m.choose(count: 4)
        #expect(e.chosen == [0, 1, 2, 3] && e.w.shoot.place == .edit)
        e.w.say.answer = false
        await m.choose(count: 9)
        #expect(e.w.say.asked.last?.title == "사진이 1장 더 필요해요" && e.w.session.needed == 4 && e.w.shoot.place == .edit)
        e.w.say.answer = true
        await m.choose(count: 9)
        #expect(e.w.session.needed == 9 && e.chosen.count == 8 && e.w.shoot.place == .camera)
    }
    @Test func framesAndTheirLock() async {
        let e = EditWorld(edition: "bday"), m = e.edit
        e.w.plans.open = []
        let locked = m.home.themes.first { $0.isLocked }!, free = m.home.themes.last { !$0.isLocked }!, old = m.theme
        await m.choose(locked)
        #expect(e.w.plans.required == [.frames] && m.theme == old && !m.canUndo)
        m.title = "우리"; m.endStep()
        await m.choose(free)
        #expect(m.theme == free.frame.preset && m.title == "우리")
        m.choose(border: "line")
        #expect(m.theme == nil)
        m.undo(); #expect(m.theme == free.frame.preset)
    }
    @Test func backgroundsPapersAndPatterns() {
        let e = EditWorld(edition: "bday"), m = e.edit
        #expect(!m.backgrounds.isEmpty && !m.backgrounds.contains { ["custom", "studio", "image"].contains($0.id) })
        let id = m.backgrounds[1].id
        m.choose(background: id)
        #expect(e.frame.bg == id && m.theme == nil && m.paper == nil && m.backgrounds[1].isOn)
        m.choose(paper: "#1c1b29"); m.endStep()
        #expect(e.frame.bg == "custom" && e.frame.titleColor == "#ffffff" && e.frame.textColor == "#e8eefc" && m.paper == "#1c1b29" && m.pattern == .none)
        m.choose(paper: "#ffffff"); m.endStep()
        #expect(e.frame.titleColor == "#b3263a" && e.frame.textColor == "#3b4a66")
        m.choose(pattern: .dots)
        #expect(e.frame.bg == "studio" && e.frame.bgFx?.mode == "dots" && e.frame.bgFx?.c1 == "#ffffff" && e.frame.bgFx?.c2 == "#e6e6e6" && m.pattern == .dots)
        m.choose(paper: "#c8d3bd")
        #expect(m.pattern == .dots && m.paper == "#c8d3bd" && e.frame.bgFx?.c2 != "#e6e6e6")
        m.choose(pattern: .none)
        #expect(e.frame.bg == "custom" && m.paper == "#c8d3bd")
        #expect(EditModel.shade("#000000") == "#292929")
        _ = m.tile(background: id)
    }
    @Test func ownPhotoBehindTheFrame() {
        let e = EditWorld(), m = e.edit, old = e.frame.bg
        m.useBackground(photo: Data())
        #expect(e.w.say.said == ["이 사진은 열 수 없어요"] && !m.usesOwnBackground && !m.canUndo)
        m.useBackground(photo: Data("mine".utf8))
        #expect(m.usesOwnBackground && e.w.session.background != nil && e.frame.titleColor == "#ffffff" && e.frame.textColor == "#f3f3f3")
        m.undo(); #expect(e.frame.bg == old && e.w.session.background == nil)
        m.redo(); #expect(m.usesOwnBackground && (e.w.session.background as? StubImage)?.name == "mine")
        #expect(e.work.finished()?.pictures[AppModel.backgroundPicture] == Data("jpeg:mine".utf8))
    }
    @Test func decorations() {
        let e = EditWorld(edition: "bday"), m = e.edit
        for o in m.topDecorations where o.isOn { m.toggle(top: o.id) }
        let a = m.topDecorations[0].id, b = m.topDecorations[1].id
        m.toggle(top: b); m.toggle(top: a)
        #expect(e.frame.top == [b, a])
        m.toggle(top: b)
        #expect(e.frame.top == [a])
        m.choose(corner: "none"); m.choose(bottom: "none"); m.choose(border: "none")
        m.borderColor = "#112233"
        #expect(e.frame.border == "line" && m.borderColor == "#112233")
        m.hasRoundPhotos = true
        #expect(e.frame.slotRadius == 14 && m.hasRoundPhotos)
        m.choose(border: "round"); m.hasRoundPhotos = false
        #expect(e.frame.slotRadius == nil && e.frame.border == "none" && !m.hasRoundPhotos)
    }

    // MARK: 사진

    @Test func retouchesOneOrAllPhotos() {
        let e = EditWorld(), m = e.edit
        m.selectedPhoto = 1
        m.skin = 150; m.brightness = -90; m.contrast = 12.4
        #expect(e.work.edits == [1: PhotoEdit(skin: 100, bright: -40, contrast: 12)] && m.isAdjusted)
        m.selectedPhoto = nil
        m.brightness = 10
        #expect(e.work.edits.count == 4 && e.work.edits.values.allSatisfy { $0.bright == 10 } && e.work.edits[1]?.skin == 100)
        m.selectedPhoto = 1; m.resetAdjust()
        #expect(e.work.edits[1] == PhotoEdit() && !m.isAdjusted)
        #expect(EditModel.name(photo: 0) == "첫 번째 사진" && EditModel.name(photo: 8) == "아홉 번째 사진" && EditModel.name(photo: nil) == "모든 사진")
    }
    /// The look belongs to the photo, not to the place.
    @Test func retouchingMovesWithThePhoto() {
        let e = EditWorld(), m = e.edit
        m.brightness = 10; m.endStep()
        m.swapPhotos(0, 2)
        #expect(e.chosen == [2, 1, 0, 3] && m.selectedPhoto == 2 && m.brightness == 10)
        m.movePhoto(from: 2, to: 0)
        #expect(e.chosen == [0, 2, 1, 3] && m.selectedPhoto == 0)
        #expect(m.spareShots == [4, 5, 6, 7])
        m.replacePhoto(with: 6)
        #expect(e.chosen == [6, 2, 1, 3] && m.brightness == 0)
        m.replacePhoto(with: 2)
        #expect(e.chosen == [6, 2, 1, 3])
    }
    @Test func newBackgroundBehindPeople() async {
        let e = EditWorld(), m = e.edit
        e.person.finds = { ($0 as? StubImage)?.name != "shot2" }
        await m.choose(photoBackground: "blur")
        #expect(e.work.edits[0]?.background == "blur" && e.work.edits.count == 1 && m.backgroundStatus?.text == "배경을 흐리게 했어요.")
        m.selectedPhoto = nil
        #expect(m.backgroundStatus == nil)
        let scene = m.photoBackgrounds.first { $0.id != "none" && $0.id != "blur" }!.id
        await m.choose(photoBackground: scene)
        #expect(m.backgroundStatus?.text == "1장에서는 사람을 찾지 못해서 원래 배경을 뒀어요." && e.work.edits[2] == nil && e.work.edits[3]?.background == scene)
        // Looked for once per photo.
        #expect(e.person.asked == [false, false, false, false])
        m.selectedPhoto = 2
        await m.choose(photoBackground: "blur")
        #expect(m.backgroundStatus == .failed("사진에서 사람을 찾지 못했어요. 얼굴이 잘 보이는 사진에서 해 보세요."))
        m.selectedPhoto = 0
        await m.choose(backdrop: Data("beach".utf8))
        #expect(m.usesBackdrop && (m.backdrop as? StubImage)?.name == "beach")
        m.undo(); #expect(m.backdrop == nil && !m.usesBackdrop)
        await m.choose(photoBackground: "none")
        #expect(e.work.edits[0]?.background == "none" && m.backgroundStatus?.text == "원래 배경으로 돌렸어요.")
        await m.choose(backdrop: Data())
        #expect(e.w.say.said.last == "이 사진은 열 수 없어요")
    }
    @Test func backgroundFails() async {
        let e = EditWorld(), m = e.edit
        e.person.fails = true
        await m.choose(photoBackground: "blur")
        #expect(m.backgroundStatus == .failed("배경을 바꾸지 못했어요. 다시 해 주세요.") && e.work.edits.isEmpty && !m.canUndo)
    }
    @Test func aRetakeComesBackHere() async {
        let e = EditWorld(), m = e.edit
        m.selectedPhoto = 1; m.brightness = 7; m.endStep()
        await m.retakePhoto()
        #expect(e.w.shoot.place == .camera)
        e.w.cam.cancelRetake()
        await eventSettle()
        #expect(e.w.shoot.place == .edit && e.chosen == [0, 1, 2, 3] && m.brightness == 7)
    }

    // MARK: 글자

    @Test func textsAndTheirLimits() {
        let e = EditWorld(), m = e.edit
        e.w.session.use(preset: "mc_ivory"); e.work.endStep()
        #expect(e.frame.bottom == "mcbrand")
        m.title = String(repeating: "가", count: 21) + "👨‍👩‍👧"
        // The plain frames would not print it.
        #expect(m.title == String(repeating: "가", count: 21) && e.frame.bottom == "none")
        m.title = ""; m.message = ""
        #expect(e.frame.bottom == "mcbrand" && m.theme == "mc_ivory")
        m.message = String(repeating: "a", count: 40)
        #expect(m.message.count == 28)
        m.showsBrand = false; m.brand = String(repeating: "b", count: 40)
        #expect(m.showsBrand && m.brand.count == 30)
        m.showsDate = false; m.choose(dateFormat: "ko")
        #expect(m.showsDate && e.frame.dateFmt == "ko" && m.dateFormats.first { $0.isOn }?.id == "ko")
        m.choose(font: "jua")
        #expect(m.fonts.first { $0.isOn }?.id == "jua" && m.theme == nil)
        m.titleColor = "#123456"; m.textColor = "#654321"
        #expect(e.frame.titleColor == "#123456" && e.frame.textColor == "#654321")
    }
    @Test func birthdayTextsFollowUntilOneIsWritten() {
        let e = EditWorld(edition: "bday"), m = e.edit
        #expect(m.isBirthday)
        m.birthdayName = "지우지우지우지우지우"; m.birthdayName = "지우"; m.birthdayAge = "5살 1234"
        #expect(m.birthdayAge == "512")
        m.birthdayAge = "5"
        #expect(m.title == "Happy Birthday 지우" && m.message == "지우의 5번째 생일")
        m.message = "사랑해"
        m.birthdayAge = "6"
        #expect(m.message == "사랑해")
        m.message = ""; m.birthdayAge = "7"
        #expect(m.message == "지우의 7번째 생일")
        #expect(!EditWorld().edit.isBirthday)
    }

    // MARK: 스티커

    @Test func halfOfTheStickersAreFree() async {
        let e = EditWorld(edition: "bday"), m = e.edit
        e.w.plans.open = []
        #expect(m.stickerArt.map(\.isLocked) == [false, false, true] && m.stickerParts == [.art, .emoji, .text])
        #expect(m.stickerEmoji.count == 32 && m.stickerEmoji.filter(\.isLocked).count == 16)
        await m.add(m.stickerArt[2])
        #expect(e.w.plans.required == [.stickers] && m.stickers.isEmpty)
        await m.add(m.stickerArt[0])
        #expect(m.sticker?.a == "b_cake" && m.sticker?.s == 110 * m.layout.k && m.sticker?.x == 0.5 && m.sticker?.y == 0.45)
        await m.add(m.stickerEmoji[0])
        #expect(m.sticker?.s == 70 * m.layout.k && m.stickers.count == 2)
        m.add(text: "  " + String(repeating: "나", count: 20)); m.add(text: "   ")
        #expect(m.sticker?.e?.count == 16 && m.sticker?.t == "text" && m.sticker?.c == "#ffffff" && m.stickers.count == 3 && e.w.plans.required.count == 1)
        #expect(EditWorld().edit.stickerParts == [.emoji, .text])
    }
    @Test func movingAndTurningStickers() {
        let e = EditWorld(), m = e.edit
        m.add(text: "하나"); m.endStep()
        let one = m.selectedSticker!
        #expect(m.hasSelection)
        #expect(m.startDrag(at: 0.5, 0.45))
        for i in 1...10 { m.drag(to: 0.5 + Double(i) * 0.1, 0.5) }
        m.endStep()
        #expect(m.sticker?.x == 1 && abs(m.sticker!.y - 0.5) < 1e-9)
        m.undo()
        #expect(m.sticker?.x == 0.5)
        m.startTransform(); m.transform(scale: 100, turn: 90); m.endStep()
        #expect(m.sticker?.s == 320 && abs(m.sticker!.r - .pi / 2) < 1e-9)
        m.transform(scale: 0.0001, turn: 0); m.endStep()
        #expect(m.sticker?.s == 14)
        m.turn(left: false); #expect(abs(m.sticker!.r - .pi / 12) < 1e-9)
        m.enlarge(); #expect(abs(m.sticker!.s - 16.1) < 1e-9)
        m.shrink(); m.wheel(up: true, turns: false); #expect(abs(m.sticker!.s - 15.12) < 1e-9)
        m.perform(.move(.left, far: true)); #expect(abs(m.sticker!.x - 0.48) < 1e-9)
        m.duplicateSticker()
        #expect(m.stickers.count == 2 && m.selectedSticker != one && abs(m.sticker!.x - 0.52) < 1e-9)
        m.selectedSticker = one; m.bringToFront()
        #expect(m.stickers.last?.id == one)
        m.perform(.delete)
        #expect(m.stickers.count == 1 && !m.hasSelection)
        m.undo(); m.clearStickers(); #expect(m.stickers.isEmpty)
        m.undo(); #expect(m.stickers.count == 2)
    }
    @Test func findsTheTopmostSticker() {
        let e = EditWorld(), m = e.edit
        e.w.session.stickers = [Sticker(x: 0.5, y: 0.5, s: 100, e: "A"), Sticker(x: 0.5, y: 0.5, s: 40, e: "B")]
        m.tap(at: 0.5, 0.5)
        #expect(m.sticker?.e == "B" && m.tool == .sticker)
        m.tap(at: 0.5 + 55 / m.layout.W, 0.5)
        #expect(m.sticker?.e == "A")
        #expect(m.box(m.sticker!).halfWidth == 62 / m.layout.W)
        m.tap(at: 0.05, 0.05)
        #expect(m.sticker == nil && !m.startDrag(at: 0.05, 0.05))
    }

    // MARK: 낙서

    @Test func drawsWithOneFinger() {
        let e = EditWorld(), m = e.edit
        m.tool = .text; m.tool = .doodle
        func line(_ f: Int, _ n: Int) { m.startStroke(finger: f, x: 0.2, y: 0.2, time: 0); for i in 0..<n { m.moveStroke(finger: f, x: 0.2 + Double(i) * 0.05, y: 0.3, time: Double(i) * 0.1) } }
        line(1, 5)
        m.startStroke(finger: 2, x: 0.5, y: 0.5, time: 1)   // a second finger zooms
        m.endStroke(finger: 1)
        #expect(!m.hasDoodle && !m.canUndo)
        line(1, 1); m.endStroke(finger: 1, cancelled: true)
        #expect(!m.hasDoodle)
        line(1, 5); m.endStroke(finger: 1)
        #expect(m.hasDoodle && m.doodleLabel == "낙서 (그린 것 있음)" && e.work.strokes[0].c == "#e0344a" && e.work.strokes[0].t == .pen)
        _ = m.doodle(width: 60, height: 180)
        // The palm beside the pencil
        m.startStroke(finger: 3, x: 0.1, y: 0.1, time: 0, pressure: 0.5, isPencil: true); m.endStroke(finger: 3)
        #expect(e.work.strokes.count == 2)
        line(4, 5); m.endStroke(finger: 4); #expect(e.work.strokes.count == 2)
        e.w.clock.move(2)
        line(4, 5); m.endStroke(finger: 4); #expect(e.work.strokes.count == 3)
        m.clearDoodle(); #expect(!m.hasDoodle)
        m.undo(); #expect(e.work.strokes.count == 3)
        m.perform(.cancel); #expect(m.tool == .text)
        line(1, 5); m.endStroke(finger: 1); #expect(e.work.strokes.count == 3)
    }
    @Test func pensAreRememberedLikeOnTheWebsite() throws {
        let e = EditWorld(), m = e.edit
        m.doodleTool = .eraser; m.doodleColor = "#3D5AFE"
        #expect(m.doodleTool == .pen)
        m.doodleTool = .highlighter; m.doodleWidth = 99
        let kept = try JSONSerialization.jsonObject(with: #require(e.w.store.data("momentcut:doodle:v1"))) as! [String: Any]
        #expect(kept["tool"] as? String == "hl" && kept["color"] as? String == "#3d5afe" && kept["size"] as? Double == 30 && kept.count == 3)
        #expect(EditModel.doodleColors.count == 11 && EditModel.doodleTools.count == 4)
        let odd = try JSONDecoder().decode(DoodleOptions.self, from: Data(#"{"tool":"x","color":"red","size":0}"#.utf8))
        #expect(odd.tool == .pen && odd.color == "#e0344a" && odd.size == 1)
    }
    @Test func sixHundredStrokes() {
        let e = EditWorld(), m = e.edit
        m.tool = .doodle
        e.work.strokes = (0..<600).map { _ in DoodleStroke(t: .pen, c: "#ffffff", s: 6, p: [0, 0, 1], lw: 600, lh: 1800) }
        m.startStroke(finger: 1, x: 0, y: 0, time: 0)
        #expect(m.live == nil && e.w.say.said.last == "낙서가 너무 많아요. 몇 개를 지운 뒤 그려 주세요")
    }

    // MARK: 도장, layers, picture

    @Test func stampFromThePlace() async {
        let e = EditWorld(), s = e.stamp
        #expect(!s.isOn && s.summary == "끔" && s.stamp(day: Date()) == nil && s.searchText == "아직 가져오지 않았어요.")
        s.isOn = true; s.city = "부산"; s.sky = .rain; s.setTemperature("3.6")
        #expect(s.temperature == 4 && s.stamp(day: Date())?.city == "부산" && s.summary == "날짜, 도시, 날씨")
        s.setTemperature("-99"); #expect(s.temperature == -60)
        s.setTemperature("x"); #expect(s.temperature == nil)
        s.usesPlace = true
        #expect(s.stamp(day: Date())?.city == "")
        await s.locate()
        #expect(s.stamp(day: Date())?.city == "서울" && s.stamp(day: Date())?.temperature == 3 && s.searchText.hasPrefix("서울 · 맑음 · 3°C ("))
        e.location.answer = .failure(.denied)
        await s.locate()
        #expect(s.search == .failed("위치 권한이 꺼져 있어요. 설정에서 켜거나 직접 입력해 주세요.", isDenied: true) && s.stamp(day: Date())?.city == "서울")
        e.location.answer = .failure(.notFound)
        await s.locate(); #expect(s.searchText == "위치를 찾지 못했어요. 직접 입력해 주세요.")
        // Values from the place are not kept, typed ones are.
        let again = StampModel(store: e.w.store, service: StampWeatherService(transport: FakeWeather()), location: e.location, system: e.w.sound)
        #expect(again.isOn && again.usesPlace && again.city == "부산" && again.stamp(day: Date())?.city == "")
        s.showsDate = false; s.showsCity = false; s.showsWeather = false
        #expect(s.stamp(day: Date()) == nil)
    }
    /// The corners of `takenCorners` in js/billing.js.
    @Test func theMarkFindsAFreeCorner() {
        func corner(_ stamp: DateStamp.Place?, _ message: String) -> String { MarkLayer(stamp: stamp, messageCorner: message).corner }
        #expect(corner(nil, "") == "br" && corner(nil, "br") == "bl" && corner(nil, "bl") == "br")
        #expect(corner(.auto, "") == "bl" && corner(.auto, "br") == "bc" && corner(.auto, "bl") == "bc" && corner(.photo, "") == "br")
        #expect(corner(.bottomLeft, "br") == "bc" && corner(.bottomRight, "") == "bl")
    }
    /// Numbers from running `drawMark` of the website with the same measurements (600 × 1800, scale 2).
    @Test func theMarkIsDrawnLikeOnTheWebsite() {
        let tape = RecordingCanvas.Tape(), c = RecordingCanvas(width: 1200, height: 3600, tape: tape)
        MarkLayer().draw(c, getLayout("strip"), FrameConfig(), scale: 2, stage: .top)
        #expect(tape.lines.contains { $0.contains("fillText") && $0.contains("Moment Cut") && $0.contains("586.8") && $0.contains("1789.44") })
        #expect(tape.lines.contains { $0.contains("italic 700 15.0px 'Playfair Display', Georgia, serif") })
        let n = tape.lines.count
        MarkLayer().draw(c, getLayout("strip"), FrameConfig(), scale: 2, stage: .compose)
        #expect(tape.lines.count == n)
    }
    @Test func layersInOrderAndOnlyWithoutAPlan() {
        let e = EditWorld()
        e.stamp.isOn = true
        e.work.strokes = [DoodleStroke(t: .pen, c: "#ffffff", s: 6, p: [0, 0, 1], lw: 600, lh: 1800)]
        #expect(!e.work.hasMark && e.work.layers(e.work.extras).map { "\(type(of: $0))" } == ["StudioLayer", "StampLayer", "DoodleLayer"])
        e.w.plans.open = []
        #expect(e.work.hasMark && "\(type(of: e.work.layers(e.work.extras).last!))" == "MarkLayer")
        #expect(e.work.layers(e.work.extras, doodle: false).count == 3)
    }
    @Test func aPictureIsDrawnOnceAndHasItsSignature() {
        let e = EditWorld(), m = e.edit
        let a = e.work.finished()!, sig = e.work.signature
        #expect(a.image.pixelWidth == 1200 && a.image.pixelHeight == 3600 && a.signature == sig && e.work.finished()!.image === a.image)
        m.add(text: "안녕")
        #expect(e.work.signature != sig)
        m.undo()
        #expect(e.work.signature == sig)
        m.choose(filter: "mono"); let f = e.work.signature
        m.undo(); e.stamp.isOn = true
        #expect(Set([sig, f, e.work.signature]).count == 3)
        e.w.session.choose([0])
        #expect(e.work.finished() == nil)
    }
    @Test func tellsTheAppAfterARest() async {
        let e = EditWorld()
        await eventSettle(); let n = e.rested
        e.edit.choose(filter: "mono"); await eventSettle()
        #expect(e.rested == n + 1)
    }
}
