import Foundation
import MomentEngine
import MomentServices

// Stand-ins for tests and Xcode previews.

@MainActor public final class PreviewAnnouncer: Announcer {
    public private(set) var said: [String] = []
    public private(set) var asked: [Question] = []
    /// The answer to every question.
    public var answer = true
    public init() {}
    public func say(_ text: String) { said.append(text) }
    public func ask(_ question: Question) async -> Bool { asked.append(question); return answer }
}

@MainActor public final class PreviewPlanGate: PlanGate {
    public var open: Set<Feature>
    public private(set) var required: [Feature] = []
    public init(open: Set<Feature> = Set(Feature.allCases)) { self.open = open }
    public func isOpen(_ feature: Feature) -> Bool { open.contains(feature) }
    public func require(_ feature: Feature) async -> Bool { required.append(feature); return open.contains(feature) }
}

/// Keeps pictures as labelled bytes; enough to follow a photo through the function code without a real decoder.
public struct PreviewImageTools: ImageTools {
    public init() {}
    public func decode(_ data: Data) -> (any CanvasImage)? { data.isEmpty ? nil : StubImage(String(decoding: data, as: UTF8.self), 1280, 960) }
    public func jpeg(_ image: any CanvasImage, quality: Double) -> Data? { Data("jpeg:\((image as? StubImage)?.name ?? "picture")".utf8) }
    public func png(_ image: any CanvasImage) -> Data? { Data("png:\((image as? StubImage)?.name ?? "picture")".utf8) }
    public func fitted(_ image: any CanvasImage, side: Int) -> any CanvasImage { image }
    public func pixels(_ image: any CanvasImage) -> PixelData { PixelData(width: Int(image.pixelWidth), height: Int(image.pixelHeight)) }
    public func image(_ pixels: PixelData) -> any CanvasImage { StubImage("pixels", Double(pixels.width), Double(pixels.height)) }
}

// MARK: device

@MainActor public final class PreviewSystem: SystemDevice {
    public var copies = true
    public private(set) var copied: [String] = [], opened: [URL] = [], settingsOpened = 0
    /// The reasons why the screen stays on.
    public private(set) var awake: Set<String> = []
    public private(set) var taps: [DeviceTap] = []
    public init() {}
    public func copy(_ text: String) -> Bool { if copies { copied.append(text) }; return copies }
    public func open(_ url: URL) { opened.append(url) }
    public func openAppSettings() { settingsOpened += 1 }
    public func keepAwake(_ on: Bool, reason: String) { if on { awake.insert(reason) } else { awake.remove(reason) } }
    public func tap(_ kind: DeviceTap) { taps.append(kind) }
}

@MainActor public final class PreviewSharing: SharingDevice {
    public private(set) var shared: [ShareContent] = []
    public private(set) var kept: [[OutgoingFile]] = []
    /// What the files of the last share sheet or save dialog contained; the files themselves may be deleted by now.
    public private(set) var contents: [Data] = []
    public var savesWithDialog = false
    public var shareResult = ShareResult.shared, keeps = true, keepFails = false
    public init() {}
    public func share(_ content: ShareContent) async -> ShareResult { shared.append(content); read(content.files); return shareResult }
    public func keep(_ files: [OutgoingFile]) async throws -> Bool { if keepFails { throw APIError("disk") }; if keeps { kept.append(files); read(files) }; return keeps }
    private func read(_ files: [OutgoingFile]) { contents = files.map { (try? Data(contentsOf: $0.url)) ?? Data() } }
}

@MainActor public final class PreviewPhotos: PhotosDevice {
    public var access: PhotosAccess
    /// What the person answers when asked.
    public var answer = PhotosAccess.allowed
    public var fails = false, albumWorks = true
    public private(set) var added: [(files: [OutgoingFile], album: String?)] = []
    public init(access: PhotosAccess = .allowed) { self.access = access }
    public func requestAccess() async -> PhotosAccess { access = answer; return access }
    public func add(_ files: [OutgoingFile], album: String?) async throws -> Bool { if fails { throw APIError("photos") }; added.append((files, album)); return album != nil && albumWorks }
}

@MainActor public final class PreviewPrinter: PrinterDevice {
    public private(set) var strips: [(job: StripPrintJob, printer: String?)] = [], jobs: [PrintJob] = []
    /// `prints`: the person does not close the window. `printer`: the one that is picked.
    public var prints = true, fails = false, printer: String?
    public init() {}
    public func print(_ picture: any CanvasImage, _ job: StripPrintJob, printer: String?) async throws -> Bool { if fails { throw APIError("printer") }; if prints { strips.append((job, printer)) }; return prints }
    public func print(_ job: PrintJob) async throws -> Bool { if fails { throw APIError("printer") }; if prints { jobs.append(job) }; return prints }
    public func pickPrinter() async -> String? { printer }
}

@MainActor public final class PreviewSound: SoundDevice {
    /// "beep", "beep high", "shutter", "chime", "whistle 0.8"
    public private(set) var played: [String] = []
    public init() {}
    public func beep(last: Bool) { played.append(last ? "beep high" : "beep") }
    public func shutter() { played.append("shutter") }
    public func chime() { played.append("chime") }
    public func call(_ sound: PetSound, volume: Double) -> Bool { played.append("\(sound.rawValue) \(volume)"); return true }
}
