import Foundation
import MomentEngine
import MomentFeatures
import MomentServices
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

// The pickers, sliders and colours that several tools share.

/// 사진 고르기, and a file where see-through pictures matter.
struct StudioPicker: View {
    let isBusy: Bool
    var withFiles = false
    let take: (Data) async -> Void
    @State private var photo: PhotosPickerItem?
    @State private var picksFile = false

    var body: some View {
        HStack(spacing: Tokens.Space.l) {
            if isBusy { ProgressView().controlSize(.small) }
            if withFiles { Button(L("파일")) { picksFile = true } }
            PhotosPicker(selection: $photo, matching: .images) { Text(L("사진 고르기")) }
        }
        .buttonStyle(.quiet)
        .disabled(isBusy)
        .onChange(of: photo) {
            guard let picked = photo else { return }
            photo = nil
            Task { if let data = try? await picked.loadTransferable(type: Data.self) { await take(data) } }
        }
        .fileImporter(isPresented: $picksFile, allowedContentTypes: [.image]) { result in
            if case .success(let url) = result { Task { if let data = await readChosenFile(url) { await take(data) } } }
        }
    }
}

struct StudioSliders: View {
    let model: StudioModel
    let sliders: [StudioModel.Slider]

    var body: some View {
        ForEach(sliders, id: \.self) { slider in
            ValueSlider(name: slider.name, value: Binding(get: { model.value(slider) }, set: { model.set(slider, to: $0) }), range: slider.range) { model.holds($0) }
                .accessibilityValue(model.valueText(slider))
        }
    }
}

/// The ready colours and the system's picker, sideways.
struct StudioSwatches: View {
    let model: StudioModel
    let colour: StudioModel.Colour
    let isOn: Bool
    @Environment(\.place) private var place

    var body: some View {
        ScrollView(.horizontal) {
            Colours(colours: StudioModel.swatches, chosen: isOn ? model.value(colour) : nil, own: studioColour(model, colour)) { model.set(colour, to: $0) }
        }
        .scrollIndicators(.never)
        .scrollClipDisabled(place == .phone)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(colour.name)
    }
}

struct StudioColourLine: View {
    let model: StudioModel
    let colour: StudioModel.Colour

    var body: some View {
        Line(name: colour.name) { ColorPicker(colour.name, selection: studioColour(model, colour), supportsOpacity: false).labelsHidden() }
    }
}

/// A colour of the frame for the system's colour picker.
@MainActor func studioColour(_ model: StudioModel, _ colour: StudioModel.Colour) -> Binding<Color> {
    Binding(get: { Color(hex: model.value(colour)) }, set: { new in
        let parts = new.resolve(in: EnvironmentValues())
        func byte(_ part: Float) -> Int { Int((min(1, max(0, part)) * 255).rounded()) }
        model.set(colour, to: String(format: "#%02x%02x%02x", byte(parts.red), byte(parts.green), byte(parts.blue)))
    })
}
