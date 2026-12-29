// Draws strips with the canvas of iPhone and Mac and compares them with the same strips drawn by the website (design/source/assets).
//   swift run native-check <design/source/assets> <fonts folder> <folder for pictures>
// The engine itself is compared call by call on Linux (tools/engine-parity). This checks the last step: how CoreGraphics paints.
// Small differences are normal: other text smoothing and shadows. The number is the mean difference per colour channel, 0…255.
#if canImport(CoreGraphics) && canImport(CoreText) && canImport(UniformTypeIdentifiers)
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import MomentEngine
import MomentPlatform
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count == 4 else { print("native-check <assets> <fonts> <out>"); exit(2) }
let assets = URL(fileURLWithPath: args[1]), out = URL(fileURLWithPath: args[3])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let fonts = try FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: args[2]), includingPropertiesForKeys: nil).filter { $0.pathExtension == "ttf" }
CTFontManagerRegisterFontURLs(fonts as CFArray, .process, true, nil)
DrawingRoom.prepare()

let photos = try (1...8).map { Picture(data: try Data(contentsOf: assets.appendingPathComponent("photos/photo-\($0).jpg")))! }
let four = [0, 1, 2, 3], other = [4, 5, 6, 7]
struct Case { let name: String; var frame: FrameConfig; let photos: [Int] }
var cases: [Case] = []
for (id, order) in [("ivory", four), ("ink", other), ("claret", four), ("sage", other), ("sky", four), ("white", other), ("black", other), ("blush", other), ("butter", four)] {
    cases.append(Case(name: "strip-\(id)", frame: cfgFromPreset("mc_\(id)", "basic"), photos: order))
}
for (layout, name, order) in [("wide", "wide", four), ("square", "square", four), ("grid6", "six", [0, 1, 2, 3, 4, 5]), ("grid9", "nine", [0, 1, 2, 3, 4, 5, 6, 7, 1])] {
    var frame = cfgFromPreset("mc_ivory", "basic"); frame.layout = layout
    cases.append(Case(name: "\(name)-ivory", frame: frame, photos: order))
}
var named = cfgFromPreset("mc_ivory", "basic"); named.titleText = "민지와 준호"; named.message = "우리의 첫 겨울"; named.bottom = "none"
cases.append(Case(name: "named-ivory", frame: named, photos: four))
for ed in ["bday", "xmas", "ny", "val", "grad"] {
    for (k, preset) in PRESETS.filter({ $0.edition == ed }).prefix(4).enumerated() {
        cases.append(Case(name: "theme-\(ed)-\(k + 1)", frame: cfgFromPreset(preset.id, ed), photos: k % 2 == 0 ? four : other))
    }
}

func pixels(_ image: CGImage, _ w: Int, _ h: Int) -> [UInt8] {
    var data = [UInt8](repeating: 255, count: w * h * 4)
    let c = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
    c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    return data
}

var worst = 0.0
for one in cases {
    let start = Date()
    guard let mine = await DrawingRoom.shared.draw(.init(one.frame, photos: one.photos.map { photos[$0] }, scale: 0.6)),
          let web = Picture(data: try Data(contentsOf: assets.appendingPathComponent("strips/\(one.name).jpg")))?.cgImage else { print(one.name, "missing"); continue }
    let time = Int(Date().timeIntervalSince(start) * 1000)
    let w = web.width, h = web.height, a = pixels(mine, w, h), b = pixels(web, w, h)
    var sum = 0, far = 0
    for i in 0..<a.count { let d = abs(Int(a[i]) - Int(b[i])); sum += d; if d > 48 { far += 1 } }
    let mean = Double(sum) / Double(a.count) * 4 / 3; worst = max(worst, mean)
    print(one.name, mine.width == w && mine.height == h ? "" : "SIZE \(mine.width)x\(mine.height) web \(w)x\(h)", "difference \((mean * 100).rounded() / 100), far \((Double(far) / Double(a.count) * 1000).rounded() / 10)%, \(time) ms")
    // mine left, the website right
    let pair = CGContext(data: nil, width: w * 2 + 20, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    pair.setFillColor(CGColor(gray: 0.6, alpha: 1)); pair.fill(CGRect(x: 0, y: 0, width: w * 2 + 20, height: h))
    pair.draw(mine, in: CGRect(x: 0, y: 0, width: w, height: h)); pair.draw(web, in: CGRect(x: w + 20, y: 0, width: w, height: h))
    if let image = pair.makeImage(), let file = CGImageDestinationCreateWithURL(out.appendingPathComponent("\(one.name).jpg") as CFURL, UTType.jpeg.identifier as CFString, 1, nil) {
        CGImageDestinationAddImage(file, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary); CGImageDestinationFinalize(file)
    }
}
// Two people on one background, joined rooms, and side by side.
// A slider of 보정 draws the photo again and again on the main thread; 16 ms is one picture of the screen.
let retouch = PhotoEditor(photos[0])
for skin in [40.0, 41, 42] {
    let start = Date()
    _ = retouch.picture(PhotoEdit(skin: skin))
    print("retouch, skin \(Int(skin)): \(Int(Date().timeIntervalSince(start) * 1000)) ms for \(photos[0].cgImage.width)x\(photos[0].cgImage.height)")
}
await checkDuo(assets, out)
print("\(cases.count) strips, largest mean difference \((worst * 100).rounded() / 100)")
#else
print("only on iPhone and Mac")
#endif
