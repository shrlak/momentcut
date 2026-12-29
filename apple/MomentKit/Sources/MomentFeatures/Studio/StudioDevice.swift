import Foundation
import MomentEngine
import MomentServices

// What the frame studio needs from outside. It has no function of the device of its own: files go through `SharingDevice`, pictures through
// `ImageTools`, and the drawn stickers through the editor's `StickerArt`.

/// The photos that are being decorated, for a studio that is opened from 꾸미기.
public struct StudioPhotos {
    /// The finished choice of photos, empty while there is none
    public var images: @MainActor () -> [any CanvasImage]
    /// Stickers that lie on them
    public var stickers: @MainActor () -> [Sticker]
    /// Puts a frame on them that is not in 내 프레임. `keepsBackground`: the background was not touched, so a background photo stays.
    /// `pinned`: these stickers belong to the frame now and leave the photos. False when the person cancelled.
    public var use: @MainActor (_ frame: SavedFrame, _ keepsBackground: Bool, _ pinned: Set<UUID>) async -> Bool
    public init(images: @escaping @MainActor () -> [any CanvasImage], stickers: @escaping @MainActor () -> [Sticker] = { [] },
                use: @escaping @MainActor (SavedFrame, Bool, Set<UUID>) async -> Bool = { _, _, _ in false }) {
        self.images = images; self.stickers = stickers; self.use = use
    }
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
