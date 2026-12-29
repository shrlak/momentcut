import MomentEngine
import MomentFeatures

extension Show {
    /// The market pictures come from the server. The stand-in has none, so its frames are drawn after their id: "mk_blush".
    static func frame(of id: String) -> FrameConfig? {
        #if DEBUG
        guard ShowRoom.wanted != nil, id.hasPrefix("mk_") else { return nil }
        return cfgFromPreset("mc_" + id.dropFirst(3), "basic")
        #else
        return nil
        #endif
    }
}

#if DEBUG
extension ShowRoom {
    @MainActor static var frames: [Scene] {
        [
            Scene("frames") { mine($0) },
            Scene("frames-empty", hasContent: false) { mine($0) },
            Scene("frames-new") { mine($0) },
            Scene("frames-menu") { mine($0) },
            Scene("frames-code") { mine($0) },
            Scene("frames-delete") { app in
                mine(app)
                ask { if let frame = app.frames.cards.first(where: { $0.frame.name == "봄 소풍" })?.frame { await app.frames.delete(frame) } }
            },
            Scene("frame-buy") { app in
                mine(app)
                // Both bought places are taken, so a copy needs a new one.
                for card in app.frames.cards.prefix(2) { app.frameStore.claimPlace(card.id) }
                ask { if let frame = app.frames.cards.first?.frame { await app.frames.duplicate(frame) } }
            },
            Scene("studio-background") { _ = await studio($0, .background) },
            Scene("studio-slots") { _ = await studio($0, .slots) },
            Scene("studio-text") { await text($0) },
            Scene("studio-layers") { await text($0) },
            Scene("studio-leave") { app in
                guard let model = await studio(app, .background) else { return }
                model.set(.first, to: "#7d1f2d")
                ask { await app.closeCover() }
            },
            Scene("market") { await market($0) },
            Scene("market-item") { await item($0) },
            Scene("market-buy") { app in
                await item(app)
                ask { await app.market.item?.get() }
            },
            Scene("market-upload") { await upload($0) },
            Scene("market-seller") { await upload($0) },
        ]
    }

    /// Goes on while a question waits for its answer.
    @MainActor private static func ask(_ work: @escaping @MainActor () async -> Void) { Task { await work() } }

    @MainActor private static func mine(_ app: AppModel) {
        app.select(.frame)
        app.frames.show(.mine)
    }
    /// 지우 생일 in the studio, with its background as an own colour.
    @MainActor private static func studio(_ app: AppModel, _ tool: StudioModel.Tool) async -> StudioModel? {
        mine(app)
        guard let frame = app.frames.cards.first(where: { $0.frame.name == "지우 생일" })?.frame else { return nil }
        await app.frames.edit(frame)
        // The app opens the studio a moment after the request.
        try? await Task.sleep(for: .seconds(0.2))
        guard case .studio(let work) = app.cover, let model = work as? StudioModel else { return nil }
        model.show(tool)
        model.set(.first, to: "#c0283a")
        return model
    }
    @MainActor private static func text(_ app: AppModel) async {
        guard let model = await studio(app, .text) else { return }
        model.addText()
        model.wantsKeyboard = false
        model.write("지우의 열 번째 생일", in: .text)
        model.choose(font: "myeongjo")
        model.set(.textSize, to: 26)
    }
    @MainActor private static func market(_ app: AppModel) async {
        app.select(.frame)
        app.frames.show(.market)
        await app.market.show(.popular)
    }
    @MainActor private static func item(_ app: AppModel) async {
        await market(app)
        await app.market.open("mk_blush")
    }
    @MainActor private static func upload(_ app: AppModel) async {
        mine(app)
        await app.market.startUpload()
        app.market.upload?.pick(app.frames.cards.first { $0.frame.name == "봄 소풍" }?.frame)
        app.market.upload?.madeItMyself = true
    }
}
#endif
