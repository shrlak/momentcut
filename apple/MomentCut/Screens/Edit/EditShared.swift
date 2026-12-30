import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import PhotosUI
import SwiftUI

// Parts that several tools of 꾸미기 use.

/// What a tray holds. It scrolls only when it does not fit: with large text, or where the less used choices follow.
struct EditScroll<Content: View>: View {
    var spacing: CGFloat = 0
    @ViewBuilder let content: Content
    @Environment(\.place) private var place
    /// On iPhone it reaches to the edges of the screen, so that rows inside can slide out there.
    private var edge: CGFloat { place == .phone ? place.margin : 0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing) { content }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.never)
        .contentMargins(.horizontal, edge, for: .scrollContent)
        .padding(.horizontal, -edge)
        #if os(iOS)
        .scrollDismissesKeyboard(.interactively)
        #endif
    }
}

/// The parts of a tool as words, the chosen one strong.
struct EditWords<Value: Hashable>: View {
    let values: [(Value, String)]
    @Binding var value: Value

    var body: some View {
        // Long words move sideways and do not push the page aside.
        ViewThatFits(in: .horizontal) {
            words
            ScrollViewReader { list in
                ScrollView(.horizontal) { words.padding(.trailing, 20) }
                    .scrollIndicators(.never)
                    // What goes on under the edge fades out, so that one sees that it moves.
                    .mask { HStack(spacing: 0) { Rectangle(); LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 20) } }
                    .onAppear { list.scrollTo(value) }
                    .onChange(of: value) { withAnimation(Tokens.Motion.fade) { list.scrollTo(value) } }
            }
        }
        .animation(Tokens.Motion.fade, value: value)
    }

    private var words: some View {
        HStack(spacing: Tokens.Space.m) {
            ForEach(values, id: \.0) { item in
                let isOn = item.0 == value
                Button { value = item.0 } label: {
                    Text(item.1).fontWeight(isOn ? .semibold : .medium).foregroundStyle(isOn ? Tokens.Colors.ink : Tokens.Colors.ink2)
                }
                .buttonStyle(.quiet)
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .id(item.0)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }
}

/// A line whose value comes from a list of the model.
struct EditMenuLine: View {
    let name: String
    let options: [EditModel.Option]
    let choose: (String) -> Void

    var body: some View {
        Line(name: name) { EditOptionMenu(name: name, options: options, choose: choose) }
    }
}

struct EditOptionMenu: View {
    let name: String
    let options: [EditModel.Option]
    /// What stands there while none of them is on.
    var none = L("없음")
    let choose: (String) -> Void

    var body: some View {
        ValueMenu(text: options.first { $0.isOn }?.name ?? none) {
            Picker(name, selection: Binding(get: { options.first { $0.isOn }?.id ?? "" }, set: { choose($0) })) {
                ForEach(options) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.inline)
        }
        .accessibilityLabel(name)
        .accessibilityValue(options.first { $0.isOn }?.name ?? none)
    }
}

/// A line with a colour of one's own.
struct EditColourLine: View {
    let name: String
    @Binding var hex: String

    var body: some View {
        Line(name: name) { ColorPicker(name, selection: $hex.colour, supportsOpacity: false).labelsHidden() }
    }
}

extension Binding where Value == String {
    /// "#rrggbb" for the system's colour picker.
    var colour: Binding<Color> {
        Binding<Color>(get: { Color(hex: wrappedValue) }, set: { new in
            let c = new.resolve(in: EnvironmentValues())
            func part(_ v: Float) -> Int { Int((Swift.min(1, Swift.max(0, v)) * 255).rounded()) }
            let whole = part(c.red) << 16 | part(c.green) << 8 | part(c.blue)
            wrappedValue = "#" + String(format: "%06x", whole)
        })
    }
}

struct EditField: View {
    let prompt: String
    @Binding var text: String

    var body: some View {
        TextField(prompt, text: $text)
            .textFieldStyle(.plain)
            .type(.body)
            .submitLabel(.done)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Tokens.Colors.fill, in: RoundedRectangle(cornerRadius: Tokens.Radius.row))
    }
}

/// A picture from the person's own photos. The system shows them; the app sees only the chosen one.
struct EditOwnPhoto: View {
    let name: String
    let use: (Data) -> Void
    @State private var item: PhotosPickerItem?

    var body: some View {
        PhotosPicker(name, selection: $item, matching: .images)
            .buttonStyle(.quiet)
            .onChange(of: item) { _, new in
                guard let new else { return }
                Task {
                    let data = try? await new.loadTransferable(type: Data.self)
                    // Empty data ends in the model's sentence for a photo that cannot be opened.
                    use(data ?? Data())
                    item = nil
                }
            }
    }
}

/// A small picture that the model draws once; `key` names what it shows.
struct EditTile: View {
    let key: String
    let make: () -> (any CanvasImage)?
    @State private var image: CGImage?

    var body: some View {
        // The empty place decides the size, the picture fills it.
        Color.clear
            .overlay { if let image { Image(decorative: image, scale: 1).resizable().interpolation(.medium).scaledToFill() } }
            .clipped()
            .task(id: key) { image = make()?.bitmap }
    }
}

extension View {
    /// A small picture with round corners; the chosen one has a frame in the accent colour.
    func editCell(chosen: Bool) -> some View {
        clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.cell))
            .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.cell).strokeBorder(chosen ? Tokens.Colors.accent : .clear, lineWidth: 2.5))
            .contentShape(RoundedRectangle(cornerRadius: Tokens.Radius.cell))
    }
}
