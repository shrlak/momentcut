import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

/// 스티커: a tap puts one on the strip, where it is moved with the fingers.
struct EditStickerTray: View {
    let model: EditModel
    @Binding var isTyping: Bool
    @State private var text = ""
    @State private var color = "#ffffff"
    @FocusState private var isFocused: Bool
    @Environment(\.place) private var place

    var body: some View {
        VStack(spacing: Tokens.Space.s) {
            Segments(L("스티커"), model.stickerParts.map { ($0, $0.name) }, value: Binding(get: { part }, set: { model.stickerPart = $0 }), full: true)
            EditScroll {
                switch part {
                case .art: grid(model.stickerArt)
                case .emoji: grid(model.stickerEmoji)
                case .text: words
                }
            }
        }
        .onChange(of: isFocused) { isTyping = isFocused && place == .phone }
        .onDisappear { isTyping = false }
    }
    /// Not every edition has drawn stickers.
    private var part: EditModel.StickerPart { model.stickerParts.contains(model.stickerPart) ? model.stickerPart : model.stickerParts[0] }

    private func grid(_ choices: [EditModel.StickerChoice]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 5), spacing: 4) {
            ForEach(choices) { choice in
                Button { Task { await model.add(choice) } } label: {
                    picture(choice)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .overlay(alignment: .topTrailing) { if choice.isLocked { Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(Tokens.Colors.ink2) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(choice.isLocked ? L("{0}, 잠김", choice.name) : choice.name)
            }
        }
    }
    @ViewBuilder private func picture(_ choice: EditModel.StickerChoice) -> some View {
        switch choice.kind {
        case .emoji: Text(choice.id).font(.system(size: 28))
        case .art: EditTile(key: choice.id) { model.tile(sticker: choice.id) }.frame(width: 44, height: 44)
        }
    }

    // MARK: 글자

    private var words: some View {
        VStack(spacing: Tokens.Space.m) {
            EditField(prompt: L("붙일 글자"), text: $text).focused($isFocused).onSubmit(add)
            HStack(spacing: Tokens.Space.l) {
                ScrollView(.horizontal) { EditPens(chosen: color) { color = $0 } }.scrollIndicators(.never)
                Button(L("붙이기"), action: add).buttonStyle(.quiet).disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
    private func add() {
        model.add(text: text, color: color)
        text = ""; isFocused = false
    }
}

/// 낙서: pens, their colour and how wide they draw. The strip is the paper.
struct EditDoodleTray: View {
    @Bindable var model: EditModel
    @Environment(\.place) private var place

    var body: some View {
        VStack(spacing: Tokens.Space.s) {
            Segments(L("낙서"), EditModel.doodleTools.map { ($0, EditModel.name($0)) }, value: $model.doodleTool, full: true)
            EditScroll(spacing: Tokens.Space.s) {
                ScrollView(.horizontal) { EditPens(chosen: model.doodleTool == .eraser ? nil : model.doodleColor, own: $model.doodleColor.colour) { model.doodleColor = $0 } }
                    .scrollIndicators(.never)
                    .contentMargins(.horizontal, place == .phone ? place.margin : 0, for: .scrollContent)
                    .padding(.horizontal, place == .phone ? -place.margin : 0)
                ValueSlider(name: L("굵기"), value: $model.doodleWidth, range: EditModel.doodleWidths)
                Button(L("모두 지우기")) { model.clearDoodle() }.buttonStyle(.quiet).disabled(!model.hasDoodle)
            }
        }
    }
}

/// The colours of the pens, also for written stickers.
private struct EditPens: View {
    let chosen: String?
    var own: Binding<Color>?
    let choose: (String) -> Void

    var body: some View { Colours(colours: EditModel.doodleColors.map(\.hex), chosen: chosen, own: own, choose: choose) }
}
