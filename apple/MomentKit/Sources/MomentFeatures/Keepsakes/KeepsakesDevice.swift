import Foundation
import MomentServices

// What the gallery and the keepsakes need from the device. Implemented in MomentPlatform; the stand-ins at the end are for tests and previews.

// MARK: Sharing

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
    /// Puts text on the clipboard. false when it did not work.
    func copy(_ text: String) -> Bool
    /// Lets the person choose a place and writes the files there under their names: `UIDocumentPickerViewController(forExporting:asCopy: true)`;
    /// on the Mac `NSSavePanel` for one file and a folder choice for several. true = written, false = closed without saving; throws when writing failed.
    func keep(_ files: [OutgoingFile]) async throws -> Bool
    /// The app's page in the system settings (`UIApplication.openSettingsURLString`); on the Mac Privacy & Security.
    func openAppSettings()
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

@MainActor public protocol PhotosDevice: AnyObject {
    /// `.readWrite` .authorized → `.allowed`; .limited → `.limited`; .denied or .restricted, but `.addOnly` authorized → `.limited`;
    /// both refused → `.denied`; .notDetermined → `.notAsked`. Never asks.
    var access: PhotosAccess { get }
    /// Asks once, with `PHPhotoLibrary.requestAuthorization(for: .readWrite)` (the album needs it), and answers like `access`.
    /// When the person refuses that, do not ask a second time.
    func requestAccess() async -> PhotosAccess
    /// Adds files in one `performChanges` with `PHAssetCreationRequest`: MIME type "image/…" as `.photo`, "video/…" as `.video`, with
    /// `originalFilename` = the file's name. `album` is nil or the exact title of an album: use the first album with this title,
    /// create it when there is none. If only the album part fails, save the files without it and answer false. Throws when nothing was saved.
    func add(_ files: [OutgoingFile], album: String?) async throws -> Bool
}

// MARK: Recording and playing

public enum RecorderProblem: Error, Equatable, Sendable { case denied, noDevice, failed }

public struct Recording: Equatable, Sendable {
    public var data: Data
    /// "audio/mp4" or "video/mp4". The server refuses "audio/x-m4a" and "video/quicktime".
    public var mime: String
    public var milliseconds: Int
    public init(data: Data, mime: String, milliseconds: Int) { self.data = data; self.mime = mime; self.milliseconds = milliseconds }
}

@MainActor public protocol RecorderDevice: AnyObject {
    /// Asks for the microphone (and camera) when needed, then records. Returns when recording has really begun.
    /// Voice: mono AAC, 32 kbit/s, 44.1 kHz, `AVAudioSession` category playAndRecord, mode voiceChat (echo and noise removal), file type `.m4a`.
    /// Video: front camera, 640×480, 24 frames, H.264 at 600 kbit/s with 32 kbit/s AAC, file type `.mp4` (not `.mov`), `shouldOptimizeForNetworkUse`.
    /// The preview is mirrored and silent, the recording is not mirrored. If the booth's camera runs, take it over and give it back afterwards.
    /// A phone call or another app may end a recording early; `stop()` then still answers what was recorded.
    /// Throws `RecorderProblem`.
    func start(_ kind: MessageKind) async throws
    /// Loudness right now, 0…1 (highest sample / 0.55, not more than 1), for the level display.
    var level: Double { get }
    /// Stops and answers the finished file, nil when nothing was recorded.
    func stop() async -> Recording?
    /// Stops and forgets.
    func cancel()
}

/// Plays one recording at a time. Apple's players cannot play WebM and Ogg, which other phones send; for those use a `WKWebView` with
/// a <video playsinline> element. The view that shows the picture of a video comes from the same object in MomentPlatform.
@MainActor public protocol PlayerDevice: AnyObject {
    /// Prepares a recording without starting it. Throws when it cannot be played on this device.
    func load(_ data: Data, mime: String) async throws
    /// Plays aloud even when the phone is on silent (category playback). false when the system refused.
    func play() -> Bool
    func pause()
    /// Goes back to the start and stops.
    func unload()
    /// Seconds from the start.
    var position: Double { get }
    /// Called when the end was reached; the position is then 0 again.
    var onEnd: (() -> Void)? { get set }
}

// MARK: Time capsules

public enum CalendarResult: Equatable, Sendable { case added, cancelled, denied, failed }

public struct Reminder: Equatable, Sendable {
    public var id: String
    public var title: String
    public var body: String
    public var url: URL
    /// The notification comes at 10:00 on this day, wherever the person is then.
    public var day: Day
}

