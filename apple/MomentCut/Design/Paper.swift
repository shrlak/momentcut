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
    /// The middle never gets narrower than this. A picture with a fixed width says it here, or it would lie over the controls.
    var least: CGFloat = 270
    @ViewBuilder let lead: Lead
    @ViewBuilder let middle: Middle
    @ViewBuilder let trail: Trail
    @Environment(\.place) private var place

    var body: some View {
        HStack(alignment: .top, spacing: place.gutter) {
            lead.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            middle.frame(minWidth: least, maxHeight: .infinity, alignment: .top)
            trail.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, place.margin)
        .padding(.top, place == .mac ? 12 : 26)
        .padding(.bottom, 40)
    }
}

/// One page in two arrangements: below each other on iPhone, side by side where it is wide. An iPad held upright is too narrow for three columns and too
/// wide for buttons from edge to edge. It gets the arrangement of the iPhone, with a larger strip, in the middle under the title of the page.
struct Arranged<Tall: View, Wide: View>: View {
    /// Above the page on an upright iPad, when `tall` does not say it.
    var title: String?
    /// The widest that words and controls get on an upright iPad; nil: `tall` sees to it.
    var width: CGFloat? = 600
    @ViewBuilder let tall: Tall
    @ViewBuilder let wide: Wide
    @Environment(\.place) private var place
    @Environment(\.isUpright) private var isUpright

    var body: some View {
        if place == .phone {
            tall
        } else if isUpright {
            VStack(spacing: 0) {
                if let title {
                    Title(title).animation(Tokens.Motion.fade, value: title).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, place.margin).padding(.top, 26)
                }
                tall.environment(\.place, .phone).frame(maxWidth: width ?? .infinity).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else { wide }
    }
}

/// Under the strip on an upright iPad, down to the edge: with it the strip has one place and size on home, in the editor, on the finish screen and in the gallery.
enum UnderStrip { static let height: CGFloat = 254 }

extension String {
    /// "4장" stays together at the end of a line.
    var keepingCounts: String { replacing(#/(\d)(\p{Hangul})/#) { "\($0.output.1)\u{2060}\($0.output.2)" } }
}
