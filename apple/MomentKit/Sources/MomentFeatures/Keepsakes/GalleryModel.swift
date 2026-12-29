import Foundation
import MomentServices
import Observation

/// 갤러리 › 사진: the finished photos by date, choosing several, and one photo large.
@MainActor @Observable public final class GalleryModel {
    public struct Section: Identifiable, Equatable {
        public let id: String
        /// "2026년 12월 29일"
        public let title: String
        public let photos: [GalleryPhoto]
    }
    public enum State: Equatable {
        case empty, ready
        /// The list cannot be read right now; `reload()` tries again. Nothing is lost.
        case unreadable
    }

    public let library: Library
    public let albums: AlbumStore
    public private(set) var userName = ""
    public private(set) var isSelecting = false
    public private(set) var selection: Set<String> = []
    /// The photo that is shown large.
    public private(set) var openID: String?
    /// A save or share is running.
    public private(set) var isBusy = false

    @ObservationIgnored private let sharing: any SharingDevice
    @ObservationIgnored private let saver: PhotoSaver
    @ObservationIgnored private let outbox: Outbox
    @ObservationIgnored private let talk: any Announcer

    public init(library: Library, albums: AlbumStore, sharing: any SharingDevice, saver: PhotoSaver, outbox: Outbox, announcer: any Announcer) {
        self.library = library; self.albums = albums; self.sharing = sharing; self.saver = saver; self.outbox = outbox; talk = announcer
    }

    // MARK: List

    public var photos: [GalleryPhoto] { library.photos }
    public var state: State { !library.isReadable ? .unreadable : photos.isEmpty ? .empty : .ready }
    /// Newest day first.
    public var sections: [Section] {
        var out: [(day: String, photos: [GalleryPhoto])] = []
        for photo in photos {
            let day = Day(photo.date).description
            if out.last?.day == day { out[out.count - 1].photos.append(photo) } else { out.append((day, [photo])) }
        }
        return out.map { Section(id: $0.day, title: AppText.day($0.photos[0].date), photos: $0.photos) }
    }
    /// "오늘", "12월 24일 목요일", and with the year when it was another one.
    public func heading(_ section: Section, now: Date = Date()) -> String {
        guard let date = section.photos.first?.date else { return section.title }
        if Day(date) == Day(now) { return L("오늘") }
        let format = DateFormatter(), calendar = Day.calendar
        format.locale = Locale(identifier: Localizer.shared.language == .ko ? "ko_KR" : "en_US")
        format.calendar = calendar
        format.setLocalizedDateFormatFromTemplate(calendar.isDate(date, equalTo: now, toGranularity: .year) ? "MMMMdEEEE" : "yMMMMdEEEE")
        return format.string(from: date)
    }
    public func reload() { library.reload() }
    public func thumbnailURL(_ photo: GalleryPhoto) -> URL { library.thumbnailURL(photo) }
    public func imageURL(_ photo: GalleryPhoto) -> URL { library.url(photo) }
    /// What VoiceOver reads for a photo of the grid.
    public func label(_ photo: GalleryPhoto) -> String { L("{0} 네컷 사진, 크게 보기", AppText.dayAndTime(photo.date)) }

    /// Whose photos these are.
    public var accountText: String {
        library.owner == Library.local ? L("로그인하지 않고 찍은 사진이에요") : userName.isEmpty ? L("내 계정의 사진이에요") : L("{0} 계정의 사진이에요", userName)
    }
    public var storageText: String { L("이 기기에만 저장돼요. 앱을 지우면 사라지니 사진첩에도 저장하세요. ({0})", AppText.size(library.bytes)) }
    public var emptyText: String { L("아직 담긴 사진이 없어요. 네컷을 저장하거나 QR로 받으면 여기에 모여요.") }

    // MARK: Accounts

    /// Every account has its own gallery. Call it at the start and after every login and logout.
    public func userChanged(_ user: User?) {
        userName = user.map { $0.isAnonymous ? "" : $0.name } ?? ""
        let owner = Library.owner(of: user)
        guard owner != library.owner else { return }
        library.owner = owner
        endSelecting(); close()
    }
    /// The account is gone; its photos and albums stay on this device, as the question before the deletion promises.
    public func accountDeleted(_ userID: String) {
        guard !userID.isEmpty else { return }
        move(from: "u:" + userID, to: Library.local)
    }
    /// Photos that were taken before the login; 0 while nobody is signed in.
    public var localPhotoCount: Int { library.owner == Library.local ? 0 : library.photos(of: Library.local).count }
    public func moveLocalPhotos() {
        guard library.owner != Library.local else { return }
        let count = move(from: Library.local, to: library.owner)
        if count > 0 { talk.say(L("{0}장을 옮겼어요", count)) }
    }
    @discardableResult private func move(from: String, to: String) -> Int {
        do {
            let count = try library.move(from: from, to: to)
            albums.move(from: from, to: to)
            return count
        } catch { talk.say(L("사진을 옮기지 못했어요. 다시 해 주세요")); return 0 }
    }

    // MARK: Choosing several

