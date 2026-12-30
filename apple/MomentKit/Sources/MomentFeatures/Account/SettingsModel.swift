import Foundation
import MomentServices
import Observation

/// The pages of 설정, in the order of the list.
public enum SettingsPage: String, CaseIterable, Identifiable, Sendable {
    case account, plan, shooting, saving, sound, language, storage, info
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .account: L("계정")
        case .plan: L("요금제")
        case .shooting: L("촬영")
        case .saving: L("사진과 저장")
        case .sound: L("소리와 진동")
        case .language: L("언어")
        case .storage: L("저장 공간")
        case .info: L("정보")
        }
    }
}

/// An option that is on or off. The camera's options sheet uses the same names in the same order.
public enum OptionSwitch: String, CaseIterable, Identifiable, Sendable {
    case handShutter, voiceShutter, mirror, faceGuide, motion, pet, autoSave, countdownSound, music, haptics
    public var id: String { rawValue }
    /// 셔터, 화면, 더 재미있게 on 촬영; the other two are pages of their own.
    public enum Group: CaseIterable, Sendable {
        case shutter, picture, fun, saving, sound
        public var title: String {
            switch self { case .shutter: L("셔터"); case .picture: L("화면"); case .fun: L("더 재미있게"); case .saving: L("사진과 저장"); case .sound: L("소리와 진동") }
        }
    }
    public var group: Group {
        switch self {
        case .handShutter, .voiceShutter: .shutter
        case .mirror, .faceGuide: .picture
        case .motion, .pet: .fun
        case .autoSave: .saving
        case .countdownSound, .music, .haptics: .sound
        }
    }
    public var name: String {
        switch self {
        case .handShutter: L("손짓으로 찍기")
        case .voiceShutter: L("말로 찍기")
        case .mirror: L("거울처럼 보기")
        case .faceGuide: L("얼굴 안내선")
        case .motion: L("움직이는 네컷")
        case .pet: L("반려동물 시선 끌기")
        case .autoSave: L("완성하면 사진첩에 바로 저장")
        case .countdownSound: L("카운트다운 소리")
        case .music: L("배경 음악")
        case .haptics: L("찍힐 때 진동")
        }
    }
    /// One sentence where the name cannot say it, else "".
    public var note: String {
        switch self {
        case .handShutter: L("브이나 손바닥을 보이면 찍어요")
        case .voiceShutter: L("‘김치’나 ‘치즈’라고 말하면 찍어요")
        case .mirror: L("저장하는 사진에도 적용돼요")
        case .faceGuide: L("사진에는 나오지 않아요")
        case .motion: L("컷마다 2초 영상을 함께 찍어요")
        case .music: L("프레임에 어울리는 음악이 나와요")
        case .pet, .autoSave, .countdownSound, .haptics: ""
        }
    }
    var path: WritableKeyPath<Preferences.Values, Bool> {
        switch self {
        case .handShutter: \.handShutter
        case .voiceShutter: \.voiceShutter
        case .mirror: \.mirror
        case .faceGuide: \.faceGuide
        case .motion: \.motion
        case .pet: \.pet
        case .autoSave: \.autoSave
        case .countdownSound: \.countdownSound
        case .music: \.music
        case .haptics: \.haptics
        }
    }
}

/// What 저장 공간 needs from the gallery and the frames. The app fills it in from their stores.
public struct LocalStorage {
    /// Photos in the gallery of every account on this device
    public var photoCount: @MainActor () -> Int
    /// Bytes of the gallery and the frames together
    public var bytes: @MainActor () -> Int
    public var frameCount: @MainActor () -> Int
    /// The part of `bytes` that belongs to the frames
    public var frameBytes: @MainActor () -> Int
    /// Names of the frames that use a bought place
    public var boughtFrames: @MainActor () -> [String]
    public var clearGallery: @MainActor () throws -> Void
    /// Deletes 내 프레임 and their pictures. A frame in use now stays in use.
    public var clearFrames: @MainActor () throws -> Void
    public init(photoCount: @escaping @MainActor () -> Int, bytes: @escaping @MainActor () -> Int, frameCount: @escaping @MainActor () -> Int, boughtFrames: @escaping @MainActor () -> [String],
                clearGallery: @escaping @MainActor () throws -> Void, clearFrames: @escaping @MainActor () throws -> Void, frameBytes: @escaping @MainActor () -> Int = { 0 }) {
        self.photoCount = photoCount; self.bytes = bytes; self.frameCount = frameCount; self.boughtFrames = boughtFrames; self.clearGallery = clearGallery; self.clearFrames = clearFrames; self.frameBytes = frameBytes
    }
}

/// 설정: the list with its current values, and every page that is not a model of its own (계정: `AccountParts`, 요금제: `PlansModel`).
@MainActor @Observable public final class SettingsModel {
    /// One stored value, shown here and in the camera.
    public let preferences: Preferences
    /// The open page. iPad and Mac start with 계정, iPhone with the list (nil).
    public var page: SettingsPage?
    /// The list and the page stand side by side (iPad, Mac): then nothing is pushed.
    public var isBesideList = false
    /// "1.0.0 (1)"
    public let version: String
    public private(set) var photoCount = 0
    public private(set) var frameCount = 0
    /// "12MB"
    public private(set) var usedSpace = ""
    /// "128장 · 412MB"
    public private(set) var photosText = ""
    /// "5개 · 9MB"
    public private(set) var framesText = ""

