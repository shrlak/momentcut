import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// The strip exactly as it is saved: with retouching, drawings, stamp and code.
struct FinishedStrip: View {
    let model: FinishModel
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let frame = model.session.frame
        GeometryReader { space in
            MadePicture(image: image(frame, space.size.height * displayScale))
        }
        .aspectRatio(DrawingRoom.ratio(frame), contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(L("완성한 네컷"))
        .accessibilityAddTraits(.isImage)
    }

    private func image(_ frame: FrameConfig, _ pixels: CGFloat) -> CGImage? {
        pixels > 1 ? model.picture(scale: frame.drawingScale(pixels)).bitmap : nil
    }
}

/// A picture the models drew, as big as its place; a quiet surface until it is there.
struct MadePicture: View {
    let image: CGImage?

    var body: some View {
        if let image {
            Image(decorative: image, scale: 1).resizable().interpolation(.high)
        } else {
            Rectangle().fill(Tokens.Colors.fill)
        }
    }
}

extension FrameConfig {
    /// How big the engine draws for this many pixels of height, in steps of 1/20, so that a small change of the window does not draw everything again.
    func drawingScale(_ pixels: CGFloat, most: Double = 1) -> Double {
        let full: Double = getLayout(layout, self).H
        let steps: Double = (Double(pixels) / full * 20).rounded(.up)
        return min(most, max(0.05, steps / 20))
    }
}
