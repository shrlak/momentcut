import MomentEngine
import MomentPlatform
import SwiftUI

/// macOS has an old type with the same name.
typealias Picture = MomentEngine.Picture

/// A strip or an empty frame, drawn by the engine in the size it is shown. While a new version is drawn the last one stays.
struct StripView: View {
    let frame: FrameConfig
    var photos: [Picture?] = []
    var photosKey = ""
    var stickers: [Sticker] = []
    var background: Picture?
    @State private var image: CGImage?
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { space in
            ZStack {
                if let image {
                    Image(decorative: image, scale: 1).resizable().interpolation(.high)
                } else {
                    Rectangle().fill(Tokens.Colors.fill)
                }
            }
            .task(id: Order(frame: frame, photosKey: photosKey, stickers: stickers, height: space.size.height, scale: displayScale)) {
                await draw(space.size.height * displayScale)
            }
        }
        .aspectRatio(DrawingRoom.ratio(frame), contentMode: .fit)
    }

    private struct Order: Equatable { let frame: FrameConfig, photosKey: String, stickers: [Sticker], height: CGFloat, scale: CGFloat }

    private func draw(_ pixels: CGFloat) async {
        guard pixels > 1 else { return }
        let full = getLayout(frame.layout, frame).H
        // Steps of 1/20, so that a small change of the window does not draw everything again.
        let scale = min(1, max(0.05, (Double(pixels) / full * 20).rounded(.up) / 20))
        if let made = await DrawingRoom.shared.draw(.init(frame, photos: photos, photosKey: photosKey, stickers: stickers, background: background, scale: scale)), !Task.isCancelled {
            image = made
        }
    }
}
