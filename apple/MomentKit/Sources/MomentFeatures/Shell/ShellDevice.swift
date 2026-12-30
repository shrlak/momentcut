import Foundation
import MomentEngine
import MomentServices

// What the frame of the app needs from the device: background music and the network. The stand-ins at the end are for tests and previews.

/// Plays the background music. Make one `MusicSynth` and one `AVAudioSourceNode` for the whole app; the camera sounds use the same synth, so the
/// class that is the `SoundDevice` is also this one: the functions have the same names.
@MainActor public protocol MusicDevice: AnyObject {
    /// `MusicSynth.play(songs, fade: fade)`; starts the audio engine when it stands still.
    /// `AVAudioSession` category `.ambient`: the ringer switch silences it. Never stops another app's music.
    func play(_ songs: [Song], fade: Double)
    /// `MusicSynth.stop(fade: 0.4)`; pauses the audio engine afterwards, so that it costs no battery.
    func stopMusic()
    /// The person's own music plays (`secondaryAudioShouldBeSilencedHint`): ours stays quiet. Call `AmbienceModel.update()` when it changes.
    var otherMusicPlays: Bool { get }
}

/// Says whether there is a network.
@MainActor public protocol ConnectionDevice: AnyObject {
    /// `NWPathMonitor`: the current path is `.satisfied`. True until the monitor has answered.
    var isOnline: Bool { get }
    /// Called on the main actor after every change of `isOnline`.
    var onChange: (() -> Void)? { get set }
}

/// Something the person has to allow. The question itself comes from the system, with the text in Info.plist; it is asked when the
/// function is used for the first time, never at the start of the app.
public enum AppPermission: CaseIterable, Sendable {
    case camera, microphone, speech, photos, location, notifications, calendar

    /// Said when it is off. The button beside it is "설정 열기".
    public var deniedText: String {
        switch self {
        case .camera: L("카메라 권한이 꺼져 있어요. 설정 › Moment Cut에서 카메라를 켜 주세요.")
        case .microphone: L("마이크 권한이 꺼져 있어요. 설정 › Moment Cut에서 마이크를 켜 주세요.")
        case .speech: L("음성 인식 권한이 꺼져 있어요. 설정 › Moment Cut에서 음성 인식을 켜 주세요.")
        case .photos: L("설정 › Moment Cut에서 사진 권한을 켜 주세요.")
        case .location: L("위치 권한이 꺼져 있어요. 설정 › Moment Cut에서 위치를 켜 주세요.")
        case .notifications: L("알림이 꺼져 있어요. 설정 › Moment Cut에서 알림을 켜 주세요.")
        case .calendar: L("설정 › Moment Cut에서 캘린더 권한을 켜 주세요.")
        }
    }
    public static var button: String { L("설정 열기") }
    /// Names of the texts in Info.plist. All of them are in apple/Config/Info.plist, except the calendar's, which is still missing there.
    public var infoKeys: [String] {
        switch self {
        case .camera: ["NSCameraUsageDescription"]
        case .microphone: ["NSMicrophoneUsageDescription"]
        case .speech: ["NSSpeechRecognitionUsageDescription"]
        case .photos: ["NSPhotoLibraryAddUsageDescription", "NSPhotoLibraryUsageDescription"]
        case .location: ["NSLocationWhenInUseUsageDescription"]
        case .notifications: []
        case .calendar: ["NSCalendarsWriteOnlyAccessUsageDescription"]
        }
    }
}

// MARK: Stand-ins

@MainActor public final class PreviewMusic: MusicDevice {
    /// Ids of the first song of every `play`, "stop" for a stop.
    public private(set) var log: [String] = []
    public var otherMusicPlays = false
    public init() {}
    public func play(_ songs: [Song], fade: Double) { log.append(songs.first?.id ?? "") }
    public func stopMusic() { log.append("stop") }
}

@MainActor public final class PreviewConnection: ConnectionDevice {
    public var isOnline: Bool { didSet { onChange?() } }
    public var onChange: (() -> Void)?
    public init(isOnline: Bool = true) { self.isOnline = isOnline }
}
