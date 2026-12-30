#if DEBUG
import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// Shows every screen of the app with sample content, one after the other, so that a script can take its picture (`apple/tools/show.sh`).
/// The names are those of the drawn screens in `design/app`.
///
/// Started with MC_SHOW="all" or MC_SHOW="home,gallery" and MC_SHOW_DIR, a folder. For each screen the app writes `ready` (the name, and on a
/// Mac the number of its window) into the folder and goes on when the script has taken the file away. MC_SHOW_LOOK is "dark", "upright" (iPad) or a language ("de").
struct ShowRoom: View {
    /// A screen and what a person does to get there.
    struct Scene {
        let id: String
        var isDark = false, signedIn = true, hasContent = true
        /// Seconds until everything has arrived.
        var rest = 0.0
        let go: @MainActor (AppModel) async -> Void
        init(_ id: String, isDark: Bool = false, signedIn: Bool = true, hasContent: Bool = true, rest: Double = 0, go: @escaping @MainActor (AppModel) async -> Void = { _ in }) {
            self.id = id; self.isDark = isDark; self.signedIn = signedIn; self.hasContent = hasContent; self.rest = rest; self.go = go
        }
    }

    static let wanted = ProcessInfo.processInfo.environment["MC_SHOW"]
    private static let look = ProcessInfo.processInfo.environment["MC_SHOW_LOOK"] ?? ""
    private static let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["MC_SHOW_DIR"] ?? NSTemporaryDirectory())
    @MainActor static var scenes: [Scene] { shoot + edit + frames + gallery + received + together + settings + account }

    @State private var now: (scene: Scene, app: AppModel)?
    private var isDark: Bool { now?.scene.isDark == true || Self.look == "dark" }

    var body: some View {
        ZStack {
            if let now {
                #if os(macOS)
                // For the whole app, as the system does it.
                RootView(app: now.app).id(now.scene.id).onChange(of: isDark, initial: true) { NSApp.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua) }
                #else
                RootView(app: now.app).id(now.scene.id).preferredColorScheme(isDark ? .dark : .light)
                #endif
            }
        }
        .task {
            #if os(macOS)
            NSApp.activate(ignoringOtherApps: true)
            // In the sandbox this is a folder of its own; the script looks for it.
            FileHandle.standardError.write(Data("home: \(NSHomeDirectory())\n".utf8))
            #endif
            #if os(iOS)
            await Self.turn()
            #endif
            let names = Self.wanted?.split(separator: ",").map(String.init) ?? []
            for scene in Self.scenes where names == ["all"] || names.contains(scene.id) {
                Show.current = scene.id
                // Warnings of the system in the log then belong to a screen.
                FileHandle.standardError.write(Data("screen: \(scene.id)\n".utf8))
                Self.closeWindows()
                PreviewServer.changed = [:]
                let app = AppModel(devices: .show(scene), makers: .show)
                if let language = AppLanguage(rawValue: Self.look) { app.preferences.language = language }
                #if os(iOS)
                AppFonts.dressBars()
                #endif
                now = (scene, app)
                try? await Task.sleep(for: .seconds(0.4))
                // On a slow machine the plan can come later than a paid function waits for it, and the paywall would stand there and wait for a person.
                for _ in 0..<200 where !app.account.plans.isKnown { try? await Task.sleep(for: .milliseconds(50)) }
                await scene.go(app)
                try? await Task.sleep(for: .seconds(1.3 + scene.rest))
                await Self.settle()
                await photograph(scene.id)
            }
            try? Data("end".utf8).write(to: Self.folder.appendingPathComponent("ready"))
        }
    }

    /// A slow build still draws while the clock runs on. This waits until the app answers at once a few times in a row, at most eight seconds.
    private static func settle() async {
        let clock = ContinuousClock(), end = clock.now + .seconds(8)
        var calm = 0
        while calm < 6, clock.now < end {
            let start = clock.now
            try? await Task.sleep(for: .milliseconds(50))
            calm = clock.now - start < .milliseconds(120) ? calm + 1 : 0
        }
    }

    /// A question or a sheet of the screen before would stay open over the next one.
    private static func closeWindows() {
        #if os(macOS)
        for window in NSApp.windows { while let sheet = window.attachedSheet { window.endSheet(sheet); sheet.orderOut(nil) } }
        #else
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes { scene.windows.forEach { $0.rootViewController?.dismiss(animated: false) } }
        #endif
    }

    #if os(iOS)
    private static var window: UIWindowScene? { UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene }
    /// The drawn iPad is held sideways.
    private static func turn() async {
        guard UIDevice.current.userInterfaceIdiom == .pad, let window else { return }
        let isUpright = Self.look == "upright"
        func say(_ text: String) { FileHandle.standardError.write(Data("orientation: \(text)\n".utf8)) }
        window.requestGeometryUpdate(.iOS(interfaceOrientations: isUpright ? .portrait : .landscape)) { error in say(error.localizedDescription) }
        for _ in 0..<50 where window.effectiveGeometry.interfaceOrientation.isPortrait != isUpright { try? await Task.sleep(for: .seconds(0.1)) }
        say("\(window.effectiveGeometry.interfaceOrientation.rawValue) \(window.screen.bounds.size)")
    }
    #endif

    private func photograph(_ id: String) async {
        let file = Self.folder.appendingPathComponent("ready")
        #if os(macOS)
        let text = "\(id) \(NSApp.windows.first { $0.isVisible && $0.styleMask.contains(.titled) }?.windowNumber ?? 0)"
        #else
        let text = "\(id) \(Self.window?.effectiveGeometry.interfaceOrientation.rawValue ?? 0)"
        #endif
        try? Data(text.utf8).write(to: file, options: .atomic)
        // Longer than the script waits for a slow picture (twice 45 s), or that picture would show the next screen.
        for _ in 0..<2400 where FileManager.default.fileExists(atPath: file.path) { try? await Task.sleep(for: .seconds(0.05)) }
    }
}

