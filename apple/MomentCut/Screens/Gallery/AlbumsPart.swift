import MomentFeatures
import MomentServices
import SwiftUI

/// 갤러리 › 앨범: each album shows its first photo.
struct AlbumsPart: View {
    let albums: AlbumsModel
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        if albums.items.isEmpty {
            Nothing(head: L("아직 앨범이 없어요"), text: L("같은 친구나 커플끼리 찍은 네컷을 모아 보세요.")) {
                Button(L("새 앨범")) { Task { await albums.newAlbum() } }.buttonStyle(.main)
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 28) {
                        ForEach(albums.items) { cell($0) }
                    }
                    Button(L("새 앨범"), systemImage: "plus") { Task { await albums.newAlbum() } }.buttonStyle(.quiet)
                }
                .padding(.horizontal, place.margin)
                .padding(.bottom, Tokens.Space.xl)
            }
        }
    }

    private var columns: [GridItem] {
        place == .phone ? Array(repeating: GridItem(.flexible(), spacing: Tokens.Space.l, alignment: .topLeading), count: 3)
            : [GridItem(.adaptive(minimum: 124, maximum: 150), spacing: Tokens.Space.xl, alignment: .topLeading)]
    }

    private func cell(_ item: AlbumsModel.Item) -> some View {
        Button { app.show(.album(item.id)) } label: {
            VStack(alignment: .leading, spacing: Tokens.Space.s) {
                AlbumFront(albums: albums, item: item).frame(maxHeight: place == .phone ? 234 : place == .wide ? 246 : 264, alignment: .bottomLeading)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.album.name).type(.label)
                    Text(L("사진 {0}장", item.count)).type(.small).foregroundStyle(Tokens.Colors.ink2)
                }
                .lineLimit(2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(L("앨범 고치기"), systemImage: "pencil") { Task { await albums.edit(item.id) } }
            Button(L("앨범 지우기"), systemImage: "trash", role: .destructive) { Task { await albums.delete(item.id) } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.label)
        .accessibilityAddTraits(.isButton)
    }
}

/// The first photo of an album; an empty one shows its symbol on the shape of a strip.
struct AlbumFront: View {
    let albums: AlbumsModel
    let item: AlbumsModel.Item

    var body: some View {
        ZStack {
            if let photo = item.first {
                StoredPicture(file: albums.library.thumbnailURL(photo), ratio: photo.ratio, side: StoredPicture.thumb)
            } else {
                Rectangle().fill(Tokens.Colors.fill).aspectRatio(1 / 3, contentMode: .fit)
                    .overlay { Text(item.album.emoji).font(.title).minimumScaleFactor(0.3) }
            }
        }
        .overlay(Rectangle().stroke(Tokens.Colors.line, lineWidth: 0.5))
        .accessibilityHidden(true)
    }
}

/// 앨범에 넣기: a tick for each album. Every tap counts at once.
struct AddToAlbumSheet: View {
    let albums: AlbumsModel
    let photo: GalleryPhoto
    /// What needs another window first (a plan, a new album) goes on after this one has closed.
    @State private var afterwards: (@MainActor () async -> Void)?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.place) private var place

    var body: some View {
        NavigationStack {
            List {
                Group {
                    ForEach(albums.items) { row($0) }
                    Button { later { await albums.newAlbum(with: photo.id) } } label: {
                        HStack(spacing: Tokens.Space.l) { Image(systemName: "plus").frame(width: 20); Text(L("새 앨범")).type(.body); Spacer(minLength: 0) }
                            .frame(minHeight: place.row).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Tokens.Colors.raised)
            .sheetBar(L("앨범에 넣기")) { dismiss() }
        }
        .modifier(SheetSize(width: 420, height: 380))
        .presentationDetents([.medium, .large])
        .sensoryFeedback(.selection, trigger: albums.items.map(\.count))
        .onDisappear { if let afterwards { Task { await afterwards() } } }
    }

    private func later(_ work: @escaping @MainActor () async -> Void) { afterwards = work; dismiss() }

    private func row(_ item: AlbumsModel.Item) -> some View {
        let isIn = albums.contains(photo.id, in: item.id)
        return Button {
            if albums.isLocked, !isIn { later { await albums.toggle(photo.id, in: item.id) } } else { Task { await albums.toggle(photo.id, in: item.id) } }
        } label: {
            HStack(spacing: Tokens.Space.l) {
                AlbumFront(albums: albums, item: item).frame(width: 20, height: 44)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.album.name).type(.body)
                    Text(L("사진 {0}장", item.count)).type(.small).foregroundStyle(Tokens.Colors.ink2).contentTransition(.numericText())
                }
                Spacer(minLength: 0)
                if isIn { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Tokens.Colors.accent).transition(.opacity) }
            }
            .frame(minHeight: place.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(Tokens.Motion.fade, value: isIn)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isIn ? .isSelected : [])
    }
}
