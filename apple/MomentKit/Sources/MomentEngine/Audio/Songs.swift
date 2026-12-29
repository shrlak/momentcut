import Foundation

// The songs of the music player: melody and chords as note names, played by the small synth orchestra in Synth.swift.

/// One song. A melody or chord line is a list of "name:beats"; "R" is a rest.
public struct Song: Identifiable, Equatable, Sendable {
    public let id: String
    /// Edition the song belongs to (xmas, ny, val, grad, bday, basic).
    public let ed: String
    /// One of `MOODS`.
    public let mood: String
    /// Korean name; show it through the app's translation.
    public let name: String
    public let bpm: Double
    /// Octaves up for the melody.
    var oct = 0
    /// Melody instrument: lead, pluck, piano, brass or box (music box).
    var inst = "lead"
    /// Drum kit pattern: march, swing or pop.
    var drums: String?
    var meter = 4
    /// Beats before the first full bar.
    var pick = 0
    /// Loudness of strings and bass.
    var pad = 1.0
    var glock = false
    var timp = false
    var sleigh = false
    /// A quiet plucked string doubles the melody.
    var pluck2 = false
    var janggu = false
    var samul = false
    let mel: String
    let ch: String
}

public let SONGS: [Song] = [
    // Christmas. Traditional melodies, all public domain; "코코아 오르골" was written for this app.
    // "O Tannenbaum": German folk melody (lyrics Ernst Anschütz 1824). "Joy to the World": arranged by Lowell Mason, 1839.
    // "The First Noel": traditional English, printed by Davies Gilbert 1823.
    Song(id: "silent", ed: "xmas", mood: "calm", name: "고요한 밤", bpm: 70,
        mel: """
            G4:1.5 A4:.5 G4:1 E4:3 G4:1.5 A4:.5 G4:1 E4:3 D5:2 D5:1 B4:3 C5:2 C5:1 G4:3 A4:2 A4:1 C5:1.5 B4:.5 A4:1 G4:1.5 A4:.5 \
            G4:1 E4:3 A4:2 A4:1 C5:1.5 B4:.5 A4:1 G4:1.5 A4:.5 G4:1 E4:3 D5:2 D5:1 F5:1.5 D5:.5 B4:1 C5:3 E5:3 C5:1.5 G4:.5 E4:1 \
            G4:1.5 F4:.5 D4:1 C4:3 R:3
            """,
        ch: """
            C:12 G:6 C:6 F:6 C:6 F:6 C:6 G:3 G7:3 C:9 G7:3 C:3 R:3
            """),
    Song(id: "wish", ed: "xmas", mood: "bright", name: "We Wish You a Merry Christmas", bpm: 116, glock: true, timp: true,
        mel: """
            G4:1 C5:1 C5:.5 D5:.5 C5:.5 B4:.5 A4:1 A4:1 A4:1 D5:1 D5:.5 E5:.5 D5:.5 C5:.5 B4:1 G4:1 G4:1 E5:1 E5:.5 F5:.5 E5:.5 \
            D5:.5 C5:1 A4:1 G4:.5 G4:.5 A4:1 D5:1 B4:1 C5:2 G4:1 C5:1 C5:.5 D5:.5 C5:.5 B4:.5 A4:1 A4:1 A4:1 D5:1 D5:.5 E5:.5 \
            D5:.5 C5:.5 B4:1 G4:1 G4:1 E5:1 E5:.5 F5:.5 E5:.5 D5:.5 C5:1 A4:1 G4:.5 G4:.5 A4:1 D5:1 B4:1 C5:3
            """,
        ch: """
            R:1 C:3 F:3 D7:3 G:3 E7:3 Am:3 F:1 G7:2 C:3 C:3 F:3 D7:3 G:3 E7:3 Am:3 F:1 G7:2 C:3
            """),
    Song(id: "deck", ed: "xmas", mood: "party", name: "Deck the Halls", bpm: 118, oct: 1, glock: true, timp: true,
        mel: """
            G4:1.5 F4:.5 E4:1 D4:1 C4:1 D4:1 E4:1 C4:1 D4:.5 E4:.5 F4:.5 D4:.5 E4:1.5 D4:.5 C4:1 B3:1 C4:2 G4:1.5 F4:.5 E4:1 \
            D4:1 C4:1 D4:1 E4:1 C4:1 D4:.5 E4:.5 F4:.5 D4:.5 E4:1.5 D4:.5 C4:1 B3:1 C4:2 D4:1.5 E4:.5 F4:1 D4:1 E4:1.5 F4:.5 \
            G4:1 D4:1 E4:.5 F#4:.5 G4:1 A4:.5 B4:.5 C5:1 B4:1 A4:1 G4:2 G4:1.5 F4:.5 E4:1 D4:1 C4:1 D4:1 E4:1 C4:1 A4:.5 A4:.5 \
            A4:.5 A4:.5 G4:1.5 F4:.5 E4:1 D4:1 C4:2 R:2
            """,
        ch: """
            C:4 C:4 G7:2 C:2 C:1 G:1 C:2 C:4 C:4 G7:2 C:2 C:1 G:1 C:2 G:4 C:2 G:2 D7:2 G:2 D7:2 G:2 C:4 C:4 F:2 C:2 C:1 G7:1 C:2 \
            R:2
            """),
    Song(id: "jingle", ed: "xmas", mood: "party", name: "징글벨", bpm: 138, oct: 1, glock: true, timp: true, sleigh: true,
        mel: """
            E4:1 E4:1 E4:2 E4:1 E4:1 E4:2 E4:1 G4:1 C4:1.5 D4:.5 E4:4 F4:1 F4:1 F4:1.5 F4:.5 F4:1 E4:1 E4:1 E4:.5 E4:.5 E4:1 \
            D4:1 D4:1 E4:1 D4:2 G4:2 E4:1 E4:1 E4:2 E4:1 E4:1 E4:2 E4:1 G4:1 C4:1.5 D4:.5 E4:4 F4:1 F4:1 F4:1.5 F4:.5 F4:1 E4:1 \
            E4:1 E4:.5 E4:.5 G4:1 G4:1 F4:1 D4:1 C4:4
            """,
        ch: """
            C:16 F:4 C:4 D7:4 G:4 C:16 F:4 C:4 G7:4 C:4
            """),
    Song(id: "tannenbaum", ed: "xmas", mood: "cozy", name: "오 탄넨바움", bpm: 84, inst: "piano", meter: 3, pad: 0.8, glock: true,
        mel: """
            D4:1 G4:.75 G4:.25 G4:1.5 A4:.5 B4:.75 B4:.25 B4:1.5 B4:.5 A4:.5 B4:.5 C5:1 F#4:1 A4:1 G4:1 D4:1 G4:.75 G4:.25 \
            G4:1.5 A4:.5 B4:.75 B4:.25 B4:1.5 B4:.5 A4:.5 B4:.5 C5:1 F#4:1 A4:1 G4:1 D5:.5 D5:.5 B4:.5 E5:1.5 D5:.5 D5:.5 C5:.5 \
            C5:1.5 C5:.5 C5:.5 A4:.5 D5:1.5 C5:.5 C5:.5 B4:1 B4:1 D4:1 G4:.75 G4:.25 G4:1.5 A4:.5 B4:.75 B4:.25 B4:1.5 B4:.5 \
            A4:.5 B4:.5 C5:1 F#4:1 A4:1 G4:2
            """,
        ch: """
            R:1 G:3 G:3 D7:3 G:3 G:3 G:3 D7:3 G:3 Em:3 Am:3 D7:3 G:3 G:3 G:3 D7:3 G:3
            """),
    Song(id: "joy", ed: "xmas", mood: "elegant", name: "기쁘다 구주 오셨네", bpm: 100, inst: "brass", glock: true, timp: true,
        mel: """
            D5:1 C#5:.75 B4:.25 A4:1.5 G4:.5 F#4:1 E4:1 D4:1.5 A4:.5 B4:1.5 B4:.5 C#5:1.5 C#5:.5 D5:3 R:.5 D5:.5 D5:.5 C#5:.5 \
            B4:.5 A4:.5 A4:.75 G4:.25 F#4:.5 D5:.5 D5:.5 C#5:.5 B4:.5 A4:.5 A4:.75 G4:.25 F#4:.5 F#4:.5 F#4:.5 F#4:.5 F#4:.5 \
            F#4:.25 G4:.25 A4:1.5 G4:.25 F#4:.25 E4:.5 E4:.5 E4:.5 E4:.25 F#4:.25 G4:1.5 F#4:.25 E4:.25 D4:.5 D5:1 B4:.5 A4:.75 \
            G4:.25 F#4:.5 G4:.5 F#4:1 E4:1 D4:2
            """,
        ch: """
            D:2 D:2 A7:2 D:2 G:2 A:2 D:4 D:2 A7:1 D:1 D:2 A7:1 D:1 D:2 D:2 A7:2 A7:2 D:1 G:1 D:1 G:1 A7:2 D:2
            """),
    Song(id: "noel", ed: "xmas", mood: "calm", name: "The First Noel", bpm: 96, inst: "piano", meter: 3, pad: 0.8,
        mel: """
            F#4:.5 E4:.5 D4:1.5 E4:.5 F#4:.5 G4:.5 A4:2 B4:.5 C#5:.5 D5:1 C#5:1 B4:1 A4:2 B4:.5 C#5:.5 D5:1 C#5:1 B4:1 A4:1 B4:1 \
            C#5:1 D5:1 A4:1 G4:1 F#4:2 F#4:.5 E4:.5 D4:1.5 E4:.5 F#4:.5 G4:.5 A4:2 B4:.5 C#5:.5 D5:1 C#5:1 B4:1 A4:2 B4:.5 \
            C#5:.5 D5:1 C#5:1 B4:1 A4:1 B4:1 C#5:1 D5:1 A4:1 G4:1 F#4:2 F#4:.5 E4:.5 D4:1.5 E4:.5 F#4:.5 G4:.5 A4:2 D5:.5 C#5:.5 \
            B4:2 B4:1 A4:3 D5:1 C#5:1 B4:1 A4:1 B4:1 C#5:1 D5:1 A4:1 G4:1 F#4:2
            """,
        ch: """
            R:1 D:3 D:3 G:3 D:3 G:3 A:3 G:3 D:2 A:1 D:3 D:3 G:3 D:3 G:3 A:3 G:3 D:2 A:1 D:3 D:3 G:3 D:3 G:3 A:3 G:3 D:2
            """),
    Song(id: "cocoa", ed: "xmas", mood: "cozy", name: "코코아 오르골 (창작)", bpm: 88, inst: "box", meter: 3, pad: 0.6,
        mel: """
            E5:1 G5:1 E5:1 D5:2 C5:1 A4:1 C5:1 F5:1 E5:3 D5:1 F5:1 A5:1 G5:2 E5:1 F5:1 E5:1 D5:1 G4:3 E5:1 G5:1 C6:1 B5:2 A5:1 \
            G5:1 E5:1 C5:1 A4:3 F5:1 A5:1 F5:1 E5:1 G5:1 E5:1 D5:1 E5:.5 D5:.5 B4:1 C5:3
            """,
        ch: """
            C:3 G:3 F:3 C:3 Dm:3 C:3 G7:3 G:3 C:3 Em:3 C:3 Am:3 F:3 C:3 G7:3 C:3
            """),
    // 설날. Arirang is a Korean traditional folk song (public domain), here in three arrangements.
    // The two 창작 songs are original melodies written for this app in the Korean pentatonic style.
    Song(id: "arirang1", ed: "ny", mood: "calm", name: "아리랑 (가야금)", bpm: 70, inst: "pluck",
        mel: """
            D4:1.5 E4:.5 D4:.5 E4:.5 G4:1.5 A4:.5 G4:.5 A4:.5 B4:1 A4:.3333 B4:.3333 A4:.3334 G4:.5 E4:.5 D4:1.5 E4:.5 D4:.5 \
            E4:.5 G4:1.5 A4:.5 G4:.5 A4:.5 B4:.5 A4:.5 G4:.5 E4:.5 D4:.5 E4:.5 G4:1.5 A4:.5 G4:1 G4:3 D5:2 D5:1 D5:1 B4:1 A4:1 \
            B4:1 A4:.3333 B4:.3333 A4:.3334 G4:.5 E4:.5 D4:1.5 E4:.5 D4:.5 E4:.5 G4:1.5 A4:.5 G4:.5 A4:.5 B4:.5 A4:.5 G4:.5 \
            E4:.5 D4:.5 E4:.5 G4:1.5 A4:.5 G4:1 G4:3
            """,
        ch: """
            G:3 G:3 G:3 D:3 G:3 Em:3 C:3 G:3 Bm:3 D:3 G:3 D:3 G:3 Em:3 C:3 G:3
            """),
    Song(id: "arirang2", ed: "ny", mood: "elegant", name: "아리랑 (장구 장단)", bpm: 112, inst: "lead", pluck2: true, janggu: true,
        mel: """
            D4:1.5 E4:.5 D4:.5 E4:.5 G4:1.5 A4:.5 G4:.5 A4:.5 B4:1 A4:.3333 B4:.3333 A4:.3334 G4:.5 E4:.5 D4:1.5 E4:.5 D4:.5 \
            E4:.5 G4:1.5 A4:.5 G4:.5 A4:.5 B4:.5 A4:.5 G4:.5 E4:.5 D4:.5 E4:.5 G4:1.5 A4:.5 G4:1 G4:3 D5:2 D5:1 D5:1 B4:1 A4:1 \
            B4:1 A4:.3333 B4:.3333 A4:.3334 G4:.5 E4:.5 D4:1.5 E4:.5 D4:.5 E4:.5 G4:1.5 A4:.5 G4:.5 A4:.5 B4:.5 A4:.5 G4:.5 \
            E4:.5 D4:.5 E4:.5 G4:1.5 A4:.5 G4:1 G4:3 R:3
            """,
        ch: """
            G:3 G:3 G:3 D:3 G:3 Em:3 C:3 G:3 Bm:3 D:3 G:3 D:3 G:3 Em:3 C:3 G:3 R:3
            """),
    Song(id: "arirang3", ed: "ny", mood: "party", name: "아리랑 (사물놀이)", bpm: 128, inst: "lead", pluck2: true, janggu: true, samul: true,
        mel: """
            D4:1.5 E4:.5 D4:.5 E4:.5 G4:1.5 A4:.5 G4:.5 A4:.5 B4:1 A4:.3333 B4:.3333 A4:.3334 G4:.5 E4:.5 D4:1.5 E4:.5 D4:.5 \
            E4:.5 G4:1.5 A4:.5 G4:.5 A4:.5 B4:.5 A4:.5 G4:.5 E4:.5 D4:.5 E4:.5 G4:1.5 A4:.5 G4:1 G4:3 D5:2 D5:1 D5:1 B4:1 A4:1 \
            B4:1 A4:.3333 B4:.3333 A4:.3334 G4:.5 E4:.5 D4:1.5 E4:.5 D4:.5 E4:.5 G4:1.5 A4:.5 G4:.5 A4:.5 B4:.5 A4:.5 G4:.5 \
            E4:.5 D4:.5 E4:.5 G4:1.5 A4:.5 G4:1 G4:3 R:3
            """,
        ch: """
            G:3 G:3 G:3 D:3 G:3 Em:3 C:3 G:3 Bm:3 D:3 G:3 D:3 G:3 Em:3 C:3 G:3 R:3
            """),
    Song(id: "bokjumeoni", ed: "ny", mood: "cozy", name: "복주머니 세마치 (창작)", bpm: 96, inst: "pluck", janggu: true,
        mel: """
            G4:1 A4:.5 B4:.5 D5:1 E5:1.5 D5:.5 B4:1 D5:1 B4:.5 A4:.5 G4:1 A4:3 B4:1 D5:.5 E5:.5 G5:1 E5:1.5 D5:.5 E5:1 D5:1 B4:1 \
            A4:.5 B4:.5 G4:3 E5:1 E5:.5 G5:.5 E5:1 D5:1.5 E5:.5 D5:1 B4:1 A4:.5 B4:.5 D5:1 E5:3 G5:1 E5:.5 D5:.5 B4:1 A4:1.5 \
            B4:.5 D5:1 B4:1 A4:.5 G4:.5 E4:1 G4:3
            """,
        ch: """
            G:3 G:3 G:3 D:3 Em:3 C:3 D:3 G:3 C:3 G:3 Em:3 C:3 G:3 D:3 Em:3 G:3
            """),
    Song(id: "yutnori", ed: "ny", mood: "party", name: "윷놀이 자진가락 (창작)", bpm: 150, inst: "lead", pluck2: true, samul: true,
        mel: """
            D5:.5 E5:.5 D5:.5 B4:.5 A4:1 G4:.5 A4:.5 B4:1 D5:1 E5:.5 G5:.5 E5:.5 D5:.5 B4:1 D5:3 D5:.5 E5:.5 D5:.5 B4:.5 A4:1 \
            G4:.5 A4:.5 B4:.5 A4:.5 G4:1 E4:.5 G4:.5 A4:1 B4:1 G4:3 B4:.5 D5:.5 E5:1 E5:1 G5:.5 E5:.5 D5:1 B4:1 A4:.5 B4:.5 \
            D5:.5 B4:.5 A4:1 E4:3 G4:.5 A4:.5 B4:1 D5:1 E5:.5 D5:.5 B4:.5 A4:.5 G4:1 A4:.5 B4:.5 A4:.5 E4:.5 D4:1 G4:3 D5:.5 \
            E5:.5 D5:.5 B4:.5 A4:1 G4:.5 A4:.5 B4:1 D5:1 E5:.5 G5:.5 E5:.5 D5:.5 B4:1 D5:3 D5:.5 E5:.5 D5:.5 B4:.5 A4:1 G4:.5 \
            A4:.5 B4:.5 A4:.5 G4:1 E4:.5 G4:.5 A4:1 B4:1 G4:3 B4:.5 D5:.5 E5:1 E5:1 G5:.5 E5:.5 D5:1 B4:1 A4:.5 B4:.5 D5:.5 \
            B4:.5 A4:1 E4:3 G4:.5 A4:.5 B4:1 D5:1 E5:.5 D5:.5 B4:.5 A4:.5 G4:1 A4:.5 B4:.5 A4:.5 E4:.5 D4:1 G4:3
            """,
        ch: """
            G:3 G:3 C:3 D:3 G:3 G:3 Em:3 G:3 Em:3 C:3 D:3 Em:3 G:3 C:3 D:3 G:3 G:3 G:3 C:3 D:3 G:3 G:3 Em:3 G:3 Em:3 C:3 D:3 \
            Em:3 G:3 C:3 D:3 G:3
            """),
    // 발렌타인. Original melodies written for this app (piano waltz, swing-pop, music box, serenade).
    Song(id: "v_waltz", ed: "val", mood: "elegant", name: "첫 고백 왈츠 (창작)", bpm: 92, inst: "piano", meter: 3, pad: 0.8,
        mel: """
            E5:2 D5:1 C5:2 G4:1 A4:1 C5:1 F5:1 E5:3 D5:2 C5:1 B4:2 G4:1 A4:1 B4:1 D5:1 C5:3 E5:2 F5:1 G5:2 E5:1 F5:1 E5:1 D5:1 \
            C5:2 A4:1 G4:1 A4:1 C5:1 F5:2 E5:1 D5:1.5 E5:.5 D5:1 C5:3
            """,
        ch: """
            C:3 Am:3 F:3 C:3 G:3 Em:3 G:3 C:3 Am:3 C:3 F:3 Am:3 F:3 Dm:3 G7:3 C:3
            """),
    Song(id: "v_swing", ed: "val", mood: "bright", name: "초콜릿 스윙 (창작)", bpm: 132, drums: "swing", glock: true,
        mel: """
            G4:.5 C5:.5 E5:1 E5:.5 D5:.5 C5:1 A4:.5 C5:.5 E5:1 D5:1 C5:1 A4:.5 C5:.5 F5:1 F5:.5 E5:.5 D5:1 D5:1.5 E5:.5 D5:2 \
            G4:.5 C5:.5 E5:1 G5:1 E5:1 A5:.5 G5:.5 E5:1 C5:1 A4:1 F5:.5 E5:.5 D5:.5 C5:.5 A4:1 C5:1 B4:1 D5:1 C5:2 G4:.5 C5:.5 \
            E5:1 E5:.5 D5:.5 C5:1 A4:.5 C5:.5 E5:1 D5:1 C5:1 A4:.5 C5:.5 F5:1 F5:.5 E5:.5 D5:1 D5:1.5 E5:.5 D5:2 G4:.5 C5:.5 \
            E5:1 G5:1 E5:1 A5:.5 G5:.5 E5:1 C5:1 A4:1 F5:.5 E5:.5 D5:.5 C5:.5 A4:1 C5:1 B4:1 D5:1 C5:2
            """,
        ch: """
            C:4 Am:4 F:4 G:4 C:4 Am:4 F:4 G7:2 C:2 C:4 Am:4 F:4 G:4 C:4 Am:4 F:4 G7:2 C:2
            """),
    Song(id: "v_box", ed: "val", mood: "calm", name: "별빛 오르골 (창작)", bpm: 84, inst: "box", pad: 0.6,
        mel: """
            D5:1 G5:1 B5:1 G5:1 E5:1 G5:1 B5:1.5 A5:.5 G5:1 E5:1 C5:1 E5:1 F#5:2 D5:2 D5:1 G5:1 B5:1 D6:1 C6:1 B5:1 G5:1 E5:1 \
            A5:1 G5:1 E5:.5 F#5:.5 G5:1 A5:1 F#5:1 G5:2
            """,
        ch: """
            G:4 Em:4 C:4 D:4 G:4 Em:4 C:4 D:2 G:2
            """),
    Song(id: "v_rose", ed: "val", mood: "elegant", name: "장미 세레나데 (창작)", bpm: 80, inst: "lead", pad: 0.9,
        mel: """
            A4:1.5 B4:.5 C5:1 E5:1 D5:1.5 C5:.5 B4:2 G4:1.5 A4:.5 B4:1 D5:1 C5:3 R:1 F5:1.5 E5:.5 D5:1 C5:1 B4:1.5 C5:.5 D5:2 \
            E5:1.5 D5:.5 C5:1 B4:1 A4:4 E5:1.5 F5:.5 G5:1 E5:1 A5:1.5 G5:.5 F5:2 D5:1.5 E5:.5 F5:1 A5:1 G5:3 R:1 F5:1.5 E5:.5 \
            D5:1 C5:1 B4:1.5 C5:.5 D5:2 E5:1.5 D5:.5 C5:1 B4:1 A4:4
            """,
        ch: """
            Am:4 E7:4 G:4 C:4 Dm:4 G:4 E7:4 Am:4 C:4 F:4 Dm:4 C:4 Dm:4 G:4 E7:4 Am:4
            """),
    // 졸업. Original melodies written for this app (brass march, school song, pop).
    Song(id: "g_march", ed: "grad", mood: "elegant", name: "새 출발 행진곡 (창작)", bpm: 108, inst: "brass", drums: "march", glock: true, timp: true,
        mel: """
            D4:1 G4:1.5 G4:.5 B4:1 D5:2 B4:1 G4:1 E5:1.5 D5:.5 C5:1 E5:1 D5:3 R:1 C5:1 A4:1.5 B4:.5 C5:1 B4:1 G4:1.5 A4:.5 B4:1 \
            A4:1 F#4:1 A4:1 D5:1 C5:2 A4:2 B4:1 D5:1.5 D5:.5 G5:1 G5:1.5 F#5:.5 E5:1 B4:1 C5:1 E5:1 G5:1.5 E5:.5 D5:3 B4:1 A4:1 \
            C5:1 E5:1.5 D5:.5 D5:1 B4:1 G4:1.5 B4:.5 A4:1 D5:1 F#5:1.5 E5:.5 G5:3 R:1
            """,
        ch: """
            G:8 C:4 G:4 Am:4 G:4 D:4 D7:4 G:4 Em:4 C:4 G:4 Am:4 G:4 D7:4 G:4
            """),
    Song(id: "g_song", ed: "grad", mood: "calm", name: "교정의 봄 (창작)", bpm: 76, inst: "piano",
        mel: """
            E4:1 G4:1 C5:1.5 B4:.5 B4:1 A4:1 G4:2 A4:1 C5:1 E5:1.5 D5:.5 B4:3 G4:1 A4:1 C5:1 F5:1.5 E5:.5 E5:1 D5:1 C5:1 E5:1 \
            D5:1.5 C5:.5 A4:1 B4:1 G4:1 B4:1 C5:2 E4:1 G4:1 C5:1.5 B4:.5 B4:1 A4:1 G4:2 A4:1 C5:1 E5:1.5 D5:.5 B4:3 G4:1 A4:1 \
            C5:1 F5:1.5 E5:.5 E5:1 D5:1 C5:1 E5:1 D5:1.5 C5:.5 A4:1 B4:1 G4:1 B4:1 C5:2
            """,
        ch: """
            C:4 G:4 Am:4 Em:4 F:4 C:4 Dm:4 G7:2 C:2 C:4 G:4 Am:4 Em:4 F:4 C:4 Dm:4 G7:2 C:2
            """),
    Song(id: "g_pop", ed: "grad", mood: "party", name: "꽃다발 팝 (창작)", bpm: 124, drums: "pop", glock: true,
        mel: """
            B4:.5 B4:.5 B4:.5 A4:.5 G4:1 D5:1 D5:.5 C5:.5 B4:.5 A4:.5 A4:2 G4:.5 A4:.5 B4:1 E5:1 D5:1 C5:.5 B4:.5 A4:1 G4:2 \
            B4:.5 D5:.5 G5:1 F#5:.5 E5:.5 D5:1 A4:.5 B4:.5 C5:1 D5:1 F#5:1 E5:1 D5:.5 B4:.5 C5:1 A4:1 B4:1 A4:1 G4:2 B4:.5 B4:.5 \
            B4:.5 A4:.5 G4:1 D5:1 D5:.5 C5:.5 B4:.5 A4:.5 A4:2 G4:.5 A4:.5 B4:1 E5:1 D5:1 C5:.5 B4:.5 A4:1 G4:2 B4:.5 D5:.5 G5:1 \
            F#5:.5 E5:.5 D5:1 A4:.5 B4:.5 C5:1 D5:1 F#5:1 E5:1 D5:.5 B4:.5 C5:1 A4:1 B4:1 A4:1 G4:2
            """,
        ch: """
            G:4 D:4 Em:4 C:4 G:4 D:4 Em:2 C:2 D:2 G:2 G:4 D:4 Em:4 C:4 G:4 D:4 Em:2 C:2 D:2 G:2
            """),
    Song(id: "g_dream", ed: "grad", mood: "bright", name: "꿈을 향해 (창작)", bpm: 116, inst: "piano", drums: "pop", glock: true,
        mel: """
            F#4:.5 A4:.5 D5:1 D5:.5 E5:.5 F#5:1 E5:.5 D5:.5 B4:1 A4:2 G4:.5 A4:.5 B4:1 D5:1 E5:.5 F#5:.5 E5:3 R:1 F#4:.5 A4:.5 \
            D5:1 D5:.5 E5:.5 F#5:1 A5:.5 G5:.5 F#5:1 E5:2 G5:.5 F#5:.5 E5:1 D5:1 C#5:.5 D5:.5 E5:1 D5:3 F#4:.5 A4:.5 D5:1 D5:.5 \
            E5:.5 F#5:1 E5:.5 D5:.5 B4:1 A4:2 G4:.5 A4:.5 B4:1 D5:1 E5:.5 F#5:.5 E5:3 R:1 F#4:.5 A4:.5 D5:1 D5:.5 E5:.5 F#5:1 \
            A5:.5 G5:.5 F#5:1 E5:2 G5:.5 F#5:.5 E5:1 D5:1 C#5:.5 D5:.5 E5:1 D5:3
            """,
        ch: """
            D:4 G:2 D:2 G:4 A:4 D:4 D:2 A:2 G:2 A:2 A7:1 D:3 D:4 G:2 D:2 G:4 A:4 D:4 D:2 A:2 G:2 A:2 A7:1 D:3
            """),
    // 생일. "Happy Birthday to You" uses the melody of "Good Morning to All" (Mildred and Patty Hill, published 1893), public domain;
    // the last copyright claim ended with Marya v. Warner/Chappell (settlement approved June 2016).
    // "Twinkle, Twinkle" is the French "Ah! vous dirai-je, maman" (published 1761), public domain; no lyrics are used.
    Song(id: "b_hbd_box", ed: "bday", mood: "cozy", name: "생일 축하 노래 (오르골)", bpm: 96, oct: 1, inst: "box", meter: 3, pick: 1, pad: 0.6,
        mel: """
            D4:.75 D4:.25 E4:1 D4:1 G4:1 F#4:2 D4:.75 D4:.25 E4:1 D4:1 A4:1 G4:2 D4:.75 D4:.25 D5:1 B4:1 G4:1 F#4:1 E4:1 C5:.75 \
            C5:.25 B4:1 G4:1 A4:1 G4:3
            """,
        ch: """
            R:1 G:3 D7:3 D7:3 G:3 G7:3 C:3 G:2 D7:1 G:3
            """),
    Song(id: "b_hbd_band", ed: "bday", mood: "party", name: "생일 축하 노래 (파티 밴드)", bpm: 144, drums: "pop", meter: 3, pick: 1, glock: true, timp: true,
        mel: """
            D4:.75 D4:.25 E4:1 D4:1 G4:1 F#4:2 D4:.75 D4:.25 E4:1 D4:1 A4:1 G4:2 D4:.75 D4:.25 D5:1 B4:1 G4:1 F#4:1 E4:1 C5:.75 \
            C5:.25 B4:1 G4:1 A4:1 G4:2 D4:.75 D4:.25 E4:1 D4:1 G4:1 F#4:2 D4:.75 D4:.25 E4:1 D4:1 A4:1 G4:2 D4:.75 D4:.25 D5:1 \
            B4:1 G4:1 F#4:1 E4:1 C5:.75 C5:.25 B4:1 G4:1 A4:1 G4:3
            """,
        ch: """
            R:1 G:3 D7:3 D7:3 G:3 G7:3 C:3 G:2 D7:1 G:3 G:3 D7:3 D7:3 G:3 G7:3 C:3 G:2 D7:1 G:3
            """),
    Song(id: "b_party", ed: "bday", mood: "party", name: "케이크 파티 (창작)", bpm: 128, drums: "pop", glock: true,
        mel: """
            C5:.5 E5:.5 G5:1 E5:.5 C5:.5 E5:1 F5:.5 E5:.5 D5:.5 C5:.5 A4:1 C5:1 B4:.5 C5:.5 D5:1 G5:1 F5:.5 D5:.5 E5:2 C5:2 \
            A4:.5 C5:.5 E5:1 A5:1 G5:1 F5:.5 G5:.5 A5:1 F5:1 C5:1 D5:.5 E5:.5 F5:.5 D5:.5 G5:1 B4:1 C5:3 R:1 C5:.5 E5:.5 G5:1 \
            E5:.5 C5:.5 E5:1 F5:.5 E5:.5 D5:.5 C5:.5 A4:1 C5:1 B4:.5 C5:.5 D5:1 G5:1 F5:.5 D5:.5 E5:2 C5:2 A4:.5 C5:.5 E5:1 A5:1 \
            G5:1 F5:.5 G5:.5 A5:1 F5:1 C5:1 D5:.5 E5:.5 F5:.5 D5:.5 G5:1 B4:1 C5:3 R:1
            """,
        ch: """
            C:4 F:4 G:4 C:4 Am:4 F:4 G:4 C:4 C:4 F:4 G:4 C:4 Am:4 F:4 G:4 C:4
            """),
    Song(id: "b_twinkle", ed: "bday", mood: "calm", name: "작은 별 (오르골)", bpm: 100, oct: 1, inst: "box", pad: 0.6,
        mel: """
            C4:1 C4:1 G4:1 G4:1 A4:1 A4:1 G4:2 F4:1 F4:1 E4:1 E4:1 D4:1 D4:1 C4:2 G4:1 G4:1 F4:1 F4:1 E4:1 E4:1 D4:2 G4:1 G4:1 \
            F4:1 F4:1 E4:1 E4:1 D4:2 C4:1 C4:1 G4:1 G4:1 A4:1 A4:1 G4:2 F4:1 F4:1 E4:1 E4:1 D4:1 D4:1 C4:2
            """,
        ch: """
            C:4 F:2 C:2 F:2 C:2 G7:2 C:2 C:2 F:2 C:2 G:2 C:2 F:2 C:2 G:2 C:4 F:2 C:2 F:2 C:2 G7:2 C:2
            """),
    // 일반. Everyday tunes with no season: "Twinkle" (as above) on the music box and two originals written for this app.
    Song(id: "m_twinkle", ed: "basic", mood: "calm", name: "작은 별 (오르골)", bpm: 100, oct: 1, inst: "box", pad: 0.6,
        mel: """
            C4:1 C4:1 G4:1 G4:1 A4:1 A4:1 G4:2 F4:1 F4:1 E4:1 E4:1 D4:1 D4:1 C4:2 G4:1 G4:1 F4:1 F4:1 E4:1 E4:1 D4:2 G4:1 G4:1 \
            F4:1 F4:1 E4:1 E4:1 D4:2 C4:1 C4:1 G4:1 G4:1 A4:1 A4:1 G4:2 F4:1 F4:1 E4:1 E4:1 D4:1 D4:1 C4:2
            """,
        ch: """
            C:4 F:2 C:2 F:2 C:2 G7:2 C:2 C:2 F:2 C:2 G:2 C:2 F:2 C:2 G:2 C:4 F:2 C:2 F:2 C:2 G7:2 C:2
            """),
    Song(id: "m_stroll", ed: "basic", mood: "cozy", name: "오후의 산책 (창작)", bpm: 84, inst: "piano", pad: 0.7,
        mel: """
            E4:1 G4:1 C5:1.5 B4:.5 A4:2 E4:1 G4:1 F4:1 A4:1 C5:1 D5:1 B4:3 R:1 E5:1 D5:.5 C5:.5 G4:1 C5:1 B4:1.5 A4:.5 G4:2 A4:1 \
            C5:1 F5:1 E5:.5 D5:.5 D5:3 R:1 C5:1 E5:1 A5:1.5 G5:.5 G5:1 E5:1 B4:2 A4:1 C5:1 F5:1.5 E5:.5 E5:2 G4:2 F4:1 A4:1 \
            D5:1.5 C5:.5 B4:1 D5:1 G5:2 F5:1 D5:1 B4:1 G4:1 C5:3 R:1
            """,
        ch: """
            C:4 Am:4 F:4 G:4 C:4 Em:4 F:4 G:4 Am:4 Em:4 F:4 C:4 Dm:4 G:4 G7:4 C:4
            """),
    Song(id: "m_daylight", ed: "basic", mood: "bright", name: "맑은 날 (창작)", bpm: 118, inst: "piano", drums: "pop", pad: 0.7, glock: true,
        mel: """
            G4:.5 B4:.5 D5:1 D5:.5 E5:.5 D5:1 A4:1 F#4:.5 A4:.5 D5:2 B4:.5 E5:.5 G5:1 F#5:.5 E5:.5 B4:1 C5:1 E5:1 G5:1 E5:1 \
            D5:.5 B4:.5 G4:1 B4:.5 D5:.5 G5:1 F#5:1 E5:.5 D5:.5 A4:2 E5:1 G5:1 E5:.5 D5:.5 C5:1 D5:3 R:1 G4:.5 B4:.5 D5:1 D5:.5 \
            E5:.5 D5:1 A4:1 F#4:.5 A4:.5 D5:2 B4:.5 E5:.5 G5:1 F#5:.5 E5:.5 B4:1 C5:1 E5:1 G5:1 E5:1 D5:.5 B4:.5 G4:1 B4:.5 \
            D5:.5 G5:1 F#5:1 E5:.5 D5:.5 A4:2 E5:1 G5:1 F#5:.5 E5:.5 D5:1 G5:3 R:1
            """,
        ch: """
            G:4 D:4 Em:4 C:4 G:4 D:4 C:4 D:4 G:4 D:4 Em:4 C:4 G:4 D:4 C:4 G:4
            """),
]

