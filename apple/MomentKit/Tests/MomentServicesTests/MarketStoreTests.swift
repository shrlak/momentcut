import Foundation
import MomentEngine
import Testing
@testable import MomentServices

@MainActor @Suite struct MarketStoreTests {
    let files = FileStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("market-" + UUID().uuidString))
    let values = MemoryStore()
    func store() -> FrameStore { FrameStore(files: files, values: values) }
    func frame(_ name: String, picture: String? = nil) -> SavedFrame {
        var cfg = FrameConfig()
        cfg.titleText = name
        if let picture { cfg.overlay = .init(); cfg.overlay!.pictures = ["strip": picture] }
        return SavedFrame(name: name, cfg: cfg)
    }

    @Test func keepsFramesNewestFirstAndSurvivesARestart() throws {
        let s = store()
        let a = frame("하나"), b = frame("둘")
        try s.add(a); try s.add(b)
        #expect(s.frames.map(\.name) == ["둘", "하나"])
        var changed = a
        changed.name = "셋"
        try s.update(changed)
        #expect(store().frames.map(\.name) == ["둘", "셋"] && store().frame(a.id) == changed)
        #expect(throws: (any Error).self) { try s.update(frame("없는 것")) }
        #expect(SavedFrame(name: "  ", cfg: FrameConfig()).name == "내 프레임")
        #expect(SavedFrame(name: String(repeating: "가", count: 40), cfg: FrameConfig()).name.count == 30)
        #expect(a.id.wholeMatch(of: #/[a-z0-9]{10,16}/#) != nil)
    }

    @Test func holdsTwentyAndDropsTheOldest() throws {
        let s = store()
        for i in 1...20 { try s.add(frame("\(i)")) }
        #expect(s.isFull)
        #expect(throws: (any Error).self) { try s.duplicate(s.frames[0].id) }
        try s.add(frame("21"))
        #expect(s.frames.count == 20 && s.frames.last?.name == "2" && s.frames.first?.name == "21")
    }

    @Test func numbersCopies() throws {
        let s = store(), a = frame("송년회")
        try s.add(frame("다른 것")); try s.add(a)
        #expect(try s.duplicate(a.id).name == "송년회 (2)")
        #expect(try s.duplicate(s.frames[1].id).name == "송년회 (3)")
        #expect(s.frames.map(\.name) == ["송년회", "송년회 (2)", "송년회 (3)", "다른 것"])
    }

    @Test func deletesPicturesOnlyWhenNothingUsesThem() throws {
        let s = store(), png = PictureURL(bytes: MarketWireTests.plainPNG)!
        let id = try s.addPicture(png)
        #expect(id.wholeMatch(of: #/ov_[a-z0-9]{6,40}/#) != nil && s.picture(id) == png && s.size > 0)
        let a = frame("그림", picture: id)
        try s.add(a)
        let copy = try s.duplicate(a.id)
        try s.delete([a.id])
        #expect(s.picture(id) != nil)
        s.picturesInUse = { [id] }
        try s.delete([copy.id])
        #expect(s.picture(id) != nil)
        s.picturesInUse = { [] }
        s.saveDraft(FrameDraft(name: "초안", cfg: FrameConfig(), pictures: [id]))
        s.dropPictures([id])
        #expect(s.picture(id) != nil && store().draft?.name == "초안")
        s.saveDraft(nil)
        #expect(s.picture(id) == nil && store().draft == nil)
    }

    @Test func givesABoughtPlaceBackWithTheFrame() throws {
        let s = store(), a = frame("하나"), b = frame("둘")
        try s.add(a); try s.add(b)
        s.claimPlace(a.id); s.claimPlace(a.id); s.claimPlace(b.id)
        #expect(store().paidFrames.count == 2)
        try s.delete([a.id])
        #expect(s.paidFrames.map(\.id) == [b.id])
    }

    @Test func remembersTheMarketInTheWebsitesFormat() throws {
        let m = MarketMemory(values: values)
        m.remember("item1", frame: "f1", version: 3, price: 1)
        m.remember("off:mc-kr-seollal___", frame: "f2")
        m.hide(seller: "abc"); m.hide(seller: "abc")
        let again = MarketMemory(values: values)
        #expect(again.got["item1"]?.v == 3 && again.got["item1"]?.price == 1 && again.got["off:mc-kr-seollal___"]?.frame == "f2" && again.hiddenSellers == ["abc"])
        again.showAllSellers()
        #expect(values.value([String].self, "momentcut:market:hidden-sellers") == [])
    }
}
