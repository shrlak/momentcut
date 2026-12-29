import Foundation
import MomentEngine
import MomentServices
import Observation

/// 갤러리 › 앨범: photos of the same people gathered in albums that live on this device.
/// Making, filling and changing an album needs 프로. Opening, saving and deleting albums always works, so nobody loses what they made when a plan ends.
@MainActor @Observable public final class AlbumsModel {
    public struct Item: Identifiable, Equatable {
        public var id: String { album.id }
        public let album: Album
        public let count: Int
        /// The first photo, for the cover.
        public let first: GalleryPhoto?
        /// "3장"
        public var countText: String { L("{0}장", count) }
        public var label: String { L("{0} 앨범 펼치기, 사진 {1}장", album.name, count) }
    }
    public let library: Library
    public let store: AlbumStore
    /// The sheet for a new album or an album that is being changed.
    public var editor: AlbumEditorModel?
    @ObservationIgnored let plan: any PlanGate
    @ObservationIgnored let talk: any Announcer

    public init(library: Library, store: AlbumStore, plan: any PlanGate, announcer: any Announcer) {
        self.library = library; self.store = store; self.plan = plan; talk = announcer
    }

    public var items: [Item] { store.albums.map { let photos = store.photos(in: $0.id); return Item(album: $0, count: photos.count, first: photos.first) } }
    public var isLocked: Bool { !plan.isOpen(.album) }
    public var introText: String { L("같은 친구나 커플끼리 찍은 네컷을 모아 한 권처럼 넘겨 봐요. 앨범은 이 기기에만 있어요.") }
    public var newAlbumHint: String { library.photos.isEmpty ? L("갤러리에 사진이 생기면 담을 수 있어요") : L("사진을 골라 담아요") }

    /// 새 앨범. `photo` is chosen already when it starts from a photo.
    public func newAlbum(with photo: String? = nil) async {
        guard await plan.require(.album) else { return }
        editor = AlbumEditorModel(self, album: nil, chosen: photo.map { [$0] } ?? [])
    }
    public func edit(_ id: String) async {
        guard let album = store.album(id), await plan.require(.album) else { return }
        editor = AlbumEditorModel(self, album: album, chosen: Set(store.photos(in: id).map(\.id)))
    }
    /// Answers whether it was deleted.
    @discardableResult public func delete(_ id: String) async -> Bool {
        guard let album = store.album(id), await talk.ask(Question(L("“{0}” 앨범을 지울까요?", album.name), message: L("갤러리의 사진은 그대로 남아요."), action: L("앨범 지우기"))) else { return false }
        store.delete(id)
        talk.say(L("앨범을 지웠어요"))
        return true
    }

    // The sheet "앨범에 넣기" of one photo: a list of albums with a tick, saved at every tap.
    public func contains(_ photo: String, in album: String) -> Bool { store.contains(photo, in: album) }
    public func toggle(_ photo: String, in id: String) async {
        guard let album = store.album(id) else { return }
        let on = !store.contains(photo, in: id)
        // Taking a photo out never needs a plan.
        if on { guard await plan.require(.album) else { return } }
        store.put(photo, in: id, on)
        talk.say(on ? L("“{0}”에 넣었어요", album.name) : L("“{0}”에서 뺐어요", album.name))
    }
}

/// 새 앨범 and 앨범 고치기: name, cover and photos. Nothing changes until `save()`.
@MainActor @Observable public final class AlbumEditorModel: Identifiable {
    public static var suggestions: [String] { [L("우리 가족"), L("커플"), L("친구들"), L("동아리"), L("교회"), L("여행")] }
    /// The album that is changed; nil for a new one.
    public let album: Album?
    public var name: String { didSet { let cut = KeepsakeText.limited(name, Album.nameLength); if cut != name { name = cut }; if !name.isEmpty { nameProblem = nil } } }
    public var cover: String
    public private(set) var chosen: Set<String>
    /// Under the name field: "앨범 이름을 적어 주세요".
    public private(set) var nameProblem: String?
    /// The album made or changed by `save()`; the screen then opens its book, except when it started from a photo.
    public private(set) var savedID: String?
    public let startedFromPhoto: Bool
    @ObservationIgnored private let albums: AlbumsModel
    @ObservationIgnored private let before: (name: String, cover: String, chosen: Set<String>)

