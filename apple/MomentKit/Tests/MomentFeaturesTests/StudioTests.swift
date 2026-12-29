import Foundation
import MomentEngine
@testable import MomentFeatures
@testable import MomentServices
import Testing

/// The studio on the frames of `MarketStage`, with a clock that only moves when a test says so.
@MainActor final class StudioStage {
    let t = MarketStage()
    var time = Date(timeIntervalSince1970: 1_000), own: [any CanvasImage] = [], closed = 0, shot: [SavedFrame] = [], uploaded: [SavedFrame] = []
    var stuck: [Sticker] = [], used: [(frame: SavedFrame, keepsBackground: Bool, pinned: Set<UUID>)] = [], uses = true
    func open(_ request: FramesModel.StudioRequest, images: (any ImageTools)? = nil) -> StudioModel {
        StudioModel(request, frames: t.frames, images: images ?? TestImages(), values: t.values, plan: t.plan, talk: t.talk, sharing: t.sharing, outbox: Outbox(files: t.files), art: EditDevices.preview.stickers,
                    places: { (self.t.frames.placesLeft, "₩4,900") }, photos: StudioPhotos(images: { self.own }, stickers: { self.stuck }, use: { frame, keeps, pinned in self.used.append((frame, keeps, pinned)); return self.uses }),
                    exits: StudioExits(close: { self.closed += 1 }, shoot: { self.shot.append($0) }, upload: { self.uploaded.append($0) }), now: { self.time }, pause: .milliseconds(5))
    }
    func new() -> StudioModel {
        open(.new(newFrame(.blank, edition: "bday", layout: "strip"), name: "새 프레임 1"))
    }
    var draft: FrameDraft? { t.store.draft }
    var said: String { t.lastSaid }
}

/// Waits until the model asks, then answers.
@MainActor private func reply(_ m: StudioModel, _ answer: StudioModel.LeaveQuestion.Answer, _ work: @escaping @MainActor () async -> Void) async {
    let task = Task { await work() }
    for _ in 0..<1000 where m.leaving == nil { await Task.yield() }
    #expect(m.leaving != nil)
    m.answer(answer)
    await task.value
}

@MainActor @Suite struct StudioModelTests {
    let s = StudioStage()
    var t: MarketStage { s.t }

    // MARK: steps back and the draft

    @Test func everyChangeIsAStepBack() {
        let m = s.new(), start = m.cfg
        #expect(!m.canUndo && !m.canRedo && m.statusText == "새 프레임")
        m.undo(); #expect(s.said == "되돌릴 것이 없어요")
        m.redo(); #expect(s.said == "다시 할 것이 없어요")
        m.choose(border: "dash"); m.choose(border: "line"); m.addText()
        #expect(m.canUndo && m.texts.count == 1)
        m.undo(); #expect(m.texts.isEmpty && m.selection == nil && m.cfg.border == "line")
        m.undo(); #expect(m.cfg.border == "dash")
        m.redo(); #expect(m.cfg.border == "line")
        m.choose(border: "none"); #expect(!m.canRedo)
        while m.canUndo { m.undo() }
        #expect(m.cfg == start)
        // The same choice again changes nothing.
        m.choose(border: m.cfg.border); #expect(!m.canUndo)
    }

    @Test func quickChangesOfOneKindAreOneStep() {
        let m = s.new()
        for v in [10.0, 20, 30] { m.set(.gap, to: v); s.time += 0.3 }
        m.undo(); #expect(m.cfg.slotGap == nil && !m.canUndo)
        // Another control right after it is a step of its own.
        m.set(.gap, to: 5); m.set(.radius, to: 5)
        m.undo(); #expect(m.cfg.slotGap == 5 && m.cfg.slotRadius == nil)
        // The same one after a while, too.
        s.time += 1; m.set(.gap, to: 6); s.time += 1; m.set(.gap, to: 7)
        m.undo(); #expect(m.cfg.slotGap == 6)
        // A slider that is held is one step, however slow.
        let before = m.cfg
        m.holds(true); for v in [11.0, 12, 13] { m.set(.gap, to: v); s.time += 5 }; m.holds(false)
        m.set(.gap, to: 14)
        m.undo(); #expect(m.cfg.slotGap == 13)
        m.undo(); #expect(m.cfg == before)
    }

    @Test func sixtyStepsAreKept() {
        let m = s.new()
        for i in 0..<70 { m.choose(border: i % 2 == 0 ? "dash" : "line") }
        var n = 0
        while m.canUndo { m.undo(); n += 1 }
        #expect(n == 60)
    }