// MARK: - Sample content

extension Devices {
    /// Stand-ins, but with real drawings and pictures. Nothing leaves the device.
    @MainActor static func show(_ scene: ShowRoom.Scene) -> Devices {
        var devices = Devices.preview(signedIn: scene.signedIn, hasContent: false)
        #if os(macOS)
        devices.canVibrate = false
        #else
        devices.canVibrate = UIDevice.current.userInterfaceIdiom == .phone
        #endif
        devices.images = LiveImages(); devices.keepsakeDrawing = LiveKeepsakeDrawing(); devices.eventDrawing = .live; devices.frameDrawing = .live; devices.relayDrawing = .live
        guard scene.hasContent else { return devices }
        let library = Library(files: devices.files), tools = devices.images
        library.owner = scene.signedIn ? "u:preview" : Library.local
        for (i, strip) in SamplePhotos.strips.enumerated() {
            let files = SamplePhotos.files[i]
            _ = try? library.add(files.whole, thumbnail: files.small, width: Int(strip.image.pixelWidth), height: Int(strip.image.pixelHeight), layout: strip.frame.layout, edition: "basic", via: i % 2 == 0 ? "save" : "share")
        }
        let frames = FrameStore(files: devices.files, values: devices.store)
        for (i, name) in ["ink", "claret", "sage", "sky"].enumerated() {
            try? frames.add(SavedFrame(name: ["우리 집", "지우 생일", "봄 소풍", "바다"][i], at: Sample.now, cfg: cfgFromPreset("mc_\(name)", "basic")))
        }
        if scene.id == "resume" {
            // Six photos of ten minutes ago: the app finds them when it starts.
            let kept = RecoveryStore(files: devices.files)
            for (i, photo) in SamplePhotos.all.prefix(6).enumerated() { if let jpeg = tools.jpeg(photo, quality: 0.9) { try? kept.save(shot: i, jpeg) } }
            try? kept.save(.init(edition: "basic", cfg: cfgFromPreset("mc_ivory", "basic"), selected: [], stickers: [], ts: Date.now.addingTimeInterval(-600).timeIntervalSince1970 * 1000))
        }
        return devices
    }
}

