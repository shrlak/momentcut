#if canImport(SwiftUI) && (os(iOS) || os(macOS))
import AuthenticationServices
import Foundation
import LocalAuthentication
import MomentFeatures
import MomentServices
import Photos
#if os(iOS)
import SafariServices
import UIKit
#else
import AppKit
#endif

/// The window in front, for the system's own windows.
@MainActor enum Front {
    #if os(iOS)
    static var window: UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        return scene?.keyWindow ?? scene?.windows.first
    }
    static var controller: UIViewController? {
        var top = window?.rootViewController
        while let next = top?.presentedViewController, !next.isBeingDismissed { top = next }
        return top
    }
    #else
    static var window: NSWindow? { NSApp.keyWindow ?? NSApp.mainWindow ?? NSApp.windows.first { $0.isVisible } }
    #endif
}

@MainActor public final class LiveSystem: SystemDevice {
    private let vibrates: () -> Bool
    private var reasons: Set<String> = []
    private var activity: (any NSObjectProtocol)?
    /// `vibrates`: the setting 찍힐 때 진동
    public init(vibrates: @escaping () -> Bool) { self.vibrates = vibrates }

    public func copy(_ text: String) -> Bool {
        #if os(iOS)
        UIPasteboard.general.string = text
        return true
        #else
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(text, forType: .string)
        #endif
    }
    public func open(_ url: URL) {
        #if os(iOS)
        if ["http", "https"].contains(url.scheme?.lowercased() ?? ""), let front = Front.controller {
            front.present(SFSafariViewController(url: url), animated: true)
        } else { UIApplication.shared.open(url) }
        #else
        NSWorkspace.shared.open(url)
        #endif
    }
    public func openAppSettings() {
        #if os(iOS)
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        #else
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security") { NSWorkspace.shared.open(url) }
        #endif
    }
    public func keepAwake(_ on: Bool, reason: String) {
        if on { reasons.insert(reason) } else { reasons.remove(reason) }
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = !reasons.isEmpty
        #else
        if reasons.isEmpty { activity.map(ProcessInfo.processInfo.endActivity); activity = nil } else if activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(options: [.idleDisplaySleepDisabled, .userInitiated], reason: "Moment Cut")
        }
        #endif
    }
    public func tap(_ kind: DeviceTap) {
        #if os(iOS)
        guard vibrates() else { return }
        switch kind {
        case .press: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .count: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .shot: UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        }
        #endif
    }
}

// MARK: login

@MainActor public final class LiveLogin: NSObject, LoginDevice, ASWebAuthenticationPresentationContextProviding {
    private var running: ASWebAuthenticationSession?
    public override init() {}
    public func login(at url: URL, callbackScheme: String) async throws -> URL {
        defer { running = nil }
        return try await withCheckedThrowingContinuation { done in
            let session = ASWebAuthenticationSession(url: url, callback: .customScheme(callbackScheme)) { answer, error in
                if let answer { done.resume(returning: answer) } else if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin { done.resume(throwing: CancellationError()) } else {
                    done.resume(throwing: error ?? CancellationError())
                }
            }
            session.presentationContextProvider = self
            running = session
            if !session.start() { done.resume(throwing: ASWebAuthenticationSessionError(.presentationContextInvalid)) }
        }
    }
    public func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor { Front.window ?? ASPresentationAnchor() }
}

// MARK: photos

@MainActor public final class LivePhotos: PhotosDevice {
    public init() {}
    public var access: PhotosAccess {
        switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
        case .authorized: .allowed
        case .limited: .limited
        case .notDetermined: .notAsked
        default: PHPhotoLibrary.authorizationStatus(for: .addOnly) == .authorized ? .limited : .denied
        }
    }
    public func requestAccess() async -> PhotosAccess {
        _ = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return access
    }
    public func add(_ files: [OutgoingFile], album: String?) async throws -> Bool {
        guard let album, access == .allowed else { try await Self.save(files, in: nil); return album == nil }
        do { try await Self.save(files, in: album); return true } catch { try await Self.save(files, in: nil); return false }
    }
    private nonisolated static func save(_ files: [OutgoingFile], in album: String?) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            let made = files.compactMap { file -> PHObjectPlaceholder? in
                let request = PHAssetCreationRequest.forAsset(), options = PHAssetResourceCreationOptions()
                options.originalFilename = file.name
                request.addResource(with: file.type.hasPrefix("video/") ? .video : .photo, fileURL: file.url, options: options)
                return request.placeholderForCreatedAsset
            }
            guard let album else { return }
            let search = PHFetchOptions(); search.predicate = NSPredicate(format: "title = %@", album)
            let target = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: search).firstObject.flatMap { PHAssetCollectionChangeRequest(for: $0) }
                ?? PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: album)
            target.addAssets(made as NSArray)
        }
    }
}

// MARK: event mode