    public var isAllSelected: Bool { !photos.isEmpty && selection.count == photos.count }
    public var countText: String { isSelecting ? L("{0}장 골랐어요", selection.count) : L("{0}장", photos.count) }
    public func startSelecting() { if state == .ready { close(); isSelecting = true; selection = [] } }
    public func endSelecting() { isSelecting = false; selection = [] }
    public func toggle(_ id: String) { if selection.remove(id) == nil, photos.contains(where: { $0.id == id }) { selection.insert(id) } }
    /// Dragging over the grid.
    public func select(_ ids: some Sequence<String>, _ on: Bool) { if on { selection.formUnion(Set(ids).intersection(photos.map(\.id))) } else { selection.subtract(ids) } }
    public func toggleAll() { selection = isAllSelected ? [] : Set(photos.map(\.id)) }
    private var selected: [GalleryPhoto] { photos.filter { selection.contains($0.id) } }

    public func saveSelected() async { if await save(selected) { endSelecting() } }
    public func shareSelected() async { if await share(selected) { endSelecting() } }
    public func deleteSelected() async {
        let ids = selected.map(\.id)
        guard !ids.isEmpty, await talk.ask(Self.question(L("사진 {0}장을 지울까요?", ids.count))), let gone = remove(ids) else { return }
        endSelecting()
        talk.say(L("{0}장을 지웠어요", gone))
    }
    /// Every photo on this device, of all accounts. `SettingsModel.clearGallery` asks first.
    public func clear() throws {
        try library.removeAll()
        albums.forgetDeletedPhotos()
        endSelecting(); close()
    }

    // MARK: One photo large

    public var openPhoto: GalleryPhoto? { photos.first { $0.id == openID } }
    private var openIndex: Int? { photos.firstIndex { $0.id == openID } }
    /// "2026년 12월 29일 오후 3:05 · 2 / 14"
    public var caption: String {
        guard let i = openIndex else { return "" }
        return "\(AppText.dayAndTime(photos[i].date)) · \(i + 1) / \(photos.count)"
    }
    public var hasNeighbours: Bool { photos.count > 1 }
    /// While choosing several, a tap chooses the photo instead.
    public func open(_ id: String) { if isSelecting { toggle(id) } else if photos.contains(where: { $0.id == id }) { openID = id } }
    public func close() { openID = nil }
    /// The next (1) or previous (-1) photo; after the last one comes the first.
    public func turn(_ step: Int) {
        guard let i = openIndex else { return }
        let n = photos.count
        openID = photos[((i + step) % n + n) % n].id
    }
    public func saveOpen() async { if let photo = openPhoto { _ = await save([photo]) } }
    public func shareOpen() async { if let photo = openPhoto { _ = await share([photo]) } }
    /// Saves to a folder instead of Photos (on the Mac the usual way).
    public func exportOpen() async {
        guard let photo = openPhoto, let files = outgoing([photo]) else { return }
        do { if try await sharing.keep(files) { talk.say(L("사진을 저장했어요")) } } catch { talk.say(L("저장하지 못했어요")) }
    }
    public func deleteOpen() async {
        guard let id = openID, await talk.ask(Self.question(L("이 사진을 지울까요?"))), let i = photos.firstIndex(where: { $0.id == id }), remove([id]) != nil else { return }
        openID = photos.isEmpty ? nil : photos[i % photos.count].id
        talk.say(L("지웠어요"))
    }

    // From the menu of a photo in the grid.
    public func save(_ id: String) async { if let photo = library.photo(id) { _ = await save([photo]) } }
    public func share(_ id: String) async { if let photo = library.photo(id) { _ = await share([photo]) } }
    public func delete(_ id: String) async {
        guard await talk.ask(Self.question(L("이 사진을 지울까요?"))), remove([id]) != nil else { return }
        talk.say(L("지웠어요"))
    }

    // MARK: Shared parts

    private static func question(_ title: String) -> Question { Question(title, message: L("이 기기의 갤러리에서 지워요. 사진첩에 저장한 사진은 그대로 남아요."), action: L("지우기")) }

    private func remove(_ ids: [String]) -> Int? {
        do {
            let count = try library.remove(ids)
            albums.forgetDeletedPhotos()
            return count
        } catch { talk.say(L("지우지 못했어요. 다시 해 주세요")); return nil }
    }
    private func save(_ photos: [GalleryPhoto]) async -> Bool {
        guard !isBusy, let files = outgoing(photos) else { return false }
        isBusy = true
        defer { isBusy = false }
        if case .saved = await saver.save(files) { return true }
        return false
    }
    private func share(_ photos: [GalleryPhoto]) async -> Bool {
        guard !isBusy, let files = outgoing(photos) else { return false }
        isBusy = true
        defer { isBusy = false }
        let result = await sharing.share(ShareContent(files: files))
        if result == .failed { talk.say(L("공유하지 못했어요")) }
        return result == .shared
    }
    /// Copies with the names people see: "momentcut-20261229-150507.jpg".
    private func outgoing(_ photos: [GalleryPhoto]) -> [OutgoingFile]? {
        guard !photos.isEmpty else { return nil }
        outbox.empty()
        var files: [OutgoingFile] = [], used: Set<String> = []
        for photo in photos {
            let base = "momentcut-" + AppText.stamp(photo.date), end = photo.type == "image/png" ? ".png" : ".jpg"
            var name = base + end, n = 2
            while !used.insert(name).inserted { name = "\(base)-\(n)\(end)"; n += 1 }
            guard let data = library.data(photo), let file = try? outbox.put(data, name: name, type: photo.type) else { continue }
            files.append(file)
        }
        guard files.count == photos.count else { talk.say(L("사진을 불러오지 못했어요")); return nil }
        return files
    }
}
