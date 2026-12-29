import Foundation
import MomentServices

// What the frame studio needs from outside. It has no function of the device of its own: files go through `SharingDevice`, pictures through
// `ImageTools`, and the drawn stickers through the editor's `StickerArt`.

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
