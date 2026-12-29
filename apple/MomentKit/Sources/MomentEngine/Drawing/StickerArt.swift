import Foundation

// The drawn stickers: key → drawing, name and edition. A drawing is centred on (0, 0) and fits a square of side s.
// Keys start with v_ (발렌타인), g_ (졸업) or b_ (생일); the others belong to 설날. Saved stickers contain the key, so keys never change.

private typealias Art = (key: String, draw: (Canvas2D, Double) -> Void)

private let newYearArt: [Art] = [
    ("pouch_r", { c, s in pouch(c, 0, s * 0.05, s, "#c8202f") }),
    ("pouch_b", { c, s in pouch(c, 0, s * 0.05, s, "#2f6fd0") }),
    ("pouch_p", { c, s in pouch(c, 0, s * 0.05, s, "#e05a9a") }),
    ("knot", { c, s in knot(c, 0, -s * 0.1, s * 0.7) }),
    ("norigae", { c, s in norigae(c, 0, 0, s) }),
    ("kite", { c, s in kite(c, 0, -s * 0.12, s * 0.55, "#c8202f", 0.1) }),
    ("lantern", { c, s in lantern(c, 0, 0, s * 0.9) }),
    ("yut", { c, s in yut(c, 0, 0, s * 0.85) }),
    ("jegi", { c, s in jegi(c, 0, 0, s * 0.8) }),
    ("paengi", { c, s in paengi(c, 0, -s * 0.05, s * 0.8) }),
    ("tteokguk", { c, s in tteokguk(c, 0, 0, s * 0.85) }),
    ("yakgwa", { c, s in yakgwa(c, 0, 0, s * 0.42) }),
    ("coin", { c, s in coin(c, 0, 0, s * 0.42) }),
    ("envelope", { c, s in envelope(c, 0, 0, s) }),
    ("fan", { c, s in fan(c, 0, -s * 0.05, s * 0.85) }),
    ("tal", { c, s in tal(c, 0, 0, s * 0.95) }),
    ("magpie", { c, s in magpie(c, 0, 0, s * 0.95) }),
    ("sheep", { c, s in sheep(c, s * 0.05, -s * 0.05, s * 0.85) }),
    ("hanbok_p", { c, s in hanbok(c, 0, 0, s * 0.95) }),
    ("hanbok_b", { c, s in hanbok(c, 0, 0, s * 0.95, "#fff1a8", "#2f6fd0") }),
    ("plum", { c, s in
        plumFlower(c, 0, 0, s * 0.3)
        plumFlower(c, s * 0.3, s * 0.25, s * 0.16, "#ffffff")
    }),
    ("cloud", { c, s in cloudMotif(c, 0, 0, s * 0.7, "#c8202f") }),
]

private let valentineArt: [Art] = [
    ("v_heart", { c, s in heart(c, 0, 0, s * 0.8, "#e23a5e") }),
    ("v_heart_p", { c, s in heart(c, 0, 0, s * 0.8, "#ff8fab") }),
    ("v_hearts", { c, s in
        heart(c, -s * 0.18, s * 0.05, s * 0.5, "#e23a5e")
        heart(c, s * 0.22, -s * 0.12, s * 0.36, "#ff8fab")
        heart(c, s * 0.14, s * 0.28, s * 0.24, "#ffd6e0")
    }),
    ("v_choco", { c, s in chocoBox(c, 0, 0, s * 0.85) }),
    ("v_rose", { c, s in rose(c, 0, -s * 0.3, s * 0.6, "#d81f45") }),
    ("v_roses", { c, s in
        rose(c, -s * 0.14, -s * 0.22, s * 0.46, "#d81f45")
        rose(c, s * 0.16, -s * 0.16, s * 0.4, "#f7a8bd")
        rose(c, 0, -s * 0.34, s * 0.36, "#c2185b")
    }),
    ("v_letter", { c, s in loveLetter(c, 0, 0, s * 0.85) }),
    ("v_arrow", { c, s in
        heart(c, 0, 0, s * 0.62, "#e23a5e")
        cupidArrow(c, 0, 0, s * 0.95, -0.5)
    }),
    ("v_lock", { c, s in loveLock(c, 0, -s * 0.04, s * 0.85) }),
    ("v_teddy", { c, s in teddy(c, 0, s * 0.02, s * 0.88) }),
    ("v_kiss", { c, s in kiss(c, 0, -s * 0.04, s * 0.8) }),
    ("v_macaron", { c, s in
        macaron(c, 0, s * 0.22, s * 0.26, "#ffb3c6")
        macaron(c, 0, -s * 0.02, s * 0.24, "#c8f0dc")
        macaron(c, 0, -s * 0.24, s * 0.22, "#e0c8ff")
    }),
    ("v_candy", { c, s in
        candyHeart(c, -s * 0.16, s * 0.1, s * 0.52, "#ffc2d1", "LOVE")
        candyHeart(c, s * 0.2, -s * 0.16, s * 0.42, "#c8f0dc", "XOXO")
    }),
    ("v_wings", { c, s in wingHeart(c, 0, 0, s * 0.9) }),
]

