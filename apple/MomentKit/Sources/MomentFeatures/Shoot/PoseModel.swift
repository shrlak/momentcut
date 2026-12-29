import Foundation
import MomentEngine
import MomentServices
import Observation

/// 포즈: a pose to copy or a mission for every shot, shown during the countdown and never in the photo.
@MainActor @Observable public final class PoseModel {
    /// A pose or a mission.
    public struct Item: Identifiable, Equatable, Sendable {
        public let id: String
        public let name: String
        public let text: String
        /// Only in this edition; such items get a mark in the list.
        public let edition: String?
        /// `pose(figure)!.draw` of the engine draws it. nil: this mission has no figure; pick an icon by `id`.
        public let figure: String?
        /// The tables are the website's; the app speaks more quietly.
        private static func calm(_ text: String) -> String { L(text).replacingOccurrences(of: "!", with: "") }
        init(_ pose: Pose) { id = pose.id; name = Self.calm(pose.name); text = Self.calm(pose.cap); edition = pose.ed; figure = pose.id }
        init(_ mission: Mission) { id = mission.id; name = Self.calm(mission.name); text = Self.calm(mission.cap); edition = mission.ed; figure = mission.pose }
    }
    /// The card in the corner of the camera picture.
    public struct Card: Equatable {
        /// From 1
        public let shot: Int
        public let isMission: Bool
        public let item: Item
        /// "3번 컷 포즈"
        public var title: String { isMission ? L("{0}번 컷 미션", shot) : L("{0}번 컷 포즈", shot) }
        /// Read aloud once when the card appears.
        public var spoken: String { "\(title): \(item.name) \(item.text)" }
    }
    public enum Order: String, Codable, CaseIterable, Sendable {
        case seq, random
        public var name: String { self == .seq ? L("순서대로") : L("랜덤") }
    }
    /// A shot in the list where the person marks missions as done.
    public struct Result: Identifiable, Equatable {
        public let shot: Int
        public let name: String
        public let isDone: Bool
        /// The photo is in the strip.
        public let isInStrip: Bool
        public var id: Int { shot }
        public var number: Int { shot + 1 }
        public var spoken: String {
            let text = L("{0}번 컷 {1}", number, name)
            return (isInStrip ? L("{0}, 사진에 들어간 컷", text) : text) + ": " + (isDone ? L("성공") : L("아직"))
        }
    }
    private struct Kept: Codable { var order = Order.seq; var stick = false }

    /// 순서대로 · 랜덤 (only for 따라 하기)
    public var order: Order { didSet { keep() } }
    /// 사진에 미션 이름 넣기
    public var showsNames: Bool { didSet { keep() } }
    private let preferences: Preferences, session: ShootSession, store: any KeyValueStore
    /// Shuffled anew for every session.
    private var plan = PosePlan()
    private var planned: UUID?
    private static let key = "momentcut:pose:v1"

    init(preferences: Preferences, session: ShootSession, store: any KeyValueStore) {
        self.preferences = preferences; self.session = session; self.store = store
        let kept = store.value(Kept.self, Self.key) ?? Kept()
        order = kept.order; showsNames = kept.stick
    }
    private func keep() { store.store(Kept(order: order, stick: showsNames), Self.key) }

    /// 끄기 · 따라 하기 · 미션
    public var help: Preferences.PoseHelp { get { preferences.values.pose } set { preferences.values.pose = newValue } }

    // MARK: lists

    /// 생일, 발렌타인 and 졸업 have no poses of their own. The website shows Santa's there; here they get the ones of 일반.
    private var poseEdition: String { ["xmas", "ny"].contains(session.edition) ? session.edition : "basic" }
    /// 따라 하기: what can come up. In 순서대로 these are the eight in their order.
    public var poses: [Item] {
        guard order == .seq else { return MomentEngine.poses(poseEdition).map(Item.init) }
        var plan = PosePlan()
        return (1...8).map { Item(plan.pose($0, poseEdition)) }
    }
    public var missions: [Item] { MomentEngine.missions(session.edition).map(Item.init) }

    // MARK: during the shoot

    /// The card for a shot (from 0), nil when 포즈 is off. A shot taken again gets the same one.
    func card(_ index: Int) -> Card? {
        if planned != session.id { planned = session.id; plan = PosePlan() }
        switch help {
        case .off: return nil
        case .guide: return Card(shot: index + 1, isMission: false, item: Item(plan.pose(index + 1, poseEdition, shuffled: order == .random)))
        case .mission:
            let mission = session.missions[index].flatMap(MomentEngine.mission) ?? plan.mission(index + 1, session.edition)
            session.missions[index] = mission.id
            return Card(shot: index + 1, isMission: true, item: Item(mission))
        }
    }

    // MARK: after the shoot

    /// 미션 성공: one row for each shot that had a mission. Empty: the box is not shown.
    public var results: [Result] {
        session.missions.keys.sorted().compactMap { i in
            guard session.shots.indices.contains(i), let item = session.missions[i].flatMap(MomentEngine.mission).map(Item.init) else { return nil }
            return Result(shot: i, name: item.name, isDone: session.doneMissions.contains(i), isInStrip: session.chosen.contains(i))
        }
    }
    public func toggle(_ result: Result) { if session.doneMissions.remove(result.shot) == nil { session.doneMissions.insert(result.shot) } }
    /// "미션 성공 3/8"
    public var score: String { let all = results; return L("미션 성공 {0}/{1}", all.count { $0.isDone }, all.count) }
    public var cheer: String {
        let all = results, done = all.count { $0.isDone }
        guard done > 0 else { return L("성공한 컷을 눌러 표시해요") }
        if done == all.count { return L("모두 성공했어요") }
        let share = Double(done) / Double(all.count)
        return share >= 0.75 ? L("거의 다 성공했어요") : share >= 0.4 ? L("좋아요, 절반쯤 왔어요") : L("시작이 반이에요")
    }
    /// 사진에 미션 이름 넣기, for the editor's canvas and every finished picture. nil when it is off or nothing had a mission.
    public var layer: (any StripLayer)? {
        guard showsNames, !results.isEmpty else { return nil }
        return MissionLabels(session.chosen.map { i in session.missions[i].flatMap(MomentEngine.mission).map { ($0, session.doneMissions.contains(i)) } })
    }
}
