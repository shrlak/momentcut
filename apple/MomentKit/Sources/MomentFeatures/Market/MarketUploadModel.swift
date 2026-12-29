import Foundation
import MomentEngine
import MomentServices
import Observation

/// "내 프레임 올리기" and "마켓 프레임 고치기".
@MainActor @Observable public final class MarketUploadModel: Identifiable {
    /// Whether the account can sell already.
    public private(set) var state: Loadable<MarketService.Seller> = .loading
    /// The item that is being changed, nil for a new one.
    public let editing: MarketItem?
    /// Id of the frame to send. nil while changing an item means "파일은 그대로".
    public private(set) var picked: String?
    public var title = "" { didSet { if title.utf16.count > 30 { title = title.limited(30) } } }
    public var price = 0
    public var about = "" { didSet { if about.utf16.count > 400 { about = about.limited(400) } } }
    /// "#겨울 #가족", at most 6
    public var tags = "" { didSet { if tags.utf16.count > 80 { tags = tags.limited(80) } } }
    public var sellerName = "" { didSet { if sellerName.utf16.count > 20 { sellerName = sellerName.limited(20) } } }
    public var agreesToTerms = false
    /// "내가 직접 만들었고 …"
    public var madeItMyself = false
    /// What is going on, or what is missing or went wrong.
    public private(set) var message = ""
    public private(set) var isBusy = false

    @ObservationIgnored private let market: MarketModel
    /// Shapes the market keeps a frame picture for.
    static let shapes = ["strip", "wide", "square"]
    static let maxFile = 1200 * 1024, maxLogo = 900 * 1024, maxPicture = 115 * 1024

    init(editing: MarketItem?, market: MarketModel) {
        self.editing = editing; self.market = market
        if let editing {
            title = editing.title; price = editing.price; about = editing.description; tags = editing.tags.map { "#" + $0 }.joined(separator: " ")
        } else if let first = frames.first { picked = first.id; title = first.name }
    }

    /// Also for "다시 시도".
    public func load() async {
        state = .loading
        do {
            let seller = try await market.service.seller()
            if sellerName.isEmpty { sellerName = seller.sellerName ?? "" }
            state = .ready(seller)
        } catch { state = MarketTexts.failed(error) }
    }

    // MARK: the form

    public var heading: String { editing == nil ? L("내 프레임 올리기") : L("마켓 프레임 고치기") }
    public var sendTitle: String { editing == nil ? L("마켓에 올리기") : L("저장") }
    /// The frames to choose from.
    public var frames: [SavedFrame] { market.frames.store.frames }
    /// There is nothing to send: say `emptyText` and offer `makeFrame()`.
    public var isEmpty: Bool { editing == nil && frames.isEmpty }
    public var emptyText: String { L("올릴 내 프레임이 없어요. 내 프레임에서 먼저 만들어 주세요.") }
    public func makeFrame() async {
        market.closeUpload()
        market.frames.show(.mine)
        await market.frames.newFromCurrent()
    }

    /// 0 and 1; an older item keeps its price in the list until it is changed.
    public var prices: [Int] { AppConfig.marketPrices + (editing.map { AppConfig.marketPrices.contains($0.price) ? [] : [$0.price] } ?? []) }
    public func priceTitle(_ price: Int) -> String { price == 0 ? L("무료 나눔 (0 Moments)") : MarketTexts.moments(price) }