private let graduationArt: [Art] = [
    ("g_cap", { c, s in gradCap(c, 0, 0, s * 0.9, "#1d2440", "#e8b03a", -0.12) }),
    ("g_cap2", { c, s in gradCap(c, 0, 0, s * 0.9, "#7b1e2b", "#ffffff", 0.12) }),
    ("g_toss", { c, s in
        gradCap(c, -s * 0.2, s * 0.14, s * 0.5, "#1d2440", "#e8b03a", -0.4)
        gradCap(c, s * 0.22, -s * 0.04, s * 0.42, "#7b1e2b", "#e8b03a", 0.35)
        gradCap(c, -s * 0.04, -s * 0.3, s * 0.36, "#1f4e8c", "#ffffff", 0.1)
    }),
    ("g_diploma", { c, s in diploma(c, 0, -s * 0.08, s * 0.9, -0.35) }),
    ("g_bouquet", { c, s in bouquet(c, 0, -s * 0.05, s * 0.85) }),
    ("g_gown", { c, s in gown(c, 0, 0, s * 0.9) }),
    ("g_medal", { c, s in medal(c, 0, 0, s * 0.8) }),
    ("g_bell", { c, s in handBell(c, 0, s * 0.08, s * 0.8) }),
    ("g_books", { c, s in books(c, 0, s * 0.32, s * 0.75) }),
    ("g_wreath", { c, s in
        wreath(c, 0, 0, s * 0.34, "#3a8a50")
        c.save()
        c.fillStyle = "#c9922a"
        c.textAlign = "center"
        c.textBaseline = "middle"
        _ = fitFont(c, "700 {s}px 'Playfair Display', Georgia, serif", s * 0.2, String(gradYear()), s * 0.42)
        c.fillText(String(gradYear()), 0, s * 0.01)
        c.restore()
    }),
    ("g_trophy", { c, s in trophy(c, 0, 0, s * 0.85) }),
    ("g_owl", { c, s in owl(c, 0, s * 0.08, s * 0.8) }),
    ("g_rosette", { c, s in rosette(c, 0, -s * 0.12, s * 0.66, "#1f4e8c", "1") }),
    ("g_pencil", { c, s in pencil(c, 0, 0, s * 0.95) }),
]

private let birthdayArt: [Art] = [
    ("b_cake", { c, s in cake(c, 0, s * 0.34, s * 0.8) }),
    ("b_cupcake", { c, s in cupcake(c, 0, 0, s * 0.8) }),
    ("b_balloons", { c, s in
        balloon(c, -s * 0.18, -s * 0.2, s * 0.17, "#ff6b8b")
        balloon(c, s * 0.18, -s * 0.26, s * 0.16, "#7ad3ff")
        balloon(c, 0, -s * 0.34, s * 0.15, "#ffd166")
    }),
    ("b_balloon", { c, s in balloon(c, 0, -s * 0.16, s * 0.22, "#b892ff") }),
    ("b_hat", { c, s in partyHat(c, 0, 0, s * 0.85, "#7ad3ff") }),
    ("b_hat2", { c, s in partyHat(c, 0, 0, s * 0.85, "#ff6b8b", 0.2) }),
    ("b_gift", { c, s in gift(c, 0, s * 0.34, s * 0.6, s * 0.5, "#ff6b8b", "#ffd166") }),
    ("b_gifts", { c, s in
        gift(c, -s * 0.18, s * 0.38, s * 0.42, s * 0.4, "#7ad3ff", "#ffffff")
        gift(c, s * 0.2, s * 0.38, s * 0.34, s * 0.3, "#b892ff", "#ffd166")
    }),
    ("b_popper", { c, s in popper(c, -s * 0.05, s * 0.12, s * 0.8, 0.5) }),
    ("b_confetti", { c, s in confettiIn(c, -s * 0.4, -s * 0.4, s * 0.8, s * 0.8, 30, mulberry32(31), s / 70, PARTY) }),
    ("b_sparkler", { c, s in sparkler(c, 0, s * 0.05, s * 0.85, 0.3) }),
    ("b_crown", { c, s in crown(c, 0, 0, s * 0.8) }),
    ("b_ice", { c, s in icecream(c, 0, -s * 0.06, s * 0.8) }),
    ("b_candles", { c, s in
        for (dx, col) in [(-0.2, "#7ad3ff"), (0.0, "#ff6b8b"), (0.2, "#ffd166")] {
            candle(c, dx * s, s * 0.36, s * (0.5 - abs(dx)), col)
        }
    }),
]