/// Semitones of the note names above C.
let SEMI: [Character: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]

/// Frequency of a note name such as "F#4".
func hz(_ n: String) -> Double {
    let c = Array(n)
    let sharp = c.contains("#") ? 1 : c.dropFirst().contains("b") ? -1 : 0
    let octave = Int(String(c.dropFirst(sharp == 0 ? 1 : 2))) ?? 4
    let midi = 12 * (octave + 1) + (SEMI[c[0]] ?? 0) + sharp
    return 440 * pow(2, Double(midi - 69) / 12)
}

let CHORDS: [String: [String]] = [
    "Dm": ["D", "F", "A"],
    "A": ["A", "C#", "E"],
    "A7": ["A", "C#", "G"],
    "D": ["D", "F#", "A"],
    "Em": ["E", "G", "B"],
    "Bm": ["B", "D", "F#"],
    "C": ["C", "E", "G"],
    "F": ["F", "A", "C"],
    "G": ["G", "B", "D"],
    "G7": ["G", "B", "F"],
    "D7": ["D", "F#", "C"],
    "E7": ["E", "G#", "D"],
    "Am": ["A", "C", "E"],
]

/// "G4:1.5 R:1" → [("G4", 1.5), ("R", 1)]
func parseSeq(_ str: String) -> [(String, Double)] {
    str.split(whereSeparator: \.isWhitespace).map { token in
        let part = token.split(separator: ":")
        return (String(part[0]), Double(part[1]) ?? 0)
    }
}
