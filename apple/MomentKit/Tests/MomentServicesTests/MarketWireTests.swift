import Foundation
import MomentEngine
import Testing
@testable import MomentServices

/// Files and codes that move between this app and the website. The long texts were made by the website's own code (js/studio.js in Node).
@Suite struct MarketWireTests {
    static let webPNG = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAmRpVFh0bW9tZW50Y3V0LWZyYW1lAAEAAAB4nG1STW/TQBD9K9HjyAZsN+nHoh7cNqlURKumTRFUFdp4164b2xt5101CFalCFHHogQOVql5QL3DhUP4WCRI/AY0TShCsLO+8mdnZt2/mDN04k+BIdaoyGxS2GuYiVWA4BV9giMug6ASut1CrgyGjKMfk3e344u2Pm0swKBnbWGfg6EgxBEOQK2EVnfQcb7HqelVvad9xePk9chznJSWFEfgZEjHUhQVHP5Z0bS9XRhEGQycCh7GFjHWJ1nWic3A88ERNLgkwWN0DP4SxIjc4Ygh0nilKyXRG1TraWp3O41yW8SSew/d1w3JR3dgmal8NiMjk5m78+Wvl+9355PZbZf7hZVZTZ5R1Uojfnv+UUwN77w1C5ZTeVBkjIlJzfP2hMv5yOX5zPbn5CAYprNrJwG1eqClqpnRJt9QhF5mkaCgSo2Z4xhUMYZzYeQn+6U6qNbUmEElaqtocUB9SLYlJlAtJzXGn/OWicgh6BMVKsFwSF1mUKHB32WEw8WsF7i0z6Bnh0fS9BvzwbDo/wiUNSMqr9+OLq8rPT9fnxHReuVmdGkPwl3SakFMuQn1wj2EA7jzy6gxDMuoMOXjVdUZHDCbRtiVkXBhw12PQpypPxJCe2NMGHEVGE8Cm88ahT1+JTiBViNGIIU5FpAwl//FzaoDgZehxL4uedIRRizUWH6zttPrO081I+77vb++1jxvtiMwG/dbW/Re0h81gb4uMjXbS2D1o1bx0u/vw2cruRt/fOI42/ecnrRXRL49stdr1Rt7diqJodRWj0S/qxCs+enfZMQAAAABJRU5ErkJggg=="
    static let webCode2 = "MC2.bZJBaxsxEIX_inm9KmV3SVpX14KvhZJbyEFejY1a7U6QtMSOMYTQlB5y6KEB40vJpb30kP6trgv9CWVkN-yhOukbDW-enrRCC43dx4f-9sPv7R0UaugVvFlyl6Bx6SxB4SJQJGEoTOfQiKmzjjO9Zs8BGs8qc2xfGigkvoA-Q0wmRJwr1BxakpaWW1GbckrcDDnYfO7dgJ90Z3mJrkueTmkhRnbbx_7bj9Gvx-vdw8_R8AK5a8KtdL3rzL_Kf-RokZ6q9YyKXG0oRjMnaPSbz6P--11_s9ltv0DBmkRvWugUOtrTpJEh73MOwbRWTmfGRzrwwSsUZs6nYQRkXXIs2U-tWcpYZguN2vgmpzpZyDs0bMXJPBgrT1Pu_dsXVAhWguZVPc7GTTv3BF2OC4Xorgi6GivwwfB6f98IfbaCk1GmlAwkyvtP_e396M_XzbU4HSZ30DnO32IQHQsVeQldQlcKC-jieXWisJTNiUKAPiqL9blC9JzeGuu6CF1W6_Vf"
    static let webCode1 = "MC1.eyJuIjoi7LSI64yAIiwiYyI6eyJsYXlvdXQiOiJzdHJpcCIsImVkaXRpb24iOiJiYXNpYyIsInRpdGxlVGV4dCI6Iu2VmOuCmCJ9fQ"
    static let plainPNG = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")!

    @Test func readsAFramePNGOfTheWebsite() throws {
        let png = try #require(Data(base64Encoded: Self.webPNG))
        guard case .frame(let text) = FramePNG.read(png) else { Issue.record("no frame data"); return }
        let file = try #require(FrameFile(json: text))
        #expect(file.id == "mabc12345" && file.name == "송년회" && file.version == 3 && file.hadPictures && !file.hadLogo)
        #expect(file.cfg.layout == "wide" && file.cfg.titleText == "우리 가족 송년회" && file.cfg.slotRadius == 12 && !file.cfg.brandOn)
        #expect(file.cfg.texts?.first?.t == "안녕 😀" && file.cfg.texts?.first?.r == -10)
        #expect(file.cfg.pictureIDs == ["ov_abcdef"] && file.cfg.overlay?.pos == "under")
        #expect(PictureURL(file.images["ov_abcdef"]!)?.bytes == Self.plainPNG)
    }