@MainActor public final class LiveKiosk: KioskDevice {
    public init() {}
    public func setKiosk(_ on: Bool) {
        #if os(macOS)
        guard let window = Front.window else { return }
        if on != window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) }
        NSApp.presentationOptions = on ? [.hideDock, .hideMenuBar, .disableProcessSwitching, .disableForceQuit, .disableHideApplication] : []
        #endif
    }
    public var isGuidedAccessOn: Bool {
        #if os(iOS)
        UIAccessibility.isGuidedAccessEnabled
        #else
        true
        #endif
    }
    public func unlockAsOwner(reason: String) async -> Bool { (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false }
}

// MARK: sharing and files

@MainActor public final class LiveSharing: NSObject, SharingDevice {
    public override init() {}
    #if os(iOS)
    public let savesWithDialog = false
    private var closed: ((Bool) -> Void)?

    public func share(_ content: ShareContent) async -> ShareResult {
        guard let front = Front.controller else { return .failed }
        var items: [Any] = content.files.map(\.url)
        if !content.text.isEmpty { items.append(content.text) }
        if let url = content.url { items.append(url) }
        let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
        sheet.setValue(content.title, forKey: "subject")
        sheet.popoverPresentationController?.sourceView = front.view
        sheet.popoverPresentationController?.sourceRect = CGRect(x: front.view.bounds.midX, y: front.view.bounds.midY, width: 0, height: 0)
        sheet.popoverPresentationController?.permittedArrowDirections = []
        return await withCheckedContinuation { done in
            sheet.completionWithItemsHandler = { _, completed, _, error in done.resume(returning: error != nil ? .failed : completed ? .shared : .cancelled) }
            front.present(sheet, animated: true)
        }
    }
    public func keep(_ files: [OutgoingFile]) async throws -> Bool {
        guard let front = Front.controller else { return false }
        let picker = UIDocumentPickerViewController(forExporting: files.map(\.url), asCopy: true)
        picker.delegate = self
        return await withCheckedContinuation { done in
            closed = { done.resume(returning: $0) }
            front.present(picker, animated: true)
        }
    }
    #else
    public let savesWithDialog = true
    private var closed: ((ShareResult) -> Void)?

    public func share(_ content: ShareContent) async -> ShareResult {
        guard let view = Front.window?.contentView else { return .failed }
        var items: [Any] = content.files.map(\.url)
        if !content.text.isEmpty { items.append(content.text) }
        if let url = content.url { items.append(url) }
        let picker = NSSharingServicePicker(items: items)
        picker.delegate = self
        return await withCheckedContinuation { done in
            closed = { [weak self] in self?.closed = nil; done.resume(returning: $0) }
            picker.show(relativeTo: CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1), of: view, preferredEdge: .minY)
        }
    }
    public func keep(_ files: [OutgoingFile]) async throws -> Bool {
        if files.count == 1 {
            let panel = NSSavePanel()
            panel.nameFieldStringValue = files[0].name
            guard await panel.begin() == .OK, let target = panel.url else { return false }
            try Self.copy(files[0].url, to: target)
            return true
        }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false; panel.canChooseDirectories = true; panel.canCreateDirectories = true; panel.prompt = L("저장")
        guard await panel.begin() == .OK, let folder = panel.url else { return false }
        for file in files { try Self.copy(file.url, to: Self.free(folder.appendingPathComponent(file.name))) }
        return true
    }
    /// The save window has asked about replacing already.
    private static func copy(_ from: URL, to target: URL) throws { try Data(contentsOf: from).write(to: target, options: .atomic) }
    /// "strip.png", "strip 2.png": a file that is there already stays.
    private static func free(_ url: URL) -> URL {
        guard FileManager.default.fileExists(atPath: url.path) else { return url }
        let base = url.deletingPathExtension().lastPathComponent, end = url.pathExtension, folder = url.deletingLastPathComponent()
        return (2...).lazy.map { folder.appendingPathComponent("\(base) \($0)").appendingPathExtension(end) }.first { !FileManager.default.fileExists(atPath: $0.path) }!
    }
    #endif
}

#if os(iOS)
extension LiveSharing: UIDocumentPickerDelegate {
    public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { closed?(true); closed = nil }
    public func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { closed?(false); closed = nil }
}
#else
extension LiveSharing: NSSharingServicePickerDelegate, NSSharingServiceDelegate {
    public nonisolated func sharingServicePicker(_ picker: NSSharingServicePicker, didChoose service: NSSharingService?) {
        MainActor.assumeIsolated { if let service { service.delegate = self } else { closed?(.cancelled) } }
    }
    public nonisolated func sharingService(_ service: NSSharingService, didShareItems items: [Any]) { MainActor.assumeIsolated { closed?(.shared) } }
    public nonisolated func sharingService(_ service: NSSharingService, didFailToShareItems items: [Any], error: any Error) {
        MainActor.assumeIsolated { closed?((error as? CocoaError)?.code == .userCancelled ? .cancelled : .failed) }
    }
}
#endif
#endif
