import Foundation

// Small helpers that behave exactly like their JavaScript counterparts. The drawing code depends on the last digit.

typealias Rand = () -> Double

/// The seeded random numbers of the web engine (mulberry32): the same seed gives the same pattern in both apps.
func mulberry32(_ seed: Int) -> Rand {
    var a = Int32(truncatingIfNeeded: seed)
    return {
        a = a &+ 0x6D2B79F5
        var t = (a ^ Int32(bitPattern: UInt32(bitPattern: a) >> 15)) &* (1 | a)
        t = (t &+ ((t ^ Int32(bitPattern: UInt32(bitPattern: t) >> 7)) &* (61 | t))) ^ t
        return Double(UInt32(bitPattern: t ^ Int32(bitPattern: UInt32(bitPattern: t) >> 14))) / 4294967296
    }
}

/// `Math.round`: halves go up, also for negative numbers.
func jsRound(_ v: Double) -> Double { (v + 0.5).rounded(.down) }
/// `a % b` for numbers (keeps the sign of a).
func jsMod(_ a: Double, _ b: Double) -> Double { a.truncatingRemainder(dividingBy: b) }
/// A number as JavaScript prints it ("12" instead of "12.0").
func js(_ v: Double) -> String { v == v.rounded() && abs(v) < 1e15 ? String(Int64(v)) : "\(v)" }
func pad2(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }

/// Runs `body` between save() and restore().
func saved(_ ctx: Canvas2D, _ body: () -> Void) { ctx.save(); body(); ctx.restore() }

/// Rounded rectangle path.
func rr(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ radius: Double) {
    let r = min(radius, w / 2, h / 2)
    ctx.beginPath(); ctx.moveTo(x + r, y)
    ctx.arcTo(x + w, y, x + w, y + h, r); ctx.arcTo(x + w, y + h, x, y + h, r)
    ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r); ctx.closePath()
}

private func hexValue(_ hex: String) -> Int { Int(hex.dropFirst().prefix(while: \.isHexDigit), radix: 16) ?? 0 }
/// Brightness of "#rrggbb", 0…1.
public func lum(_ hex: String) -> Double {
    let n = hexValue(hex), r = Double(n >> 16 & 255), g = Double(n >> 8 & 255), b = Double(n & 255)
    return (0.299 * r + 0.587 * g + 0.114 * b) / 255
}
/// "#rrggbb" darker (f < 1) or lighter (f > 1).
func shade(_ hex: String, _ f: Double) -> String {
    let n = hexValue(hex)
    func part(_ v: Int) -> Int { Int(jsRound(min(255, max(0, Double(v) * f)))) }
    let v = part(n >> 16 & 255) << 16 | part(n >> 8 & 255) << 8 | part(n & 255)
    let s = String(v, radix: 16)
    return "#" + String(repeating: "0", count: 6 - s.count) + s
}
