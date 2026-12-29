import Foundation
import MomentServices
import Observation

/// 공유 앨범 as a guest sees it, from a link or QR code (`?album=`). No login. Open it with `OnlineAlbumService.albumID(in:)`; nil means the link is
/// something else.
@MainActor @Observable public final class SharedAlbumModel {
    public enum State: Equatable {
        case loading, ready
        /// Two lines; the second one may be "". `canRetry` offers "다시 시도".
        case failed(String, String, canRetry: Bool)
    }
    public let id: String
    public private(set) var state = State.loading
    public private(set) var album: OnlineAlbumService.Album?
    /// Newest first.
    public private(set) var photos: [OnlineAlbumService.Photo] = []
    /// Photos fetched while saving all: "받는 중… 3/24".
    public private(set) var saving: (done: Int, total: Int)?
    @ObservationIgnored public private(set) var viewer: AlbumViewer!
    @ObservationIgnored public private(set) var slideshow: AlbumSlideshow!

    private let service: OnlineAlbumService, cache: FileStore, announcer: any Announcer, sharing: any SharingDevice, saver: PhotoSaver, sleep: EventSleep
    private var fetching: [String: Task<URL, Error>] = [:]

    /// `cache`: a folder the system may empty.
    public init(id: String, service: OnlineAlbumService, cache: FileStore, announcer: any Announcer, sharing: any SharingDevice, saver: PhotoSaver, system: any SystemDevice, sleep: @escaping EventSleep = eventSleep) {
        self.id = id; self.service = service; self.cache = cache; self.announcer = announcer; self.sharing = sharing; self.saver = saver; self.sleep = sleep
        viewer = AlbumViewer { [weak self] in self?.photos.map(\.id) ?? [] }
        slideshow = AlbumSlideshow({ [weak self] in self?.photos.map(\.id) ?? [] }, system: system, sleep: sleep)
    }

    /// At first, for "다시 시도" and for pull to refresh. A failed refresh keeps the photos that are there.
    public func load() async {
        if album == nil { state = .loading }
        do {
            let (album, photos) = try await service.view(id)
            self.album = album; self.photos = photos; state = .ready
            let known = Set(photos.map { $0.id + ".jpg" })
            for name in cache.names(in: "shared/" + id) where !known.contains(name) { cache.remove("shared/\(id)/\(name)") }
        } catch {
            let error = error as? APIError ?? APIError("")
            if error.code == "not_found" {
                album = nil; photos = []; viewer.close(); slideshow.stop(); cache.remove("shared/" + id)
                state = .failed(L("앨범을 찾지 못했어요."), L("링크가 맞는지, 기간이 지나지 않았는지 확인해 주세요."), canRetry: false)
                return
            }
            let texts = error.code == "rate_limited" ? (L("잠시 뒤 다시 열어 주세요."), "")
                : error.code == "not_configured" ? (L("이 앨범은 지금 열 수 없어요."), L("앨범을 만든 분께 사진을 받아 주세요."))
                : (L("앨범을 불러오지 못했어요."), error.isOffline ? L("인터넷 연결을 확인하고 다시 열어 주세요.") : "")
            if album == nil { state = .failed(texts.0, texts.1, canRetry: true) } else { announcer.say(EventTexts.line([texts.0, texts.1])) }
        }
    }

    public var title: String { album.map { $0.title.isEmpty ? L("공유 앨범") : $0.title } ?? L("공유 앨범") }
    /// "결혼식 · 2026.12.25 · 문구 · 사진 12장"
    public var line: String { album.map { EventTexts.line([$0.kind.name, EventText.dotted($0.date), $0.phrase, L("사진 {0}장", photos.count)]) } ?? "" }
    public var footer: String {
        guard let album else { return "" }
        let made = L("Moment Cut으로 만든 앨범이에요.")
        return album.expiresAt.timeIntervalSince1970 > 0 ? L("{0}까지 볼 수 있어요.", AppText.numbers(album.expiresAt)) + " " + made : made
    }
    public var emptyText: String { L("아직 올라온 사진이 없어요. 조금 뒤 다시 열어 주세요.") }
    /// For VoiceOver, numbered like the grid.
    public func label(_ photo: OnlineAlbumService.Photo) -> String { L("사진 {0} 크게 보기", (photos.firstIndex(of: photo) ?? 0) + 1) }