    /// Chooses the frame to send; nil keeps the file of the item that is changed. The title follows until the person writes an own one.
    public func pick(_ frame: SavedFrame?) {
        guard frame != nil || editing != nil else { return }
        picked = frame?.id
        if let frame, editing == nil, title.trimmed.isEmpty || frames.contains(where: { $0.name == title }) { title = frame.name }
    }
    public func preview(of frame: SavedFrame, scale: Double = 0.08) -> (any CanvasImage)? { market.frames.drawing.preview(frame.cfg, scale) }
    /// Said when the chosen frame loses something on the way.
    public var pictureNote: String? {
        guard let frame = pickedFrame, (frame.cfg.overlay?.pictures ?? [:]).contains(where: { !Self.shapes.contains($0.key) }) else { return nil }
        return L("6컷·9컷 모양의 프레임 그림은 빼고 올려요. 마켓에는 4컷 모양의 그림만 올릴 수 있어요.")
    }
    /// The first time the seller's name and the terms are needed as well.
    public var needsSeller: Bool { state.value.map { !$0.isReady } ?? false }
    public var needsTerms: Bool { state.value.map { $0.sellerAgreedAt == nil } ?? false }
    public let termsURL = AppConfig.page("terms.html#market")
    public var payoutNote: String { L("유료 프레임은 판매 금액에서 수수료를 뺀 만큼이 판매 수익으로 쌓여요. 출금(정산)은 아직 준비 중이에요.") }
    private var pickedFrame: SavedFrame? { picked.flatMap { id in frames.first { $0.id == id } } }

    // MARK: sending

    public func send() async {
        guard !isBusy, let seller = state.value else { return }
        let name = sellerName.trimmed
        if editing == nil, pickedFrame == nil { return message = L("올릴 프레임을 골라 주세요.") }
        if title.trimmed.utf16.count < 2 { return message = L("제목을 2글자 이상 적어 주세요.") }
        if needsSeller, name.utf16.count < 2 { return message = L("판매자 이름은 2글자 이상이에요.") }
        if needsTerms, !agreesToTerms { return message = L("판매자 약관 동의가 필요해요.") }
        guard madeItMyself else { return message = L("직접 만든 프레임인지 확인해 주세요.") }
        isBusy = true
        defer { isBusy = false }
        var upload = MarketService.Upload(id: editing?.id, title: title.trimmed, description: about.trimmed, tags: tags, price: price)
        if let frame = pickedFrame {
            switch file(of: frame) {
            case .success(let text): upload.file = text
            case .failure(let problem): return message = problem.text
            }
            upload.thumb = thumbnail(of: frame)?.base64EncodedString()
        }
        do {
            if needsSeller {
                message = L("판매자 정보를 저장하는 중이에요…")
                try await market.service.becomeSeller(name: name == seller.sellerName ? nil : name, agree: needsTerms)
                state = .ready(try await market.service.seller())
            }
            message = L("올리는 중이에요…")
            let item = try await market.service.upload(upload)
            message = ""
            market.talk.say(editing == nil ? L("\"{0}\"을 마켓에 올렸어요", item.title) : L("고쳤어요"))
            await market.uploaded(new: editing == nil)
        } catch { message = MarketTexts.error(error) }
    }

    struct Problem: Error { let text: String }
    /// The frame file as the server wants it: version 2, no id, pictures only for the 4컷 shapes ("frameFile" in js/market.js).
    func file(of frame: SavedFrame) -> Result<String, Problem> {
        var cfg = market.frames.drawing.sanitize(frame.cfg)
        cfg.layout = frame.cfg.layout
        cfg.keepPictures { shape, _ in Self.shapes.contains(shape) }
        var (file, lost) = market.frames.file(id: nil, name: frame.name, cfg)
        // Other people would get a frame without its picture.
        if lost { return .failure(Problem(text: L("프레임 그림을 찾을 수 없어요. 프레임을 고친 뒤 다시 올려 주세요."))) }
        file.version = FrameFile.marketVersion
        guard let text = try? file.json(), text.utf8.count <= Self.maxFile, (cfg.logo?.src.utf8.count ?? 0) <= Self.maxLogo else {
            return .failure(Problem(text: MarketTexts.error(APIError("too_large"))))
        }
        return .success(text)
    }
    /// The picture for the market: the frame with sample photos in its own shape, as a JPEG small enough for the server ("makeThumb" in js/market.js).
    func thumbnail(of frame: SavedFrame) -> Data? {
        for scale in [0.3, 0.24, 0.18] {
            guard let image = market.frames.drawing.preview(frame.cfg, scale), image.pixelWidth <= 1200, image.pixelHeight <= 1600 else { continue }
            for quality in [0.82, 0.7, 0.58] {
                if let data = market.frames.images.jpeg(image, quality: quality), data.count <= Self.maxPicture { return data }
            }
        }
        return nil
    }
}
