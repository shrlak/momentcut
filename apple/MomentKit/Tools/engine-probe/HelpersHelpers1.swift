@testable import MomentEngine

/// The calls of apple/tools/engine-parity/helpers-helpers1.mjs in Swift.
func registerHelpers1Helpers() {
    func add(_ name: String, _ draw: @escaping (Canvas2D) -> Void) {
        helpers[name] = { ctx in
            ctx.fillStyle = "#35506e"
            ctx.fillRect(0, 0, 600, 600)
            draw(ctx)
        }
    }
    add("snowflake") { ctx in
        snowflake(ctx, 120, 120, 90, "#ffffff")
        snowflake(ctx, 350, 150, 37.5, "#9fd0ff", 9)
        snowflake(ctx, 480, 400, 5.3, "rgba(110,160,220,.35)")
        snowflake(ctx, 200, 420, 60, "#ffd166", 0)
    }
    add("star") { ctx in
        star(ctx, 120, 120, 90, "#ff0000")
        star(ctx, 350, 150, 61.7, "#ffe08a", 4, 0.3)
        star(ctx, 300, 420, 120, "rgba(255,255,255,.5)", 7, 0.71)
        star(ctx, 500, 480, 3.2, "#fff", 5)
    }
    add("tree") { ctx in
        tree(ctx, 130, 300, 240, "#2f8a55", "#6b3f22", true, mulberry32(5))
        tree(ctx, 350, 260, 33, "#9be3b2", "#9be3b2", false)
        tree(ctx, 450, 560, 310.5, "#3f9a5a", "#442211", true, mulberry32(77))
    }
    add("holly") { ctx in
        holly(ctx, 150, 150, 90)
        holly(ctx, 400, 400, 61.3, 0.8)
        holly(ctx, 480, 120, 14, -2.2)
    }
    add("candyCane") { ctx in
        candyCane(ctx, 150, 150, 220)
        candyCane(ctx, 400, 400, 133, 0.4)
        candyCane(ctx, 500, 120, 31, -0.35)
    }
    add("gingerman") { ctx in
        gingerman(ctx, 160, 200, 190)
        gingerman(ctx, 430, 400, 77.7)
        gingerman(ctx, 480, 120, 21)
    }
    add("bow") { ctx in
        bow(ctx, 170, 160, 130)
        bow(ctx, 430, 390, 88.8, "#f2c14e")
        bow(ctx, 480, 120, 13, "#1f4e8c")
    }
    add("lights") { ctx in
        lights(ctx, -10, 610, 40, 30, 11, 14)
        lights(ctx, 50, 533.3, 200, 55.5, 6, 22)
        lights(ctx, 100, 300, 480, 8, 14, 3.1)
    }
    add("garland") { ctx in
        garland(ctx, 0, 600, 60, 40, 1.6, mulberry32(3))
        garland(ctx, 60, 480.5, 330, 71, 2.7, mulberry32(41))
    }
    add("knitBand") { ctx in
        knitBand(ctx, 600, 40, 1.4)
        knitBand(ctx, 433, 250, 2.35, "#d62839")
    }
    add("ornament") { ctx in
        ornament(ctx, 160, 220, 90, "#d62839")
        ornament(ctx, 430, 400, 47.3, "#2f6fd0")
        ornament(ctx, 480, 120, 8, "#f2c14e")
    }
    add("bellIcon") { ctx in
        bellIcon(ctx, 170, 200, 130)
        bellIcon(ctx, 430, 430, 63.7)
        bellIcon(ctx, 480, 100, 12)
    }
    add("gift") { ctx in
        gift(ctx, 170, 280, 180, 150, "#d62839", "#ffd166")
        gift(ctx, 430, 500, 99.5, 170, "#2f7a45", "#ffffff")
    }
    add("snowman") { ctx in
        snowman(ctx, 180, 400, 280)
        snowman(ctx, 440, 300, 91.3)
        snowman(ctx, 480, 560, 25)
    }
    add("moon") { ctx in
        moon(ctx, 200, 200, 110)
        moon(ctx, 460, 430, 43.3)
    }
    add("burst") { ctx in
        burst(ctx, 180, 180, 160, "#ffd166", mulberry32(9))
        burst(ctx, 430, 420, 97.7, "#7ad3ff", mulberry32(12), 13)
        burst(ctx, 480, 100, 18, "#ff6b8b", mulberry32(2), 40)
    }
    add("confettiIn") { ctx in
        confettiIn(ctx, 10, 10, 280, 260, 60, mulberry32(23))
        confettiIn(ctx, 300, 40.5, 280, 200, 45, mulberry32(7), 2.4)
        confettiIn(ctx, 50, 320, 500, 250, 80, mulberry32(31), 3.3, ["#e8b03a", "#1f4e8c", "#c9cfd8"])
    }
    add("sparkle") { ctx in
        sparkle(ctx, 160, 160, 100)
        sparkle(ctx, 430, 400, 41.3, "#ffffff")
    }
    add("flute") { ctx in
        flute(ctx, 170, 340, 260, -0.2)
        flute(ctx, 430, 500, 183.3, 0.35)
        flute(ctx, 480, 120, 40, 0)
    }
    add("balloon") { ctx in
        balloon(ctx, 170, 150, 110, "#ff6b8b")
        balloon(ctx, 430, 300, 57.7, "#7ad3ff")
        balloon(ctx, 540, 100, 14, "#ffffff")
    }
    add("pennants") { ctx in
        pennants(ctx, -6, 606, 40, 60, 14, 46, NY_COLS)
        pennants(ctx, 40, 511.5, 300, 33.3, 9, 71, OBANG)
        pennants(ctx, 40, 300, 500, 20, 3, 9, SAEKDONG)
    }
    add("streamers") { ctx in
        streamers(ctx, 600, 200, 1.5)
        streamers(ctx, 433, 520, 3.1)
    }
    add("clockIcon") { ctx in
        clockIcon(ctx, 170, 170, 120)
        clockIcon(ctx, 430, 400, 63.3)
        clockIcon(ctx, 500, 120, 9)
    }
    add("saekdongBand") { ctx in
        saekdongBand(ctx, 20, 30, 250, 180)
        saekdongBand(ctx, 300, 260, 277.7, 141)
    }
    add("pouch") { ctx in
        pouch(ctx, 180, 220, 260, "#c8202f")
        pouch(ctx, 440, 420, 131.7, "#2f6fd0", "#ffffff")
        pouch(ctx, 500, 100, 40, "#3aa655")
    }
    add("knot") { ctx in
        knot(ctx, 170, 220, 260)
        knot(ctx, 430, 300, 141.3, "#2f6fd0")
        knot(ctx, 520, 120, 24)
    }
    add("plumFlower") { ctx in
        plumFlower(ctx, 170, 170, 120)
        plumFlower(ctx, 430, 400, 53.3, "#ffffff")
        plumFlower(ctx, 500, 120, 7, "#ff6b8b")
    }
    add("plumBranch") { ctx in
        plumBranch(ctx, 20, 280, 420, 90, 2.2, mulberry32(17))
        plumBranch(ctx, 580, 560, 200.5, 380, 3.3, mulberry32(4), "#ff8fb0")
    }
    add("cloudMotif") { ctx in
        cloudMotif(ctx, 190, 190, 250, "#ffffff")
        cloudMotif(ctx, 430, 430, 111.3, "#f2c14e")
    }
    add("kite") { ctx in
        kite(ctx, 170, 180, 180)
        kite(ctx, 430, 330, 121.3, "#2f6fd0", 0.5)
        kite(ctx, 540, 80, 24, "#3aa655", -0.3)
    }
    add("lantern") { ctx in
        lantern(ctx, 180, 280, 260)
        lantern(ctx, 440, 350, 121.7)
        lantern(ctx, 520, 80, 26)
    }
    add("yut") { ctx in
        yut(ctx, 180, 190, 300)
        yut(ctx, 440, 420, 141.7)
        yut(ctx, 520, 80, 28)
    }
    add("tteokguk") { ctx in
        tteokguk(ctx, 220, 200, 330)
        tteokguk(ctx, 430, 470, 151.7)
        tteokguk(ctx, 520, 80, 34)
    }
    add("sheep") { ctx in
        sheep(ctx, 220, 190, 320)
        sheep(ctx, 430, 450, 161.7)
        sheep(ctx, 530, 80, 34)
    }
    add("coin") { ctx in
        coin(ctx, 180, 180, 150)
        coin(ctx, 430, 420, 71.3)
        coin(ctx, 530, 80, 16)
    }
    add("jegi") { ctx in
        jegi(ctx, 180, 250, 300)
        jegi(ctx, 440, 430, 133.3)
        jegi(ctx, 530, 90, 28)
    }
    add("paengi") { ctx in
        paengi(ctx, 180, 160, 300)
        paengi(ctx, 440, 400, 133.3)
        paengi(ctx, 530, 90, 28)
    }
    add("fan") { ctx in
        fan(ctx, 200, 180, 320)
        fan(ctx, 430, 430, 161.3, "#2f6fd0", 0.6)
        fan(ctx, 530, 90, 28, "#3aa655", -0.4)
    }
    add("tal") { ctx in
        tal(ctx, 170, 190, 310)
        tal(ctx, 430, 420, 141.3)
        tal(ctx, 530, 90, 28)
    }
    add("magpie") { ctx in
        magpie(ctx, 220, 150, 330)
        magpie(ctx, 370, 430, 211.3, true)
        magpie(ctx, 530, 90, 28, false)
    }
    add("yakgwa") { ctx in
        yakgwa(ctx, 180, 180, 150)
        yakgwa(ctx, 430, 420, 71.3)
        yakgwa(ctx, 530, 80, 14)
    }
    add("hanbok") { ctx in
        hanbok(ctx, 190, 170, 320)
        hanbok(ctx, 430, 430, 181.3, "#fff1a8", "#2f6fd0")
        hanbok(ctx, 530, 90, 28, "#ffffff")
    }
    add("envelope") { ctx in
        envelope(ctx, 200, 150, 330)
        envelope(ctx, 420, 420, 171.3)
        envelope(ctx, 530, 60, 30)
    }
    add("norigae") { ctx in
        norigae(ctx, 170, 200, 300)
        norigae(ctx, 430, 350, 171.3, "#2f6fd0")
        norigae(ctx, 540, 90, 36)
    }
    add("jogakbo") { ctx in
        jogakbo(ctx, 10, 10, 280, 250, mulberry32(11))
        jogakbo(ctx, 300, 20, 290, 130.5, mulberry32(29), 0.45)
        jogakbo(ctx, 40, 300, 411.3, 270, mulberry32(63), 1)
    }
    add("giwa") { ctx in
        giwa(ctx, 0, 600, 20, 90)
        giwa(ctx, 60, 444.4, 220, 61.3, "#7a3a22")
        giwa(ctx, 40, 120, 450, 80)
    }
}
