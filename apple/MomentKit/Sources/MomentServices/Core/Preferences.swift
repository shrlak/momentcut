import Foundation
import MomentEngine
import Observation

/// Every option a person can set. One value per option: the camera and 설정 › 촬영 show the same one.
/// Names, defaults and places are described in design/README.md, "Settings".
@Observable public final class Preferences: @unchecked Sendable {
    public struct Values: Codable, Equatable, Sendable {
        // 촬영
        /// Seconds before each shot; 0 = 수동
        public var timer = 5
        /// "거울처럼 보기", also in the saved photo
        public var mirror = true
        /// "얼굴 안내선", never in the photo
        public var faceGuide = false
        /// "손짓으로 찍기"
        public var handShutter = false
        /// "말로 찍기"
        public var voiceShutter = false
        public var pose = PoseHelp.off
        /// "움직이는 네컷": a short clip with every shot
        public var motion = true
        /// "반려동물 시선 끌기"
        public var pet = false
        public var frontCamera = true
        // 사진과 저장
        public var saveFormat = SaveFormat.png
        /// "완성하면 사진첩에 바로 저장"
        public var autoSave = false
        // 소리와 진동
        public var countdownSound = true
        public var music = true
        public var haptics = true
        // What the home screen opens with
        public var edition = "basic"
        /// Last used shape for each photo count: 4 → "strip", 6 → "grid6", 9 → "grid9"
        public var shapes: [Int: String] = [:]
        public init() {}

        // A value that is missing or unknown keeps its default, so old and new versions of the app can share the store.
        private enum Keys: String, CodingKey { case timer, mirror, faceGuide, handShutter, voiceShutter, pose, motion, pet, frontCamera, saveFormat, autoSave, countdownSound, music, haptics, edition, shapes }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: Keys.self)
            func get<T: Decodable>(_ k: Keys, _ into: inout T) { if let v = try? c.decode(T.self, forKey: k) { into = v } }
            get(.timer, &timer); get(.mirror, &mirror); get(.faceGuide, &faceGuide); get(.handShutter, &handShutter); get(.voiceShutter, &voiceShutter)
            get(.pose, &pose); get(.motion, &motion); get(.pet, &pet); get(.frontCamera, &frontCamera); get(.saveFormat, &saveFormat); get(.autoSave, &autoSave)
            get(.countdownSound, &countdownSound); get(.music, &music); get(.haptics, &haptics); get(.edition, &edition); get(.shapes, &shapes)
        }
    }
    /// 포즈: 끄기 · 따라 하기 · 미션
    public enum PoseHelp: String, Codable, CaseIterable, Sendable { case off, guide, mission }
    public enum SaveFormat: String, Codable, CaseIterable, Sendable { case png, jpg }
    public static let timers = [0, 3, 5, 10]

    public var values: Values { didSet { if values != oldValue { store.store(values, Self.key) } } }
    public var language: AppLanguage { didSet { store.store(language, Self.languageKey); apply() } }
    @ObservationIgnored private let store: any KeyValueStore
    @ObservationIgnored private let localizer: Localizer
    private static let key = "momentcut:preferences", languageKey = "momentcut:lang"

    public init(store: any KeyValueStore, deviceLanguages: [String] = Locale.preferredLanguages, localizer: Localizer = .shared) {
        self.store = store; self.localizer = localizer
        values = store.value(Values.self, Self.key) ?? Values()
        language = store.value(AppLanguage.self, Self.languageKey) ?? .best(for: deviceLanguages)
        apply()
    }
    /// The engine writes its ready-made words into photos in Korean or English; a localizer of its own (tests) leaves it alone.
    private func apply() {
        let localizer = localizer
        localizer.language = language
        guard localizer === Localizer.shared else { return }
        Engine.language = language.printed.rawValue
        Engine.translate = { localizer.language == .ko ? $0 : Localizer.english($0) }
    }
}
