import Foundation
import MomentServices

// What only the keepsakes need from the device: microphone, player and reminders. Implemented in MomentPlatform; the stand-ins at the end are for
// tests and previews.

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

// MARK: Stand-ins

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