@MainActor public protocol ReminderDevice: AnyObject {
    /// Asks for notifications when that was not done yet (`UNUserNotificationCenter`, alert and sound). false when they are off.
    func allowNotifications() async -> Bool
    /// Replaces ALL reminders of time capsules by these, in this order: `UNCalendarNotificationTrigger` with year, month, day and hour 10,
    /// no time zone, identifier = id, `userInfo["url"]` = url. The system keeps 64 in all; the app sends at most 40. Never asks for permission.
    func schedule(_ reminders: [Reminder]) async
    /// Puts an all-day event with an alarm at `alarmHour` into the calendar: `EKEventStore.requestWriteOnlyAccessToEvents`, availability
    /// free, `EKAlarm(relativeOffset: alarmHour * 3600)`, url and notes as given.
    func addToCalendar(_ event: CalendarEvent) async -> CalendarResult
}

// MARK: Printing

public struct PrintJob: Equatable, Sendable {
    public var pdf: OutgoingFile
    /// Size of the paper in inches; the pages fill it without margins.
    public var width: Double
    public var height: Double
    /// Folded cards: two-sided, turned over the short edge, otherwise the inside stands on its head.
    public var isTwoSided: Bool
}

@MainActor public protocol CardPrinterDevice: AnyObject {
    /// The system's print dialog: `UIPrintInteractionController` (`duplex = .shortEdge` or `.none`, orientation landscape), `NSPrintOperation` on the Mac.
    /// true = sent to a printer, false = closed; throws when printing failed.
    func print(_ job: PrintJob) async throws -> Bool
}

// MARK: Gifts

@MainActor public protocol GiftSoundDevice: AnyObject {
    /// Four sine tones 1046.5, 1318.5, 1568 and 2093 Hz, each 0.09 s after the one before; each rises to 0.18 in 0.02 s and fades until 0.7 s.
    /// Ambient audio session: silent when the phone is on silent, other music goes on.
    func chime()
}

// MARK: Stand-ins

@MainActor public final class PreviewSharing: SharingDevice {
    public private(set) var shared: [ShareContent] = []
    public private(set) var copied: [String] = []
    public private(set) var kept: [[OutgoingFile]] = []
    public private(set) var settingsOpened = 0
    public var savesWithDialog = false
    public var shareResult = ShareResult.shared, copies = true, keeps = true, keepFails = false
    public init() {}
    public func share(_ content: ShareContent) async -> ShareResult { shared.append(content); return shareResult }
    public func copy(_ text: String) -> Bool { if copies { copied.append(text) }; return copies }
    public func keep(_ files: [OutgoingFile]) async throws -> Bool { if keepFails { throw APIError("disk") }; if keeps { kept.append(files) }; return keeps }
    public func openAppSettings() { settingsOpened += 1 }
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

@MainActor public final class PreviewRecorder: RecorderDevice {
    public var problem: RecorderProblem?
    public var recording: Recording?
    public var level = 0.4
    public private(set) var started: [MessageKind] = []
    public private(set) var isRunning = false
    public init(_ recording: Recording? = Recording(data: Data(count: 4000), mime: "audio/mp4", milliseconds: 5000)) { self.recording = recording }
    public func start(_ kind: MessageKind) async throws { if let problem { throw problem }; started.append(kind); isRunning = true }
    public func stop() async -> Recording? { isRunning = false; return recording }
    public func cancel() { isRunning = false }
}

@MainActor public final class PreviewPlayer: PlayerDevice {
    public var fails = false, plays = true
    public var position = 0.0
    public var onEnd: (() -> Void)?
    public private(set) var loaded: [String] = []
    public private(set) var isPlaying = false
    public init() {}
    public func load(_ data: Data, mime: String) async throws { if fails { throw APIError("format") }; loaded.append(mime); position = 0 }
    public func play() -> Bool { isPlaying = plays; return plays }
    public func pause() { isPlaying = false }
    public func unload() { isPlaying = false; position = 0 }
}

@MainActor public final class PreviewReminders: ReminderDevice {
    public var allows = true, calendar = CalendarResult.added
    public private(set) var scheduled: [Reminder] = []
    public private(set) var events: [CalendarEvent] = []
    public init() {}
    public func allowNotifications() async -> Bool { allows }
    public func schedule(_ reminders: [Reminder]) async { scheduled = reminders }
    public func addToCalendar(_ event: CalendarEvent) async -> CalendarResult { events.append(event); return calendar }
}

@MainActor public final class PreviewCardPrinter: CardPrinterDevice {
    public private(set) var jobs: [PrintJob] = []
    public init() {}
    public func print(_ job: PrintJob) async throws -> Bool { jobs.append(job); return true }
}

@MainActor public final class PreviewGiftSound: GiftSoundDevice {
    public private(set) var chimes = 0
    public init() {}
    public func chime() { chimes += 1 }
}
