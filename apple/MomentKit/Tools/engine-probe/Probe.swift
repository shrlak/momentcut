import Foundation
@testable import MomentEngine

/// Draws one case. "fn" cases call a single drawing helper on a 600×600 canvas (registered in `helpers`), "compose" cases draw a whole strip.
func probe(_ kind: String, fn: String?, canvas: Canvas2D, cfg: FrameConfig, photos: [any CanvasImage], stickers: [Sticker], scale: Double) -> Bool {
    resetPlaceholders()   // they belong to the recording of the case before
    switch kind {
    case "fn":
        guard let fn, let draw = helpers[fn] else { return false }
        canvas.resize(width: 600, height: 600)
        draw(canvas)
        return true
    case "compose":
        compose(canvas, cfg, photos, scale: scale, stickers: stickers, layers: [StudioLayer()])
        return true
    default:
        return probeStudio(kind, canvas, cfg, photos: photos, scale: scale)
    }
}

/// name → a call with fixed arguments. The browser makes the same call with the web app's function (apple/tools/engine-parity/helpers.mjs).
nonisolated(unsafe) var helpers: [String: (Canvas2D) -> Void] = [:]
