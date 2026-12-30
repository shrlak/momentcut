import MomentFeatures
import MomentServices
import SwiftUI

/// 손님 폰으로 찍기: a QR code for guests, and their pictures as they arrive.
struct GuestsView: View {
    let model: GuestsHostModel
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place
    @Environment(\.isUpright) private var isUpright

    var body: some View {
        Group { if place == .phone { phone } else { wide } }
            .toolbar { BarEnd { Menu(L("더 보기"), systemImage: "ellipsis") { menu } } }
            .overlay { cover }
            .animation(Tokens.Motion.fade, value: model.viewed)
            .animation(Tokens.Motion.fade, value: model.slide == nil)
            .animation(Tokens.Motion.spring, value: model.photos)
            .onAppear { model.appeared() }
            .onDisappear { model.disappeared() }
    }

    private var phone: some View {
        StepPage(title: L("손님 폰으로 찍기")) { invitation } tray: {
            VStack(alignment: .leading, spacing: Tokens.Space.m) {
                heading
                if !model.photos.isEmpty {
                    ScrollView(.horizontal) { LazyHStack(spacing: Tokens.Space.m) { pictures(height: 170) } }
                        .frame(height: 176).scrollIndicators(.never).scrollClipDisabled()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } action: { save }
    }

    private var wide: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Space.xl) {
                HStack {
                    Title(L("손님 폰으로 찍기"))
                    Spacer(minLength: Tokens.Space.l)
                    save.frame(width: 160)
                }
                let sides = isUpright ? AnyLayout(VStackLayout(alignment: .leading, spacing: 48)) : AnyLayout(HStackLayout(alignment: .top, spacing: 64))
                sides {
                    invitation.frame(width: 280).frame(maxWidth: isUpright ? .infinity : nil).padding(.top, isUpright ? Tokens.Space.l : 0)
                    VStack(alignment: .leading, spacing: 14) {
                        heading
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 20, alignment: .top)], alignment: .leading, spacing: 20) { pictures(height: place == .mac ? 280 : 300) }
                    }
                }
            }
            .padding(.horizontal, place.margin)
            .padding(.top, place == .mac ? 12 : 26)
            .padding(.bottom, place.margin)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var invitation: some View {
        VStack(spacing: Tokens.Space.l) {
            if model.state == .closed {
                Nothing(head: L("손님 갤러리가 닫혀 있어요")) { Button(L("다시 열기")) { Task { _ = await model.open() } }.buttonStyle(.main(.plain)) }
            } else {
                if let link = model.link {
                    QRPicture(text: link.absoluteString).frame(maxWidth: 260).opacity(model.state == .ready ? 1 : 0.4)
                } else {
                    ProgressView().controlSize(.large).frame(maxHeight: 260)
                }
                Text(model.state == .ready ? L("손님이 비추면 바로 찍을 수 있어요") : model.status)
                    .type(.body).foregroundStyle(Tokens.Colors.ink2).multilineTextAlignment(.center)
            }
        }
    }
    private var heading: some View {
        HStack {
            Text(model.photoCountText).type(.label).fontWeight(.semibold).contentTransition(.numericText())
            Spacer(minLength: Tokens.Space.s)
            if model.guestCount > 0 { Text(model.guestCountText).type(.small).foregroundStyle(Tokens.Colors.ink2) }
        }
    }
    private var save: some View {
        Button(L("모두 저장")) { Task { await model.saveAll() } }.buttonStyle(.main).disabled(model.photos.isEmpty || model.isSaving)
    }

    private func pictures(height: CGFloat) -> some View {
        ForEach(model.photos) { photo in
            Button { model.view(photo) } label: { FilePicture(url: model.file(photo)).frame(maxHeight: height).thumb(chosen: model.new.contains(photo.id)) }
                .buttonStyle(.plain)
                .contextMenu { Button(L("저장"), systemImage: "square.and.arrow.down") { Task { await model.save(photo) } } }
                .accessibilityLabel(L("손님 사진 {0}", photo.id))
                .transition(.scale(scale: 0.9).combined(with: .opacity))
        }
    }

    @ViewBuilder private var menu: some View {
        Button(L("링크 복사"), systemImage: "doc.on.doc") { model.copyLink() }.disabled(model.link == nil)
        Button(L("슬라이드쇼"), systemImage: "play.rectangle") { model.startSlideshow() }.disabled(model.photos.isEmpty)
        Button(L("받은 사진 모두 지우기"), systemImage: "trash", role: .destructive) { Task { await model.deleteAll() } }.disabled(model.photos.isEmpty)
        if model.isOpen { Button(L("손님 갤러리 닫기"), systemImage: "xmark") { Task { await model.close() } } }
    }

    @ViewBuilder private var cover: some View {
        if let slide = model.slide {
            Slideshow(url: model.file(slide), caption: model.slideCaption) { model.endSlideshow() }
        } else if let photo = model.viewed {
            PictureViewer(url: model.file(photo), caption: model.viewedCaption, previous: { model.viewNewer() }, next: { model.viewOlder() }, close: { model.closeViewer() }) {
                Button(L("저장"), systemImage: "square.and.arrow.down") { Task { await model.save(photo) } }.labelStyle(.iconOnly)
            }
            .transition(.opacity)
        }
    }
}
