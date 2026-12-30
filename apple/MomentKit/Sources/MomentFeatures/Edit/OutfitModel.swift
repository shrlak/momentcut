import Foundation
import MomentEngine
import MomentServices
import Observation

/// 옷에 어울리는 색: reads the colours of the clothes and suggests three colours for the frame.
@MainActor @Observable public final class OutfitModel {
    public struct Found: Equatable, Sendable {
        /// "진한 파랑 48%", at most three
        public var colors: [(hex: String, name: String)]
        public var schemes: [Outfit.Scheme]
        public static func == (a: Found, b: Found) -> Bool { a.schemes == b.schemes && a.colors.map(\.name) == b.colors.map(\.name) }
    }
    /// `.failed` with the reason when there are no photos or no clothes to see
    public private(set) var state = Loadable<Found>.loading
    /// The suggestion that is on
    public private(set) var chosen: String?
    @ObservationIgnored private let parts: MakingParts
    /// Colours and background before the first suggestion
    @ObservationIgnored private var before: FrameConfig?

    init(_ parts: MakingParts) { self.parts = parts }
    public var privacyText: String { L("사진은 이 기기 안에서만 읽어요.") }

    public func open() async {
        let work = parts.work, session = work.session
        guard session.isComplete else { return state = .failed(L("먼저 사진을 골라 주세요"), offline: false) }
        state = .loading
        let shots = session.photos
        // Without the people the walls and tables would count as clothes. When the device cannot look, the whole photo is read as on the website.
        for shot in shots { _ = try? await work.findPerson(shot) }
        guard session.photos.map(\.id) == shots.map(\.id) else { return }
        let photos = shots.map(\.image), masks = shots.map { shot in work.masks[shot.id].flatMap { PersonMask($0).found ? $0 : nil } }
        guard let result = await FileMaker.away({ Outfit.analyse(photos, masks: masks) }) else {
            return state = .failed(L("옷 색을 찾지 못했어요. 옷이 화면 아래쪽에 보이게 찍으면 더 잘 읽어요."), offline: false)
        }
        state = .ready(Found(colors: result.colors.map { ($0.hex, "\(Self.name($0)) \(Int(($0.share * 100).rounded()))%") }, schemes: Outfit.schemes(result)))
    }
    private static func name(_ color: Outfit.Color) -> String {
        if let base = color.name.split(separator: "진한 ").first, color.name.hasPrefix("진한 ") { return L("진한 {0}", L(String(base))) }
        if let base = color.name.split(separator: "연한 ").first, color.name.hasPrefix("연한 ") { return L("연한 {0}", L(String(base))) }
        return L(color.name)
    }
    /// "톤온톤", and why it fits
    public static func name(_ scheme: Outfit.Scheme) -> String { L(scheme.name) }
    public static func reason(_ scheme: Outfit.Scheme) -> String { L(scheme.why) }
    /// The finished strip in these colours.
    public func preview(_ scheme: Outfit.Scheme, scale: Double = 0.3) -> any CanvasImage { parts.work.render(scheme.applied(to: parts.work.session.frame), scale: scale) }
    /// Changes the frame at once; the window stays open to try the others.
    public func apply(_ scheme: Outfit.Scheme) {
        let session = parts.work.session
        if before == nil { before = session.frame }
        parts.work.change { session.frame = scheme.applied(to: session.frame) }
        chosen = scheme.id
        parts.talk.say(L("{0} 색을 적용했어요", L(scheme.name)))
    }
    public var canRestore: Bool { before != nil }
    /// 원래 색으로: only background and colours; what was written or moved since stays.
    public func restore() {
        guard let old = before else { return }
        let session = parts.work.session
        parts.work.change {
            var f = session.frame
            f.bg = old.bg; f.bgFx = old.bgFx; f.bgColor = old.bgColor; f.titleColor = old.titleColor; f.textColor = old.textColor; f.preset = old.preset
            session.frame = f
        }
        before = nil; chosen = nil
        parts.talk.say(L("원래 프레임 색으로 돌렸어요"))
    }
}
