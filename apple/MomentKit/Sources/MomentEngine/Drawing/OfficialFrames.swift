import Foundation

/// 공식 프레임, part 2: the official holiday frames of the frame market, their texts and their drawings.
/// Original drawings made only with canvas shapes and the app's own fonts (no characters, logos or photos).
/// A frame's background is `off_…`; `officialOver` draws the decorations over the photos when a strip uses that background.
public struct OfficialFrame: Identifiable {
    /// Background of the frame, with the same meaning as `FrameConfig.BackgroundFx`. A missing value means the usual one.
    public struct Fill: Equatable, Sendable {
        /// solid | grad | dots | stripes | check
        public var mode: String
        public var c1: String
        public var c2: String? = nil
        public var angle: Double? = nil
        public var size: Double? = nil
    }
    /// The texts, fonts and photo border the frame starts with (keys as in `FrameConfig`).
    public struct Text: Equatable, Sendable {
        public var titleText: String
        public var titleFont: String
        public var titleColor: String
        public var textColor: String
        public var message: String
        public var brandText: String
        public var border: String
        public var borderColor: String? = nil
    }
    /// Market id, always 16 characters
    public let id: String
    /// "kr" or "us"
    public let country: String
    /// Edition of the app it belongs to (music, stickers)
    public let edition: String
    public let mood: String
    public let name: String
    public let nameEn: String
    public let when: String
    public let whenEn: String
    public let desc: String
    public let descEn: String
    public let tags: [String]
    public let fill: Fill
    public let text: Text
    /// Background id, "off_kr_seollal"
    public let bg: String
    let draw: (Canvas2D, StripLayout) -> Void

    init(
        id: String, country: String, edition: String, mood: String, name: String, nameEn: String, when: String, whenEn: String, desc: String, descEn: String,
        tags: [String], fill: Fill, text: Text, draw: @escaping (Canvas2D, StripLayout) -> Void
    ) {
        var slug = id
        while slug.hasSuffix("_") { slug.removeLast() }
        self.id = id.padding(toLength: 16, withPad: "_", startingAt: 0)
        bg = "off_" + slug.dropFirst(3).replacingOccurrences(of: "-", with: "_")
        self.country = country
        self.edition = edition
        self.mood = mood
        self.name = name
        self.nameEn = nameEn
        self.when = when
        self.whenEn = whenEn
        self.desc = desc
        self.descEn = descEn
        self.tags = tags
        self.fill = fill
        self.text = text
        self.draw = draw
    }
}

/// Every official frame, Korean holidays first.
nonisolated(unsafe) public let officialFrames: [OfficialFrame] = OfficialArt.SPECS

/// The official frame with this background id, nil for every other background.
public func officialFrame(_ bg: String) -> OfficialFrame? { officialFrames.first { $0.bg == bg } }

/// Draws the decorations of an official frame over the photos. Does nothing for other backgrounds.
func officialOver(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig) {
    guard let frame = officialFrame(cfg.bg), !L.slots.isEmpty else { return }
    saved(ctx) { frame.draw(ctx, L) }
}

/// The backgrounds of the official frames: valid in every edition, but not listed in the background pickers.
func officialBackgrounds() -> [Background] {
    officialFrames.map { frame in
        Background(
            id: frame.bg, edition: nil, name: frame.name, title: frame.text.titleColor, text: frame.text.textColor, listed: false, hidden: false,
            draw: { ctx, L, _, _, _ in OfficialArt.fill(ctx, L, frame.fill) })
    }
}

/// Ids of the official backgrounds that are light (dark texts and controls on top).
func officialLights() -> [String] { officialFrames.filter { lum($0.fill.c1) > 0.6 }.map(\.bg) }

extension OfficialArt {
    // MARK: the list

