import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// 마켓: the official frames in one row, below them what other people made.
struct MarketList: View {
    let model: MarketModel
    let space: Namespace.ID
    @State private var words = ""
    @State private var showsOfficial = false
    @State private var wanted: OfficialFrame?
    @Environment(\.place) private var place

    var body: some View {
        page
            .task { if model.state.value == nil { await model.load() } }
            .onAppear { words = model.search }
            .onChange(of: words) { model.search(words) }
            // The page of a frame opens when the sheet is gone.
            .sheet(isPresented: $showsOfficial, onDismiss: { if let frame = wanted { wanted = nil; model.open(frame) } }) {
                OfficialSheet(model: model) { wanted = $0; showsOfficial = false }
            }
    }

    @ViewBuilder private var page: some View {
        if place == .phone { list } else { list.searchable(text: $words, prompt: L("프레임 찾기")) }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: place == .phone ? 20 : 28) {
                if place == .phone { FrameField(hint: L("프레임 찾기"), text: $words, symbol: "magnifyingglass").submitLabel(.search).padding(.horizontal, place.margin) }
                if model.showsOfficial { official }
                people.padding(.horizontal, place.margin)
            }
            .padding(.top, place == .phone ? 20 : 14)
            .padding(.bottom, 40)
        }
        .refreshable { await model.refresh() }
        .scrollDismissesKeyboard(.immediately)
    }

    // MARK: official frames

    private var height: CGFloat { place == .phone ? 176 : place == .wide ? 198 : 224 }
    private var cell: CGFloat { place == .phone ? 78 : place == .wide ? 95 : 88 }
    private var gap: CGFloat { place == .phone ? 16 : place == .wide ? 52 : 60 }

    private var official: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L("공식 프레임")).type(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button(L("전체 보기")) { showsOfficial = true }.buttonStyle(.quiet)
            }
            .padding(.horizontal, place.margin)
            if let text = model.officialEmptyText {
                Text(text).type(.body).foregroundStyle(Tokens.Colors.ink2).padding(.horizontal, place.margin)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: gap) {
                        ForEach(model.official) { frame in
                            Button { model.open(frame) } label: { OfficialTile(model: model, frame: frame, height: height).frame(width: cell) }
                                .buttonStyle(.plain)
                                .opensPage(frame.id, in: space)
                        }
                    }
                }
                .contentMargins(.horizontal, place.margin, for: .scrollContent)
                .scrollIndicators(.never)
            }
        }
    }

    // MARK: frames of other people

    private var people: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L("사람들이 만든 프레임")).type(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                sorting
            }
            switch model.state {
            case .loading: ProgressView().frame(maxWidth: .infinity, minHeight: height)
            case .failed(let text, let offline): problem(text, offline: offline)
            case .ready: cards
            }
        }
    }

    private var sorting: some View {
        ValueMenu(text: model.edition.map { model.sort.title + " · " + $0.name } ?? model.sort.title) {
            Picker(L("순서"), selection: Binding(get: { model.sort }, set: { sort in Task { await model.show(sort) } })) {
                ForEach(MarketSort.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.inline)
            Picker(L("에디션"), selection: Binding(get: { model.edition }, set: { edition in Task { await model.show(edition) } })) {
                Text(L("모든 에디션")).tag(FrameEdition?.none)
                ForEach(FrameEdition.allCases, id: \.self) { Text($0.name).tag(FrameEdition?.some($0)) }
            }
            .pickerStyle(.inline)
        }
    }

    private func problem(_ text: String, offline: Bool) -> some View {
        Nothing(head: offline ? L("인터넷에 연결되어 있지 않아요") : L("아직 볼 수 없어요"), text: text) {
            Button(L("다시 시도")) { Task { await model.load() } }.buttonStyle(.main(.plain))
        }
        .frame(minHeight: height)
    }

    @ViewBuilder private var cards: some View {
        if let text = model.emptyText {
            VStack(spacing: Tokens.Space.l) {
                Text(text).type(.body).foregroundStyle(Tokens.Colors.ink2).multilineTextAlignment(.center)
                Button(L("내 프레임 올리기")) { Task { await model.startUpload() } }.buttonStyle(.quiet)
            }
            .frame(maxWidth: .infinity, minHeight: height)
        }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: cell * 0.88, maximum: cell * 1.05), spacing: gap)], alignment: .leading, spacing: 28) {
            ForEach(model.cards) { item in
                Button { Task { await model.open(item.id) } } label: {
                    FrameTile(name: item.title, note: item.tagText, height: height) {
                        MarketPicture(url: model.pictureURL(item), layout: item.layout, frame: Show.frame(of: item.id))
                    }
                }
                .buttonStyle(.plain)
                .help(item.cardText)
                .opensPage(item.id, in: space)
            }
        }
        more
    }

    @ViewBuilder private var more: some View {
        if let text = model.moreError {
            HStack {
                Text(text).type(.small).foregroundStyle(Tokens.Colors.ink2)
                Button(L("다시 시도")) { Task { await model.loadMore() } }.buttonStyle(.quiet)
            }
            .frame(maxWidth: .infinity)
        } else if model.hasMore {
            ProgressView().frame(maxWidth: .infinity, minHeight: 60)
                .task(id: model.cards.count) { await model.loadMore() }
        }
        if let text = model.hiddenSellersText {
            Button(text) { model.showHiddenSellers() }.buttonStyle(.quiet).foregroundStyle(Tokens.Colors.ink2).frame(maxWidth: .infinity)
        }
    }
}

/// One official frame in a row or a grid.
struct OfficialTile: View {
    let model: MarketModel
    let frame: OfficialFrame
    let height: CGFloat

