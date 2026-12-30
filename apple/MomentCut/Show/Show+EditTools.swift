#if DEBUG
import Foundation
import MomentEngine
import MomentFeatures

extension ShowRoom {
    /// 꾸미기 with one tool open.
    @MainActor private static func open(_ app: AppModel, _ tool: EditModel.Tool) -> EditModel? {
        decorate(app)
        guard let model = app.editModel() as? EditModel else { return nil }
        model.tool = tool
        return model
    }
    @MainActor static var editTools: [Scene] {
        [
            Scene("edit-frame") { _ = open($0, .frame) },
            Scene("edit-background") { app in
                guard let model = open(app, .frame) else { return }
                model.framePart = .background
                model.choose(paper: EditModel.papers[0]); model.endStep()
            },
            Scene("edit-deco") { open($0, .frame)?.framePart = .decoration },
            Scene("edit-mine") { app in
                guard let model = open(app, .frame) else { return }
                model.framePart = .mine
                if let birthday = model.home.mine.first(where: { $0.name == "지우 생일" }) { await model.choose(birthday) }
            },
            Scene("edit-photo") { open($0, .photo)?.photoPart = .filter },
            Scene("edit-photo-light", rest: 4) { app in
                guard let model = open(app, .photo) else { return }
                model.photoPart = .adjust
                model.skin = 40; model.brightness = 4; model.endStep()
            },
            Scene("edit-photo-back") { open($0, .photo)?.photoPart = .background },
            Scene("edit-text") { app in
                guard let model = open(app, .text) else { return }
                model.title = "민지와 준호"; model.message = "우리의 첫 겨울"; model.choose(font: "myeongjo")
            },
            Scene("edit-sticker") { app in
                guard let model = open(app, .sticker) else { return }
                model.stickerPart = .emoji
                model.session.stickers = [Sticker(x: 0.13, y: 0.7, s: 104, e: "⭐"), Sticker(x: 0.77, y: 0.23, s: 170, e: "🌷")]
                model.tap(at: 0.77, 0.23)
            },
            Scene("edit-doodle") { app in
                guard let model = open(app, .doodle) else { return }
                model.doodleTool = .pen; model.doodleColor = "#ff8fb1"; model.doodleWidth = 6
                heart(model, x: 0.78, y: 0.072, width: 0.2)
                heart(model, x: 0.2, y: 0.757, width: 0.14)
            },
        ]
    }
    /// One stroke around a heart, its middle at x, y of the strip.
    @MainActor private static func heart(_ model: EditModel, x: Double, y: Double, width: Double) {
        let layout = model.layout, high = width * layout.W / layout.H
        for step in 0...40 {
            let t = Double(step) / 40 * 2 * .pi, wave = 13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)
            let at = (x: x + pow(sin(t), 3) * width / 2, y: y - wave / 34 * high)
            if step == 0 { model.startStroke(finger: 1, x: at.x, y: at.y, time: 0) } else { model.moveStroke(finger: 1, x: at.x, y: at.y, time: Double(step) * 0.02) }
        }
        model.endStroke(finger: 1)
    }
}
#endif