    nonisolated(unsafe) static let SPECS: [OfficialFrame] = [
        OfficialFrame(
            id: "mc-kr-seollal__", country: "kr", edition: "ny", mood: "elegant", name: "설날 · 복주머니", nameEn: "Seollal · Lucky Pouch", when: "음력 1월 1일",
            whenEn: "Lunar New Year",
            desc: "한지빛 바탕에 복주머니와 구름무늬, 금빛 겹선을 두른 설날 프레임이에요.", descEn: "Hanji paper tones with lucky pouches, cloud swirls and a gold double rule.",
            tags: ["설날", "새해", "명절", "복주머니"],
            fill: .init(mode: "solid", c1: "#f4ead8", c2: "#e9dcc4"),
            text: .init(
                titleText: "새해 복 많이 받으세요", titleFont: "brush", titleColor: "#a3242f", textColor: "#5a4632", message: "행복 가득한 한 해",
                brandText: "HAPPY LUNAR NEW YEAR", border: "none"),
            draw: drawKrSeollal),
        OfficialFrame(
            id: "mc-kr-boreum___", country: "kr", edition: "ny", mood: "calm", name: "정월대보름 · 둥근 달", nameEn: "Daeboreum · Full Moon", when: "음력 1월 15일",
            whenEn: "First full moon",
            desc: "남빛 밤하늘에 커다란 보름달과 부럼, 청사초롱을 담았어요.", descEn: "A big full moon over an indigo night with nuts for good health and blue-red lanterns.",
            tags: ["대보름", "보름달", "부럼", "명절"],
            fill: .init(mode: "grad", c1: "#16224a", c2: "#2c2a5c", angle: 180),
            text: .init(
                titleText: "보름달처럼 환하게", titleFont: "myeongjo", titleColor: "#ffe7a8", textColor: "#d6d3ea", message: "소원을 빌어요", brandText: "JEONGWOL DAEBOREUM",
                border: "line", borderColor: "#e8d39a"),
            draw: drawKrBoreum),
        OfficialFrame(
            id: "mc-kr-children_", country: "kr", edition: "bday", mood: "bright", name: "어린이날 · 바람개비", nameEn: "Children's Day · Pinwheels", when: "5월 5일",
            whenEn: "May 5",
            desc: "하늘색 바탕에 바람개비와 풍선, 크레용 별이 반짝이는 어린이날 프레임이에요.", descEn: "Sky blue with pinwheels, balloons and crayon stars.", tags: ["어린이날", "가족", "5월"],
            fill: .init(mode: "dots", c1: "#dcecfa", c2: "#ffffff", size: 26),
            text: .init(
                titleText: "어린이날 축하해요", titleFont: "jua", titleColor: "#2f5fb0", textColor: "#45608a", message: "오늘은 너가 주인공", brandText: "HAPPY CHILDREN'S DAY",
                border: "white", borderColor: "#ffffff"),
            draw: drawKrChildren),
        OfficialFrame(
            id: "mc-kr-parents__", country: "kr", edition: "val", mood: "elegant", name: "어버이날 · 카네이션", nameEn: "Parents' Day · Carnations", when: "5월 8일",
            whenEn: "May 8",
            desc: "크림빛 바탕에 붉은 카네이션을 단정하게 꽂은, 부모님께 드리는 프레임이에요.", descEn: "Cream paper with neat red carnations, made for thanking parents.",
            tags: ["어버이날", "카네이션", "부모님", "5월"],
            fill: .init(mode: "solid", c1: "#fbf3ea"),
            text: .init(
                titleText: "사랑하고 감사해요", titleFont: "myeongjo", titleColor: "#9b2335", textColor: "#6a5246", message: "언제나 고마운 우리 엄마 아빠",
                brandText: "THANK YOU, MOM & DAD", border: "card", borderColor: "#ffffff"),
            draw: drawKrParents),
        OfficialFrame(
            id: "mc-kr-teacher__", country: "kr", edition: "grad", mood: "calm", name: "스승의 날 · 칠판", nameEn: "Teachers' Day · Chalkboard", when: "5월 15일",
            whenEn: "May 15",
            desc: "짙은 초록 칠판 위에 분필 선과 카네이션, 사과를 올린 감사 프레임이에요.", descEn: "A deep green chalkboard with chalk lines, a carnation and an apple.",
            tags: ["스승의날", "선생님", "감사", "5월"],
            fill: .init(mode: "solid", c1: "#24453a"),
            text: .init(
                titleText: "선생님 감사합니다", titleFont: "gaegu", titleColor: "#fffbe9", textColor: "#d6e4d8", message: "가르쳐 주셔서 고맙습니다",
                brandText: "HAPPY TEACHERS' DAY", border: "line", borderColor: "#f3ecd6"),
            draw: drawKrTeacher),
        OfficialFrame(
            id: "mc-kr-dano_____", country: "kr", edition: "ny", mood: "bright", name: "단오 · 창포와 그네", nameEn: "Dano · Iris & Swing", when: "음력 5월 5일",
            whenEn: "5th day of the 5th lunar month",
            desc: "연둣빛 바탕에 창포 잎과 그네 리본, 수리취떡을 그린 초여름 명절 프레임이에요.", descEn: "Fresh green with iris blades, swing ribbons and wheel-stamped rice cakes.",
            tags: ["단오", "창포", "그네", "명절"],
            fill: .init(mode: "grad", c1: "#eef5e4", c2: "#d9ead0", angle: 180),
            text: .init(
                titleText: "단오 잘 보내세요", titleFont: "brush", titleColor: "#2f6a43", textColor: "#4f6a52", message: "시원하고 건강한 여름", brandText: "HAPPY DANO",
                border: "white", borderColor: "#ffffff"),
            draw: drawKrDano),
        OfficialFrame(
            id: "mc-kr-liberate_", country: "kr", edition: "grad", mood: "elegant", name: "광복절 · 무궁화", nameEn: "Liberation Day · Rose of Sharon",
            when: "8월 15일", whenEn: "August 15",
            desc: "흰 바탕에 무궁화를 피우고 남색과 붉은색 선으로 단정하게 두른 프레임이에요.", descEn: "White paper with roses of Sharon and a navy-and-red rule.",
            tags: ["광복절", "무궁화", "8월"],
            fill: .init(mode: "solid", c1: "#fbfaf6"),
            text: .init(
                titleText: "빛을 되찾은 날", titleFont: "myeongjo", titleColor: "#1f3c7a", textColor: "#4a5068", message: "대한민국 만세",
                brandText: "LIBERATION DAY OF KOREA", border: "line", borderColor: "#1f3c7a"),
            draw: drawKrLiberate),
        OfficialFrame(
            id: "mc-kr-chuseok__", country: "kr", edition: "ny", mood: "cozy", name: "추석 · 한가위 달", nameEn: "Chuseok · Harvest Moon", when: "음력 8월 15일",
            whenEn: "Harvest moon festival",
            desc: "노을빛 바탕에 둥근 한가위 달과 송편, 감을 담은 풍성한 프레임이에요.", descEn: "Sunset tones with the harvest moon, songpyeon and persimmons.",
            tags: ["추석", "한가위", "송편", "명절"],
            fill: .init(mode: "grad", c1: "#fbe6cc", c2: "#f3c9a6", angle: 180),
            text: .init(
                titleText: "풍성한 한가위 보내세요", titleFont: "brush", titleColor: "#8a3a1c", textColor: "#6b4a32", message: "더도 말고 덜도 말고", brandText: "HAPPY CHUSEOK",
                border: "white", borderColor: "#fffaf2"),
            draw: drawKrChuseok),
        OfficialFrame(
            id: "mc-kr-hangeul__", country: "kr", edition: "grad", mood: "calm", name: "한글날 · 자모", nameEn: "Hangeul Day · Letters", when: "10월 9일",
            whenEn: "October 9",
            desc: "한지 바탕에 먹빛 자모를 흩뿌리고 붉은 낙관 하나를 찍은 한글날 프레임이에요.", descEn: "Hanji paper with ink-brushed Hangeul letters and one red seal.",
            tags: ["한글날", "한글", "10월"],
            fill: .init(mode: "solid", c1: "#f3ece0"),
            text: .init(
                titleText: "한글, 우리의 글", titleFont: "myeongjo", titleColor: "#1f1c2b", textColor: "#57505d", message: "가나다라마바사", brandText: "HANGEUL DAY",
                border: "line", borderColor: "#1f1c2b"),
            draw: drawKrHangeul),
        OfficialFrame(
            id: "mc-kr-christmas", country: "kr", edition: "xmas", mood: "elegant", name: "성탄절 · 솔가지", nameEn: "Christmas · Pine Sprigs", when: "12월 25일",
            whenEn: "December 25",
            desc: "깊은 초록 바탕에 솔가지와 붉은 열매, 금빛 별을 단정하게 놓은 성탄 프레임이에요.", descEn: "Deep evergreen with pine sprigs, red berries and gold stars.",
            tags: ["성탄절", "크리스마스", "12월"],
            fill: .init(mode: "solid", c1: "#1e3d30"),
            text: .init(
                titleText: "메리 크리스마스", titleFont: "myeongjo", titleColor: "#f2d991", textColor: "#d9e6dc", message: "따뜻하고 행복한 성탄", brandText: "MERRY CHRISTMAS",
                border: "line", borderColor: "#e6cf8f"),
            draw: drawKrChristmas),
        OfficialFrame(
            id: "mc-us-newyear__", country: "us", edition: "bday", mood: "party", name: "New Year's Day · 골드", nameEn: "New Year's Day · Gold", when: "1월 1일",
            whenEn: "January 1",
            desc: "잉크빛 밤에 금빛 불꽃과 반짝이를 터뜨린 새해 프레임이에요.", descEn: "Ink-black night with gold fireworks and sparkles.", tags: ["새해", "신년", "newyear", "1월"],
            fill: .init(mode: "solid", c1: "#17151f"),
            text: .init(
                titleText: "Happy New Year", titleFont: "script", titleColor: "#e7c977", textColor: "#d8d2c4", message: "Cheers to a new year",
                brandText: "HELLO NEW YEAR", border: "line", borderColor: "#d9b86a"),
            draw: drawUsNewyear),
        OfficialFrame(
            id: "mc-us-valentine", country: "us", edition: "val", mood: "elegant", name: "Valentine's Day · 레이스", nameEn: "Valentine's Day · Lace",
            when: "2월 14일", whenEn: "February 14",
            desc: "분홍 바탕에 흰 레이스 끝단과 하트를 단 발렌타인 프레임이에요.", descEn: "Blush pink with a white lace edge and hearts.", tags: ["발렌타인", "valentine", "커플", "2월"],
            fill: .init(mode: "solid", c1: "#f7dde2"),
            text: .init(
                titleText: "Be Mine", titleFont: "script", titleColor: "#a8324e", textColor: "#7a3f50", message: "With all my heart",
                brandText: "HAPPY VALENTINE'S DAY", border: "white", borderColor: "#ffffff"),
            draw: drawUsValentine),
        OfficialFrame(
            id: "mc-us-stpatrick", country: "us", edition: "bday", mood: "bright", name: "St. Patrick's Day · 클로버", nameEn: "St. Patrick's Day · Shamrocks",
            when: "3월 17일", whenEn: "March 17",
            desc: "초록 체크 바탕에 세 잎 클로버와 금화를 흩뿌린 프레임이에요.", descEn: "Green check with shamrocks and gold coins.", tags: ["stpatricks", "클로버", "3월"],
            fill: .init(mode: "check", c1: "#e7f2e4", c2: "#b9dbb5", size: 34),
            text: .init(
                titleText: "Happy St. Patrick's", titleFont: "serif", titleColor: "#1f6a3a", textColor: "#3d5a40", message: "Luck is on our side",
                brandText: "ST. PATRICK'S DAY", border: "white", borderColor: "#ffffff"),
            draw: drawUsStpatrick),
        OfficialFrame(
            id: "mc-us-easter___", country: "us", edition: "bday", mood: "calm", name: "Easter · 파스텔 달걀", nameEn: "Easter · Pastel Eggs", when: "봄 (해마다 달라요)",
            whenEn: "Spring (date varies)",
            desc: "봄빛 파스텔 바탕에 무늬 달걀과 튤립, 토끼 뒷모습을 그린 프레임이에요.", descEn: "Spring pastels with patterned eggs, tulips and a bunny seen from behind.",
            tags: ["easter", "부활절", "봄"],
            fill: .init(mode: "grad", c1: "#fdf3df", c2: "#e6f0f7", angle: 180),
            text: .init(
                titleText: "Happy Easter", titleFont: "script", titleColor: "#7a58a8", textColor: "#5a5a74", message: "Hello, spring",
                brandText: "HAPPY EASTER", border: "round", borderColor: "#ffffff"),
            draw: drawUsEaster),
        OfficialFrame(
            id: "mc-us-mothers__", country: "us", edition: "val", mood: "elegant", name: "Mother's Day · 꽃다발", nameEn: "Mother's Day · Bouquet",
            when: "5월 둘째 일요일", whenEn: "2nd Sunday of May",
            desc: "복숭앗빛 바탕에 튤립과 작은 꽃을 엮은 엄마께 드리는 프레임이에요.", descEn: "Peach tones with tulips and small blossoms for Mom.", tags: ["mothersday", "엄마", "5월"],
            fill: .init(mode: "solid", c1: "#fbe7dc"),
            text: .init(
                titleText: "Happy Mother's Day", titleFont: "serif", titleColor: "#9a3b4f", textColor: "#7a5046", message: "Thank you, Mom",
                brandText: "LOVE YOU, MOM", border: "card", borderColor: "#fffaf6"),
            draw: drawUsMothers),
        OfficialFrame(
            id: "mc-us-fathers__", country: "us", edition: "grad", mood: "calm", name: "Father's Day · 넥타이", nameEn: "Father's Day · Necktie",
            when: "6월 셋째 일요일", whenEn: "3rd Sunday of June",
            desc: "네이비 바탕에 줄무늬 넥타이와 금빛 별을 단 아빠께 드리는 프레임이에요.", descEn: "Navy with striped neckties and gold stars for Dad.", tags: ["fathersday", "아빠", "6월"],
            fill: .init(mode: "stripes", c1: "#1f2f52", c2: "#243660", angle: 45, size: 22),
            text: .init(
                titleText: "Happy Father's Day", titleFont: "serif", titleColor: "#e8c877", textColor: "#d6dcea", message: "Best dad ever",
                brandText: "THANK YOU, DAD", border: "line", borderColor: "#e8c877"),
            draw: drawUsFathers),
        OfficialFrame(
            id: "mc-us-july4th__", country: "us", edition: "bday", mood: "party", name: "Independence Day · 별과 줄무늬", nameEn: "Fourth of July · Stars & Stripes",
            when: "7월 4일", whenEn: "July 4",
            desc: "흰 바탕에 빨강·남색 줄무늬 띠와 별, 불꽃을 더한 독립기념일 프레임이에요.", descEn: "White with red-and-navy stripe bands, stars and fireworks.",
            tags: ["july4th", "독립기념일", "7월"],
            fill: .init(mode: "solid", c1: "#fbfaf6"),
            text: .init(
                titleText: "Happy 4th of July", titleFont: "serif", titleColor: "#1f3c7a", textColor: "#a8323f", message: "Land of the free",
                brandText: "INDEPENDENCE DAY", border: "line", borderColor: "#1f3c7a"),
            draw: drawUsJuly4th),
        OfficialFrame(
            id: "mc-us-halloween", country: "us", edition: "bday", mood: "party", name: "Halloween · 호박과 유령", nameEn: "Halloween · Pumpkins & Ghosts",
            when: "10월 31일", whenEn: "October 31",
            desc: "보랏빛 밤에 웃는 호박과 귀여운 유령, 박쥐가 날아다니는 프레임이에요.", descEn: "A purple night with grinning pumpkins, cute ghosts and bats.",
            tags: ["halloween", "할로윈", "10월"],
            fill: .init(mode: "grad", c1: "#2a1838", c2: "#40234f", angle: 180),
            text: .init(
                titleText: "Happy Halloween", titleFont: "xmas", titleColor: "#ff9a3c", textColor: "#e4d6ef", message: "Trick or treat",
                brandText: "SPOOKY SEASON", border: "line", borderColor: "#ff9a3c"),
            draw: drawUsHalloween),
        OfficialFrame(
            id: "mc-us-thanks___", country: "us", edition: "xmas", mood: "cozy", name: "Thanksgiving · 가을 잎", nameEn: "Thanksgiving · Autumn Leaves",
            when: "11월 넷째 목요일", whenEn: "4th Thursday of November",
            desc: "크림빛 바탕에 단풍잎과 밀 이삭, 작은 호박을 엮은 감사 프레임이에요.", descEn: "Cream paper with maple leaves, wheat and little pumpkins.",
            tags: ["thanksgiving", "추수감사절", "11월"],
            fill: .init(mode: "solid", c1: "#f6ecdc"),
            text: .init(
                titleText: "Happy Thanksgiving", titleFont: "serif", titleColor: "#8a3a1c", textColor: "#6b4a32", message: "Grateful together",
                brandText: "GIVE THANKS", border: "card", borderColor: "#fffaf2"),
            draw: drawUsThanks),
        OfficialFrame(
            id: "mc-us-christmas", country: "us", edition: "xmas", mood: "party", name: "Christmas · 오너먼트", nameEn: "Christmas · Ornaments", when: "12월 25일",
            whenEn: "December 25",
            desc: "크림 바탕에 빨간 리본과 오너먼트, 캔디 스트라이프 띠를 두른 클래식 크리스마스 프레임이에요.", descEn: "Classic cream with red bows, ornaments and a candy-stripe band.",
            tags: ["christmas", "크리스마스", "12월"],
            fill: .init(mode: "solid", c1: "#fbf5ea"),
            text: .init(
                titleText: "Merry Christmas", titleFont: "script", titleColor: "#b3263a", textColor: "#2f5d43", message: "Joy to all",
                brandText: "HAPPY HOLIDAYS", border: "white", borderColor: "#ffffff"),
            draw: drawUsChristmas),
    ]

