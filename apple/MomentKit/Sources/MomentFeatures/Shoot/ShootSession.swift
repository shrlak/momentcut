import Foundation
import MomentEngine
import MomentServices
import Observation

/// Everything about the strip that is being made: the frame, the photos taken, the ones chosen and what is put on them. There is one for the
/// whole app. Home, camera, 고르기, 꾸미기 and 완성 all work on it, and `RecoveryModel` keeps `saved` on disk.
@MainActor @Observable public final class ShootSession {
    /// Changes when the photos are thrown away. What another part made from the old photos (films, drawings, retouching) belongs to the old id.
    public private(set) var id = UUID()
    public private(set) var edition: String
    private var own: FrameConfig
    /// The host's settings while this device is the guest of 같이 찍기. Never saved as the person's own. When the connection ends they stay for
    /// the photos that are here, so that the frame does not change while the person decorates; `reset` lets them go.
    public private(set) var followed: DuoSettings?
    /// The connection to the host is there: its timer and mirror count.
    public private(set) var isFollowing = false
    private var followedBackground: (any CanvasImage)?
    private var ownBackground: (any CanvasImage)?

    /// In the order they were taken.
    public private(set) var shots: [Shot] = []
    /// Indexes of `shots` in the order of the places in the frame.
    public private(set) var chosen: [Int] = []
    public var stickers: [Sticker] = []
    /// The film of the whole session, only when every photo was taken in one go.
    public private(set) var video: URL?
    /// Retouching and drawings of `StripWork`, only for the disk
    @ObservationIgnored var decoration: RecoveryStore.Decoration?
    @ObservationIgnored private(set) var restoredBackdrop: (any CanvasImage)?
    /// 포즈 미션: the mission each shot had, and the shots the person marked as done.
    public internal(set) var missions: [Int: String] = [:]
    public internal(set) var doneMissions: Set<Int> = []

    @ObservationIgnored let memory: FrameMemory
    @ObservationIgnored let preferences: Preferences
    @ObservationIgnored let images: any ImageTools
    /// The own background photo as JPEG, for the disk and for 행사 모드.
    @ObservationIgnored public private(set) var backgroundData: Data?
    /// The two seconds around every shot (움직이는 네컷).
    @ObservationIgnored var motion = MotionRecorder<PixelData>()

    public init(memory: FrameMemory, preferences: Preferences, images: any ImageTools) {
        self.memory = memory; self.preferences = preferences; self.images = images
        // An unknown edition opens 일반; the website's fallback is Christmas.
        edition = EDS.contains(preferences.values.edition) ? preferences.values.edition : "basic"
        own = FrameConfig()
        own = memory.frame(edition)
        watchLanguage()
    }

    // MARK: frame

    /// The frame on the screen. A change is remembered for its edition.
    public var frame: FrameConfig {
        get { followed?.frame ?? own }
        set {
            guard newValue != frame else { return }
            if followed != nil { followed?.frame = newValue } else { own = newValue; memory.save(own, edition: edition) }
            // Photos that no longer have a place.
            if chosen.count > needed { chosen = Array(chosen.prefix(needed)) }
        }
    }
    /// The photo behind the frame (`frame.bg == "image"`).
    public var background: (any CanvasImage)? { followed == nil ? ownBackground : followedBackground }
    public func setBackground(_ photo: (any CanvasImage)?) {
        if followed != nil { followedBackground = photo; return }
        ownBackground = photo
        backgroundData = photo.flatMap { images.jpeg($0, quality: 0.9) }
    }