    init(_ albums: AlbumsModel, album: Album?, chosen: Set<String>) {
        self.albums = albums; self.album = album; self.chosen = chosen
        name = album?.name ?? ""; cover = album?.emoji ?? Album.covers[0]
        startedFromPhoto = album == nil && !chosen.isEmpty
        before = (album?.name ?? "", album?.emoji ?? Album.covers[0], chosen)
    }
    public var title: String { album == nil ? L("새 앨범") : L("앨범 고치기") }
    public var saveText: String { album == nil ? L("앨범 만들기") : L("저장") }
    /// All photos of the gallery, newest first.
    public var photos: [GalleryPhoto] { albums.library.photos }
    public var chosenText: String { L("담을 사진 · {0}장 골랐어요", chosen.count) }
    public var hasChanges: Bool { name != before.name || cover != before.cover || chosen != before.chosen }
    public func toggle(_ photo: String) { if chosen.remove(photo) == nil { chosen.insert(photo) } }

    public func save() {
        let clean = KeepsakeText.clean(name, max: Album.nameLength)
        guard !clean.isEmpty else { nameProblem = L("앨범 이름을 적어 주세요"); return }
        if let album {
            albums.store.change(album.id, name: clean, cover: cover, photos: chosen)
            savedID = album.id
            albums.talk.say(L("앨범을 고쳤어요"))
        } else {
            savedID = albums.store.create(name: clean, cover: cover, photos: chosen).id
            albums.talk.say(L("“{0}” 앨범을 만들었어요", clean))
        }
        albums.editor = nil
    }
    /// Closing with changes asks first.
    public func close() async {
        if hasChanges, !(await albums.talk.ask(Question(L("저장하지 않고 닫을까요?"), message: L("바꾼 내용이 사라져요."), action: L("닫기")))) { return }
        albums.editor = nil
    }
    public func delete() async { if let album, await albums.delete(album.id) { albums.editor = nil } }
}

/// One album as a book: cover, one page for each photo, back cover. Also makes the long picture and the PDF.
@MainActor @Observable public final class AlbumBookModel: Identifiable {
    public enum Page: Equatable, Identifiable {
        case cover, photo(GalleryPhoto, number: Int), back
        public var id: String { switch self { case .cover: "cover"; case .photo(let p, _): p.id; case .back: "back" } }
    }
    public enum Export: Equatable { case none, preparing(done: Int, of: Int), drawing(done: Int, of: Int), failed(String) }
    public let id: String
    public private(set) var index = 0
    public private(set) var export = Export.none
    @ObservationIgnored private let albums: AlbumsModel
    @ObservationIgnored private let sharing: any SharingDevice
    @ObservationIgnored private let images: any ImageTools
    @ObservationIgnored private let drawing: any KeepsakeDrawing
    @ObservationIgnored private let outbox: Outbox

    public init(_ id: String, albums: AlbumsModel, sharing: any SharingDevice, images: any ImageTools, drawing: any KeepsakeDrawing, outbox: Outbox) {
        self.id = id; self.albums = albums; self.sharing = sharing; self.images = images; self.drawing = drawing; self.outbox = outbox
    }

    /// nil after the album was deleted; the screen then goes back to the list.
    public var album: Album? { albums.store.album(id) }
    /// Oldest first, all of them.
    public var photos: [GalleryPhoto] { albums.store.photos(in: id) }
    public var isEmpty: Bool { photos.isEmpty }
    /// Only the cover while the album is empty.
    public var pages: [Page] {
        let photos = photos
        return photos.isEmpty ? [.cover] : [.cover] + photos.enumerated().map { .photo($0.element, number: $0.offset + 1) } + [.back]
    }
    /// The page that is open. Never outside the book, also after photos were taken out.
    public var position: Int { min(index, pages.count - 1) }
    public var page: Page { pages[position] }
    /// "표지", "3 / 12", "끝"
    public var counter: String {
        switch page { case .cover: L("표지"); case .photo(_, let n): "\(n) / \(photos.count)"; case .back: L("끝") }
    }
    public var canGoBack: Bool { position > 0 }
    public var canGoOn: Bool { position < pages.count - 1 }
    public func next() { if canGoOn { index = position + 1 } }
    public func previous() { if canGoBack { index = position - 1 } }
    /// Home and End keys, and the place a page view was swiped to.
    public func go(to page: Int) { index = max(0, min(pages.count - 1, page)) }
    public func goToEnd() { go(to: pages.count - 1) }

    public var cover: AlbumCover {
        let photos = photos, first = photos.first.map { KeepsakeText.month($0.date) } ?? "", last = photos.last.map { KeepsakeText.month($0.date) } ?? ""
        return AlbumCover(emoji: album?.emoji ?? Album.covers[0], name: album?.name ?? "", months: first == last ? first : first + " – " + last, count: L("네컷 {0}장", photos.count))
    }
    public var backText: String { L("다음 페이지는 또 함께 찍어요") }
    public func date(_ photo: GalleryPhoto) -> String { KeepsakeText.day(photo.date) }
    public func edit() async { await albums.edit(id) }
    public func delete() async -> Bool { await albums.delete(id) }

