import Foundation
import Testing
@testable import MomentEngine
import MomentServices

/// Frame files between the website and the app. Runs only from `apple/tools/engine-parity/studio.mjs --files`, which puts files written by
/// the website into the folder FRAME_FILES and opens what this test writes there.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["FRAME_FILES"] != nil)) struct FrameFileWebTests {
    @Test func bothWays() throws {
        let folder = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["FRAME_FILES"]))
        let web = try #require(FrameJSON(data: try Data(contentsOf: folder.appendingPathComponent("web.json"))))
        var out: [FrameJSON] = []
        for f in web["frames"]?.array ?? [] {
            let cfg = try #require(f["cfg"]?.string), name = try #require(f["name"]?.string)
            let picture = try #require(Data(base64Encoded: f["png"]?.string ?? ""))
            guard case .frame(let text) = FramePNG.read(picture) else {
                Issue.record("no frame in the PNG \(name)")
                continue
            }
            let file = try #require(FrameFile(json: text))
            #expect(file.name == name)
            #expect(file.cfg.sanitized().json.text == cfg)
            #expect(file.images.count == file.cfg.pictureIDs.count)
            #expect(FrameFile(json: f["json"]?.string ?? "")?.cfg == file.cfg)

            let code = try #require(ShareCode.read(f["code"]?.string ?? ""))
            var bare = file.cfg
            bare.logo = nil
            bare.overlay = nil
            #expect(code.cfg.sanitized() == bare.sanitized())

            let json = try file.json()
            let png = try #require(FramePNG.embed(json, in: picture))
            out.append(.members([
                ("file", .string(FramePNG.fileName(name))), ("png", .string(png.base64EncodedString())), ("json", .string(json)),
                ("code", ShareCode.make(name: name, cfg: file.cfg).map(FrameJSON.string)),
            ]))
        }
        #expect(!out.isEmpty)
        try Data(FrameJSON.members([("frames", .array(out))]).text.utf8).write(to: folder.appendingPathComponent("app.json"))

        // An old file: stickers without ids, one broken text, a title cut inside an emoji.
        let old = try #require(FrameFile(json: web["old"]?.string ?? ""))
        #expect(old.cfg.sanitized().frameStickers == FrameConfig.sanitized(web["oldCfg"]?.string ?? "")?.frameStickers)
    }
}
