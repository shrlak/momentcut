import Foundation

// Which song plays for which frame. Every preset has its own song. A frame without a preset goes by its mood, then by its background,
// then by its colours. The song repeats and alternates with at most one other song of the same mood and edition.

public let MOODS = ["calm", "cozy", "bright", "party", "elegant"]
/// Where to look next when an edition has no song of a mood.
let MOOD_NEAR: [String: [String]] = [
    "calm": ["cozy", "elegant", "bright", "party"],
    "cozy": ["calm", "bright", "elegant", "party"],
    "bright": ["party", "cozy", "elegant", "calm"],
    "party": ["bright", "cozy", "elegant", "calm"],
    "elegant": ["calm", "cozy", "bright", "party"],
]
/// preset → song. The plain presets count only in the basic edition; in a season `songForCfg` ignores a song of another edition.
public let PRESET_SONG: [String: String] = [
    "snownight": "silent", "tree": "tannenbaum", "candy": "jingle", "cozy": "cocoa", "ginger": "wish", "knit": "cocoa",
    "tartan": "deck", "gold": "joy", "aurora": "noel", "snowday": "jingle", "pastel": "wish", "pine": "tannenbaum",
    "hanji": "bokjumeoni", "saekdong": "yutnori", "hanbok": "arirang2", "dancheong": "arirang3", "moonnight": "arirang1",
    "plum": "arirang1", "geumbak": "arirang2", "kite": "yutnori", "jogakbo": "bokjumeoni", "munsal": "arirang1",
    "folkgames": "yutnori", "minhwa": "arirang3", "sheep": "bokjumeoni", "v_blush": "v_box", "v_wine": "v_rose",
    "v_choco": "v_swing", "v_letter": "v_waltz", "v_gingham": "v_swing", "v_night": "v_box", "v_petals": "v_rose",
    "v_lace": "v_waltz", "v_candy": "v_swing", "v_cherry": "v_rose", "v_teddy": "v_box", "v_cupid": "v_waltz", "g_navy": "g_march",
    "g_chalk": "g_song", "g_paper": "g_march", "g_confetti": "g_pop", "g_notebook": "g_pop", "g_maroon": "g_march",
    "g_sky": "g_dream", "g_kraft": "g_song", "g_plaid": "g_song", "g_bloom": "g_dream", "g_owl": "g_pop", "g_trophy": "g_march",
    "b_pink": "b_party", "b_confetti": "b_hbd_band", "b_night": "b_party", "b_stripe": "b_hbd_box", "b_dots": "b_twinkle",
    "b_frosting": "b_hbd_box", "b_sprinkle": "b_hbd_band", "b_mint": "b_twinkle", "b_galaxy": "b_twinkle", "b_rainbow": "b_party",
    "b_star": "b_hbd_band", "b_balloon": "b_party", "mc_ivory": "m_twinkle", "mc_ink": "m_stroll", "mc_claret": "m_stroll",
    "mc_sage": "m_twinkle", "mc_sky": "m_daylight", "mc_white": "m_daylight", "mc_black": "m_stroll", "mc_blush": "m_twinkle",
    "mc_butter": "m_daylight",
]
/// Type of an event (event kit) → mood.
public let EVENT_MOOD = ["wedding": "elegant", "church": "calm", "company": "bright", "birthday": "party", "club": "bright", "other": "cozy"]
/// Seconds of a change of song.
public let CROSSFADE = 1.0

public func songById(_ id: String?) -> Song? { SONGS.first { $0.id == id } }

public func songForMood(_ mood: String, _ ed: String) -> Song {
    let e = edOk(ed)
    let list = SONGS.filter { $0.ed == e }
    for m in [mood] + (MOOD_NEAR[mood] ?? MOODS) {
        if let s = list.first(where: { $0.mood == m }) { return s }
    }
    return list.first ?? SONGS[0]
}