    /// Changes to an edition with the frame it had last. Stickers go, because each edition has its own; photos stay.
    public func open(_ new: String) {
        let new = EDS.contains(new) ? new : "basic"
        if !isFollowing { followed = nil; followedBackground = nil }
        edition = new; own = memory.frame(new); setBackground(nil); stickers = []
        preferences.values.edition = new
        chosen = Array(chosen.prefix(needed))
    }
    /// Takes over a whole frame: from 내 프레임, a link, an event or a time capsule. Another edition comes with its frame.
    public func use(_ new: FrameConfig, background: (any CanvasImage)? = nil) {
        if !isFollowing, new.edition != edition { open(new.edition) }
        if let background { setBackground(background) }
        frame = new
    }
    /// A theme. Texts, shape, filter, date and logo stay as they are (`applyPreset`, index.html:2823).
    public func use(preset id: String) {
        let old = frame
        var new = cfgFromPreset(id, nil, edition: edition)
        new.layout = old.layout; new.titleText = old.titleText; new.message = old.message; new.dateOn = old.dateOn; new.dateFmt = old.dateFmt
        new.brandOn = old.brandOn; new.brandText = old.brandText; new.filter = old.filter; new.bgColor = old.bgColor; new.logo = old.logo
        if old.edition == "bday" { new.bdayName = old.bdayName ?? ""; new.bdayAge = old.bdayAge ?? "" }
        frame = new
    }
    /// A shape, remembered for its number of photos. Chosen photos that no longer have a place are let go.
    public func use(layout: String) {
        guard isLayout(layout) else { return }
        preferences.values.shapes[needed] = frame.layout
        preferences.values.shapes[photoCount(layout)] = layout
        frame.layout = layout
    }
    /// 4, 6 or 9 photos: the shape used last with that number, else the same shape.
    public func use(count: Int) {
        guard PHOTO_COUNTS.contains(count), count != needed else { return }
        use(layout: layoutForCount(count, frame.layout, preferences.values.shapes[count]))
    }
    /// Another language: default title and line of the frame follow, typed ones never.
    private func watchLanguage() {
        withObservationTracking { _ = preferences.language } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                watchLanguage()
                languageChanged()
            }
        }
    }
    func languageChanged() {
        var frame = frame
        if relangDefaults(&frame, edition) { self.frame = frame }
    }

    // MARK: photos

    /// Photos in the frame: 4, 6 or 9.
    public var needed: Int { photoCount(frame.layout) }
    /// Photos to take: 8, 10 or 12.
    public var total: Int { shotCount(frame.layout) }
    /// Every place in the frame has its photo.
    public var isComplete: Bool { chosen.count == needed }
    /// The photos in the frame, in order.
    public var photos: [Shot] { chosen.map { shots[$0] } }

    /// Forgets the photos and everything made from them. The frame stays.
    public func reset() {
        id = UUID(); shots = []; chosen = []; video = nil; missions = [:]; doneMissions = []; decoration = nil; restoredBackdrop = nil
        if !isFollowing { followed = nil; followedBackground = nil }
        motion.reset()
    }
    func add(_ shot: Shot) { shots.append(shot) }
    /// One shot taken again: it keeps its place, and stays chosen.
    func replace(_ index: Int, _ shot: Shot) { if shots.indices.contains(index) { shots[index] = shot; doneMissions.remove(index) } }
    /// The clips of the chosen photos for `MotionStrip` and `Flipbook`. nil when one of them has none: 움직이는 네컷 was off, or it came from elsewhere.
    public var clips: [MotionClip<PixelData>]? { motion.clips(for: chosen.map { (index: $0, shot: shots[$0].id) }) }
    /// The camera goes off: clips that miss their end repeat the last picture.
    func closeClips() { _ = motion.clips(for: []) }
    func setVideo(_ url: URL?) { video = url }
    /// Chooses these shots, each one once and at most `needed`.
    public func choose(_ list: [Int]) {
        var seen = Set<Int>()
        chosen = Array(list.filter { shots.indices.contains($0) && seen.insert($0).inserted }.prefix(needed))
    }
    /// Starts decorating photos from elsewhere (릴레이, 돌려 찍기), all of them chosen in this order.
    func fill(_ pictures: [any CanvasImage]) {
        reset(); stickers = []
        shots = pictures.map { Shot(image: $0) }
        choose(Array(shots.indices))
    }

    // MARK: kept on disk

    public var saved: RecoveryStore.Session { RecoveryStore.Session(edition: edition, cfg: frame, selected: chosen, stickers: stickers, decoration: decoration) }
    func restore(_ kept: RecoveryModel.Resumed) {
        reset()
        open(kept.session.edition)
        setBackground(kept.background.flatMap(images.decode))
        var frame = kept.session.cfg
        // Its photo could not be read: better the edition's own background than an empty one.
        if frame.bg == "image", background == nil { frame.bg = cfgFromPreset(MomentEngine.edition(edition).first, edition).bg }
        self.frame = frame
        shots = kept.shots; stickers = kept.session.stickers
        choose(kept.session.selected)
        decoration = kept.session.decoration; restoredBackdrop = kept.backdrop.flatMap(images.decode)
    }

    // MARK: friend's side of 같이 찍기

    func follow(_ settings: DuoSettings) { followed = settings; isFollowing = true; chosen = Array(chosen.prefix(needed)) }
    func followBackground(_ photo: any CanvasImage) { if isFollowing { followedBackground = photo } }
    func stopFollowing() {
        isFollowing = false
        if shots.isEmpty { followed = nil; followedBackground = nil }
    }
    func receive(_ pictures: [Int: any CanvasImage], all: Bool) {
        if all {
            reset()
            shots = pictures.sorted { $0.key < $1.key }.map { Shot(image: $0.value) }
        } else {
            for (i, picture) in pictures { replace(i, Shot(image: picture)) }
        }
    }

    // MARK: picture

    /// The strip with these photos (default: the chosen ones) on a canvas of the engine, `scale` times the layout's size. Places without a photo show
    /// a drawn person. Without the free plan's mark: this is for the screen while shooting and choosing.
    public func strip(_ photos: [Shot]? = nil, scale: Double) -> any CanvasImage {
        let frame = frame
        let canvas = Engine.makeCanvas(1, 1)
        compose(canvas, frame, (photos ?? self.photos).map { filteredImage($0, frame.filter) }, scale: scale, stickers: [], bgImage: background, layers: [StudioLayer()])
        return canvas
    }
    /// A filter over a 1600 pixel photo takes a moment, and the strip is drawn again after every tap.
    @ObservationIgnored private var filteredShots: [UUID: (filter: String, image: any CanvasImage)] = [:]
    private func filteredImage(_ shot: Shot, _ filter: String) -> any CanvasImage {
        guard filterParams(filter) != nil else { return shot.image }
        if let ready = filteredShots[shot.id], ready.filter == filter { return ready.image }
        let known = Set(shots.map(\.id))
        filteredShots = filteredShots.filter { known.contains($0.key) }
        let image = filtered(shot.image, filter)
        filteredShots[shot.id] = (filter, image)
        return image
    }
}
