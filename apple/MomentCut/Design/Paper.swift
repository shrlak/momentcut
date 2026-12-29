import SwiftUI

// Pictures lie on the page like paper: cut square, with the shadow of something thin.

extension View {
    /// The shadow of a finished strip.
    func paper() -> some View {
        background {
            Rectangle().fill(.black.opacity(0.24)).padding(.horizontal, 12).offset(y: 20).blur(radius: 18)
            Rectangle().fill(.black.opacity(0.14)).padding(.horizontal, 3).offset(y: 5).blur(radius: 6)
        }
        .overlay(Rectangle().stroke(Tokens.Colors.line, lineWidth: 0.5))
    }

    /// The edge of a small picture in a list. The chosen one has a frame in the accent colour.
    func thumb(chosen: Bool = false) -> some View {
        overlay(Rectangle().stroke(Tokens.Colors.line, lineWidth: 0.5))
            .padding(3)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(chosen ? Tokens.Colors.accent : .clear, lineWidth: 2))
    }
}

/// Three columns on a wide screen: title and choices left, the strip in the middle, controls right, all between one top and one
/// bottom line. The strip has the same place and size on home, in the editor and on the finish screen.
struct Stage<Lead: View, Middle: View, Trail: View>: View {
    @ViewBuilder let lead: Lead
    @ViewBuilder let middle: Middle
    @ViewBuilder let trail: Trail
    @Environment(\.place) private var place

    var body: some View {
        HStack(alignment: .top, spacing: place.gutter) {
            lead.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            middle.frame(minWidth: 270, maxHeight: .infinity, alignment: .top)
            trail.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, place.margin)
        .padding(.top, place == .mac ? 12 : 26)
        .padding(.bottom, 40)
    }
}
