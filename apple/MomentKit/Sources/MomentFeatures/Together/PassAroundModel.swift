import Foundation
import MomentEngine
import MomentServices
import Observation

/// 한 기기로 돌려 찍기: one phone goes from hand to hand; nobody sees the other cuts before the end. Needs no internet.
@MainActor @Observable public final class PassAroundModel {
    public enum Step: Equatable, Sendable {
        case start
        /// Person `n` (from 0) has the phone.
        case turn(Int)
        /// Person `n` is finished; the phone goes on.
        case handover(Int)
        case result
    }
    public private(set) var step = Step.start
    public private(set) var frame: FrameConfig
    /// The name of the person who has the phone, optional.
    public var name = "" { didSet { if name.utf16.count > RelayService.nameLength { name = name.oneLine(RelayService.nameLength) } } }
    public private(set) var cut: CutModel?
    public private(set) var isSaving = false
    @ObservationIgnored private var cuts: [any CanvasImage] = []
    @ObservationIgnored private var names: [String] = []
    @ObservationIgnored private var isInGallery = false
    @ObservationIgnored private var isKept = false

    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private let saver: PhotoSaver
    @ObservationIgnored private let outbox: Outbox
    @ObservationIgnored private let sound: any SoundDevice
    @ObservationIgnored private let images: any ImageTools
    @ObservationIgnored private let exits: any TogetherExits
    @ObservationIgnored private let camera: any CutCamera
    @ObservationIgnored private let drawing: RelayDrawing
    @ObservationIgnored private let clock: TogetherClock

    public init(announcer: any Announcer, saver: PhotoSaver, outbox: Outbox, sound: any SoundDevice, images: any ImageTools, exits: any TogetherExits, camera: any CutCamera, drawing: RelayDrawing, clock: TogetherClock = .real) {
        self.announcer = announcer; self.saver = saver; self.outbox = outbox; self.sound = sound; self.images = images; self.exits = exits; self.camera = camera; self.drawing = drawing; self.clock = clock
        frame = Self.usable(exits.frame)
    }
    /// The frame stays on this device, so it keeps its own pictures; only the shape must be known.
    private static func usable(_ frame: FrameConfig) -> FrameConfig { var f = frame; if RelayService.slots[f.layout] == nil { f.layout = "strip" }; return f }

    public var people: Int { RelayService.slots[frame.layout] ?? 4 }
    public var title: String {
        switch step {
        case .start: L("한 기기로 돌려 찍기")
        case .turn(let n): L("{0}번째 사람 차례예요", n + 1)
        case .handover: L("다음 사람에게 폰을 건네 주세요")
        case .result: L("완성됐어요")
        }
    }
    public var text: String {
        switch step {
        case .start: L("폰을 차례로 건네며 {0}명이 한 컷씩 찍어요. 서로의 컷은 마지막에 한꺼번에 공개돼요.", people)
        case .turn(let n): L("{0}칸 중 {1}번째 칸을 찍어요. 1~3번 찍고 가장 좋은 컷을 골라요.", people, n + 1)
        case .handover: L("방금 찍은 컷은 마지막에 다 같이 봐요.")
        case .result: RelayText.names(names).isEmpty ? "" : L("{0} 함께 찍었어요", RelayText.names(names))
        }
    }
    /// 여기서 끝내고 공개 is possible from the second person on.
    public var canEndEarly: Bool { if case .turn(let n) = step { n > 0 } else { false } }
    /// Cuts are only in memory until the strip is saved or opened in the editor.
    public var wouldLoseCuts: Bool { !cuts.isEmpty && !isKept }

    /// 첫 번째 사람부터 시작
    public func start() { guard step == .start else { return }; cuts = []; names = []; name = ""; isInGallery = false; isKept = false; step = .turn(0) }
    /// 카메라 켜기
    public func shoot() {
        guard case .turn(let n) = step, cut == nil else { return }
        cut = CutModel(title: L("{0}번째 컷", n + 1), useText: L("이 컷으로 할게요"), busyText: L("담는 중이에요…"), camera: camera, sound: sound, images: images, drawing: drawing, clock: clock) { [weak self] picture in
            guard let self else { return nil }
            cuts.append(picture)
            names.append(name.oneLine(RelayService.nameLength))
            name = ""
            step = n + 1 >= people ? .result : .handover(n)
            return nil
        }
    }
    public func cutClosed() { cut?.close(); cut = nil }
    /// The next person has the phone.
    public func next() { if case .handover(let n) = step { step = .turn(n + 1) } }
    /// 여기서 끝내고 공개
    public func endEarly() { if canEndEarly { step = .result } }

    public func strip() -> (any CanvasImage)? { drawing.compose(frame, placed, step == .start ? 0.22 : 0.5) }
    private var placed: [(any CanvasImage)?] { step == .result ? (0..<people).map { cuts.indices.contains($0) ? cuts[$0] : nil } : [] }

    /// 꾸미고 저장하기. True: the editor is open.
    public func decorate() -> Bool {
        guard step == .result, !cuts.isEmpty else { return false }
        if exits.decorate(placed.map(drawing.shot), frame: frame) { isKept = true; return true }
        announcer.say(L("편집기를 열지 못했어요"))
        return false
    }
    /// 바로 저장
    public func save() async {
        guard step == .result, !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        guard let picture = drawing.compose(frame, placed, 2), let jpeg = images.jpeg(picture, quality: 0.92) else { announcer.say(L("사진을 만들지 못했어요")); return }
        if let file = try? outbox.only(jpeg, name: RelayText.fileName(clock.now()), type: "image/jpeg") {
            if case .saved = await saver.save([file]) { isKept = true }
        } else { announcer.say(L("저장하지 못했어요")) }
        if !isInGallery { isInGallery = true; await exits.addToGallery(jpeg, frame: frame, via: "relay") }
    }
    /// 다시 하기, and leaving the page. Asks first when cuts would be lost. False: stay.
    @discardableResult public func startOver() async -> Bool {
        if wouldLoseCuts, !(await announcer.ask(Question(L("찍은 컷을 버릴까요?"), message: L("저장하지 않은 컷은 되돌릴 수 없어요."), action: L("버리기")))) { return false }
        cutClosed()
        cuts = []; names = []; name = ""; isInGallery = false; isKept = false
        frame = Self.usable(exits.frame)
        step = .start
        return true
    }
}
