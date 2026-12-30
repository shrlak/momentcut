import Foundation
@testable import MomentEngine

/// Not a drawing: the job "music" renders sound and answers the questions of apple/tools/engine-parity/music.mjs.
/// MUSIC_JOBS is the folder with jobs.json; the samples are written next to it (left side, then right side, Float32).
func registerMusicHelpers() {
    helpers["music"] = { _ in
        guard let path = ProcessInfo.processInfo.environment["MUSIC_JOBS"] else { return }
        let folder = URL(fileURLWithPath: path)
        do {
            let jobs = try JSONDecoder().decode(MusicJobs.self, from: Data(contentsOf: folder.appendingPathComponent("jobs.json")))
            var times: [String: Double] = [:]
            for job in jobs.sounds { times[job.name] = try job.render(to: folder) }
            let answers = MusicAnswers(
                times: times, songs: jobs.frames.map { songForCfg($0).id }, moods: jobs.frames.map { moodFromColors($0) },
                pages: jobs.frames.map { pageColors(for: $0).map(MusicAnswers.Page.init) },
                pixelPages: jobs.pixels.map { pagePalette(paletteFromPixels($0), "val").map(MusicAnswers.Page.init) },
                lists: SONGS.map { songListFor($0).map(\.id) }, mixes: mixes(jobs.frames)
            )
            try JSONEncoder().encode(answers).write(to: folder.appendingPathComponent("answers.json"))
        } catch { print("music: \(error)") }
    }
}

/// The particle tint while the page changes from frame to frame.
private func mixes(_ frames: [FrameConfig]) -> [String] {
    var a = Ambience()
    return frames.prefix(40).enumerated().map { i, cfg in
        a.apply(i % 7 == 6 ? nil : pageColors(for: cfg))
        for _ in 0..<5 { a.step() }
        return a.mix("#ffffff") + a.mix("#e23a4b", 0.4)
    }
}

private struct MusicJobs: Decodable {
    struct Event: Decodable { var at: Int; var songs: [String]?; var fade: Double?; var beep: Double?; var shutter: Bool? }
    struct Sound: Decodable {
        var name: String
        var seed: Int
        var frames: Int
        var events: [Event]

        /// Returns the time it took in seconds.
        func render(to folder: URL) throws -> Double {
            let rand = mulberry32(seed)
            let synth = MusicSynth(random: rand)
            let out = UnsafeMutablePointer<Float>.allocate(capacity: frames * 2)
            defer { out.deallocate() }
            let begin = Date()
            var at = 0, next = 0
            while at < frames {
                while next < events.count, events[next].at <= at {
                    let e = events[next]
                    if let songs = e.songs { synth.play(songs.compactMap(songById), fade: e.fade ?? 1) }
                    if let f = e.beep { synth.beep(f) }
                    if e.shutter == true { synth.playNow(shutter(44100, mulberry32(seed))) }
                    next += 1
                }
                let until = next < events.count ? min(events[next].at, frames) : frames
                let count = min(until - at, 512)
                synth.render(out + at, out + frames + at, count)
                at += count
            }
            let time = Date().timeIntervalSince(begin)
            try Data(bytes: out, count: frames * 8).write(to: folder.appendingPathComponent(name + ".swift.f32"))
            return time
        }
    }
    var sounds: [Sound]
    var frames: [FrameConfig]
    var pixels: [[UInt8]]
}

private struct MusicAnswers: Encodable {
    struct Page: Encodable {
        var colors: [String], tint: [Double], check: [Double]
        init(_ p: PageColors) {
            colors = [p.top, p.bottom, p.glowA, p.glowB, p.glowC]
            tint = p.tint
            check = [p.check.faint, p.check.muted, p.check.text]
        }
    }
    var times: [String: Double]
    var songs: [String], moods: [String], pages: [Page?], pixelPages: [Page?], lists: [[String]], mixes: [String]
}
