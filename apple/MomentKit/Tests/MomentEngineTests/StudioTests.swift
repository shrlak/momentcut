import Foundation
import Testing
@testable import MomentEngine

private let dot = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="

/// Checking of frames that come from outside. The full comparison with the website is apple/tools/engine-parity/studio.mjs.
@Suite struct SanitizeTests {
    @Test func onlyObjectsAreFrames() {
        for bad in ["", "null", "5", "\"x\"", "[]", "{", "{\"a\":1}x"] { #expect(FrameConfig.sanitized(bad) == nil) }
        #expect(FrameConfig.sanitized("{}") == cfgFromPreset("snownight", "xmas"))
        #expect(FrameConfig.sanitized([String: Any]()) == cfgFromPreset("snownight", "xmas"))
    }

    @Test func unknownChoicesFallBackAndLongTextsAreCut() throws {
        let c = try #require(FrameConfig.sanitized("""
        {"edition":"basic","layout":"round","bg":"image","top":["nothing",5],"corner":"none","titleColor":"red","dateOn":1,
         "titleText":"123456789012345678901😀","v":99,"script":"<b>"}
        """))
        #expect(c.edition == "basic")
        #expect(c.layout == "strip")
        #expect(c.bg == "custom")
        #expect(c.top.isEmpty)
        #expect(c.titleColor == "#1f1c2b")
        #expect(c.dateOn)
        #expect(c.titleText == "123456789012345678901")
        #expect(c.v == 3)
    }

    @Test func foundationValuesKeepTheirTypes() throws {
        let raw: [String: Any] = ["dateOn": false, "slotGap": 12, "slotShadow": true, "slotRadius": 7.5]
        let c = try #require(FrameConfig.sanitized(raw))
        #expect(!c.dateOn)
        #expect(c.slotGap == 12)
        #expect(c.slotShadow == nil)
        #expect(c.slotRadius == 7.5)
        let parsed = try JSONSerialization.jsonObject(with: Data("{\"dateOn\":false,\"slotGap\":1,\"slotShadow\":true}".utf8))
        let d = try #require(FrameConfig.sanitized(parsed))
        #expect(!d.dateOn && d.slotGap == 1 && d.slotShadow == nil)
    }

    @Test func oneBrokenPartDoesNotTakeTheOthers() throws {
        let c = try #require(FrameConfig.sanitized("""
        {"texts":[5,{"id":"a","t":"하나"},{"id":"a","t":"둘"}],"frameStickers":[{"a":"santa"},{"e":"<x>"},{"e":"🎂"}],
         "overlay":{"strip":"ov_abcdef","wide":"../x"},"logo":{"src":"https://example.com/a.png"}}
        """))
        #expect(c.texts?.map(\.t) == ["하나", "둘"])
        #expect(c.texts?[1].id != "a")
        #expect(c.frameStickers?.map(\.id) == ["p0", "p2"])
        #expect(c.overlay?.pictures == ["strip": "ov_abcdef"])
        #expect(c.logo == nil)
    }

    @Test func pictureAddresses() {
        #expect(isPictureURL(dot))
        #expect(isPictureURL("data:image/webp;base64,A/+9"))
        for bad in ["data:image/png;base64,", "data:image/png;base64,=", "data:image/gif;base64,AAAA", "data:image/png;base64,A=A", "data:image/png;base64,AA=="+"="] {
            #expect(!isPictureURL(bad))
        }
    }

    @Test func aHalfEmojiFromTheWebsiteDoesNotBreakTheFile() {
        #expect(FrameJSON(text: #"{"n":"제목 \ud83d"}"#)?["n"]?.string == "제목 ")
        #expect(FrameJSON(text: #"["\ud83d\ude00\n\/"]"#)?.array?.first?.string == "😀\n/")
        #expect(FrameJSON(text: String(repeating: "[", count: 100_000)) == nil)
    }

    @Test func jsonComesBackTheSame() throws {
        var c = cfgFromPreset("b_pink", "bday")
        c.addText("글 \"자\"")
        c.setLogo(src: dot)
        c.overlay = .init()
        c.overlay?.pictures["wide"] = "ov_abcdef"
        c.layerLock("logo", true)
        #expect(try #require(FrameConfig.sanitized(c.json.text)) == c)
        #expect(try JSONDecoder().decode(FrameConfig.self, from: Data(c.json.text.utf8)) == c)
        #expect(c.sanitized() == c)
    }
}

@Suite struct LayerTests {
    private func frame() -> FrameConfig {
        var c = cfgFromPreset("b_pink", "bday")
        c.addText("아래")
        c.addText("위")
        c.addPin(e: "🎂")
        c.setLogo(src: dot)
        return c
    }

    @Test func orderAndMoving() {
        var c = frame()
        let start = layerOrder(c)
        #expect(start.first == "logo" && start.count == 4)
        let moved = c.layerMoveTo("logo", 9)
        #expect(moved)
        #expect(layerOrder(c).last == "logo")
        let movedAgain = c.layerMove("logo", 1)
        #expect(!movedAgain)
        let deleted = c.layerDelete("logo")
        #expect(deleted)
        #expect(layerOrder(c) == Array(start.dropFirst()))
    }

    @Test func hidingKeepsACopy() {
        var c = frame()
        let title = c.titleText, before = c.top
        c.layerHide("title")
        c.layerHide("deco")
        #expect(c.titleText.isEmpty && c.top.isEmpty && c.layers?.stash?.title == title)
        #expect(layerList(c).first { $0.key == "title" }?.hidden == true)
        c.layerHide("title")
        c.layerHide("deco")
        #expect(c.titleText == title && c.top == before && c.layers == nil)
    }

    @Test func lockedLayersStay() {
        var c = frame()
        let key = layerOrder(c)[1]
        c.layerLock(key)
        let deleted = c.layerDelete(key), copied = c.layerDup(key)
        #expect(!deleted && copied == nil)
        c.layerLock(key)
        #expect(c.layers == nil)
        c.layerRename(key, "내 글자")
        let copy = c.layerDup(key)
        #expect(layerOrder(c)[2] == copy)
        #expect(layerList(c).first { $0.key == copy }?.name == "내 글자 사본")
    }
}

@Suite struct StudioEditTests {
    @Test func newFrames() {
        let c = newFrame(.blank, edition: "ny", layout: "grid6")
        #expect(c.edition == "ny" && c.bg == "studio" && c.bgFx?.mode == "solid" && c.layout == "grid6" && !c.dateOn)
        #expect(startName(.blank, c, count: 2) == "새 프레임 3")
        #expect(newFrame(.preset("b_night"), edition: "xmas", layout: "strip").edition == "bday")
        #expect(newFrame(.preset("nothing"), edition: "xmas", layout: "x").bg == "studio")
        #expect(resolvedName("  ", startName: "새 프레임 3") == "새 프레임 3")
        #expect(copyName("이름") == "이름 사본")
        #expect(designName("", c, fallback: "공유 프레임") == "공유 프레임")
    }

    @Test func themeAndEditionKeepTheStudioParts() {
        var c = newFrame(.preset("b_pink"), edition: "bday", layout: "wide")
        c.addText("내 글자")
        c.titleText = "우리 생일"
        c.applyTheme("b_night", edition: "bday")
        #expect(c.preset == "b_night" && c.titleText == "우리 생일" && c.texts?.count == 1 && c.layout == "wide")
        c.changeEdition("grad")
        #expect(c.edition == "grad" && c.texts?.count == 1 && c.layout == "wide" && c.titleText == "Congratulations")
    }

    @Test func ownBackgroundSetsReadableTextColours() {
        var c = cfgFromPreset("mc_ivory", "basic")
        c.setFx { $0.mode = "solid"; $0.c1 = "#101010" }
        #expect(c.bg == "studio" && c.titleColor == "#ffffff")
        c.titleColor = "#f2c14e"
        c.setFx { $0.c1 = "#202020" }
        #expect(c.titleColor == "#f2c14e")
        c.setFx { $0.c1 = "#fefefe" }
        #expect(c.titleColor == "#b3263a")
    }

    @Test func limits() {
        var c = cfgFromPreset("mc_ivory", "basic")
        for _ in 0..<7 { c.addText() }
        for _ in 0..<35 { c.addPin(a: "santa") }
        #expect(c.texts?.count == MAX_TEXTS && c.frameStickers?.count == MAX_PINS)
        let one = Sticker(x: 0.2, y: 0.3, s: 90, r: 0.1, e: "🎂")
        let left = c.pinStickers([one])
        #expect(left.count == 1)
    }

    @Test func pinningAndLettingGo() throws {
        var c = cfgFromPreset("mc_ivory", "basic")
        let list = [Sticker(x: 0.2, y: 0.3, s: 90, r: 0.1, e: "🎂"), Sticker(x: 0.4, y: 0.5, s: 60, t: "text", e: "안녕", c: "#123456"), Sticker(x: 0, y: 0, s: 50, a: "nothing")]
        let left = c.pinStickers(list)
        #expect(left.map(\.a) == ["nothing"])
        let back = c.unpinStickers()
        #expect(c.frameStickers == nil && back.count == 2)
        #expect(back[1].e == "안녕" && back[1].c == "#123456" && abs(back[0].s - 90) < 1e-9)
    }

    @Test func pictures() {
        var c = cfgFromPreset("mc_ivory", "basic")
        let goesUnder = c.setOverlay("ov_abcdef", clearShare: 0.1)
        #expect(goesUnder && c.overlay?.pos == "under")
        let removed = c.removeOverlay()
        #expect(removed && c.overlay == nil)
        #expect(closestLayout(aspect: 3, photos: 4) == "wide")
        #expect(closestLayout(aspect: 0.3, photos: 4) == "strip")
        #expect(logoSize(width: 1024, height: 100) == (512, 50))
        let L = baseLayout("strip")
        #expect(overlaySize(imageWidth: 90, L).width == 90)
        #expect(overlaySize(imageWidth: 9000, L).height == Int(L.H * 2))
    }

    @Test func undo() {
        var h = FrameHistory(), c = cfgFromPreset("mc_ivory", "basic")
        let start = c, now = Date()
        h.willChange(c, at: now)
        c.slotGap = 1
        h.willChange(c, at: now.addingTimeInterval(0.2))
        c.slotGap = 2
        let end = c
        let before = h.undo(c), after = h.redo(start)
        #expect(before == start && after == end)
        #expect(!h.canRedo && h.canUndo)
    }
}
