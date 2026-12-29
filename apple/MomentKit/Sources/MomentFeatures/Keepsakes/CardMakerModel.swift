import Foundation
import MomentEngine
import MomentServices
import Observation

/// 카드 만들기: a postcard, an invitation or a thank-you card with the finished photo, to save or print.
@MainActor @Observable public final class CardMakerModel: Identifiable {
    public enum Work: Equatable { case none, making, failed(String) }
    private static let key = "momentcut:cards:v1"

    public let photo: FinishedPhoto
    public private(set) var design: CardDesign
    /// Which side is shown: 0 or 1.
    public private(set) var side = 0
    public private(set) var preview: (any CanvasImage)?
    public private(set) var work = Work.none
    @ObservationIgnored public var redrawDelay: Duration = .milliseconds(140)
    @ObservationIgnored private let drawing: any KeepsakeDrawing
    @ObservationIgnored private let images: any ImageTools
    @ObservationIgnored private let sharing: any SharingDevice
    @ObservationIgnored private let printer: any CardPrinterDevice
    @ObservationIgnored private let store: any KeyValueStore
    @ObservationIgnored private let outbox: Outbox
    @ObservationIgnored private let talk: any Announcer
    @ObservationIgnored private var redraw: Task<Void, Never>?

    public init(photo: FinishedPhoto, drawing: any KeepsakeDrawing, images: any ImageTools, sharing: any SharingDevice, printer: any CardPrinterDevice, store: any KeyValueStore, outbox: Outbox, announcer: any Announcer) {
        self.photo = photo; self.drawing = drawing; self.images = images; self.sharing = sharing; self.printer = printer; self.store = store; self.outbox = outbox; talk = announcer
        // The last card wins; before that the one that fits the frame's edition.
        design = store.value(CardDesign.self, Self.key) ?? CardDesign(edition: photo.edition)
        draw()
    }

    public var kinds: [CardKind] { CardKind.allCases }
    public var templates: [CardTemplate] { CardTemplate.all(design.kind) }
    public var fields: [CardField] { design.kind.fields }
    public var page: CardPage { design.kind.sides[side] }
    public var infoText: String { L("300dpi로 만들어요. 접는 카드는 양면 인쇄 후 가운데를 접어요. 이 기기 안에서만 만들어요.") }

    public func choose(_ kind: CardKind) {
        guard kind != design.kind else { return }
        design.kind = kind; design.tpl = CardTemplate.all(kind)[0].id; side = 0
        changed()
    }
    /// Own texts stay when the occasion changes.
    public func choose(_ template: CardTemplate) { guard templates.contains(template) else { return }; design.tpl = template.id; changed() }
    public func show(side new: Int) { guard design.kind.sides.indices.contains(new), new != side else { return }; side = new; draw() }

    /// The person's own text; empty means the ready-made one.
    public func text(_ field: CardField) -> String { design.own(field) }
    public func setText(_ field: CardField, _ text: String) {
        design.setOwn(field, text)
        // Shows the side the text is on; the receiver of a thank-you card is on both.
        if !(design.kind == .thanks && field == .to) { side = field.side }
        store.store(design, Self.key)
        redraw?.cancel()
        redraw = Task { [weak self, redrawDelay] in try? await Task.sleep(for: redrawDelay); if !Task.isCancelled { self?.draw() } }
    }
    public func placeholder(_ field: CardField) -> String { field.example.isEmpty ? design.template.text(field) : field.example }
    /// "제목 (비우면 기본 문구)"
    public func label(_ field: CardField) -> String { design.template.text(field).isEmpty ? field.label : field.label + " " + L("(비우면 기본 문구)") }

    private func changed() { store.store(design, Self.key); draw() }
    private func draw() { redraw?.cancel(); preview = images.fitted(drawing.card(design, page: page, photo: photo.image), side: 1120) }

    /// Each side as its own PNG.
    public func savePNG() async {
        guard begin() else { return }
        let stamp = KeepsakeText.stamp(Date()), design = design
        var files: [OutgoingFile] = []
        for page in design.kind.sides {
            await Task.yield()
            guard let data = images.png(drawing.card(design, page: page, photo: photo.image)),
                  let file = try? outbox.put(data, name: "momentcut-\(design.kind.rawValue)-\(page.rawValue)-\(stamp).png", type: "image/png") else { work = .failed(L("만들지 못했어요. 다시 눌러 주세요")); return }
            files.append(file)
        }
        await deliver(files, L("{0} {1}장을 저장했어요", design.kind.name, files.count))
    }
    /// Two pages in the size of the paper; folded cards are sheets of double width.
    public func savePDF() async { if begin(), let file = await pdf() { await deliver([file], L("PDF를 저장했어요")) } }
    public func print() async {
        guard begin(), let file = await pdf() else { return }
        let size = design.kind.inches
        do {
            _ = try await printer.print(PrintJob(pdf: file, width: design.kind.isFolded ? size.width * 2 : size.width, height: size.height, isTwoSided: design.kind.isFolded))
            work = .none
        } catch { work = .failed(L("인쇄하지 못했어요. 다시 해 주세요")) }
    }

    private func begin() -> Bool { guard work != .making else { return false }; work = .making; outbox.empty(); return true }
    private func pdf() async -> OutgoingFile? {
        var pages: [JPEGPDF.Page] = []
        let design = design
        for page in design.kind.sheets {
            await Task.yield()
            let size = page.pixels(design.kind)
            guard let data = images.jpeg(drawing.card(design, page: page, photo: photo.image), quality: 0.92) else { work = .failed(L("PDF를 만들지 못했어요")); return nil }
            pages.append(.init(jpeg: data, pixels: size, points: (Double(size.width) * 72 / 300, Double(size.height) * 72 / 300)))
        }
        guard let file = try? outbox.put(JPEGPDF.make(pages, title: design.text(.title)), name: "momentcut-\(design.kind.rawValue)-\(KeepsakeText.stamp(Date())).pdf", type: "application/pdf") else { work = .failed(L("PDF를 만들지 못했어요")); return nil }
        return file
    }
    private func deliver(_ files: [OutgoingFile], _ done: String) async {
        switch await sharing.deliver(files, title: design.kind.name) {
        case .shared: work = .none; talk.say(done)
        case .cancelled: work = .none
        case .failed: work = .failed(L("저장하지 못했어요"))
        }
    }
}
