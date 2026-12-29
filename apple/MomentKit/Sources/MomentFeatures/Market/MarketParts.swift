import Foundation
import MomentEngine
import MomentServices

// What the frame and market models need from outside: the drawing code, and values that other parts of the app own.

/// The drawing code of MomentEngine that frames need. Names in quotes are the JavaScript ones.
public struct FrameDrawing {
    /// Replaces or clamps everything that is not allowed in a frame: `FrameConfig.sanitized` ("sanitizeCfg", js/studio.js).
    public var sanitize: (FrameConfig) -> FrameConfig
    /// The start frame of an edition: "cfgFromPreset(ED[edition].first, edition)", index.html.
    public var start: (_ edition: String) -> FrameConfig
    /// The kind of music that goes with a frame: "MC.music.moodOf", index.html.
    public var mood: (FrameConfig) -> String
    /// The frame in the shape of its `layout` with the nine sample photos, at `scale` times the layout units: "renderPreview" (js/studio.js) with
    /// "sampleImages" (js/frametab.js). The frame's own pictures must be loaded when this is called, because the market thumbnail is made with it.
    public var preview: (FrameConfig, _ scale: Double) -> (any CanvasImage)?
    /// The frame at twice the layout units for a file: "frameCanvas" (js/studio.js), with see-through photo windows, or with sample photos.
    public var full: (FrameConfig, _ withPhotos: Bool) -> (any CanvasImage)?
    /// The first three are the engine's own; tests may put something simpler in their place.
    public init(sanitize: @escaping (FrameConfig) -> FrameConfig = { $0.sanitized() }, start: @escaping (String) -> FrameConfig = { cfgFromPreset(edition($0).first, $0) },
                mood: @escaping (FrameConfig) -> String = { songForCfg($0).mood },
                preview: @escaping (FrameConfig, Double) -> (any CanvasImage)?, full: @escaping (FrameConfig, Bool) -> (any CanvasImage)?) {
        self.sanitize = sanitize; self.start = start; self.mood = mood; self.preview = preview; self.full = full
    }
}

/// The frame of the next shoot, or of the photos that are being decorated.
public struct LiveFrame {
    public var config: @MainActor () -> FrameConfig
    /// Takes over a frame. When its edition is another one, the app changes to that edition.
    public var use: @MainActor (FrameConfig) -> Void
    /// Stickers are attached to the photos now; they are lost when the edition changes.
    public var hasStickers: @MainActor () -> Bool
    public init(config: @escaping @MainActor () -> FrameConfig, use: @escaping @MainActor (FrameConfig) -> Void, hasStickers: @escaping @MainActor () -> Bool = { false }) {
        self.config = config; self.use = use; self.hasStickers = hasStickers
    }
}

/// Bought places for own frames (`custom_frame`): each new frame a person saves needs one.
public struct FramePlaces {
    /// How many places the account has bought; nil when saving is free.
    public var bought: @MainActor () -> Int?
    /// Opens the sheet "내 프레임 만들기" and returns when it is closed.
    public var buy: @MainActor () async -> Void
    /// The price of the store, like "₩4,900".
    public var price: @MainActor () -> String
    public init(bought: @escaping @MainActor () -> Int?, buy: @escaping @MainActor () async -> Void, price: @escaping @MainActor () -> String) {
        self.bought = bought; self.buy = buy; self.price = price
    }
}

/// Login and Moments of the person.
public struct MarketAccount {
    public var isSignedIn: @MainActor () -> Bool
    /// Opens the login sheet with a line that says why; answers whether someone is signed in afterwards.
    public var signIn: @MainActor (_ reason: String) async -> Bool
    /// Moments, nil while they are not known.
    public var balance: @MainActor () -> Int?
    /// Asks the server for the balance again and returns when `balance` is up to date (or the server did not answer).
    public var refreshBalance: @MainActor () async -> Void
    /// Opens 설정 › 계정 › Moments.
    public var openWallet: @MainActor () -> Void
    public init(isSignedIn: @escaping @MainActor () -> Bool, signIn: @escaping @MainActor (String) async -> Bool, balance: @escaping @MainActor () -> Int?,
                refreshBalance: @escaping @MainActor () async -> Void, openWallet: @escaping @MainActor () -> Void) {
        self.isSignedIn = isSignedIn; self.signIn = signIn; self.balance = balance; self.refreshBalance = refreshBalance; self.openWallet = openWallet
    }
    /// True when signed in, if need be after the login sheet.
    @MainActor func require() async -> Bool {
        if isSignedIn() { return true }
        return await signIn(L("로그인하면 프레임을 받고 올릴 수 있어요"))
    }
}
