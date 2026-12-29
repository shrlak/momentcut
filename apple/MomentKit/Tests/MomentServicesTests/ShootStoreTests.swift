import Foundation
import MomentEngine
@testable import MomentServices
import Testing

/// Frames with default texts: the language of the engine is one value for the whole process, so these tests run one after the other.
@Suite(.serialized) struct FrameTextTests {}

extension FrameTextTests {
@Suite struct ShootStoreTests {
    @Test func everyEditionHasItsOwnFrame() {
        let store = MemoryStore(), memory = FrameMemory(store: store)
        #expect(memory.frame("basic").preset == "mc_ivory")
        #expect(memory.frame("bday").preset == edition("bday").first)
        var frame = memory.frame("bday")
        frame.layout = "grid6"; frame.titleText = "우리"
        memory.save(frame, edition: "bday")
        #expect(memory.frame("bday") == frame)
        #expect(memory.frame("basic").layout == "strip")
    }
    @Test func choicesThatAreGoneAreReplaced() {
        let store = MemoryStore(), memory = FrameMemory(store: store)
        store.set(Data(#"{"layout":"round","bg":"nowhere","top":["x"],"brandText":"MERRY CUT","titleText":"hi"}"#.utf8), for: "momentcut:cfg:basic")
        let frame = memory.frame("basic")
        #expect(frame.layout == "strip" && frame.bg == cfgFromPreset("mc_ivory", "basic").bg && frame.top.isEmpty && frame.brandText == "MOMENT CUT" && frame.titleText == "hi")
        store.set(Data("nonsense".utf8), for: "momentcut:cfg:basic")
        #expect(memory.frame("basic").preset == "mc_ivory")
    }
    @Test func anOwnBackgroundSurvives() {
        let memory = FrameMemory(store: MemoryStore())
        var frame = memory.frame("basic")
        frame.bg = "studio"; frame.bgFx = .init(); frame.preset = ""
        frame.overlay = .init(); frame.overlay?.pictures = ["strip": "ov_abcdef"]
        memory.save(frame, edition: "basic")
        #expect(memory.frame("basic").bg == "studio")
        #expect(memory.pictures == ["ov_abcdef"])
        // The own photo is not kept from one start to the next.
        frame.bg = "image"
        memory.save(frame, edition: "basic")
        #expect(memory.frame("basic").bg != "image")
    }
    @Test func defaultTextsFollowTheLanguage() {
        let memory = FrameMemory(store: MemoryStore())
        defer { Engine.language = "ko"; Engine.translate = { $0 } }
        let korean = memory.frame("bday")
        memory.save(korean, edition: "bday")
        Engine.language = "en"
        #expect(memory.frame("bday").message == bdayTexts("", "").message)
        var typed = korean
        typed.message = "엄마 생일"
        memory.save(typed, edition: "bday")
        #expect(memory.frame("bday").message == "엄마 생일")
    }
}
}
