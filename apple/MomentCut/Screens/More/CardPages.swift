import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// 카드
struct CardMakerPage: View {
    let model: CardMakerModel
    let finish: FinishModel
    private enum Format: Hashable { case png, pdf }
    @State private var format = Format.png

    var body: some View {
        MakerPage(head: L("카드"), isBroad: true) { preview } tray: { tray } action: {
            Button(L("카드 저장")) { Task { if format == .png { await model.savePNG() } else { await model.savePDF() } } }
                .buttonStyle(.main).disabled(model.work == .making)
        }
        .toolbar {
            BarEnd {
                Button(L("인쇄"), systemImage: "printer") { Task { await model.print() } }.labelStyle(.iconOnly).disabled(model.work == .making)
            }
        }
    }

    private var preview: some View {
        let size = model.design.kind.inches
        return MadePicture(image: model.preview?.bitmap)
            .aspectRatio(CGFloat(size.width / size.height), contentMode: .fit)
            .paper()
            .accessibilityElement()
            .accessibilityLabel("\(model.design.kind.name), \(model.page.name)")
            .accessibilityAddTraits(.isImage)
    }

    @ViewBuilder private var tray: some View {
        Line(name: L("종류")) {
            Segments(L("종류"), model.kinds.map { ($0, $0.name) }, value: Binding(get: { model.design.kind }, set: { model.choose($0) }))
        }
        Line(name: L("디자인")) {
            ValueMenu(text: model.design.template.name) {
                Picker(L("디자인"), selection: Binding(get: { model.design.tpl }, set: { id in model.templates.first { $0.id == id }.map { model.choose($0) } })) {
                    ForEach(model.templates) { Text($0.name).tag($0.id) }
                }
                .pickerStyle(.inline)
            }
        }
        Line(name: L("보이는 면")) {
            Segments(L("보이는 면"), [(0, L("앞")), (1, L("뒤"))], value: Binding(get: { model.side }, set: { model.show(side: $0) }))
        }
        ForEach(model.fields.filter { $0.side == model.side }) { field in
            MakerField(name: field.label, prompt: prompt(field), lines: field == .message ? 4 : 1, text: Binding(get: { model.text(field) }, set: { model.setText(field, $0) }))
        }
        Line(name: L("형식")) { Segments(L("형식"), [(.png, "PNG"), (.pdf, "PDF")], value: $format) }
        if case .failed(let text) = model.work { MakerNote(text: text, isProblem: true) }
    }

    private func prompt(_ field: CardField) -> String {
        let ready = model.placeholder(field)
        return ready.isEmpty ? field.label : ready
    }
}

/// 옷에 어울리는 색: try the suggestions on the strip, then take one.
struct OutfitMakerPage: View {
    let model: OutfitModel
    let finish: FinishModel
    /// "" is the frame as it was.
    @State private var picked = ""
    @State private var pictures: [String: CGImage] = [:]

    var body: some View {
        MakerPage(head: L("옷에 어울리는 색")) { preview } tray: { tray } action: { action }
            .task(id: model.state.isLoading) { await drawAll() }
    }

    private var ratio: Double { DrawingRoom.ratio(finish.session.frame) }
    private var schemes: [Outfit.Scheme] { model.state.value?.schemes ?? [] }
    private var scheme: Outfit.Scheme? { schemes.first { $0.id == picked } }

    private var preview: some View {
        ZStack {
            if let image = pictures[picked] {
                MadePicture(image: image).aspectRatio(ratio, contentMode: .fit).id(picked).transition(.opacity)
            } else {
                FinishedStrip(model: finish)
            }
        }
        .paper()
        .animation(Tokens.Motion.fade, value: picked)
        .accessibilityElement()
        .accessibilityLabel(L("완성한 네컷"))
        .accessibilityAddTraits(.isImage)
    }

