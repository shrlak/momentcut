import MomentFeatures
import MomentServices
import SwiftUI

/// 갤러리 › 사진: every day with its strips, all of one height.
struct PhotosPart: View {
    let model: GalleryModel
    let space: Namespace.ID
    let add: (GalleryPhoto) -> Void
    @State private var width: CGFloat = 0
    @State private var position = ScrollPosition(edge: .top)
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        switch model.state {
        case .ready: days
        case .empty:
            Nothing(head: L("아직 사진이 없어요"), text: L("찍은 네컷이 이곳에 모여요.")) {
                VStack(spacing: Tokens.Space.s) {
                    Button(L("촬영 시작")) { app.select(.shoot) }.buttonStyle(.main)
                    earlier
                }
            }
        case .unreadable:
            Nothing(head: L("갤러리를 열지 못했어요"), text: L("사진은 그대로 있어요. 잠시 뒤 다시 열어 주세요.")) {
                Button(L("다시 시도")) { model.reload() }.buttonStyle(.main)
            }
        }
    }

    private var days: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let note = app.capsules.note { CapsuleNote(title: note.title, text: note.text) { app.openCapsuleNote() } }
                let lines = lines
                ForEach(lines) { line in lineView(line, isFirst: line.id == lines.first?.id) }
                about.padding(.top, Tokens.Space.xxl)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .padding(.horizontal, place.margin)
            .padding(.bottom, Tokens.Space.xl)
        }
        .scrollPosition($position)
        .onChange(of: app.scrollsToTop) { withAnimation(Tokens.Motion.spring) { position.scrollTo(edge: .top) } }
        .safeAreaInset(edge: .bottom) { if model.isSelecting { SelectionBar(model: model) } }
        .sensoryFeedback(.selection, trigger: model.selection)
    }

    /// Four strips beside each other on iPhone, strips of a fixed size on wide screens.
    private var measure: PhotoLines {
        switch place {
        case .phone:
            let strip = max(40, (width - 3 * 16) / 4)
            return PhotoLines(strip: CGSize(width: strip, height: strip * 3), gap: 16, dayGap: nil)
        case .wide: return PhotoLines(strip: CGSize(width: 82, height: 246), gap: 24, dayGap: 56)
        case .mac: return PhotoLines(strip: CGSize(width: 88, height: 264), gap: 24, dayGap: 56)
        }
    }
    private var lines: [PhotoLines.Line] { width > 0 ? measure.lines(model.sections, width: width) { model.heading($0) } : [] }

    private func lineView(_ line: PhotoLines.Line, isFirst: Bool) -> some View {
        HStack(alignment: .top, spacing: measure.dayGap ?? 0) {
            ForEach(line.parts) { part in
                VStack(alignment: .leading, spacing: Tokens.Space.m) {
                    if let title = part.title { dayTitle(title, isFirst: isFirst && part.id == line.id) }
                    HStack(alignment: .top, spacing: measure.gap) {
                        ForEach(part.photos) { photo in
                            PhotoCell(model: model, photo: photo, size: measure.size(photo), space: space) { add(photo) }
                        }
                    }
                }
            }
        }
        // Letters with marks above them, as in Thai, reach over their line, and the list cuts what stands over its edge.
        .padding(.top, line.startsDay ? (isFirst ? (AppFonts.hasLetters ? 0 : 4) : 28) : measure.gap)
    }

    private func dayTitle(_ title: String, isFirst: Bool) -> some View {
        HStack {
            Text(title).type(.label).accessibilityAddTraits(.isHeader)
            if isFirst, place == .phone, !model.isSelecting {
                Spacer(minLength: Tokens.Space.s)
                Button(L("고르기")) { model.startSelecting() }.type(.label).foregroundStyle(Tokens.Colors.ink2).buttonStyle(.plain)
                    .contentShape(Rectangle().inset(by: -12))
            }
        }
        .frame(width: isFirst && place == .phone ? width : nil, alignment: .leading)
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xs) {
            earlier
            Text(model.accountText)
            Text(model.storageText)
        }
        .type(.small)
        .foregroundStyle(Tokens.Colors.ink2)
        .frame(maxWidth: 520, alignment: .leading)
    }

    /// Photos from before the login can move into the gallery of the account.
    @ViewBuilder private var earlier: some View {
        if model.localPhotoCount > 0 {
            Button(L("로그인 전에 찍은 사진 {0}장 가져오기", model.localPhotoCount)) { model.moveLocalPhotos() }.buttonStyle(.quiet).foregroundStyle(Tokens.Colors.ink)
        }
    }
}

/// Which photos stand in which line. Only sizes; the days come from the model.
struct PhotoLines {
    struct Part: Identifiable { let id: String, title: String?, photos: [GalleryPhoto] }
    struct Line: Identifiable {
        var parts: [Part]
        /// Every day of this line is complete, so another short day may follow.
        let isWhole: Bool
        var id: String { parts.first?.id ?? "" }
        var startsDay: Bool { parts.first?.title != nil }
    }
    let strip: CGSize
    let gap: CGFloat
    /// Space between two days in one line; nil: every day has its own line.
    let dayGap: CGFloat?

