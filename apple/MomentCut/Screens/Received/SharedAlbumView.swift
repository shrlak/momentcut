import MomentFeatures
import MomentServices
import SwiftUI

/// The album of an event, opened from its link.
struct SharedAlbumView: View {
    let model: SharedAlbumModel
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        ZStack {
            if case .failed(let title, let text, let canRetry) = model.state {
                ReceivedProblem(title: title, text: text, retry: canRetry ? { Task { await model.load() } } : nil)
            } else {
                NavigationStack { page.background(Tokens.Colors.paper) }
                if model.viewer.current != nil { AlbumPhotoView(model: model).transition(.opacity) }
                if model.slideshow.current != nil { AlbumSlidesView(model: model).transition(.opacity) }
            }
        }
        .animation(Tokens.Motion.fade, value: model.viewer.current == nil)
        .animation(Tokens.Motion.fade, value: model.slideshow.current)
        .task { if model.state == .loading { await model.load() } }
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.l) {
            VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                Title(model.title)
                NoteText(model.line)
            }
            .padding(.horizontal, place.margin)
            content
        }
        .toolbar {
            ToolbarItem(placement: .navigation) { Button(L("닫기"), systemImage: "xmark") { Task { await app.closeCover() } }.labelStyle(.iconOnly) }
            BarEnd {
                Menu(L("더 보기"), systemImage: "ellipsis") {
                    Button(L("모두 사진 앱에 저장"), systemImage: "square.and.arrow.down") { Task { await model.saveAllToPhotos() } }
                    Button(L("모두 저장 (ZIP)"), systemImage: "doc.zipper") { Task { await model.saveZip() } }
                    Button(L("슬라이드쇼"), systemImage: "play.rectangle") { model.slideshow.start() }
                }
                .disabled(model.photos.isEmpty || model.saving != nil)
            }
        }
        .toolbarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var content: some View {
        if model.state == .loading {
            ProgressView().controlSize(.large).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if model.photos.isEmpty {
            Nothing(head: L("아직 사진이 없어요"), text: model.emptyText) { Button(L("새로고침")) { Task { await model.load() } }.buttonStyle(.main) }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Space.xl) {
                    if let saving = model.saving {
                        ProgressView(value: Double(saving.done), total: Double(max(1, saving.total))) {
                            Text(L("{0}장 중 {1}장을 받았어요", saving.total, saving.done)).type(.small).foregroundStyle(Tokens.Colors.ink2)
                        }
                        .tint(Tokens.Colors.accent)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: place == .phone ? 72 : 88), spacing: Tokens.Space.l, alignment: .top)], spacing: Tokens.Space.l) {
                        ForEach(model.photos) { cell($0) }
                    }
                    Text(model.footer).type(.small).foregroundStyle(Tokens.Colors.ink2)
                }
                .padding(.horizontal, place.margin)
                .padding(.bottom, Tokens.Space.xl)
            }
            .refreshable { await model.load() }
        }
    }

    private func cell(_ photo: OnlineAlbumService.Photo) -> some View {
        Button { model.viewer.open(photo.id) } label: { SharedPhoto(model: model, photo: photo, side: StoredPicture.thumb).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .contextMenu { Button(L("사진 저장"), systemImage: "square.and.arrow.down") { Task { await model.save(photo) } } }
            .accessibilityLabel(model.label(photo))
    }
}

private struct SharedPhoto: View {
    let model: SharedAlbumModel
    let photo: OnlineAlbumService.Photo
    var side = 1800

    var body: some View {
        let id = photo.id, model = model
        StoredPicture(key: "shared \(model.id) \(id)", ratio: CGFloat(max(1, photo.width)) / CGFloat(max(1, photo.height)), side: side) {
            guard let file = try? await model.picture(id) else { return nil }
            return try? Data(contentsOf: file)
        }
    }
}

/// One photo of the album, with the ones before and after it.
private struct AlbumPhotoView: View {
    let model: SharedAlbumModel
    @Environment(\.place) private var place
    private var photo: OnlineAlbumService.Photo? { model.photos.first { $0.id == model.viewer.current } }

    var body: some View {
        NavigationStack {
            VStack(spacing: Tokens.Space.l) {
                ZStack { if let photo { SharedPhoto(model: model, photo: photo).paper().id(photo.id).transition(.opacity) } }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 20).onEnded { move in
                        let x = move.predictedEndTranslation.width, y = move.predictedEndTranslation.height
                        if abs(x) > abs(y), abs(x) > 100 { x < 0 ? model.viewer.next() : model.viewer.previous() } else if y > 160 { model.viewer.close() }
                    })
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(model.viewer.caption)
                    .accessibilityAddTraits(.isImage)
                HStack {
                    Button(L("이전 사진"), systemImage: "chevron.left") { model.viewer.previous() }.disabled(!model.viewer.hasPrevious)
                    Spacer()
                    Text(model.viewer.caption).type(.label).monospacedDigit().contentTransition(.numericText())
                    Spacer()
                    Button(L("다음 사진"), systemImage: "chevron.right") { model.viewer.next() }.disabled(!model.viewer.hasNext)
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.quiet)
                Button(L("사진 저장")) { if let photo { Task { await model.save(photo) } } }.buttonStyle(.main)
            }
            .frame(maxWidth: place == .phone ? .infinity : 420)
            .padding(place.margin)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Tokens.Colors.paper)
            .animation(Tokens.Motion.fade, value: model.viewer.current)
            .toolbar { ToolbarItem(placement: .navigation) { Button(L("앨범"), systemImage: "chevron.left") { model.viewer.close() }.labelStyle(.iconOnly) } }
        }
    }
}

/// Every photo in turn, on black. A tap ends it.
private struct AlbumSlidesView: View {
    let model: SharedAlbumModel
    private var photo: OnlineAlbumService.Photo? { model.photos.first { $0.id == model.slideshow.current } }

    var body: some View {
        Button { model.slideshow.stop() } label: {
            ZStack {
                Tokens.Colors.film.ignoresSafeArea()
                if let photo { SharedPhoto(model: model, photo: photo).padding(Tokens.Space.xl).id(photo.id).transition(.opacity) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("슬라이드쇼 끝내기"))
        .onDisappear { model.slideshow.stop() }
    }
}
