import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI
import UniformTypeIdentifiers

/// 프레임: my frames, and the market beside them.
struct FramesView: View {
    let model: FramesModel
    @State private var window: FrameWindow?
    /// What the closed sheet asked for. Questions and other windows can open only after it is gone.
    @State private var next: (@MainActor () async -> Void)?
    @State private var renaming: SavedFrame?
    @State private var newName = ""
    @State private var picksFile = false
    @State private var code = ""
    @Namespace private var space
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            header
            switch model.section {
            case .mine: mine
            case .market: MarketList(model: app.market, space: space)
            }
        }
        .toolbar { if place != .phone, app.cover == nil { BarEnd { plus.labelStyle(.iconOnly) } } }
        #if os(iOS)
        .toolbarVisibility(place == .phone ? .hidden : .automatic, for: .navigationBar)
        #endif
        .sheet(item: $window, onDismiss: goOn) { sheet($0) }
        .alert(L("이름 바꾸기"), isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }), presenting: renaming) { frame in
            TextField(L("프레임 이름"), text: $newName)
            Button(L("취소"), role: .cancel) {}
            Button(L("바꾸기")) { model.rename(frame, to: newName) }
        }
        .onChange(of: renaming?.id) { app.isTyping = renaming != nil }
        .fileImporter(isPresented: $picksFile, allowedContentTypes: [.image, .json]) { result in
            switch result {
            case .success(let url): Task { await bringIn(url) }
            case .failure: model.importFailed()
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            Task { await bringIn(url) }
            return true
        }
        .modifier(MarketPages(market: app.market, isFront: app.path(.frame).isEmpty, space: space))
        .onChange(of: app.scrollsToTop) { if app.section == .frame { app.market.closePages() } }
        .onAppear(perform: openShown)
    }

    private var moving: Animation { reduceMotion ? Tokens.Motion.fade : Tokens.Motion.spring }

    // MARK: the head

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { Title(L("프레임")); Spacer(minLength: Tokens.Space.s); parts; add }
            // Very large text
            VStack(alignment: .leading, spacing: Tokens.Space.s) {
                HStack { Title(L("프레임")); Spacer(minLength: Tokens.Space.s); add }
                parts
            }
        }
        .padding(.horizontal, place.margin)
        .padding(.top, place == .mac ? 12 : place == .wide ? 26 : 0)
    }
    private var parts: some View {
        Segments(L("프레임"), [(FramesModel.Section.mine, L("내 프레임")), (.market, L("마켓"))], value: Binding(get: { model.section }, set: { model.show($0) }))
    }
    @ViewBuilder private var add: some View { if place == .phone { plus.labelStyle(.iconOnly).buttonStyle(.floating) } }
    private var plus: some View { Button(L("프레임 만들기"), systemImage: "plus") { window = .new } }

    // MARK: my frames

    @ViewBuilder private var mine: some View {
        if model.cards.isEmpty {
            VStack(spacing: 0) {
                draft.padding(.horizontal, place.margin).padding(.top, Tokens.Space.l)
                Nothing(head: L("아직 만든 프레임이 없어요"), text: L("색과 글자를 골라 직접 만들어 보세요.")) {
                    Button(L("프레임 만들기")) { window = .new }.buttonStyle(.main)
                }
            }
        } else {
            ScrollViewReader { page in
                ScrollView {
                    VStack(alignment: .leading, spacing: Tokens.Space.l) { draft; grid }
                        .padding(.horizontal, place.margin).padding(.top, 20).padding(.bottom, 40)
                }
                .onChange(of: model.highlighted, initial: true) { show(model.highlighted, in: page) }
            }
        }
    }

    /// The unfinished frame of last time.
    @ViewBuilder private var draft: some View {
        if let text = model.draftText {
            HStack(spacing: Tokens.Space.l) {
                Text(text).type(.body).frame(maxWidth: .infinity, alignment: .leading)
                Button(L("버리기")) { Task { await model.discardDraft() } }.foregroundStyle(Tokens.Colors.ink2)
                Button(L("이어서 고치기")) { model.resumeDraft() }
            }
            .buttonStyle(.quiet)
        }
    }

    private var height: CGFloat { place == .phone ? 234 : place == .wide ? 285 : 264 }
    private var grid: some View {
        var sample = FrameConfig()
        sample.layout = model.shape.id
        let ratio = DrawingRoom.ratio(sample), width = framePrintWidth(height, ratio: ratio)
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: width * 0.88, maximum: width * 1.05), spacing: place == .phone ? 16 : 46)], alignment: .leading, spacing: 28) {
            ForEach(model.cards) { card in
                Button { window = .menu(card.frame) } label: {
                    FrameTile(name: card.frame.name, note: card.note, height: width / ratio) {
                        StripView(frame: drawn(card.frame)).overlay(Rectangle().stroke(isLit(card) ? Tokens.Colors.accent : Tokens.Colors.line, lineWidth: isLit(card) ? 2 : 0.5))
                    }
                }
                .buttonStyle(.plain)
                .help(card.tags)
                .contextMenu { FrameActions(frame: card.frame, act: act) }
                .id(card.id)
            }
        }
        .animation(moving, value: model.cards.map(\.id))
    }
    private func drawn(_ frame: SavedFrame) -> FrameConfig {
        var cfg = frame.cfg
        cfg.layout = model.shape.id
        return cfg
    }
    private func isLit(_ card: FramesModel.Card) -> Bool { card.id == model.highlighted }
    private func show(_ id: String?, in page: ScrollViewProxy) {
        guard let id else { return }
        withAnimation(moving) { page.scrollTo(id, anchor: .center) }
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(Tokens.Motion.fade) { model.highlightShown() }
        }
    }

    // MARK: what can be done

    @ViewBuilder private func sheet(_ window: FrameWindow) -> some View {
        switch window {
        case .new: NewFrameSheet(model: model, act: start)
        case .menu(let frame): FrameMenuSheet(frame: frame, act: act)
        case .code(let frame): FrameCodeSheet(model: model, frame: frame) { after { model.copyCode(of: frame) } }
        case .enterCode: EnterCodeSheet(code: $code) { after { if await model.importCode(code) != nil { code = "" } } }
        }
    }
    /// Closes the sheet and goes on when it is gone; at once when none is open.
    private func after(_ work: @escaping @MainActor () async -> Void) {
        if window == nil { Task { await work() } } else { next = work; window = nil }
    }
    private func goOn() {
        guard let work = next else { return }
        next = nil
        Task { await work() }
    }
    private func act(_ action: FrameAction, _ frame: SavedFrame) {
        after {
            switch action {
            case .shoot: if await model.use(frame) { app.select(.shoot) }
            case .edit: await model.edit(frame)
            case .rename: newName = frame.name; renaming = frame
            case .duplicate: await model.duplicate(frame)
            case .code: window = .code(frame)
            case .save: await model.exportPNG(frame)
            case .upload:
                await app.market.startUpload()
                app.market.upload?.pick(frame)
            case .delete: await model.delete(frame)
            }
        }
    }
    private func start(_ way: NewFrameSheet.Way) {
        after {
            switch way {
            case .current: await model.newFromCurrent()
            case .blank: await model.newBlank()
            case .file: picksFile = true
            case .code: window = .enterCode
            }
        }
    }
    private func bringIn(_ url: URL) async {
        guard let data = await readChosenFile(url) else { return model.importFailed() }
        await model.importFile(name: url.lastPathComponent, data: data)
    }

    /// Windows that only this view knows about, for the pictures of the show room.
    private func openShown() {
        if Show.is("frames-new") { window = .new }
        guard let frame = model.cards.first?.frame else { return }
        if Show.is("frames-menu") { window = .menu(frame) }
        if Show.is("frames-code") { window = .code(frame) }
    }
}

/// The sheet that is open over 내 프레임.
enum FrameWindow: Identifiable {
    case new, enterCode, menu(SavedFrame), code(SavedFrame)
    var id: String {
        switch self { case .new: "new"; case .enterCode: "enter"; case .menu(let frame): "menu " + frame.id; case .code(let frame): "code " + frame.id }
    }
}

extension MarketModel {
    /// Back to the list.
    func closePages() { closeItem(); closeOfficial(); closeUpload() }
}
