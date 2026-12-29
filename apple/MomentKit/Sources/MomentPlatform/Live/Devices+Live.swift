#if canImport(SwiftUI) && (os(iOS) || os(macOS))
import Foundation
import MomentFeatures
import MomentServices
#if os(iOS)
import UIKit
#endif

extension Devices {
    /// The real device.
    @MainActor public static var live: Devices {
        let store = DefaultsStore(), manager = FileManager.default
        let files = FileStore(root: manager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("MomentCut"))
        let cache = FileStore(root: manager.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("MomentCut"))
        let sound = LiveSound(), info = Bundle.main.infoDictionary ?? [:]
        let vibrates = { Preferences(store: store, localizer: Localizer()).values.haptics }
        return Devices(
            transport: URLSessionTransport(), store: store, secrets: Keychain(), files: files, cache: cache, connection: LiveConnection(),
            images: LiveImages(), keepsakeDrawing: LiveKeepsakeDrawing(), eventDrawing: .live, frameDrawing: .live, relayDrawing: .live,
            duoPainter: LiveDuoPainter(),
            system: LiveSystem(vibrates: vibrates), sharing: LiveSharing(), photos: LivePhotos(),
            printer: LivePrinter(),
            sound: sound, music: sound, loginPage: LiveLogin(),
            appStore: LiveStore(), recorder: LiveRecorder(), player: LivePlayer(), reminders: LiveReminders(),
            kiosk: LiveKiosk(),
            network: peers, cutCamera: LiveCutCamera(),
            version: "\(info["CFBundleShortVersionString"] ?? "1.0") (\(info["CFBundleVersion"] ?? "1"))", canVibrate: Self.isPhone, platform: Self.platformName)
    }
    /// Friends, remotes and guests connect with the package WebRTC. Until it is part of the app nobody can be reached.
    #if canImport(WebRTC)
    @MainActor private static var peers: any PeerNetwork { LivePeerNetwork() }
    #else
    @MainActor private static var peers: any PeerNetwork { PreviewNetwork() }
    #endif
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
        #if os(macOS)
        let usesTouch = false
        #else
        let usesTouch = true
        #endif
        let edit = EditDevices(person: LivePersonMask(), video: LiveVideoWriter(), location: LiveLocation(), motion: LiveMotion(), pasteboard: LivePasteboard(), stickers: .engine)
        return Makers(camera: LiveCamera(), hand: LiveHand(), voice: LiveVoice(), usesTouch: usesTouch, edit: edit)
    }
}
#endif
