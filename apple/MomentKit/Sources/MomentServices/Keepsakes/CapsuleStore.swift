import Foundation
import MomentEngine
import Observation

/// 타임캡슐: a photo that is taken again in the same frame one year later. It lives on this device only.
public struct Capsule: Codable, Identifiable, Equatable, Sendable {
    public static let titleLength = 24, noteLength = 100
    public enum State: String, Codable, Sendable { case waiting, done }
    public let id: String
    public let created: Millis
    public let due: Day
    public let title: String
    public let note: String
    /// The whole frame, so that it can be used again even when it was changed or deleted since.
    public let cfg: FrameConfig
    public let edition: String
    public let w: Int
    public let h: Int
    public internal(set) var state = State.waiting
    public internal(set) var doneAt: Millis?
    /// The gallery photo it was made from. The capsule has its own copy; this only links the two.
    public let libId: String?
    /// The side-by-side picture in the gallery, so that saving it twice keeps one.
    public internal(set) var cmpLibId: String?
    /// Own pictures of the frame: picture id → file.
    let pictures: [String: String]

    public var createdDate: Date { Date(millis: created) }
    public func daysLeft(_ now: Date) -> Int { due.daysLeft(from: now) }
    public func isOpen(_ now: Date) -> Bool { daysLeft(now) <= 0 }
    var fileName: String { "capsules/\(id).jpg" }
    var thumbName: String { "capsules/\(id)-s.jpg" }
}

/// An all-day entry for the calendar, also as a file for calendars that are not on this device.
public struct CalendarEvent: Equatable, Sendable {
    public var uid: String
    public var title: String
    public var notes: String
    public var url: URL
    public var day: Day
    /// The reminder comes at this hour of the day.
    public var alarmHour = 10
    public var alarmText: String

    /// The entry of a capsule. Its link opens the capsule in this app.
    public init(capsule: Capsule) {
        url = KeepsakeLink.capsule(capsule.id).url
        uid = capsule.id + "@momentcut"
        title = L("Moment Cut 타임캡슐 · {0}", capsule.title)
        notes = L("{0}에 찍은 네컷이 열렸어요. 같은 프레임으로 다시 찍어서 작년 사진과 나란히 보세요.", KeepsakeText.day(capsule.created)) + "\n" + url.absoluteString + "\n" + L("(이 기기의 Moment Cut에서 열려요)")
        day = capsule.due
        alarmText = L("Moment Cut 타임캡슐이 열렸어요")
    }
    public init(uid: String, title: String, notes: String, url: URL, day: Day, alarmText: String) {
        self.uid = uid; self.title = title; self.notes = notes; self.url = url; self.day = day; self.alarmText = alarmText
    }

    /// The iCalendar file (js/capsule.js `ics`).
    public func ics(now: Date) -> Data {
        func plain(_ d: Day) -> String { d.description.replacingOccurrences(of: "-", with: "") }
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
        let p = utc.dateComponents([.year, .month, .day, .hour, .minute, .second], from: now), pad = KeepsakeText.pad
        let stamp = "\(p.year!)\(pad(p.month!))\(pad(p.day!))T\(pad(p.hour!))\(pad(p.minute!))\(pad(p.second!))Z"
        let lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Moment Cut//Time Capsule//KO", "CALSCALE:GREGORIAN", "METHOD:PUBLISH",
                     "BEGIN:VEVENT", "UID:" + uid, "DTSTAMP:" + stamp, "DTSTART;VALUE=DATE:" + plain(day), "DTEND;VALUE=DATE:" + plain(day.next),
                     "SUMMARY:" + Self.escaped(title), "DESCRIPTION:" + Self.escaped(notes), "URL:" + url.absoluteString, "TRANSP:TRANSPARENT",
                     "BEGIN:VALARM", "ACTION:DISPLAY", "DESCRIPTION:" + Self.escaped(alarmText), "TRIGGER:PT\(alarmHour)H", "END:VALARM",
                     "END:VEVENT", "END:VCALENDAR"]
        return Data((lines.map(Self.folded).joined(separator: "\r\n") + "\r\n").utf8)
    }
    static func escaped(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: ";", with: "\\;").replacingOccurrences(of: ",", with: "\\,")
            .replacingOccurrences(of: "\r\n", with: "\\n").replacingOccurrences(of: "\n", with: "\\n")
    }
    /// Lines of at most 75 bytes; the next ones start with a space (RFC 5545).
    static func folded(_ line: String) -> String {
        var out: [String] = [], part = "", bytes = 0
        for u in line.unicodeScalars {
            let n = String(u).utf8.count
            if bytes + n > (out.isEmpty ? 75 : 74) { out.append(part); part = ""; bytes = 0 }
            part.unicodeScalars.append(u); bytes += n
        }
        return (out + [part]).joined(separator: "\r\n ")
    }
}

