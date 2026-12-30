import Foundation
import MomentEngine
import MomentServices

/// Everything the app needs from the device, in one place. The app fills it once at the start; `Devices.preview` fills it with stand-ins and sample content.
public struct Devices {
    // Network and storage
    /// `URLSessionTransport()`
    public var transport: any HTTPTransport
    /// `DefaultsStore()`
    public var store: any KeyValueStore
    /// The keychain (`kSecClassGenericPassword`, `kSecAttrAccessibleAfterFirstUnlock`), one entry for each key
    public var secrets: any SecretStore
    /// Application Support: photos, frames, event albums, time capsules
    public var files: FileStore
    /// Caches: pictures of shared albums, which can be loaded again
    public var cache: FileStore
    public var connection: any ConnectionDevice

    // Pictures
    public var images: any ImageTools
    public var keepsakeDrawing: any KeepsakeDrawing
    public var eventDrawing: EventDrawing
    public var frameDrawing: FrameDrawing
    public var relayDrawing: RelayDrawing
    public var duoPainter: any DuoPainter

    // Hardware and system windows
    public var system: any SystemDevice
    public var sharing: any SharingDevice
    public var photos: any PhotosDevice
    public var printer: any PrinterDevice
    public var sound: any SoundDevice
    public var music: any MusicDevice
    public var loginPage: any LoginDevice
    public var appStore: any StoreDevice
    public var recorder: any RecorderDevice
    public var player: any PlayerDevice
    public var reminders: any ReminderDevice
    public var kiosk: any KioskDevice
    public var network: any PeerNetwork
    public var cutCamera: any CutCamera

    /// "1.0 (12)"
    public var version: String
    /// Only an iPhone vibrates.
    public var canVibrate: Bool
    /// "ios" or "macos"; the server notes it for a purchase
    public var platform: String
    /// The preferred languages of the device, the first one first: "ko-KR"
    public var deviceLanguages: [String]

    public init(transport: any HTTPTransport, store: any KeyValueStore, secrets: any SecretStore, files: FileStore, cache: FileStore, connection: any ConnectionDevice,
                images: any ImageTools, keepsakeDrawing: any KeepsakeDrawing, eventDrawing: EventDrawing, frameDrawing: FrameDrawing, relayDrawing: RelayDrawing, duoPainter: any DuoPainter,
                system: any SystemDevice, sharing: any SharingDevice, photos: any PhotosDevice, printer: any PrinterDevice, sound: any SoundDevice, music: any MusicDevice,
                loginPage: any LoginDevice, appStore: any StoreDevice, recorder: any RecorderDevice, player: any PlayerDevice, reminders: any ReminderDevice, kiosk: any KioskDevice,
                network: any PeerNetwork, cutCamera: any CutCamera, version: String, canVibrate: Bool, platform: String = "ios",
                deviceLanguages: [String] = Locale.preferredLanguages) {
        self.transport = transport; self.store = store; self.secrets = secrets; self.files = files; self.cache = cache; self.connection = connection
        self.images = images; self.keepsakeDrawing = keepsakeDrawing; self.eventDrawing = eventDrawing; self.frameDrawing = frameDrawing; self.relayDrawing = relayDrawing; self.duoPainter = duoPainter
        self.system = system; self.sharing = sharing; self.photos = photos; self.printer = printer; self.sound = sound; self.music = music
        self.loginPage = loginPage; self.appStore = appStore; self.recorder = recorder; self.player = player; self.reminders = reminders; self.kiosk = kiosk
        self.network = network; self.cutCamera = cutCamera
        self.version = version; self.canVibrate = canVibrate; self.platform = platform; self.deviceLanguages = deviceLanguages
    }
}

/// How the models are made that belong to 촬영, 꾸미기, 완성 and 프레임 스튜디오.
///
/// `shooting` is called once, the others each time their screen opens. All of them get the app model and take from it what they need
/// (`app.keeper`, `app.recovery`, `app.maker` …). They must not use `app.shooting` while `shooting` itself is being made, nor `app.duo` or `app.remoteHost`,
/// which need it; later they may.
@MainActor public struct Makers {
    public var shooting: (AppModel) -> any ShootingPart
    public var edit: (AppModel) -> any WorkModel
    public var finish: (AppModel) -> any WorkModel
    public var studio: (AppModel, FramesModel.StudioRequest) -> any WorkModel
    /// 날짜·날씨 도장, for 설정 › 사진과 저장. The same model as in 꾸미기.
    public var stamp: (AppModel) -> StampModel
    public init(shooting: @escaping (AppModel) -> any ShootingPart, edit: @escaping (AppModel) -> any WorkModel, finish: @escaping (AppModel) -> any WorkModel,
                studio: @escaping (AppModel, FramesModel.StudioRequest) -> any WorkModel, stamp: ((AppModel) -> StampModel)? = nil) {
        self.shooting = shooting; self.edit = edit; self.finish = finish; self.studio = studio
        self.stamp = stamp ?? { EditParts(devices: .preview).stamp($0) }
    }
    /// The real four. The devices are those that only 촬영, 꾸미기 and 완성 use; `usesTouch`: iPhone and iPad.
    public init(camera: any CameraDevice, hand: any HandDevice, voice: any VoiceDevice, usesTouch: Bool, edit devices: EditDevices, clock: TogetherClock = .real, sleep: @escaping EventSleep = eventSleep) {
        let parts = EditParts(devices: devices, clock: clock, sleep: sleep)
        self.init(shooting: ShootModel.maker(camera: camera, hand: hand, voice: voice, usesTouch: usesTouch, sleep: sleep), edit: parts.edit, finish: parts.finish,
                  studio: StudioModel.maker(art: devices.stickers), stamp: parts.stamp)
    }
    /// Stand-ins for all four.
    public static var preview: Makers { Makers(shooting: { _ in PreviewShooting() }, edit: { _ in PreviewWork() }, finish: { _ in PreviewWork() }, studio: { _, _ in PreviewWork() }) }
}
