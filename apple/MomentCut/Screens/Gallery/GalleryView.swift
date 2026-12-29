import MomentFeatures
import MomentServices
import SwiftUI

/// 갤러리: the photos, the albums, and what was made for others. A photo opens over the list and flies back to its place.
struct GalleryView: View {
    let model: GalleryModel
    @State private var part = Show.is("albums") ? Part.albums : Show.is("gifts") ? Part.gifts : Part.photos
    /// The photo whose albums are chosen.
    @State private var adding: GalleryPhoto?
    @Namespace private var space
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Part: Hashable { case photos, albums, gifts }

    var body: some View {
        ZStack {
            list.accessibilityHidden(isOpen)
            if let photo = model.openPhoto {
                PhotoScreen(model: model, photo: photo, space: space) { adding = photo }
                    .background(Tokens.Colors.paper.ignoresSafeArea())
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(reduceMotion ? Tokens.Motion.fade : Tokens.Motion.spring, value: model.openID)
        .animation(Tokens.Motion.fade, value: model.isSelecting)
        .toolbar {
            if place != .phone, canSelect {
                BarEnd { BarWords(L("고르기")) { model.startSelecting() } }
            }
        }
        #if os(iOS)
        .toolbarVisibility(place == .phone && !isOpen ? .hidden : .visible, for: .navigationBar)
        .toolbarVisibility(place == .phone && isOpen ? .hidden : .automatic, for: .tabBar)
        #endif
        .toolbarTitleDisplayMode(.inline)
        .sheet(item: $adding) { AddToAlbumSheet(albums: app.albums, photo: $0) }
        .modifier(AlbumEditing(isInFront: app.path(.gallery).isEmpty))
        .onAppear { if Show.is("album-add") { adding = model.photos.first } }
    }

    private var isOpen: Bool { model.openPhoto != nil }
    private var canSelect: Bool { part == .photos && model.state == .ready && !model.isSelecting && !isOpen }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(.horizontal, place.margin).padding(.top, place == .phone ? Tokens.Space.s : Tokens.Space.m).padding(.bottom, Tokens.Space.l)
            Group {
                switch part {
                case .photos: PhotosPart(model: model, space: space) { adding = $0 }
                case .albums: AlbumsPart(albums: app.albums)
                case .gifts: GiftsList(model: app.gifts)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Tokens.Space.l) { headline; Spacer(minLength: 0); choices }
            VStack(alignment: .leading, spacing: Tokens.Space.s) { headline; choices }
        }
    }
    private var headline: some View { Title(model.isSelecting ? model.countText : L("갤러리")) }

    @ViewBuilder private var choices: some View {
        if model.isSelecting {
            HStack(spacing: Tokens.Space.l) {
                Button(model.isAllSelected ? L("모두 해제") : L("모두 고르기")) { model.toggleAll() }
                Button(L("완료")) { model.endSelecting() }
            }
            .buttonStyle(.quiet)
        } else {
            Segments(L("갤러리"), [(Part.photos, L("사진")), (Part.albums, L("앨범")), (Part.gifts, L("선물"))], value: $part)
        }
    }
}

/// The page of 선물 when something opens it directly, for example the note about time capsules.
struct GiftsView: View {
    let model: GiftsModel
    @Environment(\.place) private var place

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.m) {
            Title(L("선물")).padding(.horizontal, place.margin)
            GiftsList(model: model)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .toolbarTitleDisplayMode(.inline)
    }
}
