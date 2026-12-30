import Foundation
@testable import MomentEngine
@testable import MomentFeatures
@testable import MomentServices
import Testing

/// Files that begin like a real PNG and JPEG, because the frame store looks at them.
private struct FileImages: ImageTools {
    let base = PreviewImageTools()
    func decode(_ data: Data) -> (any CanvasImage)? { base.decode(data) }
    func jpeg(_ image: any CanvasImage, quality: Double) -> Data? { base.jpeg(image, quality: quality).map { Data([0xff, 0xd8, 0xff]) + $0 } }
    func png(_ image: any CanvasImage) -> Data? { base.png(image).map { Data(FramePNG.signature) + $0 } }
    func fitted(_ image: any CanvasImage, side: Int) -> any CanvasImage { image }
    func pixels(_ image: any CanvasImage) -> PixelData { base.pixels(image) }
    func image(_ pixels: PixelData) -> any CanvasImage { base.image(pixels) }
}

/// The app as it is put together for a device, with stand-ins only for the device itself. Each test goes one long way through the screens.
@MainActor final class WholeApp {
    var devices: Devices
    let app: AppModel, camera = PreviewCamera(), person = PreviewPerson(), pasteboard = PreviewPasteboard()
    init(_ old: Devices? = nil) {
        Localizer.shared.language = .ko
        devices = old ?? .preview
        devices.images = FileImages()
        var own = EditDevices.preview
        own.person = person; own.pasteboard = pasteboard
        // Countdown and pauses take no time.
        app = AppModel(devices: devices, makers: Makers(camera: camera, hand: PreviewHand(), voice: PreviewVoice(), usesTouch: true, edit: own, sleep: { _ in await Task.yield() }))
        app.keeper.delay = .zero
    }
    var shoot: ShootModel { app.shooting as! ShootModel }
    var session: ShootSession { shoot.session }
    var said: String? { app.announcements.notice?.text }
    /// While it waits, the camera sends its small pictures for 움직이는 네컷.
    func wait(_ until: () -> Bool) async {
        for _ in 0..<2000 where !until() {
            if camera.sendsFrames { camera.onEvent?(.frame(PixelData(width: Motion.FW, height: Motion.FH))) }
            try? await Task.sleep(for: .milliseconds(1))
        }
    }
    /// Answers the question that `work` asks.
    func answer(_ yes: Bool, _ work: @escaping @MainActor () async -> Void) async {
        let task = Task { await work() }
        await wait { app.announcements.question != nil }
        app.announcements.answer(yes)
        await task.value
    }
    /// Home → camera → every photo → 고르기
    func takePhotos() async {
        #expect(app.keys.allows(.next))
        app.perform(.next)
        await wait { shoot.camera.state == .ready }
        #expect(shoot.place == .camera && !app.showsTabs)
        #expect(app.press(.space))
        await wait { shoot.place == .choose }
        #expect(session.shots.count == session.total && camera.taken == session.total)
    }
    /// The texts that a strip prints, with everything that lies on it
    func printed(_ work: StripWork) -> [String] {
        let tape = RecordingCanvas.Tape()
        compose(RecordingCanvas(width: 10, height: 10, tape: tape), session.frame, session.photos.map(\.image), scale: 1, stickers: session.stickers, layers: work.layers(work.extras))
        return tape.lines.filter { $0.contains("fillText") }
    }
}