private let allArt = newYearArt + valentineArt + graduationArt + birthdayArt

/// Drawing of every sticker.
let ART: [String: (Canvas2D, Double) -> Void] = Dictionary(uniqueKeysWithValues: allArt.map { ($0.key, $0.draw) })

/// Sticker keys in the order of the sticker tray.
let ART_KEYS: [String] = allArt.map(\.key)

/// Korean names of the stickers.
let ART_NAMES: [String: String] = [
    "pouch_r": "빨간 복주머니", "pouch_b": "파란 복주머니", "pouch_p": "분홍 복주머니", "knot": "매듭", "norigae": "노리개",
    "kite": "방패연", "lantern": "청사초롱", "yut": "윷", "jegi": "제기", "paengi": "팽이",
    "tteokguk": "떡국", "yakgwa": "약과", "coin": "엽전", "envelope": "세뱃돈 봉투", "fan": "부채",
    "tal": "탈", "magpie": "까치", "sheep": "양", "hanbok_p": "한복", "hanbok_b": "한복",
    "plum": "매화", "cloud": "구름무늬",
    "v_heart": "빨간 하트", "v_heart_p": "분홍 하트", "v_hearts": "하트 세 개", "v_choco": "초콜릿 상자", "v_rose": "장미",
    "v_roses": "장미 다발", "v_letter": "러브레터", "v_arrow": "큐피드 화살", "v_lock": "사랑의 자물쇠", "v_teddy": "곰돌이",
    "v_kiss": "입술", "v_macaron": "마카롱", "v_candy": "캔디 하트", "v_wings": "날개 하트",
    "g_cap": "학사모", "g_cap2": "자주 학사모", "g_toss": "학사모 던지기", "g_diploma": "졸업장", "g_bouquet": "꽃다발",
    "g_gown": "졸업 가운", "g_medal": "메달", "g_bell": "학교 종", "g_books": "책", "g_wreath": "월계관",
    "g_trophy": "트로피", "g_owl": "부엉이 박사", "g_rosette": "1등 리본", "g_pencil": "연필",
    "b_cake": "생일 케이크", "b_cupcake": "컵케이크", "b_balloons": "풍선 다발", "b_balloon": "풍선", "b_hat": "고깔모자",
    "b_hat2": "분홍 고깔모자", "b_gift": "선물", "b_gifts": "선물 두 개", "b_popper": "폭죽", "b_confetti": "꽃가루",
    "b_sparkler": "불꽃", "b_crown": "왕관", "b_ice": "아이스크림", "b_candles": "생일 초",
]

/// Edition of every sticker: ny, val, grad or bday.
let ART_ED: [String: String] = Dictionary(uniqueKeysWithValues: ART_KEYS.map { key in
    (key, key.hasPrefix("v_") ? "val" : key.hasPrefix("g_") ? "grad" : key.hasPrefix("b_") ? "bday" : "ny")
})

/// The drawn stickers of an edition with their names, in the order of the tray. 일반 and 크리스마스 have none.
public func drawnStickers(_ ed: String) -> [(id: String, name: String)] { ART_KEYS.filter { ART_ED[$0] == ed }.map { ($0, stickerName($0)) } }
/// Korean name of a drawn sticker, a pet's too
func stickerName(_ id: String) -> String { ART_NAMES[id] ?? PET_STICKERS.first { $0.key == id }?.name ?? "그림 스티커" }
/// Draws a drawn sticker, a pet's too, `size` large around the canvas' origin.
public func drawStickerArt(_ ctx: Canvas2D, _ id: String, _ size: Double) { (ART[id] ?? PET_ART[id])?(ctx, size) }
