import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

/// The controls of the open tool, page by page. Everything here changes the frame at once and is one step back.
struct StudioTools: View {
    let model: StudioModel
    @Environment(\.place) private var place

    var body: some View {
        VStack(alignment: .leading, spacing: place == .phone ? Tokens.Space.s : Tokens.Space.l) {
            if model.tool.parts.count > 1 {
                Segments(model.tool.name, model.tool.parts.map { ($0, $0.name) }, value: Binding(get: { model.part }, set: { model.part = $0 }), full: true)
            }
            page
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(Tokens.Motion.fade, value: model.part)
    }

    @ViewBuilder private var page: some View {
        switch model.part {
        case .colour: StudioBackgroundPage(model: model)
        case .theme: StudioThemePage(model: model)
        case .slots: StudioSlotsPage(model: model)
        case .title: StudioTitlePage(model: model)
        case .more: StudioTextPage(model: model)
        case .stickers: StudioStickerPage(model: model)
        case .top: StudioOptions(options: model.tops, isOn: { model.cfg.top.contains($0) }) { model.toggle(top: $0) }
        case .corner: StudioOptions(options: model.corners, isOn: { model.cfg.corner == $0 }) { model.choose(corner: $0) }
        case .bottom: StudioOptions(options: model.bottoms, isOn: { model.cfg.bottom == $0 }) { model.choose(bottom: $0) }
        case .picture: StudioPicturePage(model: model)
        case .logo: StudioLogoPage(model: model)
        }
    }
}

// MARK: - 배경

private struct StudioBackgroundPage: View {
    let model: StudioModel

    var body: some View {
        // Choosing a colour while a finished background is on changes to the own one.
        StudioSwatches(model: model, colour: own, isOn: model.pattern != nil || model.cfg.bg == "custom")
        Line(name: L("무늬")) {
            ValueMenu(text: StudioModel.patterns.first { $0.id == model.pattern }.map { StudioModel.name($0.name) } ?? L("없음")) {
                ForEach(StudioModel.patterns, id: \.id) { pattern in Button(StudioModel.name(pattern.name)) { model.choose(pattern: pattern.id) } }
            }
        }
        Line(name: L("내 사진으로")) { StudioPicker(isBusy: model.isWorking) { await model.addPicture($0, asBackground: true) } }
        StudioSliders(model: model, sliders: model.sliders)
        StudioTiles(items: model.backgrounds, name: { StudioModel.name($0.name) }, isOn: { model.cfg.bg == $0.id }, picture: { model.tile($0) }) { model.choose($0) }
        ForEach(model.colours.filter { $0 != own }, id: \.self) { StudioColourLine(model: model, colour: $0) }
    }
    private var own: StudioModel.Colour { model.cfg.bg == "custom" ? .plain : .first }
}

private struct StudioThemePage: View {
    let model: StudioModel

