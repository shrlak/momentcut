import Foundation
import MomentEngine
import MomentServices
import Observation

/// What is remembered about gifts: the sender's name, the last cover, and the sound when a gift opens.
struct GiftOptions: Codable {
    var from = "", cover = GiftCover.gold, sound = true
    private static let key = "momentcut:gift:v1"
    init(_ store: any KeyValueStore) { if let kept = store.value(GiftOptions.self, Self.key) { self = kept } }
    func save(_ store: any KeyValueStore) { store.store(self, Self.key) }
}

/// 선물 링크: the finished photo behind a card that has to be scratched open. As a link for 30 days, or as a file.
@MainActor @Observable public final class GiftMakerModel: Identifiable {
    public enum State: Equatable {
        case editing
        case uploading, makingFile
        /// A link exists. It stays valid when the text is changed afterwards; a new link has to be made then.
        case ready(id: String, url: URL, until: String)
        case failed(String)
    }

    public let photo: FinishedPhoto
    public var from: String { didSet { let cut = from.limited(Gift.fromLength); if cut != from { from = cut }; changed(from != oldValue) } }
    public var note = "" { didSet { let cut = note.limited(Gift.noteLength); if cut != note { note = cut }; changed(note != oldValue) } }
    public var cover: GiftCover { didSet { changed(cover != oldValue) } }
    public private(set) var state = State.editing
    @ObservationIgnored private let gifts: GiftService
    @ObservationIgnored private let store: any KeyValueStore
    @ObservationIgnored private let images: any ImageTools
    @ObservationIgnored private let sharing: any SharingDevice
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let outbox: Outbox
    @ObservationIgnored private let talk: any Announcer

    public init(photo: FinishedPhoto, gifts: GiftService, store: any KeyValueStore, images: any ImageTools, sharing: any SharingDevice, system: any SystemDevice, outbox: Outbox, announcer: any Announcer) {
        self.photo = photo; self.gifts = gifts; self.store = store; self.images = images; self.sharing = sharing; self.system = system; self.outbox = outbox; talk = announcer
        let options = GiftOptions(store)
        from = options.from; cover = options.cover
    }

    public var isBusy: Bool { state == .uploading || state == .makingFile }
    /// Links that were made here and are still valid are listed under 갤러리 › 선물.
    public var infoText: String { L("링크는 30일 동안 열려요. 링크를 가진 사람은 누구나 사진을 볼 수 있어요.") }
    /// The address for the QR (error correction M, quiet zone 4 modules).
    public var link: URL? { if case .ready(_, let url, _) = state { url } else { nil } }

    private func changed(_ really: Bool) {
        guard really else { return }
        var options = GiftOptions(store)
        options.from = from.oneLine(Gift.fromLength); options.cover = cover
        options.save(store)
        // The link on the screen would show the old text.
        if !isBusy { state = .editing }
    }

    /// Uploads the photo. Only this makes it readable for others; the screen shows `infoText` before.
    public func createLink() async {
        guard !isBusy else { return }
        state = .uploading
        guard let small = images.giftJPEG(photo.image, maxBytes: GiftService.maxBytes, width: 1600) else { state = .failed(L("사진이 너무 커요.")); return }
        do {
            let made = try await gifts.create(jpeg: small.data, cover: cover, note: note, from: from)
            state = .ready(id: made.id, url: KeepsakeLink.gift(made.id).url, until: L("{0}까지 열 수 있어요.", AppText.day(made.expiresAt)))
        } catch { state = .failed(GiftService.text(for: error)) }
    }
    public func shareLink() async {
        guard let link else { return }
        let name = from.oneLine(Gift.fromLength)
        let text = name.isEmpty ? L("네컷 선물을 보냈어요. 긁어서 열어 보세요") : L("{0}님이 네컷 선물을 보냈어요. 긁어서 열어 보세요", name)
        if await sharing.share(ShareContent(title: L("Moment Cut 선물"), text: text, url: link)) == .failed { copyLink() }
    }
    public func copyLink() { if let link { talk.say(system.copy(link.absoluteString) ? L("링크를 복사했어요") : L("링크를 복사하지 못했어요")) } }

    /// 파일로 보내기: one HTML file that opens without the internet. Nothing is uploaded.
    public func sendFile() async {
        guard !isBusy else { return }
        let before = state
        state = .makingFile
        await Task.yield()
        guard let small = images.giftJPEG(photo.image, maxBytes: 900 * 1024, width: 1400) else { state = .failed(L("사진이 너무 커서 파일을 만들지 못했어요.")); return }
        let page = GiftFile.html(jpeg: small.data, width: small.width, height: small.height, cover: cover, note: note, from: from, english: Localizer.shared.language.printed == .en)
        guard let file = try? outbox.only(page, name: "momentcut-선물.html", type: "text/html") else { state = .failed(L("파일을 만들지 못했어요.")); return }
        let result = await sharing.deliver([file], title: L("Moment Cut 선물"))
        state = result == .failed ? .failed(L("파일을 만들지 못했어요.")) : before
        if result == .shared { talk.say(L("파일을 만들었어요. 받는 사람이 열어서 긁을 수 있어요.")) }
    }
}
