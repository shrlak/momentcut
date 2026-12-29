#if canImport(SwiftUI) && (os(iOS) || os(macOS))
import Foundation
import MomentFeatures
import MomentServices
#if os(iOS)
import UIKit
#endif

extension Devices {
    /// The real device. What is still a stand-in is marked: it does nothing yet.
    @MainActor public static var live: Devices {
        let store = DefaultsStore(), manager = FileManager.default
        let files = FileStore(root: manager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("MomentCut"))
        let cache = FileStore(root: manager.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("MomentCut"))
        let sound = LiveSound(), info = Bundle.main.infoDictionary ?? [:]
        let vibrates = { Preferences(store: store, localizer: Localizer()).values.haptics }
        return Devices(
            transport: URLSessionTransport(), store: store, secrets: Keychain(), files: files, cache: cache, connection: LiveConnection(),
            images: LiveImages(), keepsakeDrawing: LiveKeepsakeDrawing(), eventDrawing: .live, frameDrawing: .live, relayDrawing: .live,
            duoPainter: PreviewDuoPainter(), // stand-in
            system: LiveSystem(vibrates: vibrates), sharing: LiveSharing(), photos: LivePhotos(),
            printer: PreviewPrinter(), // stand-in
            sound: sound, music: sound, loginPage: LiveLogin(),
            appStore: PreviewStoreDevice(), recorder: PreviewRecorder(), player: PreviewPlayer(), reminders: PreviewReminders(), // stand-ins
            kiosk: LiveKiosk(),
            network: PreviewNetwork(), cutCamera: PreviewCutCamera(), // stand-ins
            version: "\(info["CFBundleShortVersionString"] ?? "1.0") (\(info["CFBundleVersion"] ?? "1"))", canVibrate: Self.isPhone, platform: Self.platformName)
    }
    #if os(macOS)
    private static let platformName = "macos"
    private static let isPhone = false
    #else
    private static let platformName = "ios"
    @MainActor private static var isPhone: Bool { UIDevice.current.userInterfaceIdiom == .phone }
    #endif
}

extension Makers {
    @MainActor public static var live: Makers {
        var makers = Makers.preview
        #if os(macOS)
        let usesTouch = false
        #else
        let usesTouch = true
        #endif
        makers.shooting = ShootModel.maker(camera: LiveCamera(), hand: PreviewHand(), voice: PreviewVoice(), usesTouch: usesTouch) // hand and voice are stand-ins
        let parts = EditParts(devices: .preview) // stand-ins: person in a photo, video files, place, motion
        makers.edit = parts.edit; makers.finish = parts.finish
        return makers
    }
}
#endif