    @Test func readsBothKindsOfCode() throws {
        let two = try #require(ShareCode.read(Self.webCode2))
        #expect(two.name == "송년회" && two.cfg.titleText == "우리 가족 송년회" && two.cfg.bgFx?.c1 == "#ffd6e0")
        let one = try #require(ShareCode.read(" " + Self.webCode1.prefix(30) + "\n" + Self.webCode1.dropFirst(30) + "\r\n"))
        #expect(one.name == "초대" && one.cfg.titleText == "하나")
        for bad in ["", "MC2.", "MC3.abcdefghijk", "MC1.!!!!!!!!!!", "MC2.abcdefghijkl", String(Self.webCode2.dropLast(20)), "MC1." + String(repeating: "A", count: 40_001)] { #expect(ShareCode.read(bad) == nil) }
    }

    @Test func writesWhatItReads() throws {
        guard case .frame(let text) = FramePNG.read(Data(base64Encoded: Self.webPNG)!) else { return }
        let file = try #require(FrameFile(json: text))
        let png = try #require(FramePNG.embed(try file.json(), in: Self.plainPNG))
        guard case .frame(let again) = FramePNG.read(png) else { Issue.record("not readable"); return }
        #expect(FrameFile(json: again)?.cfg == file.cfg && FrameFile(json: again)?.images == file.images)
        // A second save replaces the data instead of adding to it.
        #expect(FramePNG.embed(try file.json(), in: png)?.count == png.count)
        let code = try #require(ShareCode.make(name: "송년회", cfg: file.cfg))
        #expect(code.hasPrefix("MC2.") && !code.contains("="))
        var bare = file.cfg
        bare.overlay = nil
        #expect(ShareCode.read(code)?.cfg == bare)
        // For checking with the website's code: MARKET_WIRE_OUT=<file> swift test
        if let out = ProcessInfo.processInfo.environment["MARKET_WIRE_OUT"] {
            var market = file
            market.id = nil; market.version = FrameFile.marketVersion
            try JSONEncoder().encode(["png": png.base64EncodedString(), "code": code, "market": try market.json()]).write(to: URL(fileURLWithPath: out))
        }
    }

    @Test func tellsDamagedAndOrdinaryPictures() {
        #expect(FramePNG.read(Self.plainPNG) == .plain)
        #expect(FramePNG.read(Data("hello".utf8)) == .notPNG)
        #expect(FramePNG.read(Self.plainPNG.dropLast(6)) == .notPNG)
        var broken = Data(base64Encoded: Self.webPNG)!
        broken[broken.count - 40] ^= 0xff
        #expect(FramePNG.read(broken) == .damaged)
        #expect(FrameFile(json: #"{"kind":"other","cfg":{}}"#) == nil)
        #expect(FrameFile(json: "[]") == nil)
    }

    @Test func packsAndUnpacksEveryKindOfText() throws {
        var random = SystemRandomNumberGenerator()
        let noise = (0..<70_000).map { _ in UInt8.random(in: 0...255, using: &random) }
        for bytes in [[], [1], Array(repeating: 7, count: 100_000), Array(String(repeating: "가나다라 momentcut ", count: 3000).utf8), noise] {
            #expect(try Deflate.expand(Deflate.compress(bytes), limit: 200_000).bytes == bytes)
            #expect(try Deflate.unzlib(Deflate.zlib(bytes), limit: 200_000) == bytes)
        }
        #expect(throws: (any Error).self) { try Deflate.expand(Deflate.compress(Array(repeating: 7, count: 1000)), limit: 999) }
    }

    @Test func namesFiles() {
        #expect(FramePNG.fileName("우리 집: 1/2") == "우리_집_12.momentcut.png")
        #expect(FramePNG.fileName("??", preview: true) == "frame.momentcut-preview.png")
        #expect(FramePNG.fileName(String(repeating: "a", count: 60)).count == 40 + ".momentcut.png".count)
    }

    @Test func comparesFramesLikeTheWebsite() {
        var a = FrameConfig()
        a.titleText = "하나"; a.logo = .init(src: "data:image/png;base64," + String(repeating: "A", count: 60))
        var b = a
        b.layout = "wide"; b.preset = "x"; b.mood = "calm"
        #expect(a.isSameDesign(as: b))
        b.bgFx = .init()
        #expect(a.isSameDesign(as: b))
        b.bg = "studio"
        #expect(!a.isSameDesign(as: b))
        b = a; b.titleText = "둘"
        #expect(!a.isSameDesign(as: b))
        b = a; b.logo!.src += "A"
        #expect(!a.isSameDesign(as: b))
        a.logo = nil; b = a
        a.bg = "image"; b.bg = "custom"
        #expect(a.isSameDesign(as: b))
    }
}
