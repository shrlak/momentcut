import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

/// 사진: filter, light and what is behind the people. The photo is chosen on the strip.
struct EditPhotoTray: View {
    @Bindable var model: EditModel
    private enum Window: String, Identifiable { case spare, order; var id: String { rawValue } }
    @State private var window: Window?
    @Environment(\.place) private var place

    var body: some View {
        VStack(spacing: place == .phone ? 6 : Tokens.Space.m) {
            Segments(L("사진"), EditModel.PhotoPart.allCases.map { ($0, $0.name) }, value: $model.photoPart, full: true)
            ZStack(alignment: .top) {
                switch model.photoPart {
                case .filter: filter
                case .adjust: adjust
                case .background: EditPhotoBackground(model: model)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .sheet(item: $window) { window in
            switch window {
            case .spare: EditSpareSheet(model: model)
            case .order: EditOrderSheet(model: model)
            }
        }
    }

    // MARK: 필터

    private var filter: some View {
        EditScroll(spacing: Tokens.Space.xs) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 10) { ForEach(model.filters) { filterButton($0) } }
            }
            .scrollIndicators(.never)
            .contentMargins(.horizontal, place == .phone ? place.margin : 0, for: .scrollContent)
            .padding(.horizontal, place == .phone ? -place.margin : 0)
            .padding(.vertical, place == .phone ? 6 : 10)
            HStack(spacing: 0) {
                Button(L("다시 찍기"), systemImage: "camera") { Task { await model.retakePhoto() } }.disabled(model.selectedPhoto == nil)
                Spacer(minLength: 0)
                Button(L("바꾸기"), systemImage: "photo.on.rectangle.angled") { window = .spare }.disabled(model.selectedPhoto == nil)
                Spacer(minLength: 0)
                Button(L("순서"), systemImage: "arrow.up.and.down.and.arrow.left.and.right") { window = .order }
            }
            .buttonStyle(.quiet)
        }
    }
    /// Names the photo that the filters are shown with.
    private var shown: String {
        let photos = model.session.photos, place = model.selectedPhoto ?? 0
        return photos.indices.contains(place) ? photos[place].id.uuidString : ""
    }
    private func filterButton(_ option: EditModel.Option) -> some View {
        Button { model.choose(filter: option.id) } label: {
            VStack(spacing: 6) {
                EditTile(key: "\(option.id) \(shown)") { model.tile(filter: option.id) }
                    .frame(width: 83, height: place == .phone ? 62 : 72)
                    .editCell(chosen: option.isOn)
                Text(option.name).type(.small).foregroundStyle(option.isOn ? Tokens.Colors.ink : Tokens.Colors.ink2).lineLimit(1).minimumScaleFactor(0.8).frame(width: 83)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(option.name)
        .accessibilityAddTraits(option.isOn ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { model.choose(filter: option.id) }
    }

    // MARK: 보정

    private var adjust: some View {
        EditScroll(spacing: Tokens.Space.xs) {
            ValueSlider(name: L("피부"), value: $model.skin, range: EditModel.skinRange, editing: slid)
            ValueSlider(name: L("밝기"), value: $model.brightness, range: EditModel.lightRange, editing: slid)
            ValueSlider(name: L("대비"), value: $model.contrast, range: EditModel.lightRange, editing: slid)
            if model.isAdjusted {
                Button(L("보정 처음으로")) { model.resetAdjust() }.buttonStyle(.quiet).transition(.opacity)
            }
        }
        .animation(Tokens.Motion.fade, value: model.isAdjusted)
    }
    private func slid(_ isDown: Bool) { if !isDown { model.endStep() } }
}

/// 배경 of a photo: places behind the people.
private struct EditPhotoBackground: View {
    let model: EditModel
    @Environment(\.place) private var place

    var body: some View {
        let all = model.photoBackgrounds
        VStack(alignment: .leading, spacing: place == .phone ? 4 : Tokens.Space.m) {
            EditScroll {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    ForEach(all.filter { $0.id != "none" && $0.id != "blur" }) { sceneButton($0) }
                }
            }
            .frame(maxHeight: place == .phone ? .infinity : 200)
            if let status = model.backgroundStatus { note(status) }
            HStack(spacing: 0) {
                word(L("원래대로"), isOn: isOn("none", all)) { choose("none") }
                Spacer(minLength: 0)
                word(L("흐리게"), isOn: isOn("blur", all)) { choose("blur") }
                Spacer(minLength: 0)
                EditOwnPhoto(name: L("내 사진")) { data in Task { await model.choose(backdrop: data) } }
                    .foregroundStyle(model.usesBackdrop ? Tokens.Colors.accent : Tokens.Colors.ink)
            }
        }
        .animation(Tokens.Motion.fade, value: model.backgroundStatus)
    }
    private func isOn(_ id: String, _ all: [EditModel.Option]) -> Bool { all.contains { $0.id == id && $0.isOn } }
    private func choose(_ id: String) { Task { await model.choose(photoBackground: id) } }

    private func word(_ text: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(text, action: action).buttonStyle(.quiet)
            .foregroundStyle(isOn ? Tokens.Colors.accent : Tokens.Colors.ink)
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }
    private func sceneButton(_ option: EditModel.Option) -> some View {
        Button { choose(option.id) } label: {
            EditTile(key: option.id) { sceneCanvas(option.id, 200, 130) }
                .frame(height: place == .phone ? 46 : 60)
                .editCell(chosen: option.isOn)
        }
        .buttonStyle(.plain)
        .help(option.name)
        .accessibilityLabel(option.name)
        .accessibilityAddTraits(option.isOn ? .isSelected : [])
    }
    private func note(_ status: EditModel.BackgroundStatus) -> some View {
        HStack(spacing: Tokens.Space.s) {
            if status == .searching { ProgressView().controlSize(.small) }
            Text(status.text).type(.small).foregroundStyle(Tokens.Colors.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .onChange(of: status, initial: true) { AccessibilityNotification.Announcement(status.text).post() }
    }
}

/// 바꾸기: the shots that are not on the strip.
private struct EditSpareSheet: View {
    let model: EditModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group { if model.spareShots.isEmpty { nothing } else { shots } }
                .sheetBar(L("사진 바꾸기")) { dismiss() }
        }
        .modifier(SheetSize(width: 460, height: 420, phone: [.medium, .large]))
    }
    private var nothing: some View {
        Nothing(head: L("남은 사진이 없어요"), text: L("이 사진만 다시 찍을 수 있어요.")) {
            Button(L("다시 찍기")) { dismiss(); Task { await model.retakePhoto() } }.buttonStyle(.main)
        }
    }
    private var shots: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: Tokens.Space.m)], spacing: Tokens.Space.m) {
                ForEach(model.spareShots, id: \.self) { shot in
                    Button { model.replacePhoto(with: shot); dismiss() } label: {
                        PhotoView(image: model.session.shots[shot].image).aspectRatio(4 / 3, contentMode: .fit).editCell(chosen: false)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("{0}번째 컷", shot + 1))
                }
            }
            .padding(Tokens.Space.xl)
        }
    }
}

/// 순서: the photos as a list that is sorted by dragging, the way lists are sorted everywhere in the system.
private struct EditOrderSheet: View {
    let model: EditModel
    @Environment(\.place) private var place
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(model.session.chosen.enumerated()), id: \.element) { place, _ in row(place) }
                    .onMove { from, to in
                        guard let old = from.first else { return }
                        model.movePhoto(from: old, to: to > old ? to - 1 : to)
                    }
                    .listRowSeparator(.hidden)
            }
            .listStyle(.plain)
            #if os(iOS)
            .environment(\.editMode, .constant(.active))
            #endif
            .sheetBar(L("사진 순서")) { dismiss() }
        }
        .modifier(SheetSize(width: 420, height: height, phone: [.height(height), .large]))
    }
    private var height: CGFloat { min(660, CGFloat(model.session.chosen.count) * (place == .mac ? 72 : 84) + 92) }
    private func row(_ place: Int) -> some View {
        HStack(spacing: Tokens.Space.l) {
            EditTile(key: "\(model.session.chosen[place]) \(model.session.frame.filter)") { model.photo(place) }.frame(width: 80, height: 60).editCell(chosen: false)
            Text(EditModel.name(photo: place)).type(.body)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