    @ObservationIgnored private let account: AccountParts
    @ObservationIgnored private let storage: LocalStorage
    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let canVibrate: Bool

    /// `canVibrate`: true on iPhone only; elsewhere 찍힐 때 진동 is not offered.
    public init(preferences: Preferences, account: AccountParts, storage: LocalStorage, system: any SystemDevice, announcer: any Announcer, version: String, canVibrate: Bool) {
        self.preferences = preferences; self.account = account; self.storage = storage; self.system = system; self.announcer = announcer; self.version = version; self.canVibrate = canVibrate
        refresh()
    }
    /// Counts again. Call it whenever 설정 or 저장 공간 appears.
    public func refresh() {
        photoCount = storage.photoCount(); frameCount = storage.frameCount()
        let all = storage.bytes(), frames = storage.frameBytes()
        usedSpace = AppText.size(all)
        photosText = L("{0}장", grouped(photoCount)) + (photoCount > 0 ? " · " + AppText.size(all - frames) : "")
        framesText = L("{0}개", frameCount) + (frameCount > 0 ? " · " + AppText.size(frames) : "")
    }

    // MARK: The list

    /// The value at the right of a row; "" when the page has no single one.
    public func value(_ page: SettingsPage) -> String {
        switch page {
        case .account: account.account.isSignedIn ? account.displayName : ""
        case .plan: account.offers.currentName
        case .shooting: Self.timerText(preferences.values.timer)
        case .saving: preferences.values.saveFormat == .png ? "PNG" : "JPG"
        case .sound: ""
        case .language: preferences.language.name
        case .storage: L("{0}장", grouped(photoCount))
        case .info: version
        }
    }

    // MARK: Options

    /// "수동", "5초"
    public static func timerText(_ seconds: Int) -> String { seconds == 0 ? L("수동") : L("{0}초", seconds) }
    public static func name(_ pose: Preferences.PoseHelp) -> String { switch pose { case .off: L("끄기"); case .guide: L("따라 하기"); case .mission: L("미션") } }
    /// "PNG" with "선명하게", "JPG" with "용량이 작게"
    public static func note(_ format: Preferences.SaveFormat) -> String { format == .png ? L("선명하게") : L("용량이 작게") }
    /// The engine writes its ready-made words in Korean or English only.
    public static var languageNote: String {
        let note = L("사진에 직접 적은 글자는 바뀌지 않아요."), language = Localizer.shared.language
        return language == .ko || language == .en ? note : note + " " + L("사진에 들어가는 기본 문구는 영어로 나와요.")
    }

    public func switches(_ group: OptionSwitch.Group) -> [OptionSwitch] { OptionSwitch.allCases.filter { $0.group == group && ($0 != .haptics || canVibrate) } }
    public func isOn(_ option: OptionSwitch) -> Bool { preferences.values[keyPath: option.path] }
    /// 손짓, 말 and 바로 저장 need a permission; the camera and the finish screen ask for it when it is used, not here.
    public func set(_ option: OptionSwitch, _ on: Bool) { preferences.values[keyPath: option.path] = on }

    // MARK: 저장 공간

    /// 갤러리 비우기. Off while `photoCount` is 0.
    public func clearGallery() async {
        refresh()
        guard photoCount > 0 else { return }
        let question = Question(L("갤러리 사진 {0}장을 모두 지울까요?", grouped(photoCount)),
                                message: L("이 기기에 보관된 모든 계정의 갤러리 사진을 지워요. 되돌릴 수 없어요. 사진첩에 저장한 사진은 그대로 남아요."), action: L("모두 지우기"))
        guard await announcer.ask(question) else { return }
        clear(storage.clearGallery, L("갤러리를 비웠어요"))
    }
    /// 내 프레임 모두 지우기. Bought frames are named in the question; their places can be used again.
    public func clearFrames() async {
        refresh()
        guard frameCount > 0 else { return }
        var text = L("내 프레임 목록과 프레임 그림을 지워요. 지금 쓰고 있는 프레임은 그대로예요.")
        let bought = storage.boughtFrames()
        if !bought.isEmpty { text += "\n" + L("구매한 프레임도 지워져요: {0}. 구매한 자리는 남아서 새 프레임을 저장할 수 있어요.", bought.joined(separator: ", ")) }
        guard await announcer.ask(Question(L("저장한 프레임 {0}개를 지울까요?", frameCount), message: text, action: L("모두 지우기"))) else { return }
        clear(storage.clearFrames, L("저장한 프레임을 지웠어요"))
    }
    private func clear(_ work: () throws -> Void, _ done: String) {
        do { try work(); announcer.say(done) } catch { announcer.say(L("지우지 못했어요. 잠시 뒤 다시 해 주세요.")) }
        refresh()
    }

    // MARK: 정보

    public enum InfoLink: CaseIterable, Sendable {
        case support, permissions, about, privacy, terms
        public var name: String {
            switch self {
            case .support: L("고객 지원")
            case .permissions: L("앱 권한")
            case .about: L("Moment Cut 소개")
            case .privacy: L("개인정보처리방침")
            case .terms: L("이용약관")
            }
        }
    }
    public func open(_ link: InfoLink) {
        switch link {
        case .support: system.open(AppConfig.page("support.html"))
        case .permissions: system.openAppSettings()
        case .about: system.open(AppConfig.page("about.html"))
        case .privacy: system.open(AppConfig.page("privacy.html"))
        case .terms: system.open(AppConfig.page("terms.html"))
        }
    }
}
