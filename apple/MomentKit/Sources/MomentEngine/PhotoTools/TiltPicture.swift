import Foundation

// 입체 보기: the finished strip in three layers that move against each other when the phone is tilted:
// the photos (behind the frame, they slide the other way), the frame with its decorations, and the stickers in front.

/// The strip cut into its layers. All pictures are W × H.
public struct TiltLayers {
    public let W: Double
    public let H: Double
    /// The frame with holes where the plain photos are.
    public let frame: Canvas2D
    /// Background and photos without decorations.
    public let photos: Canvas2D
    public let stickers: Canvas2D?
    /// The photo places in pixels.
    public let slots: [StripLayout.Slot]
}

/// Length of the saved loop in seconds.
public let tiltLoop = 3.0

/// The path of the loop: tilt to the side and up at the time `t`.
public func tiltPath(_ t: Double) -> (tx: Double, ty: Double) {
    let a = t / tiltLoop * .pi * 2
    return (sin(a) * 0.85, cos(a) * 0.55)
}

/// Copies the strip at the moment when the photos are drawn and the decorations are not.
private final class PhotoStageCopy: StripLayer {
    var copy: Canvas2D?
    func draw(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig, scale: Double, stage: LayerStage) {
        guard stage == .photos else { return }
        let c = Engine.makeCanvas(ctx.width, ctx.height)
        c.drawImage(ctx, 0, 0)
        copy = c
    }
}

/// Cuts a strip into its layers. The screen shows about 2 pixels per point, a video is at most 720 × 1280.
public func tiltLayers(_ cfg: FrameConfig, _ images: [any CanvasImage], scale: Double, stickers: [Sticker] = [],
                       bgImage: (any CanvasImage)? = nil, layers: [StripLayer] = []) -> TiltLayers {
    let L = getLayout(cfg.layout, cfg)
    let full = Engine.makeCanvas(1, 1)
    let grab = PhotoStageCopy()
    compose(full, cfg, images, scale: scale, stickers: [], active: -1, bgImage: bgImage, layers: layers + [grab])
    let photos = grab.copy!
    let slots = L.slots.map {
        StripLayout.Slot(x: jsRound($0.x * scale), y: jsRound($0.y * scale), w: jsRound($0.w * scale), h: jsRound($0.h * scale))
    }
    let frame = Engine.makeCanvas(full.width, full.height)
    frame.drawImage(full, 0, 0)
    for r in slots {
        let (x, y, w, h) = (Int(r.x), Int(r.y), Int(r.w), Int(r.h))
        var a = frame.getImageData(x, y, w, h)
        cutPhoto(&a, photos.getImageData(x, y, w, h))
        frame.putImageData(a, x, y)
    }
    var top: Canvas2D?
    if !stickers.isEmpty {
        let c = Engine.makeCanvas(full.width, full.height)
        c.setTransform(scale, 0, 0, scale, 0, 0)
        for st in stickers { drawTiltSticker(c, st, L) }
        top = c
    }
    return TiltLayers(W: full.pixelWidth, H: full.pixelHeight, frame: frame, photos: photos, stickers: top, slots: slots)
}

/// Makes every pixel of the frame clear that shows the same as the plain photo.
func cutPhoto(_ frame: inout PixelData, _ photo: PixelData) {
    photo.data.withUnsafeBufferPointer { e in
        frame.data.withUnsafeMutableBufferPointer { d in
            for i in 0..<d.count / 4 {
                let j = i * 4
                let r = abs(Int(d[j]) - Int(e[j]))
                let g = abs(Int(d[j + 1]) - Int(e[j + 1]))
                let b = abs(Int(d[j + 2]) - Int(e[j + 2]))
                if r + g + b < 10 { d[j + 3] = 0 }
            }
        }
    }
}

/// The same drawing as the sticker pass of `compose`.
private func drawTiltSticker(_ ctx: Canvas2D, _ st: Sticker, _ L: StripLayout) {
    ctx.save()
    ctx.translate(st.x * L.W, st.y * L.H)
    ctx.rotate(st.r)
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    let text = st.e ?? ""
    if st.t == "text" {
        let col = st.c ?? "#ffffff"
        ctx.font = "\(js(st.s))px 'Jua', 'Apple SD Gothic Neo', sans-serif"
        ctx.lineWidth = st.s * 0.14
        ctx.strokeStyle = lum(col) > 0.55 ? "rgba(0,0,0,.45)" : "rgba(255,255,255,.9)"
        ctx.lineJoin = "round"
        ctx.strokeText(text, 0, 0)
        ctx.fillStyle = col
        ctx.fillText(text, 0, 0)
    } else if let a = st.a, !a.isEmpty {
        (ART[a] ?? PET_ART[a])?(ctx, st.s)
    } else {
        ctx.font = "\(js(st.s))px \(EMOJI_FONT)"
        ctx.fillText(text, 0, 0)
    }
    ctx.restore()
}

/// Draws the strip for a tilt, tx and ty from −1 to 1, on a canvas of the size W × H.
public func drawTilt(_ ctx: Canvas2D, _ Ls: TiltLayers, _ tx: Double, _ ty: Double, depth: Double = 0.018) {
    let W = Ls.W
    let H = Ls.H
    let D = min(W, H) * depth
    ctx.setTransform(1, 0, 0, 1, 0, 0)
    ctx.clearRect(0, 0, W, H)
    ctx.drawImage(Ls.frame, 0, 0)   // behind the photos too, so that soft edges stay clean
    // the photos are a little bigger, so they can slide inside their places without showing an edge
    let z = 1.07
    for r in Ls.slots {
        let mx = r.w * (z - 1) / 2
        let my = r.h * (z - 1) / 2
        let ox = max(-mx, min(mx, -tx * D * 1.3))
        let oy = max(-my, min(my, -ty * D * 1.3))
        ctx.save()
        ctx.beginPath()
        ctx.rect(r.x, r.y, r.w, r.h)
        ctx.clip()
        ctx.drawImage(Ls.photos, r.x, r.y, r.w, r.h, r.x - mx + ox, r.y - my + oy, r.w * z, r.h * z)
        ctx.restore()
    }
    ctx.drawImage(Ls.frame, 0, 0)
    if let stickers = Ls.stickers {
        ctx.save()
        ctx.shadowColor = "rgba(0,0,0,.28)"
        ctx.shadowBlur = D * 0.9
        ctx.shadowOffsetX = -tx * D * 0.5
        ctx.shadowOffsetY = D * 0.5 - ty * D * 0.3
        ctx.drawImage(stickers, tx * D * 1.6, ty * D * 1.6)
        ctx.restore()
    }
    // light that follows the tilt
    let cx = W * (0.5 - tx * 0.6)
    let cy = H * (0.5 - ty * 0.6)
    let g = ctx.createLinearGradient(cx - W * 0.4, cy - H * 0.4, cx + W * 0.4, cy + H * 0.4)
    let a = 0.05 + 0.1 * min(1, (tx * tx + ty * ty).squareRoot())
    g.addColorStop(0, "rgba(255,255,255,0)")
    g.addColorStop(0.5, "rgba(255,255,255,\(String(format: "%.3f", a)))")
    g.addColorStop(1, "rgba(255,255,255,0)")
    ctx.fillStyle = g
    ctx.fillRect(0, 0, W, H)
}
