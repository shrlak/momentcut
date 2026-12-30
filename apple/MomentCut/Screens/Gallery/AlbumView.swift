import MomentFeatures
import MomentServices
import SwiftUI

/// One album: its photos beside each other, the oldest first.
struct AlbumView: View {
    let id: String
    @State private var book: AlbumBookModel?
    @Environment(AppModel.self) private var app

    var body: some View {
        ZStack { if let book { AlbumPages(book: book) } }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear { if book == nil { book = app.album(id) } }
    }
}

private struct AlbumPages: View {
    let book: AlbumBookModel
    @State private var current: String?
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Title(book.album?.name ?? "").padding(.horizontal, place.margin)
            if book.isEmpty {
                Nothing(head: L("담긴 사진이 없어요"), text: L("갤러리의 사진을 골라 담아 보세요.")) {
                    Button(L("사진 고르기")) { Task { await book.edit() } }.buttonStyle(.main)
                }
            } else {
                GeometryReader { room in photos(in: room.size) }
                status.frame(maxWidth: .infinity, minHeight: 44).padding(.bottom, Tokens.Space.l)
            }
        }
        .padding(.top, Tokens.Space.s)
        .toolbar {
            BarEnd {
                Menu(L("더 보기"), systemImage: "ellipsis") {
                    Button(L("앨범 고치기"), systemImage: "pencil") { Task { await book.edit() } }
                    Button(L("긴 이미지로 저장"), systemImage: "photo") { Task { await book.saveLongImage() } }.disabled(book.isEmpty || book.isExporting)
                    Button(L("PDF로 저장"), systemImage: "doc.richtext") { Task { await book.savePDF() } }.disabled(book.isEmpty || book.isExporting)
                    Button(L("앨범 지우기"), systemImage: "trash", role: .destructive) { Task { if await book.delete() { app.back() } } }
                }
            }
        }
        .toolbarTitleDisplayMode(.inline)
        .modifier(AlbumEditing(isInFront: true))
    }

    private func photos(in room: CGSize) -> some View {
        let height = max(80, min(room.height - 64, place == .phone ? 420 : 540)), width = max(80, room.width - 2 * place.margin)
        return ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: place == .phone ? 32 : 48) {
                ForEach(book.photos) { photo in
                    let size = fitted(photo, CGSize(width: width, height: height))
                    StoredPicture(file: app.gallery.imageURL(photo), small: app.gallery.thumbnailURL(photo), ratio: photo.ratio)
                        .frame(width: size.width, height: size.height)
                        .paper()
                        .contextMenu { menu(photo) }
                        .accessibilityElement()
                        .accessibilityLabel(L("{0}에 찍은 네컷", book.date(photo)))
                        .accessibilityAddTraits(.isImage)
                }
            }
            .scrollTargetLayout()
            .frame(minWidth: width)
            .padding(.top, 20)
        }
        .contentMargins(.horizontal, place.margin, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $current)
        .scrollIndicators(.never)
        .scrollClipDisabled()
    }

    private func fitted(_ photo: GalleryPhoto, _ room: CGSize) -> CGSize {
        let height = min(room.height, room.width / photo.ratio)
        return CGSize(width: height * photo.ratio, height: height)
    }

    @ViewBuilder private func menu(_ photo: GalleryPhoto) -> some View {
        Button(L("사진 저장"), systemImage: "square.and.arrow.down") { Task { await app.gallery.save(photo.id) } }
        Button(L("공유"), systemImage: "square.and.arrow.up") { Task { await app.gallery.share(photo.id) } }
        Button(L("앨범에서 빼기"), systemImage: "minus.circle", role: .destructive) { Task { await app.albums.toggle(photo.id, in: book.id) } }
    }

    /// The month of the photo in front, or how far the file is.
    private var status: some View {
        HStack(spacing: Tokens.Space.s) {
            if book.isExporting { ProgressView().controlSize(.small) }
            Text(book.exportText.isEmpty ? month : book.exportText).type(.label).contentTransition(.opacity)
        }
        .animation(Tokens.Motion.fade, value: month)
    }
    private var month: String { (book.photos.first { $0.id == current } ?? book.photos.first).map { AppText.month($0.date) } ?? "" }
}

/// Shows 새 앨범 and 앨범 고치기. Both the gallery and an album can open it; only the page in front does.
struct AlbumEditing: ViewModifier {
    let isInFront: Bool
    @Environment(AppModel.self) private var app

    func body(content: Content) -> some View {
        content.sheet(item: Binding(get: { isInFront ? app.albums.editor : nil }, set: { if $0 == nil { app.albums.editor = nil } })) { editor in
            AlbumEditorSheet(editor: editor, albums: app.albums)
        }
    }
}

/// Name, symbol and photos of an album. Nothing changes until it is saved.
private struct AlbumEditorSheet: View {
    @Bindable var editor: AlbumEditorModel
    let albums: AlbumsModel
    @State private var asksToClose = false
    @Environment(\.place) private var place

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Space.l) {
                    name
                    symbols
                    Text(editor.photos.isEmpty ? albums.newAlbumHint : editor.chosenText).type(.label).contentTransition(.numericText())
                    photos
                }
                .padding(place == .phone ? Tokens.Margin.phone : 28)
            }
            .background(Tokens.Colors.raised)
            .sheetBar(editor.title) { if editor.hasChanges { asksToClose = true } else { albums.editor = nil } } end: {
                Button(editor.saveText) { editor.save() }
            }
        }
        .modifier(SheetSize(width: 560, height: 640))
        .interactiveDismissDisabled(editor.hasChanges)
        .alert(L("저장하지 않고 닫을까요?"), isPresented: $asksToClose) {
            Button(L("닫기"), role: .destructive) { albums.editor = nil }
            Button(L("취소"), role: .cancel) {}
        } message: { Text(L("바꾼 내용이 사라져요.")) }
    }

    private var name: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.s) {
            FormField(L("앨범 이름"), text: $editor.name).submitLabel(.done)
            if let problem = editor.nameProblem { Text(problem).type(.small).foregroundStyle(Tokens.Colors.danger) }
            if editor.album == nil, editor.name.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 20) { ForEach(AlbumEditorModel.suggestions, id: \.self) { word in Button(word) { editor.name = word } } }.buttonStyle(.quiet)
                }
                .scrollIndicators(.never)
            }
        }
    }

    private var symbols: some View {
        Line(name: L("표지 그림")) {
            ValueMenu(text: editor.cover) {
                Picker(L("표지 그림"), selection: $editor.cover) { ForEach(Album.covers, id: \.self) { Text($0).tag($0) } }.pickerStyle(.inline)
            }
        }
    }

    private var photos: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: Tokens.Space.l, alignment: .top)], spacing: Tokens.Space.l) {
            ForEach(editor.photos) { photo in
                let isIn = editor.chosen.contains(photo.id)
                Button { editor.toggle(photo.id) } label: {
                    StoredPicture(file: albums.library.thumbnailURL(photo), ratio: photo.ratio, side: StoredPicture.thumb)
                        .thumb(chosen: isIn)
                        .overlay(alignment: .bottomTrailing) {
                            if isIn { Image(systemName: "checkmark.circle.fill").symbolRenderingMode(.palette).foregroundStyle(Tokens.Colors.onAccent, Tokens.Colors.accent).padding(8) }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("{0}에 찍은 네컷", AppText.day(photo.date)))
                .accessibilityAddTraits(isIn ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: editor.chosen)
    }
}
