import Foundation
import MomentEngine
import MomentServices
import Observation

/// 입체 사진: photos, frame and stickers move apart when the device is tilted or a finger moves over the picture.
@MainActor @Observable public final class TiltModel {
    public enum Sensor: Equatable, Sendable { case none, off, on }
    public let film = FileMaker()
    public private(set) var sensor: Sensor
    /// What to do, or why it does not react.
    public private(set) var hint: String
    /// The tilt right now, -1…1. The view turns the card by `angles` and draws `draw(on:)`.
    public private(set) var tilt: (x: Double, y: Double) = (0, 0)
    @ObservationIgnored public var reduceMotion = false
    @ObservationIgnored private let parts: MakingParts
    @ObservationIgnored private let device: any MotionSensor
    @ObservationIgnored private let sleep: EventSleep
    @ObservationIgnored private var cut: (signature: String, scale: Double, layers: TiltLayers)?
    @ObservationIgnored private var goal = (x: 0.0, y: 0.0)
    @ObservationIgnored private var center: (side: Double, front: Double)?
    @ObservationIgnored private var clock = 0.0
    @ObservationIgnored private var quietSince = 0.0

    init(_ parts: MakingParts, sensor device: any MotionSensor, sleep: @escaping EventSleep = eventSleep) {
        self.parts = parts; self.device = device; self.sleep = sleep
        sensor = device.isAvailable ? .off : .none
        hint = L("사진 위에서 움직여 보세요.")
    }
    public var reason: String? { parts.work.session.isComplete ? nil : L("먼저 사진을 {0}장 골라 주세요", parts.work.session.needed) }

    /// The window opened. Tilting needs no permission, so it works at once where there is a sensor.
    public func open() async { if reason == nil, sensor == .off { await useSensor() } }
    public func close() { device.stop(); center = nil; if sensor == .on { sensor = .off }; film.cancel(); cut = nil }

    // MARK: movement

    /// 기울여서 보기. The way the device is held now is the middle.
    public func useSensor() async {
        guard sensor != .none else { return }
        if sensor == .on { return recenter() }
        sensor = .on; center = nil
        hint = L("기기를 살짝 기울여 보세요. 사진, 프레임, 스티커가 따로 움직여요.")
        device.start { [weak self] side, front in self?.held(side, front) }
        await sleep(1.5)
        guard sensor == .on, center == nil else { return }
        device.stop(); sensor = .off
        hint = L("기울기를 읽지 못했어요. 손가락으로 끌어서 움직여 보세요.")
    }
    /// 가운데 맞추기
    public func recenter() { center = nil; hint = L("지금 기울기를 가운데로 맞췄어요.") }
    private func held(_ side: Double, _ front: Double) {
        guard sensor == .on else { return }
        let middle = center ?? (side, front)
        center = middle
        let most = reduceMotion ? 0.5 : 1
        func part(_ v: Double) -> Double { min(1, max(-1, v / 18)) * most }
        let new = (part(side - middle.side), part(front - middle.front))
        // A device lying on the table trembles a little; that is not a movement.
        if abs(new.0 - goal.x) > 0.02 || abs(new.1 - goal.y) > 0.02 { quietSince = clock }
        goal = new
    }
    /// A finger or the mouse is over the picture, x and y 0…1 of it.
    public func point(at x: Double, _ y: Double) {
        guard sensor != .on else { return }
        goal = (min(1, max(-1, (x - 0.5) * 2)), min(1, max(-1, (y - 0.5) * 2)))
        quietSince = clock
    }
    public func pointLeft() { if sensor != .on { goal = (0, 0) } }

    /// Once for every picture on the screen (`TimelineView(.animation)`), with the seconds since the last one. After 2.5 quiet seconds the card sways by itself.
    public func step(_ seconds: Double) {
        clock += seconds
        var to = goal
        if !reduceMotion, clock - quietSince > 2.5 { let a = clock * 1.1; to = (sin(a) * 0.45, cos(a * 0.8) * 0.3) }
        // 12 % of the way in every 60th of a second
        let part = 1 - pow(0.88, max(0, seconds) * 60)
        let next = (x: tilt.x + (to.x - tilt.x) * part, y: tilt.y + (to.y - tilt.y) * part)
        if abs(next.x - tilt.x) > 0.0005 || abs(next.y - tilt.y) > 0.0005 { tilt = next }
    }
    /// The turn of the card in degrees, at most 7.
    public var angles: (aroundX: Double, aroundY: Double) { (-tilt.y * 7, tilt.x * 7) }
    /// Draws the strip for this tilt; the canvas gets the strip's size times `scale`.
    public func draw(on canvas: Canvas2D, scale: Double) {
        guard reason == nil else { return }
        let signature = parts.work.signature
        if cut?.signature != signature || cut?.scale != scale { cut = (signature, scale, layers(scale)) }
        let layers = cut!.layers
        if canvas.width != Int(layers.W) || canvas.height != Int(layers.H) { canvas.resize(width: Int(layers.W), height: Int(layers.H)) }
        drawTilt(canvas, layers, tilt.x, tilt.y)
    }
    private func layers(_ scale: Double) -> TiltLayers {
        let work = parts.work, session = work.session
        return tiltLayers(session.frame, work.photos, scale: scale, stickers: session.stickers, bgImage: session.background, layers: work.layers(work.extras))
    }

    // MARK: film

    /// 영상으로 저장: a loop of three seconds, twice
    public func saveFilm() async {
        guard reason == nil else { return }
        let size = getLayout(parts.work.session.frame.layout, parts.work.session.frame)
        let file = await film.make(parts.work.signature, name: parts.name("3d", "mp4"), type: "video/mp4", failure: L("영상을 만들지 못했어요. 다시 눌러 주세요")) { progress in
            let layers = layers(min(720 / size.W, 1280 / size.H)), canvas = Engine.makeCanvas(Int(layers.W) & ~1, Int(layers.H) & ~1), count = Int(tiltLoop) * 30 * 2
            return try await parts.video.write(VideoPlan(width: canvas.width, height: canvas.height, times: (0..<count).map { Double($0) / 30 }, duration: tiltLoop * 2, bitRate: 3_000_000, picture: {
                let at = tiltPath(Double($0) / 30)
                drawTilt(canvas, layers, at.tx, at.ty)
                return canvas
            }), progress: { progress($0, 0) })
        }
        if let file { _ = await parts.save(file) }
    }
    public var statusText: String? {
        switch film.state {
        case .idle: nil
        case .making(let n, _): L("영상을 만드는 중이에요… {0}%", n)
        case .ready(let size): L("영상 준비됐어요 · {0}", size)
        case .failed(let text): text
        }
    }
}
