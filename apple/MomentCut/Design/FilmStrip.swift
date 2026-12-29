import SwiftUI

/// The sign of 프레임: the system's film, standing like a strip.
@MainActor enum FilmStrip {
    static let icon: Image = {
        let renderer = ImageRenderer(content: Image(systemName: "film").font(.system(size: 19, weight: .regular)).rotationEffect(.degrees(90)).frame(width: 20, height: 25))
        renderer.scale = 3
        #if os(macOS)
        guard let image = renderer.nsImage else { return Image(systemName: "film") }
        image.isTemplate = true
        return Image(nsImage: image)
        #else
        guard let image = renderer.uiImage else { return Image(systemName: "film") }
        return Image(uiImage: image.withRenderingMode(.alwaysTemplate))
        #endif
    }()
}
