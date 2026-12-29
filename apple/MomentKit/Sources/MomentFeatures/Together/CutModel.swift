import Foundation
import MomentEngine
import MomentServices
import Observation

/// The camera sheet for one cut (릴레이, 돌려 찍기): one to three tries, the best one is used.
@MainActor @Observable public final class CutModel: Identifiable {
    public let title: String
    /// Text of the button that takes the chosen try.
    public let useText: String
    public private(set) var tries: [any CanvasImage] = []
    public private(set) var chosen: Int?
    /// 3, 2, 1; 0 without a countdown
    public private(set) var count = 0
    public private(set) var isBusy = false
    public private(set) var isCameraOn = false
    public private(set) var isFront = true
    /// Shows the chosen try instead of the live picture.
    public private(set) var showsTry = false
    public private(set) var message = ""
    /// Rises with every picture; the screen flashes.
    public private(set) var flashes = 0
    /// True when the sheet should go away.
    public private(set) var isDone = false
    public static let most = 3

    @ObservationIgnored private let camera: any CutCamera
    @ObservationIgnored private let sound: any SoundDevice
    @ObservationIgnored private let images: any ImageTools
    @ObservationIgnored private let drawing: RelayDrawing
    @ObservationIgnored private let clock: TogetherClock
    @ObservationIgnored private let busyText: String
    /// Takes the cut. nil: done, the sheet closes. A text: shown, and with `closes` the sheet goes away after 1.6 seconds.
    @ObservationIgnored private let use: @MainActor (any CanvasImage) async -> (text: String, closes: Bool)?

    init(title: String, useText: String, busyText: String, camera: any CutCamera, sound: any SoundDevice, images: any ImageTools, drawing: RelayDrawing, clock: TogetherClock,
         use: @escaping @MainActor (any CanvasImage) async -> (text: String, closes: Bool)?) {
        self.title = title; self.useText = useText; self.busyText = busyText; self.camera = camera; self.sound = sound; self.images = images; self.drawing = drawing; self.clock = clock; self.use = use
    }

    public var hint: String { L("화면 가운데에 얼굴이 오게 찍어요. 4:3으로 잘려요.") }
    public var feed: (any VideoFeed)? { isCameraOn ? camera.feed : nil }
    public var canShoot: Bool { !isBusy && tries.count < Self.most }
    public var canUse: Bool { !isBusy && chosen != nil }
    public var shootText: String {
        tries.count >= Self.most ? L("{0}번 다 찍었어요", Self.most) : tries.isEmpty ? L("찍기 (3초)") : L("한 번 더 ({0}/{1})", tries.count, Self.most)
    }

    /// The sheet appeared.
    public func start() async {
        do { try await camera.start(front: isFront); isCameraOn = true; message = "" } catch {
            isCameraOn = false
            message = switch error as? CutCameraError {
            case .denied: L("카메라 권한이 막혀 있어요. 허용한 뒤 다시 해 보거나, 사진을 골라 주세요.")
            case .missing: L("카메라를 찾지 못했어요. 사진을 골라 주세요.")
            default: L("카메라를 켜지 못했어요. 사진을 골라 주세요.")
            }
        }
        if isDone { camera.stop(); isCameraOn = false }
    }
    /// 카메라 바꾸기
    public func flip() async { guard !isBusy else { return }; isFront.toggle(); showsTry = false; await start() }
    /// 찍기: three seconds, then the picture.
    public func shoot() async {
        guard canShoot else { return }
        guard isCameraOn else { message = L("카메라가 꺼져 있어요. 사진을 골라 주세요."); return }
        isBusy = true; showsTry = false
        for n in [3, 2, 1] {
            count = n
            sound.beep(last: n == 1)
            try? await clock.sleep(1)
            if isDone { return }
        }
        count = 0
        isBusy = false
        guard let picture = camera.take() else { message = L("카메라가 꺼져 있어요. 사진을 골라 주세요."); return }
        flashes += 1
        add(picture)
    }
    /// 사진 고르기: a photo counts as a try; with three tries the oldest one goes.
    public func pick(_ data: Data) {
        guard !isBusy else { return }
        guard let picture = images.decode(data) else { message = L("이 사진은 열 수 없어요."); return }
        if tries.count >= Self.most { tries.removeFirst() }
        add(drawing.cropped(picture))
    }
    private func add(_ picture: any CanvasImage) {
        tries.append(picture)
        chosen = tries.count - 1
        showsTry = true
        message = tries.count < Self.most ? L("마음에 들면 올리고, 아니면 한 번 더 찍어요.") : L("가장 마음에 드는 컷을 골라 올려 주세요.")
    }
    public func choose(_ index: Int) { guard !isBusy, tries.indices.contains(index) else { return }; chosen = index; showsTry = true }
    /// 이 컷으로 올리기
    public func useChosen() async {
        guard canUse, let chosen else { return }
        isBusy = true
        message = busyText
        let problem = await use(tries[chosen])
        if let problem {
            message = problem.text
            guard problem.closes else { isBusy = false; return }
            try? await clock.sleep(1.6)
        }
        isBusy = false
        close()
    }
    /// 닫기
    public func close() { isDone = true; count = 0; isCameraOn = false; camera.stop() }
}

enum CutPicture {
    /// A JPEG that is small enough: lower quality first, then a smaller picture (`jpegUnder` in js/relay.js).
    static func jpeg(_ picture: any CanvasImage, under limit: Int, _ images: any ImageTools) -> Data? {
        var side = min(1600, Int(max(picture.pixelWidth, picture.pixelHeight)))
        for _ in 0..<4 {
            let small = images.fitted(picture, side: side)
            for quality in [0.86, 0.76, 0.66] { if let data = images.jpeg(small, quality: quality), data.count <= limit { return data } }
            side = Int((Double(side) * 0.78).rounded())
        }
        return nil
    }
}
