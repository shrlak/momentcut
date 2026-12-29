import Foundation
import MomentServices
import Observation

/// "온라인 공유 앨범" on the album screen of one event, and all online albums of the account.
@MainActor @Observable public final class OnlineAlbumModel {
    public enum State: Equatable { case needsLogin, none, creating, ready(EventRecord.OnlineAlbum) }

    public let event: String
    public private(set) var createError: String?
    public private(set) var isDeleting = false
    /// Every running album of the account, also those made on another device or for an event that is deleted here. nil before `loadMine`.
    public private(set) var mine: Loadable<[OnlineAlbumService.Album]>?
    private var isCreating = false

    private let store: EventStore, service: OnlineAlbumService, uploader: EventUploader, plans: any PlanGate, announcer: any Announcer, system: any SystemDevice
    private let isSignedIn: () -> Bool, signIn: () async -> Bool, now: () -> Date

    public init(event: String, store: EventStore, service: OnlineAlbumService, uploader: EventUploader, plans: any PlanGate, announcer: any Announcer, system: any SystemDevice,
                isSignedIn: @escaping () -> Bool, signIn: @escaping () async -> Bool, now: @escaping () -> Date = Date.init) {
        self.event = event; self.store = store; self.service = service; self.uploader = uploader; self.plans = plans; self.announcer = announcer; self.system = system
        self.isSignedIn = isSignedIn; self.signIn = signIn; self.now = now
    }

    private var record: EventRecord? { store.event(event) }
    /// After 90 days the album is gone and the card offers a new one, with a new link.
    public var state: State {
        guard isSignedIn() else { return .needsLogin }
        if isCreating { return .creating }
        guard let album = record?.album, !album.isOver(at: now()) else { return .none }
        return .ready(album)
    }
    /// For the QR code: error correction M, white margin of 4 modules. "" without an album.
    public var link: String {
        guard case .ready(let album) = state else { return "" }
        return OnlineAlbumService.link(album.id, server: album.viewUrl)
    }
    public var total: Int { store.photos(event).count }
    public var done: Int { total - uploader.waiting(event) }
    public var isUploading: Bool { uploader.busy == event }
    public var canUpload: Bool { done < total && !isUploading }
    public var uploadError: String? { uploader.problems[event] }
    public var autoUpload: Bool { record?.autoUpload ?? true }
    /// "12장 중 3장 올렸어요 · 2027. 3. 29.까지 볼 수 있어요"
    public var progressText: String {
        guard case .ready(let album) = state else { return "" }
        let up = L("{0}장 중 {1}장 올렸어요", total, done)
        return album.expiresAt > 0 ? EventTexts.line([up, L("{0}까지 볼 수 있어요", AppText.numbers(Date(timeIntervalSince1970: album.expiresAt / 1000)))]) : up
    }

    public func login() async { if await signIn() { await uploader.resume() } }

    /// 온라인 앨범 만들기. The card says before that everyone with the link can see the photos; the upload starts at once.
    public func create() async {
        guard !isCreating, let record, isSignedIn(), await plans.require(.album) else { return }
        createError = nil; isCreating = true
        do {
            let album = try await service.create(title: record.name, kind: record.type, date: record.date, phrase: record.phrase)
            isCreating = false
            guard self.record != nil else { try? await service.delete(album: album.id); return }
            store.update(event) { $0.album = album; $0.uploaded = [:]; $0.toDelete = [] }
            announcer.say(L("온라인 앨범을 만들었어요. 사진을 올릴게요"))
            await uploader.upload(event)
        } catch { isCreating = false; createError = EventTexts.online(error) }
    }
    /// 링크 복사
    public func copyLink() { announcer.say(system.copy(link) ? L("링크를 복사했어요") : L("복사하지 못했어요. 링크를 길게 눌러 복사해 주세요")) }
    /// 새 사진 올리기
    public func upload() async { await uploader.upload(event) }
    /// 새 사진 자동으로 올리기
    public func setAutoUpload(_ on: Bool) async {
        store.update(event) { $0.autoUpload = on }
        if on { await uploader.resume() }
    }
    /// 온라인 앨범 지우기
    public func delete() async {
        guard !isDeleting, let album = record?.album,
              await announcer.ask(Question(L("온라인 앨범을 지울까요?"), message: L("링크로는 더 이상 볼 수 없어요. 이 기기의 사진은 그대로 있어요."), action: L("지우기"))) else { return }
        await remove(album.id)
    }

    /// The account's albums, newest first.
    public func loadMine() async {
        guard isSignedIn() else { mine = nil; return }
        if mine?.value == nil { mine = .loading }
        do { mine = .ready(try await service.mine()) } catch { mine = .failed(EventTexts.online(error), offline: (error as? APIError)?.isOffline ?? false) }
    }
    public func delete(_ album: OnlineAlbumService.Album) async {
        guard !isDeleting, await announcer.ask(Question(L("\"{0}\" 온라인 앨범을 지울까요?", album.title), message: L("링크로는 더 이상 볼 수 없어요. 이 기기의 사진은 그대로 있어요."), action: L("지우기"))) else { return }
        await remove(album.id)
    }
    private func remove(_ id: String) async {
        isDeleting = true
        defer { isDeleting = false }
        do { try await service.delete(album: id) } catch { announcer.say(EventTexts.online(error)); return }
        for event in store.events where event.album?.id == id { store.update(event.id) { $0.album = nil; $0.uploaded = [:]; $0.toDelete = [] } }
        if let list = mine?.value { mine = .ready(list.filter { $0.id != id }) }
        announcer.say(L("온라인 앨범을 지웠어요"))
    }
}
