import Foundation

/// Last year's photo and today's in one picture (js/capsule.js `combine`): next to each other, wide ones one above the other.
/// - Parameters:
///   - title: name of the time capsule; empty for "우리 네컷"
///   - created: when the first photo was taken
public func combineCapsule(_ a: any CanvasImage, _ b: any CanvasImage, title: String, created: Date, now: Date = Engine.now()) -> Canvas2D {
    func tt(_ s: String) -> String { Engine.translate(s) }
    func parts(_ d: Date) -> DateComponents { Engine.calendar.dateComponents([.year, .month, .day], from: d) }
    func dateKo(_ d: DateComponents) -> String { "\(d.year!)년 \(d.month!)월 \(d.day!)일" }

    let wide = a.pixelWidth / a.pixelHeight > 1.25 && b.pixelWidth / b.pixelHeight > 1.25
    let S = 1500.0, gap = 60.0, padX = 70.0, top = 170.0, bottom = 150.0
    let sa = wide ? S / a.pixelWidth : S / a.pixelHeight, sb = wide ? S / b.pixelWidth : S / b.pixelHeight
    let aw = a.pixelWidth * sa, ah = a.pixelHeight * sa, bw = b.pixelWidth * sb, bh = b.pixelHeight * sb
    let W = jsRound(wide ? max(aw, bw) + padX * 2 : aw + bw + gap + padX * 2)
    let H = jsRound(wide ? ah + bh + gap * 2 + top + bottom + 60 : max(ah, bh) + top + bottom + 60)
    let x = Engine.makeCanvas(Int(W), Int(H))
    let g = x.createLinearGradient(0, 0, 0, H)
    g.addColorStop(0, "#24224c")
    g.addColorStop(1, "#141329")
    x.fillStyle = g
    x.fillRect(0, 0, W, H)
    x.textAlign = "center"
    x.textBaseline = "alphabetic"
    x.fillStyle = "#f7f3ec"
    x.font = "italic 64px 'Playfair Display', Georgia, serif"
    x.fillText(title.isEmpty ? tt("우리 네컷") : title, W / 2, 105)
    x.font = "500 32px 'IBM Plex Sans KR', 'Apple SD Gothic Neo', sans-serif"
    let d0 = parts(created), d1 = parts(now)
    let la = tt("\(d0.year!)년"), lb = tt("\(d1.year!)년")

    let ax: Double, ay: Double, bx: Double, by: Double
    if wide {
        (ax, ay) = ((W - aw) / 2, top)
        (bx, by) = ((W - bw) / 2, top + ah + gap + 40)
    } else {
        let tall = max(ah, bh)
        (ax, ay) = (padX, top + (tall - ah) / 2)
        (bx, by) = (padX + aw + gap, top + (tall - bh) / 2)
    }
    x.shadowColor = "rgba(0,0,0,.45)"
    x.shadowBlur = 30
    x.shadowOffsetY = 10
    x.drawImage(a, ax, ay, aw, ah)
    x.drawImage(b, bx, by, bw, bh)
    x.shadowColor = "transparent"
    x.shadowBlur = 0
    x.shadowOffsetY = 0
    x.fillStyle = "#b6bdd5"
    if wide {
        x.fillText(la + " · " + tt(dateKo(d0)), W / 2, ay + ah + 44)
        x.fillText(lb + " · " + tt(dateKo(d1)), W / 2, by + bh + 44)
    } else {
        let ly = top + max(ah, bh) + 54
        x.fillText(la, ax + aw / 2, ly)
        x.fillText(lb, bx + bw / 2, ly)
    }
    x.fillStyle = "#f2c14e"
    x.font = "italic 34px 'Playfair Display', Georgia, serif"
    x.fillText(tt("Moment Cut · 1년 뒤의 우리"), W / 2, H - 60)
    return x
}
