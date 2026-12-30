import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

/// 레이어: what the frame is made of, the front one first. Hold a row and drag it to another place.
struct StudioLayersSheet: View {
    let model: StudioModel
    @State private var renaming: StudioModel.Layer?
    @State private var newName = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(\.place) private var place
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            List {
                ForEach(model.layers) { layer in
                    row(layer)
                        .moveDisabled(!layer.row.canMove)
                        .swipeActions(edge: .trailing) {
                            if layer.row.canDel { Button(L("지우기"), systemImage: "trash", role: .destructive) { model.delete(layer.id) } }
                        }
                        .listRowInsets(EdgeInsets(top: 0, leading: edge, bottom: 0, trailing: edge - 8))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
                .onMove { from, to in if let first = from.first { model.moveLayer(from: first, to: to) } }
            }
            .listStyle(.plain)
            .scrollBounceBehavior(.basedOnSize)
            .animation(reduceMotion ? Tokens.Motion.fade : Tokens.Motion.spring, value: model.layers.map(\.id))
            .sheetBar(L("레이어")) { dismiss() }
        }
        .alert(L("이름 바꾸기"), isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }), presenting: renaming) { layer in
            TextField(layer.name, text: $newName)
            Button(L("취소"), role: .cancel) {}
            Button(L("바꾸기")) { model.rename(layer.id, to: newName) }
        }
        .modifier(SheetSize(width: 400, height: height, phone: [.height(height), .large]))
    }

    /// The rows can be sorted, so this is a list of the system, and those do not say how high they are.
    private var height: CGFloat { min(620, CGFloat(model.layers.count) * (place == .mac ? 32 : 51) + 92) }

    /// Where the title and the other sheets have their edge.
    private var edge: CGFloat { place == .phone ? place.margin : 24 }

    private func row(_ layer: StudioModel.Layer) -> some View {
        HStack(spacing: Tokens.Space.xs) {
            Button { model.select(layer.id); dismiss() } label: {
                Label { Text(layer.name) } icon: { Image(systemName: symbol(layer.row)).rowSymbol() }.type(.body).lineLimit(1)
                    .foregroundStyle(layer.isSelected ? Tokens.Colors.accent : Tokens.Colors.ink)
                    .opacity(layer.row.hidden ? 0.4 : 1)
                    .frame(maxWidth: .infinity, minHeight: place.control, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityAddTraits(layer.isSelected ? .isSelected : [])
            if layer.row.canHide {
                Button { model.hide(layer.id) } label: { icon(layer.row.hidden ? "eye.slash" : "eye") }.accessibilityLabel(layer.hideLabel)
            }
            if layer.row.fixed { icon("lock").accessibilityHidden(true) } else { menu(layer) }
        }
        .buttonStyle(.plain)
    }
    private func icon(_ name: String) -> some View {
        Image(systemName: name).foregroundStyle(Tokens.Colors.ink2).frame(width: place.control, height: place.control).contentShape(Rectangle())
    }

    private func menu(_ layer: StudioModel.Layer) -> some View {
        Menu {
            Button(L("한 층 앞으로"), systemImage: "chevron.up") { model.moveUp(layer.id) }.disabled(!layer.row.up)
            Button(L("한 층 뒤로"), systemImage: "chevron.down") { model.moveDown(layer.id) }.disabled(!layer.row.down)
            if layer.row.canLock { Button(layer.row.locked ? L("잠금 풀기") : L("잠그기"), systemImage: layer.row.locked ? "lock.open" : "lock") { model.lock(layer.id) } }
            if layer.canRename { Button(L("이름 바꾸기"), systemImage: "character.cursor.ibeam") { newName = layer.name; renaming = layer } }
            if layer.row.canDup { Button(L("복제"), systemImage: "plus.square.on.square") { model.duplicate(layer.id) } }
            if layer.row.canDel { Button(L("지우기"), systemImage: "trash", role: .destructive) { model.delete(layer.id) } }
        } label: { icon(layer.row.locked ? "lock" : "chevron.up.chevron.down") }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(L("{0}, 순서와 더 보기", layer.name))
    }

    private func symbol(_ row: LayerRow) -> String {
        switch row.kind {
        case .logo, .overlay: "photo"
        case .text: "textformat"
        case .pin: "face.smiling"
        case .photos: "square.grid.2x2"
        case .bg: "paintpalette"
        case .core: row.key == "date" ? "calendar" : row.key == "deco" ? "sparkles" : "textformat"
        }
    }
}