/// The song for a frame. `ed` is the edition of the app, used when the frame has none; `picture` is the photo background.
public func songForCfg(_ cfg: FrameConfig, _ ed: String = "", _ picture: (any CanvasImage)? = nil) -> Song {
    let e = edOk(cfg.edition.isEmpty ? ed : cfg.edition)
    func own(_ preset: String) -> Song? {
        guard let s = songById(PRESET_SONG[preset]), s.ed == e else { return nil }
        return s
    }
    if !cfg.preset.isEmpty, let s = own(cfg.preset) { return s }
    var ofBackground: Song?
    if let p = PRESETS.first(where: { $0.bg == cfg.bg && $0.edition == e }) { ofBackground = own(p.id) }
    if MOODS.contains(cfg.mood) {
        if let s = ofBackground, s.mood == cfg.mood { return s }
        return songForMood(cfg.mood, e)
    }
    if let s = ofBackground { return s }
    if !cfg.bg.isEmpty { return songForMood(moodFromColors(cfg, picture), e) }
    return own(ED[e]!.first) ?? songForMood("calm", e)
}

/// The song and its partner: the first other one with the same edition and mood.
public func songListFor(_ S: Song) -> [Song] {
    if let partner = SONGS.first(where: { $0.id != S.id && $0.ed == S.ed && $0.mood == S.mood }) { return [S, partner] }
    return [S]
}

/// Decides when the song changes. Nothing sounds before `start()`; after that the music only ever changes song.
public final class MusicPicker {
    /// Edition of the app and the frame that is chosen now. Call `follow()` after a change (the website waits 300 ms first).
    public var edition = "basic"
    public var cfg = FrameConfig()
    /// The photo behind the frame, for `bg == "image"`.
    public var picture: (any CanvasImage)?
    public private(set) var started = false
    public private(set) var current: Song?
    /// The songs that repeat in turn.
    public private(set) var list: [Song] = []
    /// Set while a song picked by hand stays until the frame changes.
    private var hold: String?
    private let play: (_ songs: [Song], _ fade: Double) -> Void

    /// `play` starts the songs, normally `{ synth.play($0, fade: $1) }`.
    public init(play: @escaping (_ songs: [Song], _ fade: Double) -> Void) { self.play = play }

    /// Starts the music with the first touch.
    public func start() {
        hold = nil
        let s = songForCfg(cfg, edition, picture)
        if started, current == s { return }
        change(s, started ? CROSSFADE : 0.25)
    }

    /// After `MusicSynth.stop`: the next `start()` begins again.
    public func stopped() { started = false; current = nil; list = []; hold = nil }

    /// Changes to the song of the chosen frame, unless a song picked by hand still holds.
    @discardableResult
    public func follow() -> Bool {
        guard started, hold != signature else { return false }
        hold = nil
        let s = songForCfg(cfg, edition, picture)
        if s == current { return false }
        return change(s, CROSSFADE)
    }

    /// Plays the song of a frame that is being edited and stays with it.
    @discardableResult
    public func follow(_ other: FrameConfig) -> Bool { pick(songForCfg(other, edition, picture)) }
    @discardableResult
    public func setMood(_ mood: String) -> Bool { MOODS.contains(mood) && pick(songForMood(mood, edition)) }
    /// Plays a song by id and stays with it until the frame changes.
    @discardableResult
    public func play(_ id: String) -> Bool { songById(id).map(pick) ?? false }

    private func pick(_ s: Song) -> Bool {
        guard started else { return false }
        hold = signature
        return s == current || change(s, CROSSFADE)
    }
    @discardableResult
    private func change(_ s: Song, _ fade: Double) -> Bool {
        started = true
        current = s
        list = songListFor(s)
        play(list, fade)
        return true
    }
    private var signature: String {
        [cfg.edition, cfg.preset, cfg.bg, cfg.mood, cfg.bgColor, cfg.bgFx?.c1 ?? ""].joined(separator: "|")
    }
}
