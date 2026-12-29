import Foundation
@testable import MomentEngine

/// The whole pictures of the frame studio, for the cases of apple/tools/engine-parity/studio-cases.mjs.
func probeStudio(_ kind: String, _ canvas: Canvas2D, _ cfg: FrameConfig, photos: [any CanvasImage], scale: Double) -> Bool {
    let picture: any CanvasImage
    switch kind {
    case "cut": picture = frameCanvas(cfg, scale: scale)
    case "template": picture = makeTemplate(cfg.layout, cfg)
    case "sample": picture = sampleImages()[photos.count]
    default: return false
    }
    canvas.resize(width: Int(picture.pixelWidth), height: Int(picture.pixelHeight))
    canvas.drawImage(picture, 0, 0)
    return true
}

/// Not a drawing: the job "studio" answers the questions of apple/tools/engine-parity/studio.mjs. STUDIO_JOBS is the folder with
/// jobs.json; the answers are the finished frames as JSON texts.
func registerStudioHelpers() {
    // studio-cases.mjs puts a frame picture and a logo at these places of the photo list.
    Engine.picture = { $0.hasPrefix("ov_") ? StubImage("photo10", 600, 1800) : StubImage("photo11", 300, 120) }
    helpers["studio"] = { _ in
        guard let path = ProcessInfo.processInfo.environment["STUDIO_JOBS"] else { return }
        let folder = URL(fileURLWithPath: path)
        do {
            guard let jobs = FrameJSON(data: try Data(contentsOf: folder.appendingPathComponent("jobs.json"))) else { return print("studio: jobs.json cannot be read") }
            let clean = (jobs["raw"]?.array ?? []).map { FrameConfig.sanitized($0)?.json ?? .null }
            // The same through Foundation's JSON, where numbers and booleans look alike.
            let foundation = try (jobs["raw"]?.array ?? []).map { raw in
                FrameConfig.sanitized(try JSONSerialization.jsonObject(with: Data(raw.text.utf8), options: .fragmentsAllowed))?.json ?? .null
            }
            let edited = (jobs["edits"]?.array ?? []).map(edit)
            let numbers = (jobs["numbers"]?.array ?? []).map { FrameJSON.string($0.text) }
            let answers = FrameJSON.members([("clean", .array(clean)), ("foundation", .array(foundation)), ("edited", .array(edited)), ("numbers", .array(numbers))])
            try Data(answers.text.utf8).write(to: folder.appendingPathComponent("answers.json"))
        } catch { print("studio: \(error)") }
    }
}

/// Runs the steps of one job on a frame. Each step is [name, arguments…]; the answer is the frame, what the steps returned and the layer list.
private func edit(_ job: FrameJSON) -> FrameJSON {
    guard var c = FrameConfig.sanitized(job["cfg"] ?? .null) else { return .null }
    var results: [FrameJSON] = []
    for step in job["steps"]?.array ?? [] {
        let a = step.array ?? []
        let key = a.count > 1 ? a[1].string ?? "" : ""
        let on = a.count > 2 ? a[2].bool : nil
        let number = a.count > 2 ? jsNumber(a[2]) : 0
        func firstText() -> String { c.texts?.first?.id ?? "" }
        switch a.first?.string {
        case "hide": c.layerHide(key, on)
        case "lock": c.layerLock(key, on)
        case "rename": c.layerRename(key, a[2].string ?? "")
        case "move": c.layerMove(key, Int(number))
        case "moveTo": results.append(.bool(c.layerMoveTo(key, Int(number))))
        case "dup": results.append(.bool(c.layerDup(key) != nil))
        case "delete": results.append(.bool(c.layerDelete(key)))
        case "addText": c.addText()
        case "setText":
            c.setTxt(firstText()) {
                $0.t = key
                $0.size = number
                $0.r = 400
            }
        case "delText": c.delText(firstText())
        case "fx":
            c.setFx {
                $0.mode = key
                $0.c1 = a[2].string ?? ""
            }
        case "bg": c.setBg(key)
        case "border": c.setSlotBorder(w: key.isEmpty ? nil : Double(key), c: a[2].string)
        case "resetSlots": c.resetSlots()
        case "plain": c.plainFrame()
        case "pos": c.setPos(key)
        case "overlayPos": c.overlay?.pos = key
        case "removeOverlay": c.removeOverlay()
        case "hit": results.append(.string(hitLayer(jsNumber(a[1]), number, c) ?? ""))
        default: results.append(.string("no such step"))
        }
    }
    c.tidyLayers()
    let rows = layerList(c).map { r in
        let flags = [r.hidden, r.locked, r.canHide, r.canLock, r.canMove, r.up, r.down, r.canDup, r.canDel, r.fixed]
        return FrameJSON.string("\(r.key) \(r.kind.rawValue) \(r.name) " + flags.map { $0 ? "1" : "0" }.joined())
    }
    return .members([("cfg", c.json), ("results", .array(results)), ("rows", .array(rows))])
}