    // MARK: Long picture and PDF

    public var isExporting: Bool { switch export { case .preparing, .drawing: true; default: false } }
    public var exportText: String {
        switch export {
        case .none: ""
        case .preparing(let i, let n): L("사진을 준비하는 중… {0}/{1}", i, n)
        case .drawing(let i, let n): L("쪽을 만드는 중… {0}/{1}", i, n)
        case .failed(let text): text
        }
    }

    /// 긴 이미지로 저장: one JPEG 1080 wide; an album longer than 15,000 pixels becomes several files in one share sheet.
    public func saveLongImage() async {
        guard let name = begin() else { return }
        let photos = photos, cover = cover, sizes = photos.map { (width: $0.w, height: $0.h) }
        let parts = AlbumLayout.longImages(sizes)
        var files: [OutgoingFile] = [], done = 0
        for part in parts {
            var pictures: [any CanvasImage] = []
            for place in part.photos {
                done += 1; export = .preparing(done: done, of: photos.count)
                await Task.yield()
                guard let picture = picture(photos[place.index]) else { return fail(L("이미지를 만들지 못했어요.")) }
                pictures.append(picture)
            }
            let image = drawing.albumLong(part, cover: cover, photos: pictures, dates: part.photos.map { date(photos[$0.index]) })
            let file = "momentcut-\(name)" + (parts.count > 1 ? "-\(part.number)" : "") + ".jpg"
            guard let data = images.jpeg(image, quality: 0.88), let out = try? outbox.put(data, name: file, type: "image/jpeg") else { return fail(L("이미지를 만들지 못했어요.")) }
            files.append(out)
        }
        await send(files, parts.count > 1 ? L("긴 이미지 {0}장으로 나눠 저장했어요", parts.count) : L("긴 이미지로 저장했어요"))
    }

    /// PDF로 저장: A5, a cover and one page for each photo. More than 150 photos become several files, so none is left out.
    public func savePDF() async {
        guard let name = begin(), let album else { return }
        let photos = photos, cover = cover, size = (AlbumLayout.pageWidth, AlbumLayout.pageHeight), paper = (AlbumLayout.paperWidth, AlbumLayout.paperHeight)
        let parts = stride(from: 0, to: photos.count, by: AlbumLayout.photosPerPDF).map { $0..<min(photos.count, $0 + AlbumLayout.photosPerPDF) }
        var files: [OutgoingFile] = [], count = 0
        for (i, part) in parts.enumerated() {
            var pages: [JPEGPDF.Page] = []
            func add(_ image: any CanvasImage) -> Bool {
                guard let data = images.jpeg(image, quality: 0.86) else { return false }
                pages.append(.init(jpeg: data, pixels: size, points: paper)); return true
            }
            guard add(drawing.albumCover(cover)) else { return fail(L("PDF를 만들지 못했어요.")) }
            for n in part {
                export = .drawing(done: n + 1, of: photos.count)
                await Task.yield()
                guard let picture = picture(photos[n]), add(drawing.albumPage(photo: picture, date: date(photos[n]), number: n + 1)) else { return fail(L("PDF를 만들지 못했어요.")) }
            }
            let file = "momentcut-\(name)-\(L("앨범"))" + (parts.count > 1 ? "-\(i + 1)" : "") + ".pdf"
            guard let out = try? outbox.put(JPEGPDF.make(pages, title: album.name + " · Moment Cut"), name: file, type: "application/pdf") else { return fail(L("PDF를 만들지 못했어요.")) }
            files.append(out); count += pages.count
        }
        await send(files, L("{0}쪽 PDF를 만들었어요", count))
    }

    /// Only one export at a time.
    private func begin() -> String? {
        guard !isExporting, let album else { return nil }
        guard !isEmpty else { export = .failed(L("담긴 사진이 없어요.")); return nil }
        export = .preparing(done: 0, of: photos.count)
        outbox.empty()
        return AlbumLayout.fileName(album.name)
    }
    /// The full photo, or its small picture when the file is damaged.
    private func picture(_ photo: GalleryPhoto) -> (any CanvasImage)? {
        albums.library.data(photo).flatMap(images.decode) ?? albums.library.thumbnail(photo).flatMap(images.decode)
    }
    private func fail(_ text: String) { export = .failed(text) }
    private func send(_ files: [OutgoingFile], _ done: String) async {
        export = .none
        switch await sharing.deliver(files, title: album?.name ?? "Moment Cut") {
        case .shared: albums.talk.say(done)
        case .failed: albums.talk.say(L("저장하지 못했어요"))
        case .cancelled: break
        }
    }
}