/// The capsules of this device, with their photo and everything their frame needs. No limit on their number.
@MainActor @Observable public final class CapsuleStore {
    private struct Saved: Codable { var items: [Capsule] = []; var redo: Redo? }
    private struct Redo: Codable { var id: String; var at: Millis }
    /// After "다시 찍기" the finish screen offers the comparison for this long.
    public static let redoTime: TimeInterval = 12 * 3600
    private static let index = "capsules/index.json"
    private var saved = Saved()
    /// False when the list could not be read; nothing is written then.
    public private(set) var isReadable = true
    @ObservationIgnored private let files: FileStore

    public init(files: FileStore) { self.files = files; reload() }
    public func reload() {
        guard files.exists(Self.index) else { saved = Saved(); isReadable = true; return }
        guard let data = files.read(Self.index), let list = try? JSONDecoder().decode(Saved.self, from: data) else { isReadable = false; return }
        saved = list; isReadable = true
    }

    /// Newest first.
    public var capsules: [Capsule] { saved.items }
    public func capsule(_ id: String) -> Capsule? { saved.items.first { $0.id == id } }
    /// Capsules that can be opened and were not taken again yet.
    public func due(_ now: Date) -> [Capsule] { saved.items.filter { $0.state != .done && $0.isOpen(now) } }

    public func photo(_ capsule: Capsule) -> Data? { files.read(capsule.fileName) }
    public func photoURL(_ capsule: Capsule) -> URL { files.url(capsule.fileName) }
    public func thumbnailURL(_ capsule: Capsule) -> URL { files.url(capsule.thumbName) }
    /// The own pictures of the frame by their id.
    public func pictures(_ capsule: Capsule) -> [String: Data] { capsule.pictures.compactMapValues { files.read($0) } }

    @discardableResult public func create(photo: Data, thumbnail: Data, width: Int, height: Int, title: String, note: String, frame: FrameConfig, edition: String,
                                          pictures: [String: Data] = [:], galleryPhoto: String?, now: Date = Date()) throws -> Capsule {
        guard isReadable else { throw LibraryError.unreadable }
        let id = KeepsakeText.newID("tc_", now: now), title = KeepsakeText.clean(title, max: Capsule.titleLength)
        let names = Dictionary(uniqueKeysWithValues: pictures.keys.sorted().enumerated().map { ($0.element, "capsules/\(id)-p\($0.offset)") })
        let capsule = Capsule(id: id, created: now.millis, due: .nextYear(after: now), title: title.isEmpty ? L("우리 네컷") : title, note: KeepsakeText.clean(note, max: Capsule.noteLength),
                              cfg: frame, edition: edition, w: width, h: height, libId: galleryPhoto, pictures: names)
        do {
            try files.write(photo, capsule.fileName)
            try files.write(thumbnail, capsule.thumbName)
            for (picture, name) in names { try files.write(pictures[picture]!, name) }
            try change { $0.items.insert(capsule, at: 0) }
        } catch { removeFiles(capsule); throw LibraryError.noSpace }
        return capsule
    }
    public func remove(_ id: String) throws {
        guard let capsule = capsule(id) else { return }
        try change { $0.items.removeAll { $0.id == id }; if $0.redo?.id == id { $0.redo = nil } }
        removeFiles(capsule)
    }

    public func startRedo(_ id: String, now: Date = Date()) throws { try change { $0.redo = Redo(id: id, at: now.millis) } }
    /// The capsule that is being taken again right now.
    public func redoing(_ now: Date) -> Capsule? {
        guard let redo = saved.redo, now.timeIntervalSince(Date(millis: redo.at)) < Self.redoTime else { return nil }
        return capsule(redo.id)
    }
    /// The comparison was saved: the capsule has done its work.
    public func finish(_ id: String, comparison: String?, now: Date = Date()) throws {
        try change { s in
            guard let i = s.items.firstIndex(where: { $0.id == id }) else { return }
            s.items[i].state = .done; s.items[i].doneAt = now.millis
            if let comparison { s.items[i].cmpLibId = comparison }
            if s.redo?.id == id { s.redo = nil }
        }
    }

    private func removeFiles(_ capsule: Capsule) { ([capsule.fileName, capsule.thumbName] + capsule.pictures.values).forEach(files.remove) }
    private func change(_ body: (inout Saved) -> Void) throws {
        guard isReadable else { throw LibraryError.unreadable }
        var next = saved
        body(&next)
        do { try files.write(JSONEncoder().encode(next), Self.index) } catch { throw LibraryError.noSpace }
        saved = next
    }
}
