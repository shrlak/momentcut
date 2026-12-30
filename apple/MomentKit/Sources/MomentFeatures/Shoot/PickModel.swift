import Foundation
import MomentEngine
import MomentServices
import Observation

/// 고르기: a tap puts a photo into the next free place of the strip, another tap takes it out.
@MainActor @Observable public final class PickModel {
    public struct Photo: Identifiable {
        public let id: UUID
        /// Place in `shots`, from 0
        public let index: Int
        public let shot: Shot
        /// Its place in the strip from 1, nil when it is not in it.
        public let place: Int?
        /// "3번 사진, 2번째로 골랐어요"
        public var spoken: String { place.map { L("{0}번 사진, {1}번째로 골랐어요", index + 1, $0) } ?? L("{0}번 사진", index + 1) }
    }
    private let session: ShootSession, announcer: any Announcer
    @ObservationIgnored weak var flow: ShootModel?
    init(session: ShootSession, announcer: any Announcer) { self.session = session; self.announcer = announcer }

    /// Without the filter, in the order they were taken.
    public var photos: [Photo] {
        session.shots.enumerated().map { i, shot in Photo(id: shot.id, index: i, shot: shot, place: session.chosen.firstIndex(of: i).map { $0 + 1 }) }
    }
    public var needed: Int { session.needed }
    public var missing: Int { needed - session.chosen.count }
    /// The number of photos was changed to more than were taken.
    public var isShort: Bool { session.shots.count < needed }
    /// "네 장을 골라 주세요", "한 장 더 골라 주세요", "다 골랐어요"
    public var title: String {
        if isShort { return L("사진이 {0}장 더 필요해요", needed - session.shots.count) }
        if missing == 0 { return L("다 골랐어요") }
        return missing == needed ? L("{0} 장을 골라 주세요", Self.word(needed)) : L("{0} 장 더 골라 주세요", Self.word(missing))
    }
    /// "네 장", but "4 photos".
    private static func word(_ n: Int) -> String { Localizer.shared.language == .ko ? words[n] : String(n) }
    private static let words = ["", "한", "두", "세", "네", "다섯", "여섯", "일곱", "여덟", "아홉"]
    /// "누른 순서대로 프레임에 들어가요 (2/4)"
    public var note: String { L("누른 순서대로 프레임에 들어가요 ({0}/{1})", session.chosen.count, needed) }
    /// The strip next to the photos, with the filter.
    public func strip(scale: Double = 0.5) -> any CanvasImage { session.strip(scale: scale) }

    public func toggle(_ photo: Photo) {
        if photo.place != nil { session.choose(session.chosen.filter { $0 != photo.index }) } else if missing > 0 { session.choose(session.chosen + [photo.index]) } else {
            announcer.say(L("{0}장까지 고를 수 있어요", needed))
        }
    }
    /// "앞의 4장"
    public var firstName: String { L("앞의 {0}장", needed) }
    public func chooseFirst() { session.choose(Array(session.shots.indices)) }
    /// 랜덤: another mix every time, the order too
    public func chooseRandom() { session.choose(session.shots.indices.shuffled()) }
    /// 지우기: nothing is chosen any more, the photos stay
    public func clear() { session.choose([]) }

    /// 이 컷만 다시
    public func retake(_ photo: Photo) async { await flow?.retake(photo.index) }
    /// 전부 다시 찍기, with a question
    public func retakeAll() async { await flow?.retakeAll() }
    /// 더 찍기: only the missing photos
    public func shootMore() async { await flow?.backToCamera() }
    public var canGoOn: Bool { session.isComplete }
    /// 꾸미기, also Enter
    public func goOn() { if canGoOn { flow?.openEditor() } }
}