extension Makers {
    @MainActor static var show: Makers {
        LiveCamera.sample = SamplePhotos.all.first?.cgImage
        // A simulator and a Mac do not tilt, and the page of the tilting picture says so.
        var edit = EditDevices.preview
        edit.motion = LiveMotion()
        return Makers(camera: LiveCamera(), hand: PreviewHand(), voice: PreviewVoice(), usesTouch: true, edit: edit)
    }
}

/// The drawn couple of the design files.
@MainActor enum SamplePhotos {
    static let all: [Picture] = (1...8).compactMap { n in
        Bundle.main.url(forResource: "photo-\(n)", withExtension: "jpg").flatMap { try? Data(contentsOf: $0) }.flatMap { Picture(data: $0) }
    }
    static let strips: [(image: Picture, frame: FrameConfig)] = [("ivory", "strip"), ("claret", "strip"), ("sky", "square"), ("ink", "strip"), ("sage", "wide"), ("white", "strip")].enumerated().compactMap { i, look in
        guard !all.isEmpty else { return nil }
        var frame = cfgFromPreset("mc_\(look.0)", "basic")
        frame.layout = look.1
        let photos = (0..<9).map { all[($0 + i) % all.count] as any CanvasImage }
        return (frameCanvas(frame, photos: photos).bitmap.map { Picture($0) } ?? all[0], frame)
    }
    /// The strips as the files of the gallery. Made once for all screens.
    static let files: [(whole: Data, small: Data)] = strips.map { strip in
        let tools = LiveImages()
        return (tools.jpeg(strip.image, quality: 0.9) ?? Data(), tools.jpeg(tools.fitted(strip.image, side: 900), quality: 0.85) ?? Data())
    }
}

// MARK: - 촬영

extension ShowRoom {
    @MainActor static func shoot(_ app: AppModel) -> ShootModel { app.shooting as! ShootModel }
    /// Eight photos taken, the first four chosen.
    @MainActor static func take(_ app: AppModel) {
        let shoot = shoot(app)
        shoot.resume(RecoveryModel.Resumed(session: RecoveryStore.Session(edition: "basic", cfg: shoot.frame, selected: [0, 1, 2, 3], stickers: []), shots: SamplePhotos.all.map { Shot(image: $0) }))
    }
    /// 꾸미기 with four photos.
    @MainActor static func decorate(_ app: AppModel) { take(app); shoot(app).openEditor() }
    /// 완성
    @MainActor static func finish(_ app: AppModel) { decorate(app); shoot(app).openFinish() }
    @MainActor static var shoot: [Scene] {
        [
            Scene("home"),
            Scene("home-dark", isDark: true),
            Scene("home-birthday") { shoot($0).home.choose(edition: "bday") },
            Scene("frames-all"),
            Scene("camera-ready", rest: 1) { await shoot($0).start() },
            Scene("camera-options", rest: 1) { await shoot($0).start() },
            // Three photos are there, and the number counts down for the fourth.
            Scene("camera", rest: 0.4) { app in
                let shoot = shoot(app)
                shoot.resume(.init(session: .init(edition: "basic", cfg: shoot.frame, selected: [], stickers: []), shots: SamplePhotos.all.prefix(3).map { Shot(image: $0) }, missing: 5))
                try? await Task.sleep(for: .seconds(0.6))
                shoot.camera.press()
            },
            Scene("camera-off", rest: 0.5) { app in LiveCamera.fails = .denied; await shoot(app).start(); LiveCamera.fails = nil },
            Scene("pick") { take($0) },
            Scene("resume"),
        ]
    }
}
#endif