    var body: some View {
        FrameTile(name: frame.title, note: model.officialTag(frame), height: height) {
            StripView(frame: frame.config.sanitized()).overlay(Rectangle().stroke(Tokens.Colors.line, lineWidth: 0.5))
        }
    }
}

/// All official frames, by country.
private struct OfficialSheet: View {
    let model: MarketModel
    let open: (OfficialFrame) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.place) private var place

    var body: some View {
        NavigationStack {
            ScrollView {
                if let text = model.officialEmptyText { Text(text).type(.body).foregroundStyle(Tokens.Colors.ink2).padding(40) }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: place == .phone ? 68 : 96), spacing: 16)], spacing: 24) {
                    ForEach(model.official) { frame in
                        Button { open(frame) } label: { OfficialTile(model: model, frame: frame, height: place == .phone ? 180 : 216) }.buttonStyle(.plain)
                    }
                }
                .padding(place == .phone ? 20 : 28)
            }
            .sheetBar { dismiss() } lead: {
                Segments(L("나라"), countries, value: Binding(get: { model.country }, set: { (new: MarketModel.Country?) in model.show(new) })).fixedSize()
            }
        }
        .modifier(SheetSize(width: 860, height: 650))
        .onDisappear { model.show(MarketModel.Country?.none) }
    }

    private var countries: [(MarketModel.Country?, String)] {
        let all: [(MarketModel.Country?, String)] = [(nil, L("모두"))]
        return all + MarketModel.Country.allCases.map { ($0, $0.title) }
    }
}

// MARK: - Pages

/// The page that a market model has opened. Pages are the same when their model is.
private struct MarketPage: Hashable {
    let model: AnyObject
    let id: String
    static func == (a: MarketPage, b: MarketPage) -> Bool { a.model === b.model }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(model)) }
}

/// Pushes the pages of the market: a frame of a person, an official one, 마켓에 올리기.
struct MarketPages: ViewModifier {
    let market: MarketModel
    /// Only the view in front pushes.
    let isFront: Bool
    var space: Namespace.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.navigationDestination(item: Binding(get: { isFront ? page : nil }, set: { if $0 == nil { market.closePages() } })) { page in
            #if os(iOS)
            if let space, !reduceMotion, !(page.model is MarketUploadModel) {
                view(page).navigationTransition(.zoom(sourceID: page.id, in: space))
            } else { view(page) }
            #else
            view(page)
            #endif
        }
    }

    private var page: MarketPage? {
        if let model = market.upload { return MarketPage(model: model, id: "upload") }
        if let model = market.item { return MarketPage(model: model, id: model.id) }
        return market.officialItem.map { MarketPage(model: $0, id: $0.frame.id) }
    }

    @ViewBuilder private func view(_ page: MarketPage) -> some View {
        Group {
            if let model = page.model as? MarketItemModel { MarketItemView(model: model, market: market) }
            else if let model = page.model as? OfficialItemModel { OfficialItemView(model: model) }
            else if let model = page.model as? MarketUploadModel { MarketUploadView(model: model) }
        }
        .background(Tokens.Colors.paper)
    }
}

extension View {
    /// The picture that grows into the page of `id`.
    @ViewBuilder func opensPage(_ id: String, in space: Namespace.ID) -> some View {
        #if os(iOS)
        matchedTransitionSource(id: id, in: space)
        #else
        self
        #endif
    }
}

/// A page about one frame: the print large, words and one button beside it (below it on iPhone).
struct FramePage<Print: View, About: View, Action: View>: View {
    let title: String
    /// Height of the print on iPhone; nil: what is left.
    var phoneHeight: CGFloat?
    @ViewBuilder let print: Print
    @ViewBuilder let about: About
    @ViewBuilder let action: Action
    @Environment(\.place) private var place

    var body: some View {
        Group { if place == .phone { phone } else { wide } }
            .toolbarTitleDisplayMode(.inline)
            #if os(iOS)
            .navigationTitle(place == .phone ? title : "")
            .toolbarVisibility(.visible, for: .navigationBar)
            .toolbarVisibility(place == .phone ? .hidden : .automatic, for: .tabBar)
            #endif
    }

    @ViewBuilder private var phone: some View {
        if let phoneHeight {
            ScrollView { VStack(spacing: Tokens.Space.xxl) { print.paper().frame(height: phoneHeight); lines }.padding(.horizontal, place.margin).padding(.top, Tokens.Space.l) }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom) { action.padding(.horizontal, place.margin).padding(.vertical, Tokens.Space.s) }
        } else {
            // Large text needs more room than the screen has; then the page scrolls.
            ViewThatFits(in: .vertical) {
                VStack(spacing: Tokens.Space.xxl) { print.paper().frame(minHeight: 260, maxHeight: 460).frame(maxHeight: .infinity); lines; action }
                ScrollView { VStack(spacing: Tokens.Space.xxl) { print.paper().frame(height: 300); lines; action }.padding(.vertical, Tokens.Space.s) }
            }
            .padding(.horizontal, place.margin)
            .padding(.vertical, Tokens.Space.s)
        }
    }
    private var lines: some View { VStack(alignment: .leading, spacing: Tokens.Space.m) { about }.frame(maxWidth: .infinity, alignment: .leading) }

    private var wide: some View {
        Stage { Title(title) } middle: { print.paper() } trail: {
            VStack(spacing: Tokens.Space.l) {
                ScrollView { lines }.scrollBounceBehavior(.basedOnSize).scrollIndicators(.never)
                action
            }
        }
    }
}