    @ViewBuilder private var tray: some View {
        switch model.state {
        case .loading:
            HStack(spacing: Tokens.Space.m) { ProgressView().controlSize(.small); MakerNote(text: L("옷 색을 찾는 중이에요…")) }
        case .failed(let text, _):
            Text(text).type(.body).fixedSize(horizontal: false, vertical: true)
        case .ready(let found):
            Line(name: L("옷에서 찾은 색")) {
                HStack(spacing: Tokens.Space.s) {
                    ForEach(Array(found.colors.enumerated()), id: \.offset) { _, color in
                        Circle().fill(Color(hex: color.hex)).overlay(Circle().stroke(Tokens.Colors.line, lineWidth: 0.5)).frame(width: 28, height: 28).accessibilityLabel(color.name)
                    }
                }
            }
            HStack(spacing: 0) {
                ForEach(found.schemes) { scheme in
                    choice(scheme.id, OutfitModel.name(scheme))
                    Spacer(minLength: 0)
                }
                choice("", L("원래 색"))
            }
            if let scheme { MakerNote(text: OutfitModel.name(scheme) + " · " + OutfitModel.reason(scheme)) }
        }
        MakerNote(text: model.privacyText)
    }

    private func choice(_ id: String, _ name: String) -> some View {
        Button {
            picked = id
            if id.isEmpty, model.canRestore { model.restore() }
        } label: {
            MadePicture(image: pictures[id]).aspectRatio(ratio, contentMode: .fit).frame(height: 104).thumb(chosen: picked == id).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
        .accessibilityAddTraits(picked == id ? .isSelected : [])
    }

    @ViewBuilder private var action: some View {
        if case .failed = model.state {
            Button(L("완성으로")) { finish.closeSheet() }.buttonStyle(.main(.plain))
        } else if model.chosen != nil, model.chosen == picked {
            Button(L("완료")) { finish.closeSheet() }.buttonStyle(.main)
        } else {
            Button(L("이 색으로 바꾸기")) { if let scheme { model.apply(scheme) } }.buttonStyle(.main).disabled(scheme == nil)
        }
    }

    /// Each strip once; a tap then only changes which one shows.
    private func drawAll() async {
        guard !schemes.isEmpty, pictures.isEmpty else { return }
        pictures[""] = finish.picture(scale: 0.7).bitmap
        picked = schemes[0].id
        for scheme in schemes {
            await Task.yield()
            pictures[scheme.id] = model.preview(scheme, scale: 0.7).bitmap
        }
    }
}

/// 작년과 나란히 보기: a time capsule and the strip of today in one picture.
struct CompareMakerPage: View {
    let model: CapsuleCompareModel
    let finish: FinishModel

    var body: some View {
        MakerPage(head: L("작년과 나란히 보기"), isBroad: true) { preview } tray: {
            Text(model.title).type(.headline)
            if !model.noteText.isEmpty { MakerNote(text: model.noteText) }
            if model.state == .ready { Button(L("공유"), systemImage: "square.and.arrow.up") { Task { await model.share() } }.buttonStyle(.quiet).disabled(model.isSaving) }
        } action: { action }
        .task { await model.draw() }
    }

    @ViewBuilder private var preview: some View {
        if let picture = model.picture {
            MadePicture(image: picture.bitmap)
                .aspectRatio(CGFloat(picture.pixelWidth / max(1, picture.pixelHeight)), contentMode: .fit)
                .paper()
                .accessibilityElement()
                .accessibilityLabel(model.title)
                .accessibilityAddTraits(.isImage)
        } else if case .failed(let text) = model.state {
            Nothing(head: text) { Button(L("다시 시도")) { Task { await model.draw() } }.buttonStyle(.main(.plain)) }
        } else {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder private var action: some View {
        if model.isSaved {
            Button(L("또 1년 뒤에 담기")) { finish.sheet = .capsule(model.again()) }.buttonStyle(.main)
        } else {
            Button(L("사진 저장")) { Task { await model.save() } }.buttonStyle(.main).disabled(model.state != .ready || model.isSaving)
        }
    }
}
