import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// 프레임: frames, background, decorations and the frames of one's own.
struct EditFrameTray: View {
    @Bindable var model: EditModel
    @Environment(\.place) private var place

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // With long words the two menus stand below.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Tokens.Space.m) { words; HStack(spacing: 0) { menus; extra } }
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: Tokens.Space.m) { words; extra }
                    menus.frame(minHeight: place == .phone ? 0 : 44)
                }
            }
            .frame(minHeight: place == .phone ? 44 : 52)
            part.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder private var part: some View {
        switch model.framePart {
        case .frame: EditFrames(model: model, choices: model.home.choices.filter { !isMine($0) })
        case .mine: mine
        case .background: EditBackground(model: model)
        case .decoration: EditDecoration(model: model)
        }
    }
    private func isMine(_ choice: HomeModel.Choice) -> Bool { if case .mine = choice.kind { true } else { false } }

    @ViewBuilder private var mine: some View {
        if model.home.mine.isEmpty {
            Nothing(head: L("아직 내 프레임이 없어요")) {
                Button(L("지금 프레임 저장")) { save() }.buttonStyle(.quiet).foregroundStyle(Tokens.Colors.accent)
            }
            .frame(maxHeight: 220)
        } else {
            EditFrames(model: model, choices: model.home.mine)
        }
    }
    private func save() { Task { await model.saveFrame() } }

    // MARK: beside the words

    private var words: some View {
        EditWords(values: EditModel.FramePart.allCases.map { ($0, $0.name) }, value: $model.framePart).frame(maxWidth: .infinity, alignment: .leading)
    }
    @ViewBuilder private var menus: some View {
        if place != .phone, model.framePart == .frame {
            HStack(spacing: Tokens.Space.m) {
                ValueMenu(text: HomeModel.name(count: model.home.count)) { counts }
                if model.home.shapes.count > 1 { ValueMenu(text: HomeModel.name(shape: model.home.shape)) { shapes } }
            }
        }
    }
    @ViewBuilder private var extra: some View {
        switch model.framePart {
        case .frame:
            Menu {
                if place == .phone { Menu(L("사진 수")) { counts }; Menu(L("모양")) { shapes } }
                Button(L("처음 모양으로"), systemImage: "arrow.counterclockwise", role: .destructive) { model.reset() }
            } label: {
                Image(systemName: "ellipsis").frame(minWidth: place == .phone ? 44 : 28, minHeight: place.control, alignment: .trailing).contentShape(Rectangle())
            }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel(L("더 보기"))
        case .mine:
            if !model.home.mine.isEmpty {
                Button { save() } label: { Image(systemName: "plus").frame(minWidth: place.control, minHeight: place.control, alignment: .trailing).contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("지금 프레임 저장"))
            }
        case .background, .decoration: EmptyView()
        }
    }
    private var counts: some View {
        Picker(L("사진 수"), selection: Binding(get: { model.home.count }, set: { count in Task { await model.choose(count: count) } })) {
            ForEach(HomeModel.counts, id: \.self) { Text(HomeModel.name(count: $0)).tag($0) }
        }
        .pickerStyle(.inline)
    }
    private var shapes: some View {
        Picker(L("모양"), selection: Binding(get: { model.home.shape.id }, set: { id in chooseShape(id) })) {
            ForEach(model.home.shapes, id: \.id) { Text(HomeModel.name(shape: $0, spoken: true)).tag($0.id) }
        }
        .pickerStyle(.inline)
    }
    private func chooseShape(_ id: String) { if let shape = model.home.shapes.first(where: { $0.id == id }) { model.choose(shape: shape) } }
}

/// Frames with the photos in them: a row on iPhone, a field of small pictures on a wide screen.
private struct EditFrames: View {
    let model: EditModel
    let choices: [HomeModel.Choice]
    @Environment(\.place) private var place

    private var height: CGFloat { place == .phone ? 156 : place == .wide ? 189 : 150 }

