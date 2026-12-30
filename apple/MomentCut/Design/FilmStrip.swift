import SwiftUI

/// The sign of 프레임: the system's film, standing like a strip.
@MainActor enum FilmStrip {
    static let icon: Image = {
        // As large as the other signs: the tab bar's are larger than those of the list on a Mac.
        #if os(macOS)
        let size: CGFloat = 13
        #else
        let size: CGFloat = 19
        #endif
        let renderer = ImageRenderer(content: Image(systemName: "film").font(.system(size: size, weight: .regular)).rotationEffect(.degrees(90)).frame(width: size * 1.05, height: size * 1.3))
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
