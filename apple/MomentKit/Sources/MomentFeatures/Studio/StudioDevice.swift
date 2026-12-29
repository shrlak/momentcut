import Foundation
import MomentEngine
import MomentServices

// What the frame studio needs from outside. It uses no function of the device of its own: files go through `SharingDevice`, pictures through `ImageTools`.

/// Drawn stickers and small background pictures for the tools. They belong to MomentEngine, where these parts are not public yet.
public struct StudioArt {
    /// Ids of the drawn stickers of an edition, in the order of the website: the `ART_KEYS` whose `ART_ED` is the edition. Empty for 크리스마스 and 일반.
    public var stickers: (_ edition: String) -> [String]
    /// The Korean name of a drawn sticker: `ART_NAMES`.
    public var name: (_ sticker: String) -> String
    /// One drawn sticker on a see-through square of `side` pixels: move to (side × 0.5, side × 0.53) and call `ART[id](ctx, side × 0.81)`.
    public var sticker: (_ id: String, _ side: Double) -> (any CanvasImage)?
    /// A square of `side` pixels filled with a background: scale by side / 200 and call its `draw` with a layout of W 200, H 200 and k 1,
    /// `mulberry32(3)`, the frame, and no photo ("bgTile", js/frametab.js).
    public var background: (_ id: String, _ frame: FrameConfig, _ side: Double) -> (any CanvasImage)?
    public init(stickers: @escaping (String) -> [String], name: @escaping (String) -> String, sticker: @escaping (String, Double) -> (any CanvasImage)?,
                background: @escaping (String, FrameConfig, Double) -> (any CanvasImage)?) {
        self.stickers = stickers; self.name = name; self.sticker = sticker; self.background = background
    }
    /// For tests and previews: two stickers for 생일, no pictures.
    public static let preview = StudioArt(stickers: { $0 == "bday" ? ["b_cake", "b_balloon"] : [] }, name: { $0 }, sticker: { _, _ in nil }, background: { _, _, _ in nil })
}

/// The ways out of the studio, set by the app.
public struct StudioExits {
    /// The studio may go away; it has nothing unsaved.
    public var close: @MainActor () -> Void
    /// Use this saved frame for the next photos and go to 촬영.
    public var shoot: @MainActor (SavedFrame) -> Void
    /// Open "마켓에 올리기" with this saved frame chosen.
    public var upload: @MainActor (SavedFrame) -> Void
    public init(close: @escaping @MainActor () -> Void, shoot: @escaping @MainActor (SavedFrame) -> Void, upload: @escaping @MainActor (SavedFrame) -> Void) {
        self.close = close; self.shoot = shoot; self.upload = upload
    }
}