    /// A strip has the full height; a square or wide picture is at most as wide as two strips.
    func size(_ photo: GalleryPhoto) -> CGSize {
        let height = min(strip.height, (2 * strip.width + gap) / photo.ratio)
        return CGSize(width: height * photo.ratio, height: height)
    }

    func lines(_ days: [GalleryModel.Section], width: CGFloat, title: (GalleryModel.Section) -> String) -> [Line] {
        var out: [Line] = [], used: CGFloat = 0
        for day in days {
            var rows: [[GalleryPhoto]] = [], x: CGFloat = 0
            for photo in day.photos {
                let next = size(photo).width
                if rows.isEmpty || x + gap + next > width + 0.5 { rows.append([photo]); x = next } else { rows[rows.count - 1].append(photo); x += gap + next }
            }
            let parts: [Part] = rows.enumerated().map { Part(id: "\(day.id) \($0.offset)", title: $0.offset == 0 ? title(day) : nil, photos: $0.element) }
            // The title needs room too.
            x = max(x, 150)
            if let dayGap, parts.count == 1, let last = out.last, last.isWhole, used + dayGap + x <= width {
                out[out.count - 1].parts += parts
                used += dayGap + x
            } else {
                out += parts.map { Line(parts: [$0], isWhole: parts.count == 1) }
                used = x
            }
        }
        return out
    }
}

private struct PhotoCell: View {
    let model: GalleryModel
    let photo: GalleryPhoto
    let size: CGSize
    let space: Namespace.ID
    let add: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button { model.open(photo.id) } label: {
            picture
                .frame(width: size.width, height: size.height)
                .overlay(alignment: .bottomTrailing) { if model.isSelecting { mark } }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(L("앨범에 넣기"), systemImage: "book", action: add)
            Button(L("사진 저장"), systemImage: "square.and.arrow.down") { Task { await model.save(photo.id) } }
            Button(L("공유"), systemImage: "square.and.arrow.up") { Task { await model.share(photo.id) } }
            Button(L("고르기"), systemImage: "checkmark.circle") { model.startSelecting(); model.toggle(photo.id) }
            Button(L("지우기"), systemImage: "trash", role: .destructive) { Task { await model.delete(photo.id) } }
        }
        .accessibilityLabel(model.label(photo))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var isChosen: Bool { model.selection.contains(photo.id) }

    /// The place is empty while the photo is open, and only then do both share one name: so it flies from here and back.
    @ViewBuilder private var picture: some View {
        if model.openID == photo.id {
            Color.clear
        } else {
            StoredPicture(file: model.thumbnailURL(photo), ratio: photo.ratio, side: StoredPicture.thumb)
                .matchedGeometryEffect(id: model.openID == nil && !reduceMotion ? photo.id : "place " + photo.id, in: space)
                .overlay(Rectangle().stroke(Tokens.Colors.line, lineWidth: 0.5))
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(isChosen ? Tokens.Colors.accent : .clear, lineWidth: 2).padding(-3))
        }
    }

    private var mark: some View {
        Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 22, weight: .medium))
            .symbolRenderingMode(.palette)
            .foregroundStyle(isChosen ? Tokens.Colors.onAccent : .white, isChosen ? Tokens.Colors.accent : .white)
            .shadow(color: .black.opacity(isChosen ? 0 : 0.4), radius: 2)
            .padding(6)
            .accessibilityHidden(true)
    }
}

/// What can be done with the chosen photos.
private struct SelectionBar: View {
    let model: GalleryModel
    @Environment(\.place) private var place

    var body: some View {
        HStack(spacing: Tokens.Space.l) {
            Button(L("공유"), systemImage: "square.and.arrow.up") { Task { await model.shareSelected() } }.buttonStyle(.quiet)
            Button(L("지우기"), systemImage: "trash", role: .destructive) { Task { await model.deleteSelected() } }.buttonStyle(.quiet).foregroundStyle(Tokens.Colors.danger)
            Button(L("사진 저장")) { Task { await model.saveSelected() } }.buttonStyle(.main)
        }
        .disabled(model.selection.isEmpty || model.isBusy)
        .frame(maxWidth: 520)
        .padding(.horizontal, place.margin)
        .padding(.vertical, Tokens.Space.m)
        .frame(maxWidth: .infinity)
        .background(Tokens.Colors.paper.ignoresSafeArea())
    }
}

/// An open time capsule waits.
private struct CapsuleNote: View {
    let title: String
    let text: String
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: Tokens.Space.m) {
                Image(systemName: "hourglass").foregroundStyle(Tokens.Colors.accent)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).type(.label)
                    Text(text).type(.small).foregroundStyle(Tokens.Colors.ink2).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.bottom, Tokens.Space.l)
    }
}
