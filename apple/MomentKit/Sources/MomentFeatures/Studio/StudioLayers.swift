import Foundation
import MomentEngine
import MomentServices

// 레이어: what the frame is made of, the front one first. Every change here is a step back of its own.

extension StudioModel {
    public struct Layer: Identifiable, Equatable {
        public let row: LayerRow
        public var id: String { row.key }
        public let name: String
        public let isSelected: Bool
        /// "숨기기: 로고" or "보이기: 로고"
        public var hideLabel: String { row.hidden ? L("보이기: {0}", name) : L("숨기기: {0}", name) }
        public var lockLabel: String { row.locked ? L("잠금 풀기: {0}", name) : L("잠그기: {0}", name) }
        /// 배경 and 사진 칸 keep their names.
        public var canRename: Bool { !row.fixed }
    }
    public var layers: [Layer] { layerList(cfg).map { Layer(row: $0, name: name(of: $0), isSelected: $0.key == selection) } }

    /// The person's own name as it is; the names the app gives in the language of the app.
    private func name(of row: LayerRow) -> String {
        guard cfg.layers?.names?.contains(where: { $0.k == row.key }) != true else { return row.name }
        switch row.kind {
        case .text: return texts.first { "t_" + $0.id == row.key }?.t.trimmed.isEmpty == false ? row.name : L("글자")
        case .pin:
            guard let pin = stickers.first(where: { "p_" + $0.id == row.key }) else { return row.name }
            return L("스티커 {0}", pin.t == nil && pin.a != nil ? L(String(row.name.dropFirst("스티커 ".count))) : pin.e ?? "")
        default: return L(row.name)
        }
    }

    /// Chooses a layer and opens the tool that changes it; nil lets go. On an iPhone the list closes to show the tool.
    public func select(_ key: String?) {
        guard key != selection || key != nil else { return }
        guard let key else { selection = nil; return }
        guard layerList(cfg).contains(where: { $0.key == key }) else { return }
        selection = key
        let place: (Tool, Part) = switch key {
        case "bg": (.background, .colour)
        case "photos": (.slots, .slots)
        case "overlay": (.picture, .picture)
        case "logo": (.picture, .logo)
        case "deco": (.sticker, .top)
        case "title", "msg", "date", "brand": (.text, .title)
        default: key.hasPrefix("t_") ? (.text, .more) : (.sticker, .stickers)
        }
        tool = place.0
        partOf[place.0] = place.1
    }
    /// ↑ and ↓ in the list
    public func selectNeighbour(_ step: Int) {
        let rows = layerList(cfg)
        guard let i = rows.firstIndex(where: { $0.key == selection }) else { return select(rows.first?.key) }
        if rows.indices.contains(i + step) { select(rows[i + step].key) }
    }

    private func row(_ key: String) -> LayerRow? { layerList(cfg).first { $0.key == key } }

    /// Hides without deleting, or shows again.
    public func hide(_ key: String) { if row(key)?.canHide == true { change { $0.layerHide(key) } } }
    /// Locked: it cannot be touched on the preview, moved with the keys, copied or deleted.
    public func lock(_ key: String) { if row(key)?.canLock == true { change { $0.layerLock(key) } } }
    /// An empty name gives the usual name back.
    public func rename(_ key: String, to name: String) { if row(key)?.fixed == false { change { $0.layerRename(key, name) } } }

    /// 앞으로, 뒤로. The frame picture only jumps over or under the photos.
    public func moveUp(_ key: String) { if row(key)?.up == true { change { $0.layerMove(key, 1) } } }
    public func moveDown(_ key: String) { if row(key)?.down == true { change { $0.layerMove(key, -1) } } }
    /// For `List.onMove`: row `from` goes in front of row `to`. Texts, stickers and the logo stay among themselves, at the top.
    public func moveLayer(from: Int, to: Int) {
        let rows = layerList(cfg)
        guard rows.indices.contains(from), rows[from].canMove else { return }
        let key = rows[from].key
        if key == "overlay" {
            guard let photos = rows.firstIndex(where: { $0.key == "photos" }) else { return }
            return to <= photos ? moveUp(key) : moveDown(key)
        }
        let count = layerOrder(cfg).count, place = min(count - 1, max(0, to > from ? to - 1 : to))
        // The list begins at the front, the frame's own order at the back.
        change { $0.layerMoveTo(key, count - 1 - place) }
    }

    /// Texts and stickers. The copy lies right in front of the original and is chosen.
    public func duplicate(_ key: String) {
        guard let row = row(key), row.kind == .text || row.kind == .pin else { return }
        if row.kind == .text, texts.count >= MAX_TEXTS { return talk.say(L("글자는 {0}개까지 넣을 수 있어요", MAX_TEXTS)) }
        if row.kind == .pin, stickers.count >= MAX_PINS { return talk.say(L("프레임 스티커는 {0}개까지 붙일 수 있어요", MAX_PINS)) }
        var copy: String?
        change { copy = $0.layerDup(key) }
        if let copy { select(copy) }
    }
    /// Without a question, because one step back brings it again. Date and small text are only switched off.
    public func delete(_ key: String) {
        guard let row = row(key), !row.fixed else { return }
        guard !row.locked else { return talk.say(L("잠긴 레이어예요. 잠금을 풀고 지워 주세요")) }
        if row.canDel { change { $0.layerDelete(key) } }
    }
}
