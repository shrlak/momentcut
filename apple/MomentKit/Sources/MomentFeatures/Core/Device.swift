import Foundation
import MomentEngine
import MomentServices

// Every function of the device that more than one part of the app uses. There is exactly one protocol for each of them, and one
// implementation in MomentPlatform; the stand-ins for tests and previews are in Stand-ins.swift.
//
// Functions that only one part uses stay with that part: login and App Store (Account/AccountDevice.swift), kiosk (Event/EventDevice.swift),
// microphone, player and reminders (Keepsakes/KeepsakesDevice.swift), connections between devices (Together/TogetherDevice.swift), camera, hand signs
// and speech (Shoot/ShootDevice.swift), music and network (Shell/ShellDevice.swift).

// MARK: System

/// What the finger feels.
public enum DeviceTap: Equatable, Sendable {
    /// shutter pressed
    case press
    /// next number of the countdown
    case count
    /// a photo was taken
    case shot
}

/// Clipboard, web pages, settings, screen and vibration.
@MainActor public protocol SystemDevice: AnyObject {
    /// Puts text on the clipboard (`UIPasteboard.general.string`, `NSPasteboard.general`). false when it did not work.
    func copy(_ text: String) -> Bool
    /// Opens a web page: `SFSafariViewController` on iPhone and iPad, the browser on the Mac.
    func open(_ url: URL)
    /// The app's page in the system settings (`UIApplication.openSettingsURLString`); on the Mac
    /// "x-apple.systempreferences:com.apple.preference.security".
    func openAppSettings()
    /// Keeps the screen on until the same `reason` is switched off. It may go dark only when no reason is left:
    /// `isIdleTimerDisabled`, on the Mac `ProcessInfo.beginActivity(.idleDisplaySleepDisabled)`.
    func keepAwake(_ on: Bool, reason: String)
    /// Does nothing when 진동 is off, or on a device without it.
    func tap(_ kind: DeviceTap)
}

// MARK: Sharing and files

public struct ShareContent: Equatable, Sendable {
    public var files: [OutgoingFile] = []
    public var title = "Moment Cut"
    public var text = ""
    public var url: URL?
    public init(files: [OutgoingFile] = [], title: String = "Moment Cut", text: String = "", url: URL? = nil) { self.files = files; self.title = title; self.text = text; self.url = url }
}
public enum ShareResult: Equatable, Sendable { case shared, cancelled, failed }

@MainActor public protocol SharingDevice: AnyObject {
    /// How people save a file here: true on the Mac (a save dialog), false on iPhone and iPad (the share sheet, which also has "이미지 저장" and Files).
    var savesWithDialog: Bool { get }
    /// Shows one share sheet with everything in `content` and answers when it has closed: `UIActivityViewController` (from its
    /// `completionWithItemsHandler`; `completed == false` without an error is `.cancelled`), `NSSharingServicePicker` on the Mac.
    /// Files go in as file URLs so that their names are kept; `title` is the subject.
    func share(_ content: ShareContent) async -> ShareResult
    /// Lets the person choose a place and writes the files there under their names, byte for byte: `UIDocumentPickerViewController(forExporting:asCopy: true)`;
    /// on the Mac `NSSavePanel` for one file and a folder choice for several. true = written, false = closed without saving; throws when writing failed.
    func keep(_ files: [OutgoingFile]) async throws -> Bool
}

extension SharingDevice {
    /// Hands over files the person asked to save, in the way that is usual on the device.
    func deliver(_ files: [OutgoingFile], title: String = "Moment Cut") async -> ShareResult {
        guard savesWithDialog else { return await share(ShareContent(files: files, title: title)) }
        do { return try await keep(files) ? .shared : .cancelled } catch { return .failed }
    }
}

// MARK: Photos

public enum PhotosAccess: Equatable, Sendable {
    case notAsked
    /// Everything may be read and written: new photos go into the album.
    case allowed
    /// Only adding is allowed, or only chosen photos can be seen. Photos are saved, but an album cannot be used.
    case limited
    /// Refused, or blocked by a profile or Screen Time.
    case denied
}

/// Models do not use it themselves: `PhotoSaver` asks for permission and says how it went.
@MainActor public protocol PhotosDevice: AnyObject {
    /// `.readWrite` .authorized → `.allowed`; .limited → `.limited`; .denied or .restricted, but `.addOnly` authorized → `.limited`;
    /// both refused → `.denied`; .notDetermined → `.notAsked`. Never asks.
    var access: PhotosAccess { get }
    /// Asks once, with `PHPhotoLibrary.requestAuthorization(for: .readWrite)` (the album needs it), and answers like `access`.
    /// When the person refuses that, do not ask a second time.
    func requestAccess() async -> PhotosAccess
    /// Adds files in one `performChanges` with `PHAssetCreationRequest`: MIME type "image/…" as `.photo`, "video/…" as `.video`, with
    /// `originalFilename` = the file's name, in this order. `album` is nil or the exact title of an album: use the first album with this title,
    /// create it when there is none. If only the album part fails, save the files without it and answer false. Throws when nothing was saved.
    func add(_ files: [OutgoingFile], album: String?) async throws -> Bool
}

// MARK: Printing

/// Finished pages.
public struct PrintJob: Equatable, Sendable {
    public var pdf: OutgoingFile
    /// Size of the paper in inches; the pages fill it without margins.
    public var width: Double
    public var height: Double
    /// Folded cards: two-sided, turned over the short edge, otherwise the inside stands on its head.
    public var isTwoSided: Bool
}

/// `UIPrintInteractionController`, on the Mac `NSPrintOperation`. Both functions answer true when it was sent to a printer and false when the
/// person closed the window, and throw when printing could not start.
@MainActor public protocol PrinterDevice: AnyObject {
    /// Prints one sheet with a strip as `job` says: white paper, no margins, photo quality, the picture once in every rectangle of `job.copies`.
    /// `printer` is what `pickPrinter` answered: then print without a window (`print(to:)`), otherwise show the system's print window.
    func print(_ picture: any CanvasImage, _ job: StripPrintJob, printer: String?) async throws -> Bool
    /// Prints a PDF, with the print window: `duplex = .shortEdge` or `.none`, orientation landscape when it is wider than high.
    func print(_ job: PrintJob) async throws -> Bool
    /// Lets the person pick a printer once (`UIPrinterPickerController`, answer its URL as text; Mac: the printer's name). nil when closed.
    func pickPrinter() async -> String?
}

// MARK: Sounds

/// Short sounds that do not belong to a film. Ambient audio session: silent when the phone is on silent, other music goes on.
/// Whether a sound is wanted at all (카운트다운 소리, 셔터 소리) is decided before.
@MainActor public protocol SoundDevice: AnyObject {
    /// One second of the countdown: `MusicSynth.countdown`, 880 Hz, and 1320 Hz for the `last` one.
    func beep(last: Bool)
    /// `MusicSynth.shutter`. Does nothing where the system makes its own shutter sound with the photo.
    func shutter()
    /// Calls a pet: `MusicSynth.play(sound, volume:)`; never `.mix`. Heard with the silent switch on as well (`.playback`, mixing with others), because
    /// the person turned it on to be heard. False: no sound could be made.
    @discardableResult func call(_ sound: PetSound, volume: Double) -> Bool
    /// A gift is open: four sine tones 1046.5, 1318.5, 1568 and 2093 Hz, each 0.09 s after the one before; each rises to 0.18 in 0.02 s and
    /// fades until 0.7 s.
    func chime()
}