    // MARK: the drawings

    static func drawKrSeollal(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        rule(ctx, L, "rgba(176,138,60,.75)")
        let s0 = S0(L)
        let sn = SN(L)
        sticker("pouch_r", ctx, s0.x + 20 * k, s0.y + 26 * k, 58 * k, -0.2)
        sticker("knot", ctx, sn.x + sn.w - 18 * k, sn.y + sn.h - 30 * k, 54 * k, 0.15)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            if i % 2 != 0 { sticker("pouch_b", ctx, x, F.y, F.s * 0.85, 0.12) } else { cloudKR(ctx, x, F.y, F.s, "rgba(176,138,60,.85)") }
        }
        for (i, (x, y)) in freeSpots(L, 14, 11).enumerated() {
            if i % 3 != 0 { dot(ctx, x, y, 2.4 * k, "rgba(163,36,47,.55)") } else { sparkle(ctx, x, y, 6 * k, "rgba(176,138,60,.8)") }
        }
    }

    static func drawKrBoreum(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        rule(ctx, L, "rgba(232,211,154,.55)")
        for (i, (x, y)) in freeSpots(L, 26, 21, 4).enumerated() {
            if i % 4 != 0 { dot(ctx, x, y, 1.6 * k, "rgba(255,255,255,.7)") } else { sparkle(ctx, x, y, 5 * k, "#ffe7a8") }
        }
        moon(ctx, s0.x + s0.w - 26 * k, s0.y + 26 * k, 34 * k)
        sticker("lantern", ctx, s0.x + 22 * k, s0.y + 40 * k, 60 * k, 0.05)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            let s = F.s
            nut(ctx, x - s * 0.22, F.y + s * 0.05, s * 0.42, i % 3, -0.3)
            nut(ctx, x + s * 0.2, F.y + s * 0.12, s * 0.36, (i + 1) % 3, 0.4)
            nut(ctx, x, F.y - s * 0.22, s * 0.34, (i + 2) % 3, 0.1)
        }
        sticker("kite", ctx, sn.x + sn.w - 20 * k, sn.y + sn.h - 30 * k, 56 * k, 0.25)
    }

    static func drawKrChildren(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        let C = ["#ff6b8b", "#ffd166", "#5cc8a8", "#6f9bff"]
        pinwheel(ctx, s0.x + 16 * k, s0.y + 18 * k, 64 * k, C, 0.3)
        balloon(ctx, sn.x + sn.w - 22 * k, sn.y + sn.h - 70 * k, 58 * k, "#ff8fab")
        balloon(ctx, sn.x + sn.w - 62 * k, sn.y + sn.h - 46 * k, 46 * k, "#ffd166")
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            if i % 2 != 0 {
                pinwheel(ctx, x, F.y - F.s * 0.3, F.s * 0.8, [C[3], C[1], C[0], C[2]], 0.8)
            } else {
                balloon(ctx, x, F.y - F.s * 0.35, F.s * 0.7, C[(i / 2) % 4])
            }
        }
        for (i, (x, y)) in freeSpots(L, 16, 31).enumerated() { star(ctx, x, y, 6.5 * k, C[i % 4], 5, 0.5, -Double.pi / 2 + Double(i)) }
    }

    static func drawKrParents(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        rule(ctx, L, "rgba(155,35,53,.35)")
        carnation(ctx, s0.x + 14 * k, s0.y + 6 * k, 74 * k, "#d8344f", "#f27a8c", -0.5)
        carnation(ctx, sn.x + sn.w - 10 * k, sn.y + sn.h - 54 * k, 70 * k, "#e05a78", "#f7a3b3", 0.45)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            carnation(ctx, x, F.y - F.s * 0.5, F.s * 0.95, i % 2 != 0 ? "#e05a78" : "#d8344f", i % 2 != 0 ? "#f7a3b3" : "#f27a8c", i % 2 != 0 ? 0.15 : -0.15)
        }
        for (i, (x, y)) in freeSpots(L, 10, 41).enumerated() { heart(ctx, x, y, 9 * k, i % 2 != 0 ? "rgba(216,52,79,.45)" : "rgba(176,138,60,.5)") }
    }

    static func drawKrTeacher(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        P(ctx) {
            ctx.strokeStyle = "rgba(255,255,255,.55)"
            ctx.lineWidth = 2.2 * k
            ctx.setLineDash([14 * k, 6 * k, 3 * k, 6 * k])
            ctx.strokeRect(13 * k, 13 * k, L.W - 26 * k, L.H - 26 * k)
        }
        carnation(ctx, s0.x + 16 * k, s0.y + 4 * k, 70 * k, "#e04a62", "#f58da0", -0.45)
        apple(ctx, sn.x + sn.w - 22 * k, sn.y + sn.h - 18 * k, 56 * k)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            if i % 2 != 0 { sticker("g_pencil", ctx, x, F.y, F.s * 0.9, 0.5) } else { sticker("g_books", ctx, x, F.y, F.s * 0.9) }
        }
        for (i, (x, y)) in freeSpots(L, 14, 51).enumerated() {
            if i % 2 != 0 {
                star(ctx, x, y, 6 * k, "rgba(255,251,233,.75)")
            } else {
                jamo(ctx, x, y, 18 * k, ["가", "나", "1", "+", "ㅎ", "♡"][i % 6], "rgba(255,251,233,.5)", Double(i % 5 - 2) * 0.15)
            }
        }
    }

    static func drawKrDano(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        rule(ctx, L, "rgba(63,122,74,.45)")
        irisLeaves(ctx, s0.x + 4 * k, s0.y + 78 * k, 96 * k, "#3f7a4a")
        sticker("fan", ctx, sn.x + sn.w - 26 * k, sn.y + sn.h - 26 * k, 62 * k, 0.4)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            if i % 2 != 0 { wheelCake(ctx, x, F.y, F.s * 0.36) } else { swing(ctx, x, F.y, F.s * 1.05, i % 4 != 0 ? "#2f6fd0" : "#c8202f") }
        }
        for (i, (x, y)) in freeSpots(L, 12, 61).enumerated() {
            leafOval(ctx, x, y, 14 * k, 4 * k, Double(i), i % 2 != 0 ? "rgba(63,122,74,.5)" : "rgba(200,32,47,.35)")
        }
    }

    static func drawKrLiberate(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        P(ctx) {
            ctx.strokeStyle = "#1f3c7a"
            ctx.lineWidth = 2 * k
            ctx.strokeRect(12 * k, 12 * k, L.W - 24 * k, L.H - 24 * k)
            ctx.strokeStyle = "#c8202f"
            ctx.lineWidth = 1.2 * k
            ctx.strokeRect(17 * k, 17 * k, L.W - 34 * k, L.H - 34 * k)
        }
        mugunghwa(ctx, s0.x + 12 * k, s0.y + 14 * k, 34 * k, 0.2)
        leafOval(ctx, s0.x + 30 * k, s0.y + 40 * k, 40 * k, 11 * k, 0.6, "#4e7a3a", "rgba(255,255,255,.4)")
        mugunghwa(ctx, s0.x + 50 * k, s0.y + 4 * k, 18 * k, 1)
        mugunghwa(ctx, sn.x + sn.w - 14 * k, sn.y + sn.h - 14 * k, 34 * k, 0.6)
        leafOval(ctx, sn.x + sn.w - 30 * k, sn.y + sn.h - 40 * k, 40 * k, 11 * k, 3.7, "#4e7a3a", "rgba(255,255,255,.4)")
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            mugunghwa(ctx, x, F.y, F.s * 0.38, Double(i))
            leafOval(ctx, x, F.y, F.s * 0.5, F.s * 0.13, i % 2 != 0 ? -2.5 : -0.6, "#4e7a3a")
        }
    }

    static func drawKrChuseok(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        rule(ctx, L, "rgba(138,58,28,.4)")
        moon(ctx, s0.x + s0.w - 30 * k, s0.y + 22 * k, 36 * k, "#fff6dc", "rgba(255,240,200,.6)")
        persimmon(ctx, s0.x + 20 * k, s0.y + 22 * k, 24 * k)
        let sc = ["#f6f1e6", "#f3a8b9", "#9cc98a", "#f2d27a"]
        songpyeon(ctx, sn.x + sn.w - 40 * k, sn.y + sn.h - 10 * k, 46 * k, sc[1], 0.2)
        songpyeon(ctx, sn.x + sn.w - 8 * k, sn.y + sn.h - 34 * k, 42 * k, sc[2], -0.4)
        songpyeon(ctx, sn.x + sn.w - 18 * k, sn.y + sn.h + 4 * k, 40 * k, sc[0], 0.5)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            if i % 2 != 0 {
                persimmon(ctx, x, F.y + F.s * 0.05, F.s * 0.32)
            } else {
                songpyeon(ctx, x - F.s * 0.18, F.y + F.s * 0.1, F.s * 0.5, sc[3], -0.2)
                songpyeon(ctx, x + F.s * 0.2, F.y - F.s * 0.06, F.s * 0.44, sc[1], 0.4)
            }
        }
        for (i, (x, y)) in freeSpots(L, 12, 71).enumerated() {
            maple(ctx, x, y, 16 * k, Double(i), i % 2 != 0 ? "rgba(224,101,30,.55)" : "rgba(176,138,60,.55)")
        }
    }

    static func drawKrHangeul(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        rule(ctx, L, "rgba(31,28,43,.55)")
        let J = ["ㄱ", "ㄴ", "ㄷ", "ㄹ", "ㅁ", "ㅂ", "ㅅ", "ㅇ", "ㅈ", "ㅎ", "ㅏ", "ㅓ", "ㅗ", "ㅜ", "ㅡ", "ㅣ"]
        for (i, (x, y)) in freeSpots(L, 22, 81, 2).enumerated() {
            jamo(ctx, x, y, Double(16 + (i % 4) * 5) * k, J[i % J.count], "#1f1c2b", Double((i % 7) - 3) * 0.12, 0.28 + Double(i % 3) * 0.14)
        }
        jamo(ctx, s0.x + 22 * k, s0.y + 26 * k, 64 * k, "ㅎ", "#1f1c2b", -0.12, 0.9)
        jamo(ctx, sn.x + sn.w - 22 * k, sn.y + sn.h - 24 * k, 60 * k, "ㄱ", "#1f1c2b", 0.1, 0.9)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            if i % 2 != 0 {
                P(ctx) {
                    ctx.fillStyle = "#b3262f"
                    rr(ctx, x - F.s * 0.24, F.y - F.s * 0.24, F.s * 0.48, F.s * 0.48, F.s * 0.06)
                    ctx.fill()
                }
                jamo(ctx, x, F.y + F.s * 0.02, F.s * 0.3, "한글", "#fbf6ec")
            } else {
                jamo(ctx, x, F.y, F.s * 0.8, "ㅎ", "#1f1c2b", 0, 0.75)
            }
        }
    }

    static func drawKrChristmas(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        rule(ctx, L, "rgba(230,207,143,.65)")
        pine(ctx, s0.x - 10 * k, s0.y + 4 * k, 90 * k, 0.35, "#3f7a55")
        pine(ctx, s0.x + 4 * k, s0.y - 8 * k, 70 * k, 1.0, "#4a8a60")
        berries(ctx, s0.x + 18 * k, s0.y + 20 * k, 6 * k)
        pine(ctx, sn.x + sn.w + 10 * k, sn.y + sn.h - 4 * k, 90 * k, Double.pi + 0.35, "#3f7a55")
        berries(ctx, sn.x + sn.w - 28 * k, sn.y + sn.h - 24 * k, 6 * k)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            star(ctx, x, F.y, F.s * 0.3, "#f2d991")
            sparkle(ctx, x + F.s * 0.32 * (i % 2 != 0 ? -1 : 1), F.y - F.s * 0.25, F.s * 0.1, "#fff4cf")
        }
        for (i, (x, y)) in freeSpots(L, 18, 91).enumerated() {
            if i % 3 != 0 { dot(ctx, x, y, 2 * k, "rgba(255,255,255,.6)") } else { star(ctx, x, y, 6 * k, "rgba(242,217,145,.85)") }
        }
    }

    static func drawUsNewyear(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        rule(ctx, L, "rgba(217,184,106,.6)")
        firework(ctx, s0.x + 26 * k, s0.y + 20 * k, 40 * k, "#e7c977", 16, 3)
        firework(ctx, sn.x + sn.w - 26 * k, sn.y + sn.h - 20 * k, 36 * k, "#f3e3b0", 14, 5)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() { firework(ctx, x, F.y, F.s * 0.42, i % 2 != 0 ? "#f3e3b0" : "#e7c977", 12, 7 + i) }
        for (i, (x, y)) in freeSpots(L, 26, 101, 4).enumerated() {
            if i % 3 != 0 { dot(ctx, x, y, 1.8 * k, i % 2 != 0 ? "#e7c977" : "#f3e3b0") } else { sparkle(ctx, x, y, 6 * k, "#f3e3b0") }
        }
    }

    static func drawUsValentine(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        let f = L.footer
        lace(ctx, 0, L.W, f.y + 8 * k, 9 * k, "rgba(255,255,255,.95)")
        heart(ctx, s0.x + 14 * k, s0.y + 14 * k, 44 * k, "#c43a5c")
        heart(ctx, s0.x + 46 * k, s0.y + 2 * k, 22 * k, "#f29ab0")
        heart(ctx, sn.x + sn.w - 14 * k, sn.y + sn.h - 12 * k, 44 * k, "#c43a5c")
        heart(ctx, sn.x + sn.w - 46 * k, sn.y + sn.h, 22 * k, "#ffffff")
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            heart(ctx, x, F.y + F.s * 0.08, F.s * 0.5, i % 2 != 0 ? "#c43a5c" : "#e8758f")
            heart(ctx, x + F.s * 0.3 * (i % 2 != 0 ? -1 : 1), F.y - F.s * 0.22, F.s * 0.22, "#ffffff")
        }
        for (i, (x, y)) in freeSpots(L, 14, 111).enumerated() { heart(ctx, x, y, 10 * k, i % 2 != 0 ? "rgba(196,58,92,.5)" : "rgba(255,255,255,.85)") }
    }

    static func drawUsStpatrick(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        rule(ctx, L, "rgba(31,106,58,.5)")
        shamrock(ctx, s0.x + 16 * k, s0.y + 16 * k, 60 * k, "#2f8a4a", -0.3)
        shamrock(ctx, s0.x + 52 * k, s0.y + 2 * k, 30 * k, "#5cae6a", 0.4)
        coin(ctx, sn.x + sn.w - 18 * k, sn.y + sn.h - 16 * k, 18 * k)
        coin(ctx, sn.x + sn.w - 44 * k, sn.y + sn.h - 4 * k, 13 * k)
        coin(ctx, sn.x + sn.w - 10 * k, sn.y + sn.h - 44 * k, 11 * k)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            if i % 2 != 0 {
                coin(ctx, x - F.s * 0.12, F.y + F.s * 0.1, F.s * 0.22)
                coin(ctx, x + F.s * 0.16, F.y - F.s * 0.06, F.s * 0.18)
            } else {
                shamrock(ctx, x, F.y - F.s * 0.12, F.s * 0.8, "#2f8a4a", 0.2)
            }
        }
        for (i, (x, y)) in freeSpots(L, 12, 121).enumerated() {
            shamrock(ctx, x, y, 15 * k, i % 2 != 0 ? "rgba(47,138,74,.55)" : "rgba(214,169,46,.7)", Double(i))
        }
    }

    static func drawUsEaster(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        rule(ctx, L, "rgba(122,88,168,.35)")
        tulip(ctx, s0.x + 14 * k, s0.y + 6 * k, 54 * k, "#f29ab0", -0.35)
        tulip(ctx, s0.x + 42 * k, s0.y - 6 * k, 44 * k, "#ffd166", 0.2)
        bunny(ctx, sn.x + sn.w - 24 * k, sn.y + sn.h - 30 * k, 76 * k)
        egg(ctx, sn.x + sn.w - 64 * k, sn.y + sn.h - 8 * k, 36 * k, "#cfe6ff", "#8fb6e8", "#ffffff", -0.3, 0)
        let F = feet(L)
        let E = [["#ffd6e0", "#f29ab0", "#fff"], ["#fff1b8", "#f2c14e", "#8fb6e8"], ["#d7f0dc", "#7ac08a", "#f29ab0"], ["#e6dcff", "#a58ad8", "#fff"]]
        for (i, x) in F.xs.enumerated() {
            let e = E[i % 4]
            egg(ctx, x - F.s * 0.14, F.y + F.s * 0.04, F.s * 0.55, e[0], e[1], e[2], -0.2, i % 3)
            let e2 = E[(i + 1) % 4]
            egg(ctx, x + F.s * 0.2, F.y + F.s * 0.1, F.s * 0.42, e2[0], e2[1], e2[2], 0.3, (i + 1) % 3)
        }
        for (i, (x, y)) in freeSpots(L, 12, 131).enumerated() { flower(ctx, x, y, 8 * k, ["#f7b6c6", "#ffe08a", "#b8d8f5", "#cdb8f0"][i % 4], "#fff6d0") }
    }

    static func drawUsMothers(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        rule(ctx, L, "rgba(154,59,79,.35)")
        func bouquet(_ x: Double, _ y: Double, _ s: Double, _ rot: Double) {
            P(ctx) {
                ctx.translate(x, y)
                ctx.rotate(rot)
                tulip(ctx, -s * 0.2, -s * 0.1, s * 0.6, "#e8758f", -0.35)
                tulip(ctx, s * 0.2, -s * 0.12, s * 0.6, "#f6b26b", 0.35)
                tulip(ctx, 0, -s * 0.28, s * 0.62, "#c94c6a", 0)
                flower(ctx, -s * 0.34, s * 0.12, s * 0.12, "#fff", "#f2c14e")
                flower(ctx, s * 0.36, s * 0.1, s * 0.11, "#ffd6e0", "#f2c14e")
                bow(ctx, 0, s * 0.4, s * 0.3, "#b99560")
            }
        }
        bouquet(s0.x + 20 * k, s0.y + 26 * k, 80 * k, -0.3)
        bouquet(sn.x + sn.w - 20 * k, sn.y + sn.h - 34 * k, 76 * k, 0.3)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() { bouquet(x, F.y, F.s * 0.9, i % 2 != 0 ? 0.15 : -0.15) }
        for (i, (x, y)) in freeSpots(L, 12, 141).enumerated() { flower(ctx, x, y, 8 * k, i % 2 != 0 ? "#f7b6c6" : "#ffffff", "#e7b860") }
    }

    static func drawUsFathers(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        rule(ctx, L, "rgba(232,200,119,.6)")
        tie(ctx, s0.x + 18 * k, s0.y + 26 * k, 70 * k, "#a8323f", "#e8c877", -0.25)
        tie(ctx, sn.x + sn.w - 18 * k, sn.y + sn.h - 26 * k, 66 * k, "#4f7ac2", "#ffffff", 0.25)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            if i % 2 != 0 { tie(ctx, x, F.y, F.s * 0.85, "#a8323f", "#e8c877", 0.1) } else { star(ctx, x, F.y, F.s * 0.3, "#e8c877") }
        }
        for (i, (x, y)) in freeSpots(L, 16, 151).enumerated() { star(ctx, x, y, (i % 3 != 0 ? 4.5 : 7) * k, "rgba(232,200,119,.75)") }
    }

    static func drawUsJuly4th(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        stripes(ctx, 0, 0, L.W, 10 * k, "#b22234", "#ffffff", 2)
        stripes(ctx, 0, L.H - 10 * k, L.W, 10 * k, "#ffffff", "#b22234", 2)
        ctx.fillStyle = "#1f3c7a"
        ctx.fillRect(0, 5 * k, L.W, 2 * k)
        ctx.fillRect(0, L.H - 7 * k, L.W, 2 * k)
        P(ctx) {
            ctx.fillStyle = "#1f3c7a"
            rr(ctx, s0.x - 10 * k, s0.y - 10 * k, 64 * k, 44 * k, 6 * k)
            ctx.fill()
            for r in 0..<3 { for c in 0..<4 { star(ctx, s0.x + Double(c * 13) * k + 2 * k, s0.y + Double(r * 11) * k + 2 * k, 4 * k, "#ffffff") } }
        }
        firework(ctx, sn.x + sn.w - 24 * k, sn.y + sn.h - 20 * k, 34 * k, "#b22234", 14, 9)
        firework(ctx, sn.x + sn.w - 58 * k, sn.y + sn.h + 4 * k, 22 * k, "#1f3c7a", 12, 11)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            if i % 2 != 0 {
                firework(ctx, x, F.y, F.s * 0.4, "#b22234", 12, 13 + i)
            } else {
                star(ctx, x, F.y, F.s * 0.3, "#1f3c7a")
                star(ctx, x + F.s * 0.3, F.y - F.s * 0.25, F.s * 0.12, "#b22234")
            }
        }
        for (i, (x, y)) in freeSpots(L, 14, 161).enumerated() { star(ctx, x, y, 5 * k, i % 2 != 0 ? "#b22234" : "#1f3c7a") }
    }

    static func drawUsHalloween(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        rule(ctx, L, "rgba(255,154,60,.45)")
        crescent(ctx, s0.x + s0.w - 24 * k, s0.y + 14 * k, 22 * k, "#ffe7a8")
        ghost(ctx, s0.x + 18 * k, s0.y + 22 * k, 62 * k, -0.2)
        pumpkin(ctx, sn.x + sn.w - 26 * k, sn.y + sn.h - 14 * k, 64 * k, "#ef8a2c", true)
        pumpkin(ctx, sn.x + sn.w - 72 * k, sn.y + sn.h + 4 * k, 40 * k, "#f6a043", false)
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            if i % 2 != 0 { pumpkin(ctx, x, F.y + F.s * 0.1, F.s * 0.8, "#ef8a2c", true) } else { ghost(ctx, x, F.y, F.s * 0.85, 0.15) }
        }
        for (i, (x, y)) in freeSpots(L, 14, 171).enumerated() {
            if i % 3 != 0 { dot(ctx, x, y, 1.8 * k, "rgba(255,231,168,.7)") } else { bat(ctx, x, y, 46 * k, "#0d0714", Double(i % 5 - 2) * 0.15) }
        }
    }

    static func drawUsThanks(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        rule(ctx, L, "rgba(138,58,28,.4)")
        let LC = ["#c8452a", "#e0782a", "#d6a92e", "#9a4a2a"]
        maple(ctx, s0.x + 14 * k, s0.y + 14 * k, 56 * k, -0.4, LC[0])
        maple(ctx, s0.x + 50 * k, s0.y - 2 * k, 38 * k, 0.5, LC[2])
        wheat(ctx, s0.x - 6 * k, s0.y + 70 * k, 70 * k, 0.5)
        pumpkin(ctx, sn.x + sn.w - 24 * k, sn.y + sn.h - 12 * k, 56 * k, "#e0782a")
        maple(ctx, sn.x + sn.w - 62 * k, sn.y + sn.h + 2 * k, 40 * k, 2.4, LC[3])
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            if i % 2 != 0 {
                wheat(ctx, x - F.s * 0.1, F.y + F.s * 0.45, F.s * 0.9, -0.25)
                wheat(ctx, x + F.s * 0.1, F.y + F.s * 0.45, F.s * 0.9, 0.25)
            } else {
                maple(ctx, x, F.y, F.s * 0.72, Double(i) * 0.3 - 0.2, LC[i % 4])
            }
        }
        for (i, (x, y)) in freeSpots(L, 14, 181).enumerated() { maple(ctx, x, y, 15 * k, Double(i), LC[i % 4] + "b0") }
    }

    static func drawUsChristmas(_ ctx: Canvas2D, _ L: StripLayout) {
        let k = L.k
        let s0 = S0(L)
        let sn = SN(L)
        P(ctx) {
            let w = 9 * k
            ctx.beginPath()
            ctx.rect(0, 0, L.W, L.H)
            ctx.rect(w, w, L.W - 2 * w, L.H - 2 * w)
            ctx.clip("evenodd")
            ctx.fillStyle = "#ffffff"
            ctx.fillRect(0, 0, L.W, L.H)
            ctx.fillStyle = "#c8202f"
            var x = -L.H
            while x < L.W + L.H {
                ctx.beginPath()
                ctx.moveTo(x, 0)
                ctx.lineTo(x + 11 * k, 0)
                ctx.lineTo(x + 11 * k + L.H, L.H)
                ctx.lineTo(x + L.H, L.H)
                ctx.closePath()
                ctx.fill()
                x += 22 * k
            }
        }
        bow(ctx, s0.x + 20 * k, s0.y + 8 * k, 56 * k, "#c8202f")
        ornament(ctx, sn.x + sn.w - 22 * k, sn.y + sn.h - 14 * k, 18 * k, "#2f5d43")
        ornament(ctx, sn.x + sn.w - 54 * k, sn.y + sn.h - 2 * k, 13 * k, "#c8202f")
        let F = feet(L)
        for (i, x) in F.xs.enumerated() {
            if i % 2 != 0 {
                ornament(ctx, x, F.y + F.s * 0.15, F.s * 0.26, i % 4 == 1 ? "#c8202f" : "#2f5d43")
            } else {
                pine(ctx, x - F.s * 0.5, F.y + F.s * 0.2, F.s, -0.25, "#2f5d43")
                berries(ctx, x - F.s * 0.05, F.y, F.s * 0.08)
            }
        }
        for (i, (x, y)) in freeSpots(L, 12, 191, 8).enumerated() { star(ctx, x, y, 5 * k, i % 2 != 0 ? "#c9a14a" : "rgba(200,32,47,.6)") }
    }

}