    /// The picture as a file; fetched once and then kept, because everyone on the same Wi-Fi shares 900 pictures per 10 minutes. Ask only for
    /// pictures that are on the screen and show a quiet placeholder meanwhile. When the server is busy this waits and tries again, twice.
    public func picture(_ photo: String) async throws -> URL {
        let name = "shared/\(id)/\(photo).jpg"
        if cache.exists(name) { return cache.url(name) }
        if let running = fetching[photo] { return try await running.value }
        let task = Task { [service, cache, id, sleep] in
            var tries = 0
            while true {
                do {
                    try cache.write(try await service.picture(photo, of: id), name)
                    return cache.url(name)
                } catch let error as APIError where error.code == "rate_limited" && tries < 2 {
                    tries += 1
                    await sleep(min(60, error.retryAfter ?? 10))
                }
            }
        }
        fetching[photo] = task
        defer { fetching[photo] = nil }
        return try await task.value
    }

    /// 001 is the oldest photo, as in the host's files.
    private func entry(_ photo: OnlineAlbumService.Photo, _ file: URL) -> AlbumFiles.Entry {
        .init(name: "\(EventText.fileName(title))-\(EventTexts.number(photos.count - (photos.firstIndex(of: photo) ?? 0))).jpg", file: file, date: photo.date)
    }
    /// 저장, one photo.
    public func save(_ photo: OnlineAlbumService.Photo) async {
        guard let file = try? await picture(photo.id) else { announcer.say(L("사진을 받지 못했어요. 인터넷 연결을 확인해 주세요")); return }
        do {
            let (folder, files) = try AlbumFiles.named([entry(photo, file)])
            defer { try? FileManager.default.removeItem(at: folder) }
            if await sharing.deliver(files) == .failed { announcer.say(L("저장하지 못했어요")) }
        } catch { announcer.say(L("저장하지 못했어요")) }
    }
    /// 모두 사진 앱에 저장
    public func saveAllToPhotos() async {
        await saveAll { [saver] entries in
            let (folder, files) = try AlbumFiles.named(entries)
            defer { try? FileManager.default.removeItem(at: folder) }
            // It says itself how it went.
            if case .saved = await saver.save(files) { return nil }
            throw CancellationError()
        }
    }
    /// 모두 저장 (ZIP): "제목-12장.zip"
    public func saveZip() async {
        let name = EventText.fileName(title)
        await saveAll { [sharing] entries in
            let zip = try await AlbumFiles.zip(entries) { "\(name)-\($0)장.zip" }
            defer { try? FileManager.default.removeItem(at: zip.file.deletingLastPathComponent()) }
            switch await sharing.deliver([zip.outgoing]) {
            case .shared: return L("{0}장을 ZIP으로 묶었어요", zip.count)
            case .cancelled: throw CancellationError()
            case .failed: throw CocoaError(.fileWriteUnknown)
            }
        }
    }
    /// `keep` answers what to say, or throws `CancellationError` when nothing more is to be said.
    private func saveAll(_ keep: ([AlbumFiles.Entry]) async throws -> String?) async {
        guard saving == nil, !photos.isEmpty else { return }
        let all = Array(photos.reversed())
        var entries: [AlbumFiles.Entry] = []
        saving = (0, all.count)
        defer { saving = nil }
        for (i, photo) in all.enumerated() {
            saving = (i + 1, all.count)
            do { entries.append(entry(photo, try await picture(photo.id))) } catch {
                // Offline or refused for now: the other photos would only fail the same way.
                if let error = error as? APIError, error.isOffline || error.code == "rate_limited" { break }
            }
        }
        guard !entries.isEmpty else { announcer.say(L("사진을 받지 못했어요. 인터넷 연결을 확인해 주세요")); return }
        do {
            let text = try await keep(entries), missing = all.count - entries.count
            if missing > 0 { announcer.say(L("{0}장은 받지 못했어요", missing)) } else if let text { announcer.say(text) }
        } catch { if !(error is CancellationError) { announcer.say(L("저장하지 못했어요")) } }
    }
}