@Suite(.serialized) @MainActor struct WholeRunTests {
    /// 촬영 홈 → 카메라 → 고르기 → 꾸미기 with every tool → back to the start and forward again → 완성 → saved → 갤러리
    @Test func fromHomeToTheGallery() async throws {
        let w = WholeApp(), app = w.app, kept = app.library.all.count, shown = app.gallery.photos.count
        app.preferences.values.timer = 3
        await app.start()
        #expect(app.section == .shoot && w.shoot.place == .start && app.showsTabs)
        // Home
        w.shoot.home.choose(count: 4)
        await w.shoot.home.show(try #require(w.shoot.home.themes.first { !$0.isLocked }))
        // Camera
        await w.takePhotos()
        // 고르기
        let pick = w.shoot.pick
        #expect(!pick.canGoOn)
        for i in [2, 0, 5, 7] { pick.toggle(pick.photos[i]) }
        #expect(pick.canGoOn && w.session.chosen == [2, 0, 5, 7])
        app.perform(.next)
        #expect(w.shoot.place == .edit)

        // 꾸미기
        let m = try #require(app.editModel() as? EditModel), work = m.work
        #expect(w.shoot.work === m && !m.canUndo)
        let start = work.state
        // 프레임
        await m.choose(try #require(m.home.themes.last { !$0.isLocked && !$0.name.isEmpty }))
        m.choose(shape: try #require(m.home.shapes.first { $0.id != m.frame.layout }))
        // 배경
        m.framePart = .background
        m.choose(background: try #require(m.backgrounds.last).id)
        m.useBackground(photo: Data("sky".utf8)); #expect(m.usesOwnBackground)
        m.choose(paper: "#cddcec"); m.choose(pattern: .dots); m.endStep(); #expect(m.frame.bg == "studio" && m.pattern == .dots)
        // 장식
        m.framePart = .decoration
        m.toggle(top: try #require(m.topDecorations.first { !$0.isOn }).id)
        m.choose(corner: try #require(m.corners.first { !$0.isOn }).id)
        m.choose(bottom: try #require(m.bottoms.first { !$0.isOn && $0.id != "mcbrand" }).id)
        m.choose(border: "line"); m.borderColor = "#ff0000"; m.endStep(); m.hasRoundPhotos.toggle()
        // 사진
        m.tool = .photo
        m.choose(filter: "mono")
        m.selectedPhoto = 1; m.skin = 40; m.endStep(); m.brightness = 12; m.endStep(); m.contrast = -8; m.endStep()
        await m.choose(photoBackground: "blur"); #expect(m.backgroundStatus == .done("배경을 흐리게 했어요."))
        await m.choose(backdrop: Data("beach".utf8)); #expect(m.usesBackdrop)
        m.swapPhotos(0, 3); m.movePhoto(from: 0, to: 2); m.replacePhoto(with: 1)
        #expect(w.session.chosen.contains(1))
        // 글자
        m.tool = .text
        m.title = "우리 둘"; m.endStep(); m.message = "12월의 어느 날"; m.endStep(); m.brand = "민지와 준호"; m.endStep()
        m.choose(font: try #require(m.fonts.first { !$0.isOn }).id); m.titleColor = "#123456"; m.endStep(); m.textColor = "#654321"; m.endStep()
        m.showsDate = true; m.choose(dateFormat: try #require(m.dateFormats.last).id)
        // 스티커
        m.tool = .sticker
        await m.add(m.stickerEmoji[0]); m.add(text: "최고")
        let id = try #require(m.selectedSticker)
        let s = try #require(m.sticker)
        #expect(m.startDrag(at: s.x, s.y)); m.drag(to: 0.3, 0.3); m.endStep()
        m.startTransform(); m.transform(scale: 1.4, turn: 0.2); m.endStep()
        m.enlarge(); m.shrink(); m.turn(left: true); #expect(app.press(.right, shift: true)); m.endStep()
        m.duplicateSticker(); m.bringToFront(); #expect(app.press(.delete))
        #expect(m.stickers.count == 2 && m.stickers.contains { $0.id == id })
        // 낙서
        m.tool = .doodle
        for tool in EditModel.doodleTools {
            m.doodleTool = tool
            m.startStroke(finger: 1, x: 0.1, y: 0.1, time: 0); for i in 1..<6 { m.moveStroke(finger: 1, x: 0.1 + Double(i) * 0.05, y: 0.2, time: Double(i) * 0.02) }; m.endStroke(finger: 1)
        }
        m.finishDrawing(); #expect(m.tool == .sticker && work.strokes.count == EditModel.doodleTools.count)
        #expect(w.printed(work).contains { $0.contains("우리 둘") } && w.printed(work).contains { $0.contains("최고") })

        // Back to the start and forward again
        let end = work.state
        var steps = 0
        while app.keys.canUndo, steps < 100 { app.perform(.undo); steps += 1 }
        #expect(steps > 30 && work.state == start && !m.canUndo)
        for _ in 0..<steps { app.perform(.redo) }
        #expect(work.state == end && !m.canRedo)

        // Only one photo again, and back here
        m.selectedPhoto = 0
        let old = w.session.photos[0].id
        await m.retakePhoto(); #expect(w.shoot.place == .camera)
        await w.wait { w.shoot.camera.state == .ready }
        app.perform(.shoot)
        await w.wait { w.shoot.place == .edit }
        #expect(w.shoot.place == .edit && w.session.photos[0].id != old && w.session.stickers.count == 2)

        // 완성
        m.finish()
        let finish = try #require(app.finishModel() as? FinishModel)
        #expect(w.shoot.place == .finish && w.shoot.work === finish)
        #expect(await finish.save(.png))
        let photos = try #require(app.devices.photos as? PreviewPhotos)
        #expect(photos.added.count == 1)
        await finish.copy(); #expect(w.pasteboard.copied.count == 1)
        // Going back keeps everything.
        finish.backToEditing(); #expect(w.shoot.place == .edit && m.title == "우리 둘")
        m.finish()

        // 갤러리: one photo, although it was saved and copied
        app.keeper.flush()
        await eventSettle()
        #expect(app.library.all.count == kept + 1)
        app.select(.gallery)
        #expect(app.gallery.photos.count == shown + 1 && app.gallery.photos.first?.edition == "basic")
        app.gallery.open(app.gallery.photos[0].id)
        #expect(app.gallery.openPhoto?.layout == w.session.frame.layout)
        app.perform(.cancel); #expect(app.gallery.openPhoto == nil)

        // The next shoot starts empty; the frame stays.
        app.select(.shoot); #expect(w.shoot.place == .finish)
        let frame = w.session.frame
        finish.startOver(); await w.wait { w.shoot.place == .start }
        #expect(w.session.shots.isEmpty && w.session.stickers.isEmpty && w.session.frame == frame)
        #expect(work.strokes.isEmpty || !w.session.isComplete)
    }

    /// 이어서 하기 in an app that was closed in the middle of decorating
    @Test func goesOnAfterTheAppWasClosed() async throws {
        let w = WholeApp(), app = w.app
        await app.start(); await w.takePhotos()
        w.shoot.pick.chooseFirst(); w.shoot.pick.goOn()
        let m = try #require(app.editModel() as? EditModel)
        m.tool = .photo; m.selectedPhoto = 1
        await m.choose(backdrop: Data("beach".utf8))
        m.brightness = 9; m.endStep()
        m.add(text: "안녕")
        m.tool = .doodle; m.startStroke(finger: 1, x: 0.1, y: 0.1, time: 0); m.moveStroke(finger: 1, x: 0.4, y: 0.3, time: 0.1); m.endStroke(finger: 1)
        await eventSettle()
        await app.wentToBack()

        let again = WholeApp(w.devices)
        await again.app.start()
        #expect(again.app.prompt == .recovery)
        again.app.resumeShoot(); #expect(again.shoot.place == .choose && again.session.isComplete)
        again.shoot.pick.goOn()
        let n = try #require(again.app.editModel() as? EditModel)
        #expect(n.stickers.map(\.e) == ["안녕"] && n.work.strokes == m.work.strokes && n.work.strokes.count == 1)
        #expect(n.work.edits[1] == PhotoEdit(background: "upload", bright: 9) && n.backdrop != nil && !n.canUndo)
        await again.wait { !again.person.asked.isEmpty }
        #expect(again.person.asked.count == 1, "the person is looked for again")
        // A new shoot does not inherit it.
        await again.answer(true) { await again.app.goHome() }
        await again.takePhotos(); again.shoot.pick.chooseFirst(); again.shoot.pick.goOn()
        _ = again.app.editModel()
        #expect(n.work.strokes.isEmpty && n.work.edits.isEmpty && n.backdrop == nil && !n.canUndo)
    }

    /// 프레임 → 새로 만들기 → 스튜디오 → 이 프레임으로 찍기 → a finished strip with the own text on it
    @Test func ownFrameFromTheStudioToTheStrip() async throws {
        let w = WholeApp(), app = w.app
        let run = Task { await app.run() }
        defer { run.cancel() }
        await app.start()
        await w.wait { app.account.account.isSignedIn && app.account.plans.isOpen(.studio) }
        app.select(.frame)
        await app.frames.newBlank()
        await w.wait { app.cover != nil }
        guard case .studio(let cover)? = app.cover else { Issue.record("no studio"); return }
        let studio = try #require(cover as? StudioModel)
        await studio.start()
        // Every tool
        studio.show(.background); studio.choose(pattern: "dots"); studio.set(.first, to: "#cddcec")
        studio.show(.slots); studio.holds(true); studio.set(.radius, to: 12); studio.set(.radius, to: 18); studio.holds(false)
        studio.show(.text); studio.addText(); studio.write("지우의 스무 살", in: .text)
        studio.show(.sticker); studio.add(emoji: "🎂")
        studio.show(.picture); await studio.addLogo(Data("logo".utf8))
        #expect(studio.cfg.texts?.count == 1 && studio.stickers.count == 1 && studio.cfg.logo != nil)
        // The drawing code finds the logo.
        #expect(Engine.picture(studio.cfg.logo!.src) != nil && Engine.picture("ov_unknown1") == nil)
        #expect(studio.layers.count > 3)
        let made = studio.cfg
        #expect(app.press(.escape)); #expect(app.press(.character("z"), command: true)); #expect(studio.cfg.logo == nil)
        app.perform(.redo); #expect(studio.cfg == made)
        // ⌘S keeps the frame and the studio.
        studio.rename("스무 살")
        let before = app.frameStore.frames.count
        #expect(app.press(.character("s"), command: true))
        await w.wait { !studio.isChanged }
        #expect(app.frameStore.frames.count == before + 1 && app.cover != nil && studio.status == .saved)
        // 이 프레임으로 찍기
        await studio.shoot()
        await w.wait { app.cover == nil && app.section == .shoot }
        #expect(w.session.frame.texts?.first?.t == "지우의 스무 살" && w.shoot.place == .start)
        #expect(w.shoot.home.mine.contains { $0.name == "스무 살" })
        await w.takePhotos()
        w.shoot.pick.chooseRandom(); w.shoot.pick.goOn()
        let edit = try #require(app.editModel() as? EditModel)
        #expect(w.printed(edit.work).contains { $0.contains("지우의 스무 살") })

        // From 꾸미기 back into the studio: the frame goes on these photos without being saved, and undo knows it.
        let was = w.session.frame
        await app.frames.newFromCurrent()
        await w.wait { app.cover != nil }
        guard case .studio(let second)? = app.cover, let again = second as? StudioModel else { Issue.record("no studio"); return }
        #expect(again.canUseOnPhotos && again.hasOwnPhotos)
        again.addText(); again.write("둘째 줄", in: .text)
        await again.useOnPhotos()
        await w.wait { app.cover == nil }
        #expect(w.session.frame.texts?.count == 2 && app.frameStore.frames.count == before + 1 && w.shoot.place == .edit)
        #expect(edit.canUndo); edit.undo(); #expect(w.session.frame.texts == was.texts)
        edit.redo(); #expect(w.session.frame.texts?.count == 2)

        edit.finish()
        let finish = try #require(app.finishModel() as? FinishModel)
        #expect(await finish.save(.jpg))
        #expect(edit.work.finished()?.frame.texts?.count == 2)
    }

    /// 설정 and 꾸미기 have one stamp, and the drawn stickers are the engine's.
    @Test func partsAreShared() async throws {
        let w = WholeApp(), app = w.app
        await app.start(); w.shoot.home.choose(edition: "bday")
        await w.takePhotos(); w.shoot.pick.chooseFirst(); w.shoot.pick.goOn()
        let m = try #require(app.editModel() as? EditModel)
        #expect(app.stamp === m.stamp)
        app.stamp.isOn = true; #expect(m.work.extras.stamp != nil)
        #expect(m.stickerArt.count >= 14 && m.stickerArt[0].name == "생일 케이크")
        #expect(drawnStickers("basic").isEmpty && EDS.flatMap(drawnStickers).count == ART_KEYS.count)
        #expect(Engine.translate("축 졸 업") == L("축 졸 업"))
    }

    /// What the screens of 꾸미기 and 완성 ask for besides the long way above: pictures, tiles, names and small switches.
    @Test func screensOfEditingAndFinish() async throws {
        let w = WholeApp(), app = w.app, system = try #require(app.devices.system as? PreviewSystem)
        app.preferences.values.motion = true
        await app.start(); w.shoot.home.choose(edition: "bday")
        await w.takePhotos(); w.shoot.pick.chooseFirst(); w.shoot.pick.goOn()
        let m = try #require(app.editModel() as? EditModel), L = m.layout
        let picture = m.picture(scale: 0.5)
        #expect(picture.pixelWidth == (L.W * 0.5).rounded() && picture.pixelHeight == (L.H * 0.5).rounded())
        #expect(m.picture(scale: 0.5) === picture, "nothing changed, nothing is drawn again")
        #expect(m.photo(0) === w.session.photos[0].image)
        #expect(m.filters.count == FILTERS.count && m.filters.filter(\.isOn).map(\.id) == ["none"] && m.tile(filter: "mono").pixelWidth > 0)
        m.choose(border: "dash"); #expect(m.borders.filter(\.isOn).map(\.id) == ["dash"])
        #expect(m.tile(sticker: m.stickerArt[0].id).pixelWidth == 120)
        m.birthdayName = "지우"; m.titleColor = "#112233"; m.textColor = "#445566"
        #expect(m.birthdayName == "지우" && m.titleColor == "#112233" && m.textColor == "#445566")
        #expect([EditModel.Tool.allCases.map(\.name), EditModel.FramePart.allCases.map(\.name), EditModel.PhotoPart.allCases.map(\.name), EditModel.StickerPart.allCases.map(\.name), EditModel.Pattern.allCases.map(\.name)]
            == [["프레임", "사진", "글자", "스티커", "낙서"], ["프레임", "배경", "장식", "내 프레임"], ["필터", "보정", "배경"], ["그림", "이모지", "글자"], ["없음", "점", "줄", "체크"]])
        m.doodleColor = "#ff0000"; m.doodleWidth = 9; #expect(m.doodleColor == "#ff0000" && m.doodleWidth == 9)
        // The stamp
        let stamp = m.stamp
        stamp.isOn = true; stamp.city = "서울"; stamp.sky = .clear; stamp.place = .bottomLeft
        #expect(stamp.sky == .clear && stamp.place == .bottomLeft && m.work.extras.stamp?.place == .bottomLeft && !stamp.isSearching)
        #expect(stamp.preview(for: m.frame).pixelWidth == 240)
        stamp.openSettings(); #expect(system.settingsOpened == 1)

        m.finish()
        let f = try #require(app.finishModel() as? FinishModel)
        #expect(f.picture(scale: 0.25).pixelHeight == (L.H * 0.25).rounded())
        #expect(!f.canUndo || m.canUndo); #expect(await f.mayClose()); #expect(!f.hasSelection)
        f.openSaving(); #expect(f.sheet?.id == "save"); f.closeSheet(); #expect(f.sheet == nil)
        await f.open(.motion)
        #expect(f.motion.reason == nil && f.motion.isPlaying); f.motion.togglePlaying(); #expect(!f.motion.isPlaying)
        #expect(f.motion.picture(step: 0, scale: 0.2) != nil)
        // The real encoder; what it writes is compared with the website by engine-parity.
        await w.wait { !f.motion.gif.isMaking }
        await f.motion.saveGif()
        let photos = try #require(app.devices.photos as? PreviewPhotos)
        #expect(photos.added.count == 1)
        await f.open(.flipbook)
        #expect(f.flipbook.isPlaying); f.flipbook.togglePlaying(); #expect(!f.flipbook.isPlaying)
        f.closeSheet()
        f.closed(); m.closed()
    }
    /// 꾸미기 › 내 프레임으로 저장, and the free plan's mark
    @Test func savesTheFrameAndTakesTheMarkAway() async throws {
        let w = WholeApp(), app = w.app, run = Task { await w.app.run() }
        defer { run.cancel() }
        await app.start(); await w.wait { app.account.plans.isOpen(.nomark) && app.account.plans.framesBought != nil }
        await w.takePhotos(); w.shoot.pick.chooseFirst(); w.shoot.pick.goOn()
        let m = try #require(app.editModel() as? EditModel)
        await m.saveFrame(name: "우리 프레임")
        #expect(app.frameStore.frames.contains { $0.name == "우리 프레임" } && m.home.mine.contains { $0.name == "우리 프레임" })
        m.finish()
        let f = try #require(app.finishModel() as? FinishModel)
        await f.removeMark(); #expect(!f.hasMark && app.prompt == nil)
    }
    /// The parts of the studio that only show or choose something
    @Test func partsOfTheStudio() async throws {
        let w = WholeApp(), app = w.app, run = Task { await w.app.run() }
        defer { run.cancel() }
        await app.start(); await w.wait { app.account.plans.isOpen(.studio) }
        w.shoot.home.choose(edition: "bday")
        await app.frames.newBlank(); await w.wait { app.cover != nil }
        guard case .studio(let cover)? = app.cover, let s = cover as? StudioModel else { Issue.record("no studio"); return }
        #expect(StudioModel.Tool.allCases.allSatisfy { !$0.name.isEmpty && $0.parts.allSatisfy { !$0.name.isEmpty } })
        #expect(!s.tops.isEmpty && !s.bottoms.isEmpty)
        s.choose(corner: try #require(s.corners.last).id); #expect(s.cfg.corner == s.corners.last?.id)
        s.add(sticker: s.drawnStickers[1].id)
        #expect(s.stickers.map(\.a) == ["b_cupcake"] && s.layers.contains { $0.name == "스티커 컵케이크" && $0.lockLabel == "잠그기: 스티커 컵케이크" })
        s.showsBrand = true; #expect(s.showsBrand)
        for note in [s.logoNote, s.pictureNote, s.stickerNote, s.textNote] { #expect(!note.isEmpty) }
        let picture = s.picture; #expect(s.picture === picture); s.forgetPicture(); #expect(s.picture !== picture)
        let task = Task { await app.closeCover() }
        await w.wait { s.leaving != nil }; s.answer(.leave); await task.value
        #expect(app.cover == nil)
    }

    /// 손님 폰으로 찍기: the strip goes to the host's screen from 완성, and the host's new frame waits for the next round.
    @Test func aGuestSendsTheStripToTheHost() async throws {
        let w = WholeApp(), app = w.app, network = try #require(app.devices.network as? PreviewNetwork)
        var frame = cfgFromPreset("mc_ivory", "basic"); frame.titleText = "민지 ♥ 지우"
        await app.start()
        await app.open(TogetherLink.gallery(host: "sample-host", edition: "basic").url.absoluteString)
        await w.wait { !network.links.isEmpty }
        let host = try #require(network.links.last)
        if !host.isOpen { host.open() }
        await w.wait { app.guest.state == .connected }
        host.send(GalleryMessage.frame(GuestFrame(edition: "basic", frame: frame)).text)
        await w.wait { w.session.frame.titleText == "민지 ♥ 지우" }
        app.preferences.values.timer = 3
        await w.takePhotos()
        frame.titleText = "새 프레임"
        host.send(GalleryMessage.frame(GuestFrame(edition: "basic", frame: frame)).text)
        await w.wait { app.guest.frame?.titleText == "새 프레임" }
        #expect(w.session.frame.titleText == "민지 ♥ 지우")
        for i in 0..<4 { w.shoot.pick.toggle(w.shoot.pick.photos[i]) }
        app.perform(.next)
        let finish = try #require(app.finishModel() as? FinishModel)
        w.shoot.openFinish()
        #expect(finish.guest === app.guest && !finish.isKept)
        host.onEvent = { event in if case .text(let text) = event, case .end = GalleryMessage(text) { host.send(GalleryMessage.ok.text) } }
        await finish.sendToHost()
        #expect(app.guest.sending == .sent && finish.isKept)
        finish.startOver()
        #expect(w.shoot.place == .start && w.session.frame.titleText == "새 프레임" && app.guest.sending == .idle)
        app.guest.leave()
        #expect(finish.guest == nil)
    }
    /// 지금 프레임으로 고정: guests decorate everything but the frame.
    @Test func aFixedFrameHasNoFrameTool() async throws {
        let w = WholeApp(), app = w.app
        await app.start()
        let m = try #require(app.editModel() as? EditModel)
        #expect(m.tools == EditModel.Tool.allCases && !m.isFrameFixed)
        app.eventMode.setup = .init(); app.eventMode.setup?.pin = "1234"; app.eventMode.setup?.again = "1234"; app.eventMode.setup?.lock = true
        app.eventMode.turnOn()
        #expect(m.isFrameFixed && !m.tools.contains(.frame) && m.tools.count == EditModel.Tool.allCases.count - 1)
        m.opened()
        #expect(m.tool == .photo)
    }
}
