import Foundation
@testable import MomentEngine

// Draws test cases on a RecordingCanvas and writes the calls down.
//   engine-probe <cases.json> <widths.json> <out-dir>
// apple/tools/engine-parity/run.mjs makes the cases, plays the calls in a browser and compares them with the web app's picture.
let args = CommandLine.arguments
guard args.count == 4 else { print("usage: engine-probe <cases.json> <widths.json> <out-dir>"); exit(2) }
struct Case: Decodable {
    var name: String
    var kind: String
    var cfg: FrameConfig?
    var photos: Int?
    var stickers: [Sticker]?
    var scale: Double?
    var fn: String?
}
let cases = try JSONDecoder().decode([Case].self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
let widths = (try? JSONDecoder().decode([String: Double].self, from: Data(contentsOf: URL(fileURLWithPath: args[2])))) ?? [:]
let out = URL(fileURLWithPath: args[3])

var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
Engine.calendar = calendar
Engine.now = { Date(timeIntervalSince1970: 1_798_521_600) }   // 2026-12-29 14:20 in Seoul, the browser uses the same moment
// The web app draws "Moment Cut" in the footer in the wrong font; repeat it here to compare everything else.
// `run.mjs --footer` repairs the web side instead and compares the footer the app really draws.
Engine.webFooterBug = ProcessInfo.processInfo.environment["ENGINE_WEB_FOOTER_BUG"] != "0"

registerCoreHelpers()
registerBackgroundsHelpers()
registerHelpers1Helpers()
registerHelpers2Helpers()
registerOfficialHelpers()
registerMusicHelpers()
registerStudioHelpers()
registerMakersHelpers()
registerPhotoToolsHelpers()

var unmeasured: Set<String> = []
for c in cases {
    let tape = RecordingCanvas.Tape()
    tape.widths = widths
    Engine.makeCanvas = { RecordingCanvas(width: $0, height: $1, tape: tape) }
    let photos = (0..<(c.photos ?? 0)).map { StubImage("photo\($0)", 1280, 960) as any CanvasImage }
    let canvas = RecordingCanvas(width: 10, height: 10, tape: tape)
    guard probe(c.kind, fn: c.fn, canvas: canvas, cfg: c.cfg ?? FrameConfig(), photos: photos, stickers: c.stickers ?? [], scale: c.scale ?? 1) else {
        print("no such case: \(c.name) (\(c.kind) \(c.fn ?? ""))"); continue
    }
    unmeasured.formUnion(tape.unmeasured)
    try ("[\n" + tape.lines.joined(separator: ",\n") + "\n]").write(to: out.appendingPathComponent(c.name + ".json"), atomically: true, encoding: .utf8)
}
try JSONEncoder().encode(unmeasured.sorted()).write(to: out.appendingPathComponent("_unmeasured.json"))
print("\(cases.count) cases, \(unmeasured.count) text widths missing")
