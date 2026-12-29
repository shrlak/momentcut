#if DEBUG
import MomentFeatures
import MomentServices

extension ShowRoom {
    @MainActor static var edit: [Scene] { editTools + finish + more }

    /// 완성, with one of the pages of 더 만들기 open
    @MainActor private static func open(_ extra: FinishModel.Extra, _ app: AppModel) async -> FinishModel.Sheet? {
        finish(app)
        try? await Task.sleep(for: .seconds(0.3))
        guard let model = shoot(app).work as? FinishModel else { return nil }
        await model.open(extra)
        return model.sheet
    }

    @MainActor private static var finish: [Scene] {
        [
            Scene("finish") { finish($0) },
            Scene("finish-save") { app in
                finish(app)
                try? await Task.sleep(for: .seconds(0.3))
                (shoot(app).work as? FinishModel)?.openSaving()
            },
            Scene("finish-qr", rest: 0.5) { app in
                (app.devices.network as? PreviewNetwork)?.isAutomatic = true
                finish(app)
                try? await Task.sleep(for: .seconds(0.3))
                await (shoot(app).work as? FinishModel)?.openQR()
            },
            Scene("finish-more", rest: 0.5) { finish($0) },
            Scene("finish-new") { app in
                finish(app)
                try? await Task.sleep(for: .seconds(0.3))
                (shoot(app).work as? FinishModel)?.startOver()
            },
        ]
    }

    @MainActor private static var more: [Scene] {
        [
            Scene("moving", rest: 1) { app in
                take(app)
                shoot(app).session.addSampleMotion()
                shoot(app).openFinish()
                try? await Task.sleep(for: .seconds(0.3))
                await (shoot(app).work as? FinishModel)?.open(.motion)
            },
            Scene("flipbook", rest: 2) { _ = await open(.flipbook, $0) },
            Scene("card") { app in
                guard case .card(let card)? = await open(.card, app) else { return }
                if let year = card.templates.first(where: { $0.id == "ny" }) { card.choose(year) }
                card.setText(.message, "새해에도 네 컷처럼 웃는 날이 많기를")
                card.setText(.from, "민지가")
            },
            Scene("message", rest: 4) { app in
                guard case .message(let message)? = await open(.message, app) else { return }
                await message.startRecording()
            },
            Scene("message-place") { app in
                guard case .message(let message)? = await open(.message, app) else { return }
                await message.startRecording(); await message.stopRecording(); await message.attach()
                await message.setShowsPhoto(true)
            },
            Scene("gift") { _ = await open(.gift, $0) },
            Scene("gift-done") { app in
                guard case .gift(let gift)? = await open(.gift, app) else { return }
                await gift.createLink()
            },
            Scene("capsule") { _ = await open(.capsule, $0) },
            Scene("tilt") { app in
                guard case .tilt(let tilt)? = await open(.tilt, app) else { return }
                tilt.point(at: 0.05, 0.3)
            },
            Scene("outfit", rest: 2) { _ = await open(.outfit, $0) },
        ]
    }
}
#endif
