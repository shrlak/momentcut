import MomentFeatures
import MomentServices
import SwiftUI

/// 고르기: tap the photos in the order they go into the strip.
struct PickView: View {
    let model: ShootModel
    let pick: PickModel
    @Environment(\.place) private var place
    @Environment(\.isUpright) private var isUpright

    var body: some View {
        Arranged(title: pick.title) { phone } wide: { wide }
            .toolbar {
                BarStart {
                    Button(L("카메라로"), systemImage: "chevron.left") { Task { await model.backToCamera() } }.labelStyle(.iconOnly)
                }
                BarEnd {
                    Menu(L("한 번에 고르기"), systemImage: "ellipsis") {
                        if place == .phone || isUpright { quick }
                        Button(L("전부 다시 찍기"), systemImage: "arrow.counterclockwise", role: .destructive) { Task { await pick.retakeAll() } }
                    }
                }
            }
    }

    private var phone: some View {
        VStack(spacing: Tokens.Space.xl) {
            strip.frame(maxHeight: .infinity)
            VStack(alignment: .leading, spacing: Tokens.Space.m) {
                if !isUpright { Text(pick.title).type(.label).contentTransition(.opacity).animation(Tokens.Motion.fade, value: pick.title) }
                photos(columns: pick.photos.count > 8 ? 5 : 4, space: isUpright ? 12 : 8)
            }
            next
        }
        .padding(.horizontal, place.margin)
        .padding(.top, Tokens.Space.l)
        .padding(.bottom, Tokens.Space.m)
    }

    private var wide: some View {
        Stage {
            VStack(alignment: .leading, spacing: Tokens.Space.m) {
                Title(pick.title).animation(Tokens.Motion.fade, value: pick.title)
                Spacer(minLength: 0)
                HStack(spacing: 20) { quick }.buttonStyle(.quiet)
            }
        } middle: { strip } trail: {
            VStack(spacing: Tokens.Space.xl) {
                // All of them are seen at once: where there is less height, each picture gets a little lower.
                GeometryReader { room in
                    let columns = pick.photos.count > 8 ? 3 : 2, rows = CGFloat((pick.photos.count + columns - 1) / columns), space: CGFloat = 12
                    let width = (room.size.width - space * CGFloat(columns - 1)) / CGFloat(columns), height = (room.size.height - space * (rows - 1)) / rows
                    photos(columns: columns, space: space, shape: height > 0 ? min(max(4 / 3, width / height), 2.4) : 4 / 3)
                }
                next
            }
        }
    }

    private var strip: some View { model.session.view(model.session.chosenShots).paper().accessibilityLabel(pick.note) }

    private var next: some View {
        Button(pick.isShort ? L("더 찍기") : L("꾸미기")) { if pick.isShort { Task { await pick.shootMore() } } else { pick.goOn() } }
            .buttonStyle(.main).disabled(!pick.isShort && !pick.canGoOn)
    }

    @ViewBuilder private var quick: some View {
        Button(pick.firstName) { pick.chooseFirst() }
        Button(L("랜덤")) { pick.chooseRandom() }
        Button(L("지우기")) { pick.clear() }.disabled(pick.missing == pick.needed)
    }

    private func photos(columns: Int, space: CGFloat, shape: CGFloat = 4 / 3) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: space), count: columns), spacing: space) {
            ForEach(pick.photos) { photo in
                Button { pick.toggle(photo) } label: {
                    PhotoView(image: photo.shot.image)
                        .aspectRatio(shape, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.cell))
                        .overlay(alignment: .topTrailing) {
                            if let place = photo.place {
                                Text(verbatim: "\(place)").type(.small).fontWeight(.semibold).monospacedDigit().foregroundStyle(Tokens.Colors.onAccent)
                                    .frame(minWidth: 24, minHeight: 24).background(Tokens.Colors.accent, in: Circle()).padding(6)
                                    .contentTransition(.numericText()).transition(.scale.combined(with: .opacity))
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: Tokens.Radius.cell))
                }
                .buttonStyle(.plain)
                .contextMenu { Button(L("이 컷만 다시"), systemImage: "arrow.counterclockwise") { Task { await pick.retake(photo) } } }
                .accessibilityLabel(photo.spoken)
                .accessibilityAddTraits(photo.place == nil ? [] : .isSelected)
            }
        }
        .animation(Tokens.Motion.spring, value: model.session.chosen)
        .sensoryFeedback(.selection, trigger: model.session.chosen)
    }
}
