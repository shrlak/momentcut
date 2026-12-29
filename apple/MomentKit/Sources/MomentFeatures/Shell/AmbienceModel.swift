import Foundation
import MomentEngine
import MomentServices
import Observation

/// Music, page colours and falling particles that go with the chosen frame.
///
/// The music follows the switch 배경 음악 and the ringer switch of the phone. Page colours always follow the frame; with "움직임 줄이기" they change at
/// once instead of fading, and nothing falls.
@MainActor @Observable public final class AmbienceModel {
    /// Who needs silence. Several can at the same time; the music comes back when none is left.
    public enum Silence: Hashable, Sendable {
        /// The app is not in front
        case background
        /// The microphone records a message
        case recording
        /// A message or a clip is played
        case playback
        /// A page for guests: 사진 받기, 선물, 공유 앨범 …
        case guestPage
    }
    /// What the page behind the screen shows.
    public enum Page: Equatable, Sendable {
        /// The normal colours: 갤러리, 함께, 설정
        case plain
        /// Home, camera, 고르기, 프레임: the colours of the frame
        case frame
        /// 꾸미기 and 완성: the colours of the finished strip
        case strip
    }

    /// Colours of the page; nil: the normal ones. The view fades to new ones in `fade` seconds.
    public private(set) var colors: PageColors?
    public var fade: Double { reduceMotion ? 0 : 0.6 }
    /// "움직임 줄이기" of the system; the root view sets it (`accessibilityReduceMotion`).
    public var reduceMotion = false { didSet { if reduceMotion != oldValue { tint.reduceMotion = reduceMotion; tint.apply(colors) } } }
    /// What falls behind the home screen; nil: nothing. It rests on the camera, in 고르기 and in 꾸미기, where it would only take battery and attention.
    public var particles: Particles? { showsParticles && !reduceMotion && !field.isEmpty ? field : nil }
    /// The song now, for a preview in 프레임. nil while nothing plays.
    public private(set) var song: Song?

    private var field = Particles(edition: "basic")
    /// The same ones on their way. Not observed: they change with every picture on the screen.
    @ObservationIgnored private var moving = Particles(edition: "basic")
    private var showsParticles = false
    @ObservationIgnored private var tint = Ambience()
    @ObservationIgnored private var picker: MusicPicker!
    @ObservationIgnored private var silences: Set<Silence> = []
    @ObservationIgnored private var isTouched = false
    @ObservationIgnored private var following: Task<Void, Never>?
    @ObservationIgnored private let device: any MusicDevice
    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let sleep: @Sendable (Double) async -> Void

    public init(device: any MusicDevice, preferences: Preferences, sleep: @escaping @Sendable (Double) async -> Void = { try? await Task.sleep(for: .seconds($0)) }) {
        self.device = device; self.preferences = preferences; self.sleep = sleep
        picker = MusicPicker { songs, fade in device.play(songs, fade: fade) }
    }

    // MARK: Music

    /// The first touch or key after the start. Until then the app is quiet, like the website.
    public func touched() { if !isTouched { isTouched = true; update() } }
    /// Call it when 배경 음악 was switched.
    public func update() {
        let plays = isTouched && preferences.values.music && silences.isEmpty && !device.otherMusicPlays
        if plays { picker.start() } else if picker.started { picker.stopped(); device.stopMusic() }
        song = picker.current
    }
    public func quiet(_ who: Silence, _ on: Bool) {
        let before = silences
        if on { silences.insert(who) } else { silences.remove(who) }
        if before != silences { update() }
    }
    /// 프레임 스튜디오: the mood chosen there sounds at once and stays until the frame of the next shoot changes. Answers false while the music is off.
    @discardableResult public func listen(to frame: FrameConfig) -> Bool { defer { song = picker.current }; return picker.follow(frame) }

    // MARK: What it follows

    /// The app calls it after every change of page, frame, edition or strip.
    public func show(_ page: Page, frame: FrameConfig, edition: String, photo: (any CanvasImage)?, strip: (any CanvasImage)?, isHome: Bool) {
        let old = (picker.edition, picker.cfg)
        picker.edition = edition; picker.cfg = frame; picker.picture = photo
        if old != (edition, frame) {
            // Several quick changes (swiping through frames) are one change of song.
            following?.cancel()
            following = Task { [weak self, sleep] in
                await sleep(0.3)
                guard !Task.isCancelled, let self else { return }
                self.picker.follow(); self.song = self.picker.current
            }
        }
        if field.edition != edition { field = Particles(edition: edition); moving = field }
        showsParticles = isHome
        let new: PageColors? = switch page {
        case .plain: nil
        case .frame: pageColors(for: frame, picture: photo)
        case .strip: strip.map { pageColors(of: $0, cfg: frame, edition: edition) } ?? pageColors(for: frame, picture: photo)
        }
        guard new != colors else { return }
        colors = new
        tint.apply(new)
    }
    /// Once per display frame while `particles` is not nil; answers what to draw.
    public func particleFrame(after seconds: Double) -> [Particles.Item] {
        guard showsParticles, !reduceMotion else { return [] }
        tint.step()
        moving.step(seconds)
        return moving.items(tint)
    }
}