    var body: some View {
        Line(name: L("에디션")) {
            ValueMenu(text: model.edition.name) {
                Picker(L("에디션"), selection: Binding(get: { model.edition }, set: { model.choose($0) })) {
                    ForEach(FrameEdition.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .pickerStyle(.inline)
            }
        }
        StudioTiles(items: model.themes, name: { StudioModel.name($0.name) }, isOn: { model.isChosen($0) }, picture: { model.tile($0) }) { model.choose($0) }
        Button(L("기본 장식·글자 끄기")) { model.clearDecoration() }.buttonStyle(.quiet)
    }
}

/// Small prints beside each other; the chosen one has the frame in the accent colour.
private struct StudioTiles<Item: Identifiable>: View {
    let items: [Item]
    let name: (Item) -> String
    let isOn: (Item) -> Bool
    let picture: (Item) -> any CanvasImage
    let choose: (Item) -> Void
    @Environment(\.place) private var place

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: Tokens.Space.s) {
                ForEach(items) { item in
                    Button { choose(item) } label: { StudioTile(image: picture(item)).frame(width: 64, height: 64).thumb(chosen: isOn(item)).contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                        .help(name(item))
                        .accessibilityLabel(name(item))
                        .accessibilityAddTraits(isOn(item) ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.never)
        .scrollClipDisabled(place == .phone)
        .frame(height: 72)
    }
}

// MARK: - 사진 칸

private struct StudioSlotsPage: View {
    let model: StudioModel

    var body: some View {
        StudioSliders(model: model, sliders: [.gap, .radius, .margin])
        Line(name: L("테두리")) {
            ValueMenu(text: BORDERS.first { $0.id == model.cfg.border }.map { StudioModel.name($0.name) } ?? L("없음")) {
                Picker(L("테두리"), selection: Binding(get: { model.cfg.border }, set: { model.choose(border: $0) })) {
                    ForEach(BORDERS) { Text(StudioModel.name($0.name)).tag($0.id) }
                }
                .pickerStyle(.inline)
            }
        }
        StudioSliders(model: model, sliders: [.shadow, .slotLine])
        ForEach(model.colours, id: \.self) { StudioColourLine(model: model, colour: $0) }
        Button(L("처음대로")) { model.resetSlots() }.buttonStyle(.quiet)
    }
}

// MARK: - 글자

private struct StudioTitlePage: View {
    let model: StudioModel

    var body: some View {
        if model.hidesTitle {
            Text(L("지금 고른 아래 장식에는 제목과 문구가 보이지 않아요.")).type(.small).foregroundStyle(Tokens.Colors.ink2)
        }
        StudioWords(model: model, field: .title)
        StudioWords(model: model, field: .line)
        StudioFontLine(chosen: model.cfg.titleFont) { model.choose(titleFont: $0) }
        ForEach(model.colours, id: \.self) { StudioColourLine(model: model, colour: $0) }
        Line(name: L("날짜")) {
            HStack(spacing: Tokens.Space.m) {
                if model.showsDate { dates }
                Toggle(L("날짜"), isOn: Binding(get: { model.showsDate }, set: { model.showsDate = $0 })).labelsHidden().toggleStyle(.switch)
            }
        }
        Line(name: L("맨 아래 작은 글씨")) {
            Toggle(L("맨 아래 작은 글씨"), isOn: Binding(get: { model.showsBrand }, set: { model.showsBrand = $0 })).labelsHidden().toggleStyle(.switch)
        }
        if model.showsBrand { StudioWords(model: model, field: .brand) }
    }

    private var dates: some View {
        ValueMenu(text: model.dateFormats.first { $0.id == model.cfg.dateFmt }.map { StudioModel.name($0.name) } ?? "") {
            ForEach(model.dateFormats) { format in Button(StudioModel.name(format.name)) { model.choose(dateFormat: format.id) } }
        }
    }
}

/// 글자 더 넣기: texts at any place of the frame.
private struct StudioTextPage: View {
    let model: StudioModel

    var body: some View {
        if model.selectedText != nil {
            StudioWords(model: model, field: .text, wantsCursor: Binding(get: { model.wantsKeyboard }, set: { model.wantsKeyboard = $0 }))
            StudioFontLine(chosen: model.selectedText?.font ?? "") { model.choose(font: $0) }
            StudioSliders(model: model, sliders: [.textSize])
            StudioSwatches(model: model, colour: .text, isOn: true)
            StudioSliders(model: model, sliders: [.outline, .textTilt])
            StudioColourLine(model: model, colour: .outline)
            HStack {
                add
                Spacer()
                Button(L("이 글자 지우기")) { if let key = model.selection { model.delete(key) } }.foregroundStyle(Tokens.Colors.danger)
            }
            .buttonStyle(.quiet)
        } else {
            Text(model.textNote).type(.small).foregroundStyle(Tokens.Colors.ink2)
            ForEach(model.texts) { text in
                Button { model.select("t_" + text.id) } label: { Text(text.t).type(.body).lineLimit(1).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle()) }
                    .buttonStyle(.plain)
            }
            add.buttonStyle(.quiet)
        }
    }
    private var add: some View { Button(L("글자 넣기"), systemImage: "plus") { model.addText() }.disabled(!model.canAddText) }
}

private struct StudioWords: View {
    let model: StudioModel
    let field: StudioModel.Field
    var wantsCursor: Binding<Bool>?
    var body: some View { FrameField(hint: field.placeholder, text: Binding(get: { model.text(field) }, set: { model.write($0, in: field) }), wantsCursor: wantsCursor) }
}

private struct StudioFontLine: View {
    let chosen: String
    let choose: (String) -> Void

    var body: some View {
        Line(name: L("글꼴")) {
            ValueMenu(text: TITLE_FONTS.first { $0.id == chosen }.map { StudioModel.name($0.name) } ?? "") {
                Picker(L("글꼴"), selection: Binding(get: { chosen }, set: choose)) {
                    ForEach(TITLE_FONTS) { Text(StudioModel.name($0.name)).tag($0.id) }
                }
                .pickerStyle(.inline)
            }
        }
    }
}

// MARK: - 스티커

private struct StudioStickerPage: View {
    let model: StudioModel
    private let columns = [GridItem(.adaptive(minimum: 44), spacing: Tokens.Space.s)]

    var body: some View {
        if model.selectedSticker != nil {
            StudioSliders(model: model, sliders: [.stickerSize, .stickerTilt])
            Button(L("이 스티커 지우기")) { if let key = model.selection { model.delete(key) } }.buttonStyle(.quiet).foregroundStyle(Tokens.Colors.danger)
        }
        if !model.photoStickers.isEmpty { Button(L("붙인 스티커 고정하기"), systemImage: "pin") { model.pinPhotoStickers() }.buttonStyle(.quiet) }
        LazyVGrid(columns: columns, spacing: Tokens.Space.s) {
            ForEach(model.drawnStickers, id: \.id) { sticker in
                Button { model.add(sticker: sticker.id) } label: { StudioTile(image: model.tile(sticker: sticker.id)).frame(width: 44, height: 44).contentShape(Rectangle()) }
                    .accessibilityLabel(sticker.name)
            }
            ForEach(model.emojiStickers, id: \.self) { emoji in
                Button { model.add(emoji: emoji) } label: { Text(emoji).font(.system(size: 30)).frame(width: 44, height: 44).contentShape(Rectangle()) }
            }
        }
        .buttonStyle(.plain)
        Text(model.stickerNote).type(.small).foregroundStyle(Tokens.Colors.ink2)
        if !model.stickers.isEmpty { Button(L("모두 지우기")) { Task { await model.clearStickers() } }.buttonStyle(.quiet) }
    }
}

/// The names of a decoration list, with a tick at what is on.
private struct StudioOptions: View {
    let options: [FrameOption]
    let isOn: (String) -> Bool
    let choose: (String) -> Void
    @Environment(\.place) private var place

    var body: some View {
        VStack(spacing: 0) {
            ForEach(options) { option in
                Button { choose(option.id) } label: {
                    HStack {
                        Text(StudioModel.name(option.name)).type(.body)
                        Spacer(minLength: Tokens.Space.s)
                        if isOn(option.id) { Image(systemName: "checkmark").foregroundStyle(Tokens.Colors.accent) }
                    }
                    .frame(minHeight: place.control)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn(option.id) ? .isSelected : [])
            }
        }
    }
}

// MARK: - 그림

private struct StudioPicturePage: View {
    let model: StudioModel
    private var shapes: String { model.pictureShapes.filter { $0.has }.map { $0.shape.fullName }.joined(separator: ", ") }

    var body: some View {
        if let note = model.hiddenPicturesNote { Text(note).type(.small) }
        Line(name: L("프레임 그림")) { StudioPicker(isBusy: model.isWorking, withFiles: true) { await model.addPicture($0) } }
        Text(model.pictureNote).type(.small).foregroundStyle(Tokens.Colors.ink2)
        if model.cfg.overlay != nil {
            Line(name: L("사진 아래에 깔기")) {
                Toggle(L("사진 아래에 깔기"), isOn: Binding(get: { model.pictureIsUnder }, set: { model.pictureIsUnder = $0 })).labelsHidden().toggleStyle(.switch)
            }
            Text(L("그림이 있는 모양: {0}", shapes)).type(.small).foregroundStyle(Tokens.Colors.ink2)
        }
        HStack {
            Button(L("그리기용 템플릿 받기")) { Task { await model.saveTemplate() } }
            Spacer()
            if model.hasPicture { Button(L("그림 빼기")) { model.removePicture() }.foregroundStyle(Tokens.Colors.danger) }
        }
        .buttonStyle(.quiet)
    }
}

private struct StudioLogoPage: View {
    let model: StudioModel

    var body: some View {
        if let note = model.hiddenPicturesNote { Text(note).type(.small) }
        Line(name: L("로고")) { StudioPicker(isBusy: model.isWorking, withFiles: true) { await model.addLogo($0) } }
        Text(model.logoNote).type(.small).foregroundStyle(Tokens.Colors.ink2)
        if let logo = model.cfg.logo {
            Line(name: L("위치")) {
                ValueMenu(text: StudioModel.logoPlaces.first { $0.id == logo.pos }.map { StudioModel.name($0.name) } ?? "") {
                    ForEach(StudioModel.logoPlaces, id: \.id) { place in Button(StudioModel.name(place.name)) { model.choose(logoPlace: place.id) } }
                }
            }
            StudioSliders(model: model, sliders: model.sliders)
            Button(L("로고 빼기")) { model.removeLogo() }.buttonStyle(.quiet).foregroundStyle(Tokens.Colors.danger)
        }
    }
}
