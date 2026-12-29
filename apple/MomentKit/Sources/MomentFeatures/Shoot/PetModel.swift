import Foundation
import MomentEngine
import MomentServices
import Observation

/// 반려동물 시선 끌기: a sound in the last second before each shot, and frames and stickers for pets.
@MainActor @Observable public final class PetModel {
    private struct Kept: Codable { var sound = PetSound.mix; var vol = 0.8 }
    public static func name(_ sound: PetSound) -> String { L(sound.name) }
    public static let volumes = stride(from: 20, through: 100, by: 5)

    /// A tap on a sound also plays it, see `choose`.
    public private(set) var sound: PetSound
    /// 20 … 100 in steps of 5; call `test()` when the slider is let go.
    public var volume: Int { didSet { let v = min(100, max(20, Int((Double(volume) / 5).rounded()) * 5)); if v != volume { volume = v } else if v != oldValue { keep() } } }
    private let preferences: Preferences, session: ShootSession, store: any KeyValueStore, device: any SoundDevice, frames: FrameStore, announcer: any Announcer
    /// For 골고루, which plays the sounds in turn.
    private var next = 0
    private static let key = "momentcut:pet:v1"

    init(preferences: Preferences, session: ShootSession, store: any KeyValueStore, device: any SoundDevice, frames: FrameStore, announcer: any Announcer) {
        self.preferences = preferences; self.session = session; self.store = store; self.device = device; self.frames = frames; self.announcer = announcer
        let kept = store.value(Kept.self, Self.key) ?? Kept()
        sound = kept.sound; volume = min(100, max(20, Int((kept.vol * 20).rounded()) * 5))
    }
    private func keep() { store.store(Kept(sound: sound, vol: Double(volume) / 100), Self.key) }

    public var isOn: Bool { get { preferences.values.pet } set { preferences.values.pet = newValue } }
    /// "찍기 직전에 소리를 내서 카메라를 보게 해요."
    public var note: String { L("찍기 직전에 소리를 내서 카메라를 보게 해요.") }
    /// When it is heard, for the timer that is set now.
    public var timing: String { preferences.values.timer == 0 ? L("수동 촬영이면 찍을 차례마다 소리가 나요.") : L("찍기 1초 전에 소리가 나요.") }

    public func choose(_ sound: PetSound) { self.sound = sound; keep(); test() }
    /// 들어 보기
    public func test() { if !play() { announcer.say(L("소리를 낼 수 없어요")) } }
    /// The camera: once for every shot. The switch 카운트다운 소리 does not matter here.
    func cue() { if isOn { _ = play() } }
    private func play() -> Bool {
        defer { next += 1 }
        return device.call(sound.turn(next), volume: Double(volume) / 100)
    }

    // MARK: frames and stickers

    /// The pet row among the stickers: while the mode is on, or when the frame has a pet on it.
    public var showsStickers: Bool { isOn || session.frame.frameStickers?.contains { $0.a?.hasPrefix("pet_") == true } == true }

    /// 반려동물 프레임 3개 넣기: into 내 프레임, free, each one only once.
    public func addFrames() async {
        let have = Set(frames.frames.map(\.name))
        // Under either language: they may have been added before the language was changed.
        let new = petFrames(edition: session.edition, layout: session.frame.layout).filter { !have.contains(L($0.name)) && !have.contains($0.name) }
        guard !new.isEmpty else { return announcer.say(L("반려동물 프레임은 이미 내 프레임에 있어요")) }
        let over = frames.frames.count + new.count - FrameStore.limit
        if over > 0 {
            let names = frames.frames.suffix(over).map { "“\($0.name)”" }.joined(separator: ", ")
            guard await announcer.ask(Question(L("오래된 프레임을 지우고 넣을까요?"), message: L("내 프레임은 {0}개까지 저장돼요. {1} 프레임이 지워져요.", FrameStore.limit, names), action: L("지우고 넣기"))) else { return }
        }
        do {
            // The first one ends up on top.
            for (i, one) in new.reversed().enumerated() { try frames.add(SavedFrame(name: L(one.name), at: Date().addingTimeInterval(Double(i) / 1000), cfg: one.cfg)) }
            announcer.say(L("내 프레임에 반려동물 프레임 {0}개를 넣었어요", new.count))
        } catch { announcer.say(L("프레임을 저장하지 못했어요")) }
    }
}