    @Test func keepsADraftOfEveryChange() async throws {
        let m = s.new()
        #expect(s.draft == nil)
        m.rename(String(repeating: "가", count: 40)); #expect(m.name.count == 30)
        m.rename("파티"); m.write("안녕", in: .title)
        for _ in 0..<500 where s.draft == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(s.draft?.name == "파티" && s.draft?.cfg.titleText == "안녕" && s.draft?.id == nil && s.draft?.baseName == "새 프레임 1")
        // The app ended; the draft opens as it was and is still unsaved.
        let again = s.open(.resume(try #require(s.draft)))
        #expect(again.name == "파티" && again.cfg == m.cfg && again.suggestedName == "새 프레임 1" && again.isChanged && !again.canUndo)
    }

    @Test func aDraftOfADeletedFrameBecomesANewOne() {
        let frame = t.save("봄")
        var cfg = frame.cfg; cfg.border = "dash"
        let m = s.open(.resume(FrameDraft(id: frame.id, name: "봄", cfg: cfg, base: frame.cfg, baseName: "봄")))
        #expect(m.id == frame.id && m.status == .unsaved)
        let lost = s.open(.resume(FrameDraft(id: "gone", name: "봄", cfg: cfg, base: frame.cfg, baseName: "봄")))
        #expect(lost.id == nil && lost.status == .new(price: nil) && lost.isChanged)
    }

    // MARK: saving

    @Test func savesASavedFrameForFree() async {
        t.bought = 0
        let frame = t.save("봄"), m = s.open(.edit(frame))
        #expect(m.status == .saved && m.statusText == "저장됨" && m.canSaveAsNew)
        m.show(FrameShape.of("wide")); #expect(m.status == .saved)
        m.choose(border: "dash"); #expect(m.statusText == "저장 안 됨")
        await m.save()
        #expect(s.closed == 1 && t.store.frames.count == 1 && t.store.frame(frame.id)?.cfg.border == "dash" && t.store.frame(frame.id)?.cfg.layout == "wide")
        #expect(s.draft == nil && m.status == .saved && t.buys == 0 && s.said == "\"봄\" 프레임을 저장했어요")
    }

    @Test func theFrameInUseChangesAtOnce() async {
        let frame = t.save("봄")
        t.live = frame.cfg
        let m = s.open(.edit(frame))
        m.choose(border: "dash"); await m.save()
        #expect(t.live.border == "dash" && s.said.hasSuffix("다음 촬영에 바로 쓰여요"))
    }

    @Test func aNewFrameNeedsAPlace() async {
        t.bought = 0
        let m = s.new()
        #expect(m.status == .new(price: "₩4,900") && m.statusText == "새 프레임 · 저장할 때 ₩4,900")
        m.choose(border: "dash"); await m.save()
        #expect(t.buys == 1 && s.closed == 0 && t.store.frames.isEmpty && m.cfg.border == "dash" && s.draft?.cfg.border == "dash")
        #expect(s.said == "프레임을 구매하면 저장할 수 있어요. 만든 내용은 그대로 있어요.")
        t.boughtBySheet = 1; await m.save()
        #expect(s.closed == 1 && t.store.frames.map(\.name) == ["새 프레임 1"] && t.store.paidFrames.count == 1)
    }

    @Test func savesASecondOne() async {
        let frame = t.save("봄"), m = s.open(.edit(frame))
        m.choose(border: "dash"); await m.saveAsNew()
        #expect(t.store.frames.map(\.name) == ["봄 사본", "봄"] && t.store.frame(frame.id)?.cfg.border == "none" && s.closed == 1)
        let other = s.open(.edit(frame)); other.rename("여름"); await other.saveAsNew()
        #expect(t.store.frames.first?.name == "여름")
    }

    @Test func shootsAndUploadsTheSavedFrame() async {
        let frame = t.save("봄"), m = s.open(.edit(frame))
        await m.shoot(); #expect(s.shot == [frame] && t.talk.said.isEmpty)
        m.choose(border: "dash"); await m.upload()
        #expect(s.uploaded.first?.cfg.border == "dash" && s.uploaded.first?.id == frame.id && s.closed == 0)
        t.bought = 0
        let new = s.new(); await new.shoot()
        #expect(s.shot.count == 1 && t.buys == 1)
    }

    /// From 꾸미기: a frame for these photos only is free, as in the website's editor.
    @Test func goesOnThePhotosWithoutBeingSaved() async {
        t.bought = 0
        let m = s.new(); #expect(!m.canUseOnPhotos)
        await m.useOnPhotos(); #expect(s.used.isEmpty)
        s.own = [StubImage("a", 4, 3)]
        s.stuck = [Sticker(x: 0.5, y: 0.5, s: 70, e: "🎂"), Sticker(x: 0.2, y: 0.5, s: 70, e: "🎈")]
        m.addText(); m.pinPhotoStickers()
        #expect(m.stickers.map(\.e) == ["🎂", "🎈"] && m.photoStickers.isEmpty && s.said == "스티커 2개를 프레임에 고정했어요")
        m.undo(); #expect(m.photoStickers.count == 2)
        m.pinPhotoStickers(); m.delete("p_" + m.stickers[1].id); #expect(m.photoStickers.map(\.id) == [s.stuck[1].id])
        s.uses = false; await m.useOnPhotos(); #expect(s.closed == 0 && m.isChanged)
        s.uses = true; await m.useOnPhotos()
        #expect(s.closed == 1 && !m.isChanged && s.draft == nil && t.store.frames.isEmpty && t.buys == 0)
        #expect(s.used.last?.frame.cfg.texts?.count == 1 && s.used.last?.keepsBackground == true && s.used.last?.pinned == [s.stuck[0].id])
        #expect(!s.open(.edit(t.save("봄"))).canUseOnPhotos)
    }

    // MARK: PNG

    @Test func aNewFrameIsSavedBeforeItLeavesAsAFile() async {
        t.bought = 0; t.boughtBySheet = 1; t.talk.answer = false
        let m = s.new(); m.choose(border: "dash")
        await m.exportPNG(); #expect(t.sharing.kept.isEmpty && t.store.frames.isEmpty && t.talk.asked.last?.title == "먼저 프레임을 저장해 주세요")
        t.talk.answer = true
        await m.exportPNG()
        #expect(t.sharing.kept.count == 1 && t.store.frames.count == 1 && m.id == t.store.frames[0].id && s.closed == 0)
        // Saved once: saving again changes that frame and costs nothing.
        m.choose(border: "line"); await m.save()
        #expect(t.store.frames.count == 1 && t.buys == 1)
    }

    @Test func exportsThePreviewWithTheShownPhotos() async throws {
        let frame = t.save("봄 소풍"), m = s.open(.edit(frame))
        #expect(!m.hasOwnPhotos)
        s.own = (0..<4).map { StubImage("own\($0)", 1600, 1200) }
        #expect(m.hasOwnPhotos && m.photos == .sample)
        m.photos = .own; #expect(m.photos == .own)
        m.write("새 제목", in: .title)
        await m.exportPNG(preview: true)
        #expect(t.sharing.kept.last?.first?.name == "봄_소풍.momentcut-preview.png" && s.said == "미리보기 PNG를 저장했어요")
        guard case .frame(let json) = FramePNG.read(try #require(t.sharing.contents.last)) else { Issue.record("no frame in the PNG"); return }
        #expect(FrameFile(json: json)?.cfg.titleText == "새 제목")
        // Six places need six photos.
        m.show(count: 6); #expect(m.photos == .sample && m.shape.id == "grid6")
    }

    // MARK: leaving

    @Test func leavesWithoutAQuestionWhenNothingChanged() async {
        let m = s.new()
        #expect(await m.mayClose()); m.closed(); #expect(s.draft == nil)
        let frame = t.save("봄"), edit = s.open(.edit(frame))
        edit.choose(border: "dash"); edit.undo()
        #expect(await edit.mayClose()); edit.closed(); #expect(s.draft == nil)
    }

    @Test func asksBeforeUnsavedWorkIsLeft() async {
        let frame = t.save("봄"), m = s.open(.edit(frame))
        m.choose(border: "dash")
        var leaves = true
        await reply(m, .stay) { leaves = await m.mayClose() }
        #expect(!leaves && m.leaving == nil && t.store.frame(frame.id)?.cfg.border == "none")
        await reply(m, .leave) { leaves = await m.mayClose() }
        #expect(leaves)
        m.closed()
        #expect(s.draft?.cfg.border == "dash" && t.store.frame(frame.id)?.cfg.border == "none")
        await reply(m, .save) { leaves = await m.mayClose() }
        #expect(leaves && t.store.frame(frame.id)?.cfg.border == "dash")
        m.closed(); #expect(s.draft == nil)
    }

    @Test func staysWhenSavingFailed() async {
        t.bought = 0
        let m = s.new(); m.choose(border: "dash")
        var leaves = true
        await reply(m, .save) { leaves = await m.mayClose() }
        #expect(!leaves && m.cfg.border == "dash")
    }

    @Test func keysDoNothingBehindTheQuestion() async {
        let m = s.new(); m.addText()
        let first = Task { await m.mayClose() }
        while m.leaving == nil { await Task.yield() }
        #expect(!m.canUndo && !m.hasSelection)
        m.perform(.undo); m.perform(.delete); #expect(m.texts.count == 1)
        #expect(await !m.mayClose())
        m.answer(.stay)
        #expect(await !first.value)
        #expect(m.canUndo && m.hasSelection)
    }

    // MARK: another frame

    @Test func opensAnotherFrame() async {
        let one = t.save("하나"), two = t.save("둘")
        let m = s.open(.edit(one)); m.show(FrameShape.of("square"))
        #expect(m.saved.map(\.name) == ["둘", "하나"] && m.savedText == "2/20")
        await m.open(two)
        #expect(m.id == two.id && m.shape.id == "square" && !m.canUndo)
        m.choose(border: "dash")
        await reply(m, .stay) { await m.open(one) }
        #expect(m.id == two.id && m.cfg.border == "dash")
        await reply(m, .leave) { await m.open(one) }
        #expect(m.id == one.id && s.draft == nil && t.store.frame(two.id)?.cfg.border == "none")
    }

    @Test func startsFromATemplate() async throws {
        let m = s.open(.edit(t.save("하나") { $0.edition = "bday" }))
        let theme = try #require(m.themes.first { $0.edition == "bday" })
        await m.startNew(from: theme)
        #expect(m.id == nil && m.cfg.preset == theme.id && m.suggestedName == "\(theme.name) 2" && !m.isChanged)
        m.choose(border: "dash")
        await reply(m, .leave) { await m.startNew() }
        #expect(m.cfg.bg == "studio" && m.cfg.edition == "bday" && m.suggestedName == "새 프레임 2")
    }

    @Test func importsWhileAFrameIsOpen() async throws {
        let frame = t.save("하나")
        await t.frames.edit(frame)
        let m = s.open(try #require(t.frames.studio))
        m.choose(border: "dash")
        // A file that cannot be read does not touch the open frame.
        await m.importFile(name: "a.txt", data: Data("x".utf8))
        #expect(m.leaving == nil && m.cfg.border == "dash" && s.said == "Moment Cut 프레임 PNG가 아니에요")
        // The file of the frame that is open already: it opens again as it was saved.
        let json = try FrameFile(id: frame.id, name: "하나", cfg: frame.cfg).json()
        await reply(m, .leave) { await m.importFile(name: "하나.json", data: Data(json.utf8)) }
        #expect(m.id == frame.id && m.cfg.border == "none" && !m.isChanged)
        let other = try FrameFile(name: "둘", cfg: frame.cfg).json()
        await m.importFile(name: "둘.json", data: Data(other.utf8))
        guard case .edit(let new)? = t.frames.studio else { Issue.record("not opened"); return }
        #expect(new.name == "둘" && t.store.frames.count == 2)
    }

    // MARK: keyboard and tools

    @Test func followsTheKeys() throws {
        let m = s.new(); m.addText()
        let x = try #require(m.selectedText).x
        m.perform(.move(.right, far: false)); #expect(abs(m.selectedText!.x - x - 0.01) < 1e-9)
        m.perform(.move(.up, far: true)); #expect(abs(m.selectedText!.y - 0.4) < 1e-9)
        s.time += 1
        for _ in 0..<40 { m.perform(.move(.left, far: true)) }; #expect(m.selectedText?.x == 0)
        m.perform(.undo); #expect(abs(m.selectedText!.x - x - 0.01) < 1e-9)
        m.perform(.redo); #expect(m.selectedText?.x == 0)
        m.perform(.cancel); #expect(m.selection == nil && !m.hasSelection && m.texts.count == 1)
        m.select("t_" + m.texts[0].id); m.perform(.delete); #expect(m.texts.isEmpty)
        m.perform(.undo); #expect(m.texts.count == 1)
    }
    @Test func zoomsAndMovesLayersWithTheKeys() throws {
        let m = s.new(); m.addText(); m.addText()
        m.perform(.zoomIn); #expect(m.zoom > 1)
        m.perform(.zoomOut); m.perform(.zoomOut); #expect(m.zoom < 1)
        m.perform(.zoomToFit); #expect(m.zoom == 1)
        let front = try #require(m.layers.first?.id)
        m.select(front); m.perform(.layerDown); #expect(m.layers[1].id == front)
        m.perform(.layerUp); #expect(m.layers[0].id == front)
        m.perform(.layerUp); #expect(m.layers[0].id == front)
        m.select(nil); m.perform(.layerDown); #expect(m.layers[0].id == front)
    }

    @Test func remembersTheTool() {
        let m = s.new(); #expect(m.tool == .background && m.part == .colour)
        m.show(.sticker); m.part = .corner; m.part = .logo; #expect(m.part == .corner)
        #expect(s.new().tool == .sticker)
    }
}

@MainActor @Suite struct StudioToolTests {
    let s = StudioStage()
    var t: MarketStage { s.t }

    @Test func themesKeepWhatThePersonMade() throws {
        let m = s.new()
        m.write("우리", in: .title); m.addText(); m.add(emoji: "🎂"); m.set(.gap, to: 9)
        let theme = try #require(m.themes.first { $0.edition == "bday" })
        m.choose(theme)
        #expect(m.isChosen(theme) && m.cfg.titleText == "우리" && m.texts.count == 1 && m.stickers.count == 1 && m.cfg.slotGap == 9 && m.shape.id == "strip")
        m.choose(FrameEdition.xmas)
        #expect(m.edition == .xmas && m.cfg.titleText != "우리" && m.texts.count == 1 && m.drawnStickers.isEmpty)
        m.undo(); #expect(m.edition == .bday && m.cfg.titleText == "우리")
        m.clearDecoration(); #expect(m.cfg.titleText.isEmpty && m.cfg.top.isEmpty && !m.showsDate && s.said == "기본 장식과 글자를 껐어요")
    }

    @Test func backgroundsAndColours() throws {
        let m = s.new()
        #expect(m.pattern == "solid" && m.sliders == [] && m.colours == [.first, .title, .line, .border])
        #expect(!m.backgrounds.contains { $0.id == "studio" || $0.id == "image" || $0.id.hasPrefix("off_") } && m.backgrounds.contains { $0.id == "custom" })
        m.choose(pattern: "stripes"); #expect(m.sliders == [.angle, .pattern] && m.colours.contains(.second))
        m.choose(pattern: "dots"); #expect(m.sliders == [.pattern])
        m.choose(pattern: "grad"); #expect(m.sliders == [.angle])
        m.set(.first, to: "#1A1A1A"); #expect(m.value(.first) == "#1a1a1a")
        m.set(.first, to: "red"); #expect(m.value(.first) == "#1a1a1a")
        m.choose(try #require(m.backgrounds.first { $0.id == "custom" }))
        #expect(m.pattern == nil && m.colours == [.plain, .title, .line, .border])
        m.set(.plain, to: "#ffffff"); #expect(m.cfg.bg == "custom" && m.cfg.bgColor == "#ffffff" && m.cfg.titleColor == "#b3263a")
    }

    @Test func slidersStayInTheirRange() {
        let m = s.new(); m.show(.slots)
        #expect(m.sliders == [.gap, .radius, .margin, .shadow, .slotLine] && m.value(.gap) == baseGap("strip"))
        m.choose(border: "round"); #expect(m.value(.radius) == 11)
        for (slider, low, high) in [(StudioModel.Slider.radius, 0.0, 60.0), (.gap, 0, 60), (.margin, -50, 60), (.shadow, 0, 100)] {
            m.set(slider, to: -999); #expect(m.value(slider) == low)
            m.set(slider, to: 999); #expect(m.value(slider) == high)
        }
        #expect(m.cfg.slotShadow == 1 && m.valueText(.shadow) == "100%")
        m.set(.shadow, to: 33); #expect(m.value(.shadow) == 35)
        m.set(.slotLine, to: 3); m.set(.slotLine, to: "#000000"); #expect(m.cfg.slotBorder == .init(w: 3, c: "#000000") && m.colours == [.border, .slotLine])
        m.set(.slotLine, to: 0); #expect(m.cfg.slotBorder == nil)
        m.resetSlots(); #expect(m.cfg.slotGap == nil && m.cfg.slotRadius == nil && m.cfg.slotMargin == nil && m.cfg.slotShadow == nil)
    }

    @Test func textsOfTheFrame() {
        let m = s.new()
        for (field, limit) in [(StudioModel.Field.title, 22), (.line, 28), (.brand, 30)] {
            m.write(String(repeating: "가", count: 50), in: field); #expect(m.text(field).count == limit)
        }
        m.choose(dateFormat: "ko"); #expect(m.showsDate && m.cfg.dateFmt == "ko")
        m.showsDate = false; m.showsBrand = true; #expect(!m.cfg.dateOn && m.cfg.brandOn)
        m.choose(titleFont: "brush"); #expect(m.cfg.titleFont == "brush" && !m.hidesTitle)
        m.choose(bottom: "mcbrand"); #expect(m.hidesTitle)
        #expect(m.dateFormats.contains { $0.id == "bday" } && !m.dateFormats.contains { $0.id == "seollal" })
    }

    @Test func ownTexts() throws {
        let m = s.new()
        #expect(m.textNote == "원하는 곳에 글자를 넣어요. 최대 5개까지예요.")
        m.addText()
        let text = try #require(m.selectedText)
        #expect(text.t == "여기에 글자" && text.size == 26 && text.y == 0.45 && m.wantsKeyboard && m.tool == .text && m.part == .more)
        m.write(String(repeating: "a", count: 60), in: .text); #expect(m.selectedText?.t.count == 40)
        #expect(m.sliders == [.textSize, .outline, .textTilt] && m.colours == [.text, .outline])
        m.set(.outline, to: "#ff0000"); #expect(m.selectedText?.ow == 2 && m.selectedText?.o == "#ff0000")
        m.set(.outline, to: 5); m.set(.outline, to: "#00ff00"); #expect(m.selectedText?.ow == 5)
        m.set(.textTilt, to: 200); m.set(.textSize, to: 1); m.choose(font: "gaegu")
        #expect(m.selectedText?.r == 90 && m.selectedText?.size == 8 && m.selectedText?.font == "gaegu" && m.valueText(.textTilt) == "90°")
        m.duplicate("t_" + text.id)
        #expect(m.texts.count == 2 && m.selectedText?.id != text.id && abs(m.selectedText!.x - 0.54) < 1e-9)
        for _ in 0..<3 { m.addText() }
        #expect(!m.canAddText); m.addText(); #expect(m.texts.count == 5 && s.said == "글자는 5개까지 넣을 수 있어요")
        m.duplicate("t_" + text.id); #expect(m.texts.count == 5)
    }

    @Test func stickers() async throws {
        let m = s.new()
        #expect(m.drawnStickers.map(\.id).starts(with: ["b_cake", "b_cupcake", "b_balloons"]) && m.drawnStickers.count == 14 && m.emojiStickers.count == 32)
        m.add(emoji: "🎂")
        let pin = try #require(m.selectedSticker)
        #expect(pin.e == "🎂" && pin.s == 70 && (0.35...0.65).contains(pin.x) && (0.3...0.7).contains(pin.y) && m.tool == .sticker && m.part == .stickers)
        m.set(.stickerSize, to: 500); m.set(.stickerTilt, to: 45)
        #expect(m.selectedSticker?.s == 320 && abs(m.selectedSticker!.r - .pi / 4) < 1e-9 && m.value(.stickerTilt) == 45)
        while m.stickers.count < 30 { m.add(emoji: "🎈") }
        m.add(emoji: "🎈"); #expect(m.stickers.count == 30 && s.said == "프레임 스티커는 30개까지 붙일 수 있어요")
        t.talk.answer = false; await m.clearStickers(); #expect(m.stickers.count == 30)
        t.talk.answer = true; await m.clearStickers(); #expect(m.stickers.isEmpty && m.selection == nil)
        m.undo(); #expect(m.stickers.count == 30)
        m.toggle(top: "a"); m.toggle(top: "b"); m.toggle(top: "a"); #expect(m.cfg.top == ["b"])
    }

    @Test func logo() async {
        let m = s.new()
        await m.addLogo(Data(count: 20 * 1024 * 1024 + 1)); #expect(s.said == "파일이 너무 커요 (20MB까지)")
        t.plan.open = []; await m.addLogo(MarketStage.png); #expect(m.cfg.logo == nil && t.plan.required == [.studio])
        t.plan.open = [.studio]; await m.addLogo(Data("no".utf8)); #expect(m.cfg.logo == nil && s.said == "이미지를 읽지 못했어요")
        await m.addLogo(MarketStage.png)
        #expect(m.cfg.logo?.src == MarketStage.pictureURL && m.cfg.logo?.pos == "br" && m.value(.logoSize) == 70 && m.part == .logo && m.sliders == [.logoSize, .logoOpacity] && s.said == "로고를 넣었어요")
        m.showsBrand = true; m.choose(logoPlace: "bc")
        #expect(m.cfg.logo?.pos == "bc" && !m.cfg.brandOn && s.said == "로고가 맨 아래 작은 글씨 자리에 들어가서 작은 글씨는 껐어요")
        m.set(.logoOpacity, to: 20); await m.addLogo(MarketStage.png); #expect(m.cfg.logo?.pos == "bc" && m.cfg.logo?.opacity == 0.2)
        #expect(m.hiddenPicturesNote == nil); t.plan.open = []; #expect(m.hiddenPicturesNote != nil)
        m.removeLogo(); #expect(m.cfg.logo == nil && m.selection == nil && m.hiddenPicturesNote == nil)
    }

    @Test func framePicture() async throws {
        let m = s.new()
        await m.addPicture(Data(count: 30 * 1024 * 1024 + 1)); #expect(s.said == "파일이 너무 커요 (30MB까지)")
        // The test picture is square, the frame is not.
        t.talk.answer = false; await m.addPicture(MarketStage.png); #expect(!m.hasPicture && t.talk.asked.last?.message == "그림 비율이 세로 프레임(1200×3600)과 달라서 늘어나 보일 수 있어요.")
        t.talk.answer = true; await m.addPicture(MarketStage.png)
        let first = try #require(m.cfg.overlay?.pictures["strip"])
        // Written down at once, so that nothing deletes the picture.
        #expect(s.draft?.pictures == [first] && t.store.picture(first) != nil && s.said == "세로 프레임 그림을 넣었어요")
        m.show(FrameShape.of("wide")); #expect(!m.hasPicture && m.pictureShapes.filter(\.has).map(\.shape.id) == ["strip"])
        await m.addPicture(MarketStage.png, asBackground: true); #expect(m.pictureIsUnder && s.said == "그림을 배경으로 깔았어요")
        m.pictureIsUnder = false; m.show(FrameShape.of("strip"))
        m.removePicture(); #expect(!m.hasPicture && m.cfg.overlay?.pictures.count == 1 && t.store.picture(first) != nil)
        m.undo(); #expect(m.hasPicture)
        m.removePicture(); await m.save()
        #expect(t.store.picture(first) == nil && t.store.frames[0].cfg.pictureIDs.allSatisfy { t.store.picture($0) != nil })
    }

    @Test func aPictureTooLargeGetsSmaller() async throws {
        struct Big: ImageTools {
            let base = TestImages(), limit: Double
            func decode(_ data: Data) -> (any CanvasImage)? { StubImage("big", 1200, 3600) }
            func jpeg(_ image: any CanvasImage, quality: Double) -> Data? { nil }
            func png(_ image: any CanvasImage) -> Data? { MarketStage.png + Data(count: image.pixelWidth > limit ? 7_000_000 : Int(image.pixelWidth)) }
            func fitted(_ image: any CanvasImage, side: Int) -> any CanvasImage { image }
            func pixels(_ image: any CanvasImage) -> PixelData { PixelData(width: 2, height: 2) }
            func image(_ pixels: PixelData) -> any CanvasImage { base.image(pixels) }
        }
        let m = s.open(.new(FrameConfig(), name: "a"), images: Big(limit: 700))
        await m.addPicture(MarketStage.png)
        #expect(t.store.picture(try #require(m.cfg.overlay?.pictures["strip"]))?.bytes.count == MarketStage.png.count + 675)
        let never = s.open(.new(FrameConfig(), name: "b"), images: Big(limit: 1))
        await never.addPicture(MarketStage.png); #expect(!never.hasPicture && s.said == "그림을 처리하지 못했어요. 더 작은 파일로 해 주세요.")
    }

    @Test func opensAPictureAsAFrame() async {
        let m = s.open(.picture(newFrame(.blank, edition: "basic", layout: "square"), name: "새 프레임 1", picture: MarketStage.png, notice: "알림"))
        #expect(!m.hasPicture)
        await m.start()
        #expect(m.hasPicture && m.tool == .picture && s.said == "알림" && m.isChanged)
        await m.start(); #expect(t.talk.said.count == 2)
    }

    @Test func template() async {
        let m = s.new(); await m.saveTemplate()
        #expect(t.sharing.kept.last?.first?.name == "momentcut-template-strip-1200x3600.png" && s.said == "세로 템플릿을 받았어요")
        t.sharing.keeps = false; let n = t.talk.said.count; await m.saveTemplate(); #expect(t.talk.said.count == n)
    }
}

@MainActor @Suite struct StudioPreviewTests {
    let s = StudioStage()

    @Test func zooms() {
        let m = s.new()
        m.hasRoom(width: 400, height: 600, pixelsPerPoint: 2)
        #expect(m.size == (200, 600) && m.zoomText == "맞춤 33%" && m.offset == (0, 0))
        m.zoomIn(); #expect(m.zoom == 1.25 && m.zoomText == "42%")
        m.zoomOut(); #expect(m.zoom == 1)
        m.zoomToReal(); #expect(m.zoom == 3 && m.zoomText == "100%")
        m.zoomIn(); m.zoomIn(); #expect(m.zoom == 4 && !m.canZoomIn)
        m.zoomToFit(); for _ in 0..<9 { m.zoomOut() }; #expect(m.zoom == 0.5 && !m.canZoomOut)
        m.pinch(2.06); #expect(m.zoom == 1); m.pinch(3); #expect(m.zoom == 1.5); m.pinchEnded(); m.pinch(2); #expect(m.zoom == 3); m.pinchEnded()
        m.wheel(1000); #expect(m.zoom == 2.01)
        #expect(m.zoomLabel == "확대 67%, 누르면 화면에 맞춰요")
        #expect(!m.canUndo)
    }

    @Test func pansOnlyWhatIsLarger() {
        let m = s.new()
        m.hasRoom(width: 400, height: 600, pixelsPerPoint: 2)
        m.pan(x: 50, y: 50); #expect(m.offset == (0, 0))
        m.zoomIn(); m.pan(x: 50, y: 30); #expect(m.offset.x == 0 && abs(m.offset.y - 30) < 1e-9)
        m.pan(x: 0, y: 999); #expect(abs(m.offset.y - 75) < 1e-9)
        m.zoomToFit(); #expect(m.offset == (0, 0))
    }

    @Test func dragsInOneStep() throws {
        let m = s.new(); m.addText(); m.select(nil)
        m.show(.background)
        #expect(m.press(x: 0.51, y: 0.45) && m.tool == .text && m.selectedText != nil)
        m.release(); let before = m.cfg
        m.press(x: 0.51, y: 0.45)
        for i in 1...5 { m.drag(x: 0.51 + Double(i) * 0.05, y: 0.45); s.time += 2 }
        #expect(abs(m.selectedText!.x - 0.75) < 1e-9)
        m.drag(x: 5, y: -5); #expect(m.selectedText?.x == 1 && m.selectedText?.y == 0)
        m.release(); m.undo(); #expect(m.cfg == before)
        // Two fingers: the drag ends where it is.
        m.press(x: 0.51, y: 0.45); m.drag(x: 0.61, y: 0.45); m.pinch(1.5); m.drag(x: 0.9, y: 0.45); m.pinchEnded(); m.release()
        #expect(abs(m.selectedText!.x - 0.6) < 1e-9)
        #expect(!m.press(x: 0.05, y: 0.99) && m.selection == nil)
    }

    @Test func lockedLayersStay() {
        let m = s.new(); m.addText()
        let key = m.selection!, cfg = m.cfg
        m.lock(key); #expect(m.layers[0].row.locked)
        m.perform(.move(.left, far: true)); #expect(m.selectedText?.x == cfg.texts![0].x)
        m.perform(.delete); #expect(m.texts.count == 1 && s.said == "잠긴 레이어예요. 잠금을 풀고 지워 주세요")
        m.duplicate(key); #expect(m.texts.count == 1)
        #expect(!m.press(x: 0.5, y: 0.45))
    }

    @Test func drawsOnceAndMarksTheChoice() throws {
        let m = s.new()
        m.hasRoom(width: 400, height: 600, pixelsPerPoint: 2)
        let one = m.picture
        #expect(one === m.picture && one.pixelWidth == 400 && one.pixelHeight == 1200 && m.selectionBox == nil)
        #expect(m.tile(m.backgrounds[0]) === m.tile(m.backgrounds[0]) && m.tile(m.themes[0]).pixelWidth == 72 && m.templateTile(nil).pixelHeight == 180 && m.tile(sticker: "b_cake").pixelWidth == 120)
        m.add(emoji: "🎂"); #expect(m.picture !== one)
        let box = try #require(m.selectionBox)
        #expect(abs(box.width - 70 * 1.24 / 600) < 1e-9 && abs(box.height - 70 * 1.24 / 1800) < 1e-9 && box.x == m.selectedSticker?.x)
        m.show(FrameShape.of("wide")); #expect(abs(m.selectionBox!.width - 70 * 1.1 * 1.24 / 1820) < 1e-9)
        m.addText(); #expect(m.selectionBox!.height > 0 && m.pictureLabel == "프레임 미리보기 (가로). 글자 1개, 스티커 1개")
    }

    @Test func layers() throws {
        let m = s.new()
        m.write("우리", in: .title); m.addText(); m.add(emoji: "🎂"); m.add(emoji: "🎈")
        #expect(m.layers.map(\.name) == ["스티커 🎈", "스티커 🎂", "여기에 글자", "작은 글씨", "날짜", "제목", "사진 칸", "배경"] && m.layers[0].isSelected)
        let cake = m.layers[1].id
        m.moveUp(cake); #expect(m.layers[0].id == cake); m.moveUp(cake); m.moveDown(cake); #expect(m.layers[1].id == cake)
        m.moveLayer(from: 1, to: 3); #expect(m.layers[2].id == cake)
        m.moveLayer(from: 2, to: 0); #expect(m.layers[0].id == cake)
        m.moveLayer(from: 0, to: 8); #expect(m.layers[2].id == cake)
        let order = m.layers; m.moveLayer(from: 5, to: 0); #expect(m.layers == order)
        m.rename(cake, to: "케이크"); #expect(m.layers[2].name == "케이크" && m.layers[2].hideLabel == "숨기기: 케이크")
        m.duplicate(cake); #expect(m.layers[2].name == "케이크 사본" && m.layers[2].isSelected && m.layers[3].id == cake)
        m.rename(cake, to: ""); #expect(m.layers[3].name == "스티커 🎂")
        m.rename("bg", to: "x"); #expect(m.layers.last?.name == "배경" && m.layers.last?.canRename == false)
        m.hide("title"); #expect(m.cfg.titleText.isEmpty && m.layers.first { $0.id == "title" }?.row.hidden == true)
        m.hide("title"); #expect(m.cfg.titleText == "우리")
        m.hide("bg"); m.delete("photos"); #expect(m.layers.last?.row.hidden == false && m.layers.count == 9)
        m.select("title"); #expect(m.tool == .text && m.part == .title)
        m.selectNeighbour(1); #expect(m.selection == "photos" && m.tool == .slots)
        m.selectNeighbour(1); m.selectNeighbour(1); #expect(m.selection == "bg")
        m.showsBrand = true; m.delete("brand"); #expect(!m.cfg.brandOn)
        m.delete("title"); m.undo(); #expect(m.cfg.titleText == "우리")
    }

    @Test func theFramePictureJumpsOverThePhotos() async {
        let m = s.new(); await m.addPicture(MarketStage.png); m.addText()
        #expect(!m.pictureIsUnder)
        let rows = m.layers, i = rows.firstIndex { $0.id == "overlay" }!
        m.moveLayer(from: i, to: rows.count); #expect(m.pictureIsUnder)
        m.moveLayer(from: m.layers.firstIndex { $0.id == "overlay" }!, to: 0); #expect(!m.pictureIsUnder)
        m.moveDown("overlay"); #expect(m.pictureIsUnder && m.layers.map(\.id).suffix(3) == ["photos", "overlay", "bg"])
        m.lock("overlay"); m.delete("overlay"); #expect(m.hasPicture)
    }

    /// The whole way through the app: the grid asks for the studio, the studio asks before it closes.
    @Test func worksInTheApp() async throws {
        let app = AppModel(devices: .preview(), makers: Makers(shooting: { _ in PreviewShooting() }, edit: { _ in PreviewWork() }, finish: { _ in PreviewWork() }, studio: StudioModel.maker(art: EditDevices.preview.stickers)))
        app.select(.frame)
        await app.frames.newBlank()
        for _ in 0..<1000 where app.cover == nil { await Task.yield() }
        guard case .studio(let work)? = app.cover, let m = work as? StudioModel else { Issue.record("no studio"); return }
        m.addText(); #expect(app.press(.left) && app.press(.character("z"), command: true))
        m.choose(border: "dash")
        await reply(m, .leave) { await app.closeCover() }
        #expect(app.cover == nil && app.frames.draftText != nil)
        app.frames.resumeDraft()
        for _ in 0..<1000 where app.cover == nil { await Task.yield() }
        guard case .studio(let again)? = app.cover, let n = again as? StudioModel else { Issue.record("no studio"); return }
        #expect(n.cfg.border == "dash")
        n.closed()
    }
}
