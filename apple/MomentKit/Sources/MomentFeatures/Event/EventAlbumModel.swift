import Foundation
import MomentServices
import Observation

/// 행사 앨범 of one event on this device.
@MainActor @Observable public final class EventAlbumModel {
    public let event: String
    public private(set) var isZipping = false
    @ObservationIgnored public private(set) var viewer: AlbumViewer!
    @ObservationIgnored public private(set) var slideshow: AlbumSlideshow!

    private let store: EventStore, uploader: EventUploader, collector: EventCollector?, announcer: any Announcer, sharing: any SharingDevice

    public init(event: String, store: EventStore, uploader: EventUploader, collector: EventCollector? = nil, announcer: any Announcer, sharing: any SharingDevice, system: any SystemDevice, sleep: @escaping EventSleep = eventSleep) {
        self.event = event; self.store = store; self.uploader = uploader; self.collector = collector; self.announcer = announcer; self.sharing = sharing
        let ids: () -> [String] = { store.photos(event).map(\.id) }
        viewer = AlbumViewer(ids); slideshow = AlbumSlideshow(ids, system: system, sleep: sleep)
    }

    /// nil after the event was deleted: close the screen.
    public var record: EventRecord? { store.event(event) }
    public var title: String { L("{0} 앨범", record?.name ?? "") }
    /// "결혼식 · 2026.12.25 · 사진 12장"
    public var line: String { EventTexts.line([record?.type.name ?? "", EventText.dotted(record?.date ?? ""), L("사진 {0}장", photos.count)]) }
    /// Newest first; new ones appear by themselves.
    public var photos: [EventPhoto] { store.photos(event) }
    public var emptyText: String {
        isCollecting ? L("아직 사진이 없어요. 네컷을 완성하면 여기에 모여요.") : L("아직 사진이 없어요. \"이 앨범에 모으기\"를 켜고 촬영해 주세요.")
    }
    /// A photo could not be kept, for example because the device is full.
    public var notice: String? { isCollecting ? collector?.notice : nil }
    public func thumbnail(_ photo: EventPhoto) -> URL { store.thumbnailURL(photo, of: event) }
    public func picture(_ photo: EventPhoto) -> URL { store.url(photo, of: event) }
    /// "올림"
    public func isOnline(_ photo: EventPhoto) -> Bool { record?.uploaded[photo.id] != nil }
    /// For VoiceOver: "사진 3 크게 보기".
    public func label(_ photo: EventPhoto) -> String { L("사진 {0} 크게 보기", (photos.firstIndex(of: photo) ?? 0) + 1) }

    public var isCollecting: Bool { record?.collect ?? false }
    /// "이 앨범에 모으기" ↔ "모으는 중 · 멈추기"
    public func toggleCollecting() {
        guard record != nil else { return }
        let on = !isCollecting
        store.setCollecting(event, on)
        announcer.say(on ? L("이제 찍는 네컷을 이 앨범에 모아요") : L("앨범에 모으기를 멈췄어요"))
    }

    /// 001 is the oldest photo, in single files and in the ZIP.
    private func entry(_ photo: EventPhoto) -> AlbumFiles.Entry {
        let number = photos.count - (photos.firstIndex(of: photo) ?? 0)
        return .init(name: "\(EventText.fileName(record?.name ?? ""))-\(EventTexts.number(number)).\(photo.fileExtension)", file: picture(photo), date: photo.date)
    }
    /// 저장: "민지-준호-001.jpg"
    public func save(_ photo: EventPhoto) async {
        do {
            let (folder, files) = try AlbumFiles.named([entry(photo)])
            defer { try? FileManager.default.removeItem(at: folder) }
            if await sharing.deliver(files) == .failed { announcer.say(L("저장하지 못했어요")) }
        } catch { announcer.say(L("저장하지 못했어요")) }
    }
    /// 지우기, here and in the online album.
    public func delete(_ photo: EventPhoto) async {
        let message = isOnline(photo) ? L("온라인 앨범에서도 지워져요.") : ""
        guard await announcer.ask(Question(L("이 사진을 행사 앨범에서 지울까요?"), message: message, action: L("지우기"))) else { return }
        let shown = viewer.current == photo.id
        store.removePhoto(photo.id, of: event)
        if shown { viewer.deleted() }
        announcer.say(L("지웠어요"))
        uploader.photosChanged(event)
    }
    /// ZIP으로 모두 저장: "민지-준호-앨범-12장.zip". Written to disk piece by piece, whatever the size.
    public func saveZip() async {
        guard !isZipping, !photos.isEmpty else { return }
        isZipping = true
        defer { isZipping = false }
        do {
            let name = EventText.fileName(record?.name ?? ""), zip = try await AlbumFiles.zip(photos.reversed().map(entry)) { "\(name)-앨범-\($0)장.zip" }
            defer { try? FileManager.default.removeItem(at: zip.file.deletingLastPathComponent()) }
            switch await sharing.deliver([zip.outgoing]) {
            case .shared: announcer.say(L("{0}장을 ZIP으로 묶었어요", zip.count))
            case .cancelled: break
            case .failed: announcer.say(L("저장하지 못했어요"))
            }
        } catch { announcer.say(L("ZIP을 만들지 못했어요. 저장 공간을 확인해 주세요")) }
    }
}