    var body: some View {
        let chosen = model.home.shown.id
        ScrollViewReader { list in
            Group { if place == .phone { row } else { grid } }
                .scrollIndicators(.never)
                .onAppear { list.scrollTo(chosen) }
                .onChange(of: chosen) { withAnimation(Tokens.Motion.spring) { list.scrollTo(chosen) } }
        }
    }
    private var row: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 2) { ForEach(choices) { button($0) } }
        }
        // The row goes on to the edges of the screen.
        .contentMargins(.horizontal, place.margin, for: .scrollContent)
        .padding(.horizontal, -place.margin)
        .frame(height: height + 10)
    }
    private var grid: some View {
        let width = height * CGFloat(DrawingRoom.ratio(model.session.frame)) + 6, gap: CGFloat = place == .wide ? 12 : 8
        return ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: width, maximum: width), spacing: gap, alignment: .leading)], alignment: .leading, spacing: gap) {
                ForEach(choices) { button($0) }
            }
            .padding(.vertical, 1)
        }
    }

    private func button(_ choice: HomeModel.Choice) -> some View {
        let isOn = choice.id == model.home.shown.id
        return Button { Task { await model.choose(choice) } } label: {
            picture(choice)
                .frame(height: height)
                .overlay(alignment: .topTrailing) { if choice.isLocked { Lock().scaleEffect(0.7, anchor: .topTrailing) } }
                .thumb(chosen: isOn)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(choice.name)
        .accessibilityLabel(choice.isLocked ? L("{0}, 잠김", choice.name) : choice.name)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .id(choice.id)
    }
    private func picture(_ choice: HomeModel.Choice) -> StripView {
        let shots = model.session.photos
        return StripView(frame: choice.frame, photos: shots.map { $0.image as? Picture }, photosKey: shots.map(\.id.uuidString).joined(separator: ","), background: model.session.background as? Picture)
    }
}

/// 배경: one colour with a pattern, a drawn background or an own photo.
private struct EditBackground: View {
    let model: EditModel
    @Environment(\.place) private var place

    var body: some View {
        EditScroll(spacing: place == .phone ? 0 : Tokens.Space.s) {
            GeometryReader { space in
                ScrollView(.horizontal) {
                    Colours(colours: EditModel.papers, chosen: model.paper, own: own) { model.choose(paper: $0); model.endStep() }
                        .frame(minWidth: space.size.width)
                }
                .scrollIndicators(.never)
            }
            .frame(height: 46)
            Line(name: L("무늬")) {
                Segments(L("무늬"), EditModel.Pattern.allCases.map { ($0, $0.name) }, value: Binding(get: { model.pattern }, set: { model.choose(pattern: $0) }))
            }
            Line(name: L("내 사진으로")) { EditOwnPhoto(name: L("사진 고르기")) { model.useBackground(photo: $0) } }
            Line(name: L("그림")) { EditOptionMenu(name: L("그림"), options: model.backgrounds) { model.choose(background: $0) } }
        }
    }
    private var own: Binding<Color> {
        Binding<String>(get: { model.paper ?? EditModel.papers[0] }, set: { model.choose(paper: $0) }).colour
    }
}

/// 장식: what lies around the photos. Pictures for the upper and lower edge follow below.
private struct EditDecoration: View {
    @Bindable var model: EditModel
    @Environment(\.place) private var place

    /// The three borders with a segment; the others are in the menu under them.
    private static let plain = [("none", "없음"), ("line", "얇게"), ("white", "두껍게")]

    var body: some View {
        EditScroll(spacing: place == .phone ? 4 : Tokens.Space.s) {
            Line(name: L("테두리")) {
                Segments(L("테두리"), Self.plain.map { ($0.0, L($0.1)) }, value: Binding(get: { border }, set: { model.choose(border: $0) }))
            }
            Line(name: L("사진 모서리")) {
                Segments(L("사진 모서리"), [(false, L("각지게")), (true, L("둥글게"))], value: $model.hasRoundPhotos)
            }
            EditMenuLine(name: L("모서리 그림"), options: model.corners) { model.choose(corner: $0) }
            if !model.topDecorations.isEmpty { Line(name: L("위쪽 장식")) { tops } }
            EditMenuLine(name: L("아래쪽 장식"), options: model.bottoms) { model.choose(bottom: $0) }
            Line(name: L("특별한 테두리")) { EditOptionMenu(name: L("특별한 테두리"), options: special) { model.choose(border: $0) } }
            if border != "none" { EditColourLine(name: L("테두리 색"), hex: $model.borderColor) }
        }
    }
    /// 둥근 모서리 has its own line.
    private var border: String { model.borders.first { $0.isOn && $0.id != "round" }?.id ?? "none" }
    private var special: [EditModel.Option] { model.borders.filter { option in option.id != "round" && !Self.plain.contains { $0.0 == option.id } } }

    private var tops: some View {
        let on = model.topDecorations.filter(\.isOn).map(\.name)
        return ValueMenu(text: on.isEmpty ? L("없음") : on.count == 1 ? on[0] : L("{0}개 고름", on.count)) {
            ForEach(model.topDecorations) { option in
                Toggle(option.name, isOn: Binding(get: { option.isOn }, set: { _ in model.toggle(top: option.id) }))
            }
        }
    }
}
