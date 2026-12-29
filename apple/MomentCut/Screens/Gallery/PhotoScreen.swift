import MomentFeatures
import MomentServices
import SwiftUI

/// One photo large, at the place where the strip always stands. Swipe to the next one, pull down to close.
struct PhotoScreen: View {
    let model: GalleryModel
    let photo: GalleryPhoto
    let space: Namespace.ID
    let add: () -> Void
    @State private var sending: Sending?
    @State private var drag = CGSize.zero
    /// Where the next photo comes from after a swipe.
    @State private var edge: Edge?
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Sending: Identifiable { let id: String, model: QRSendModel }

    var body: some View {
        Group { if place == .phone { phone } else { wide } }
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Button(L("갤러리"), systemImage: "chevron.left") { model.close() }.labelStyle(.iconOnly)
                }
                BarEnd {
                    Menu(L("더 보기"), systemImage: "ellipsis") {
                        Button(L("앨범에 넣기"), systemImage: "book", action: add)
                        Button(L("파일로 저장"), systemImage: "folder") { Task { await model.exportOpen() } }
                        Button(L("지우기"), systemImage: "trash", role: .destructive) { Task { await model.deleteOpen() } }
                    }
                }
            }
            #if os(iOS)
            .navigationTitle(place == .phone ? day : "")
            #endif
            .sheet(item: $sending) { SendSheet(model: $0.model) }
    }

    private var day: String { AppText.shortDay(photo.date) }

    private var phone: some View {
        VStack(spacing: Tokens.Space.m) {
            picture.frame(maxWidth: .infinity, maxHeight: .infinity).padding(.bottom, Tokens.Space.xl)
            ways
            save
        }
        .padding(.horizontal, place.margin)
        .padding(.top, Tokens.Space.l)
        .padding(.bottom, Tokens.Space.m)
    }

    private var wide: some View {
        Stage {
            VStack(alignment: .leading, spacing: 0) {
                Title(day).animation(Tokens.Motion.fade, value: day)
                Spacer(minLength: Tokens.Space.l)
                Button(L("앨범에 넣기"), systemImage: "book", action: add)
                Button(L("지우기"), systemImage: "trash", role: .destructive) { Task { await model.deleteOpen() } }.foregroundStyle(Tokens.Colors.danger)
            }
            .buttonStyle(.quiet)
        } middle: { picture } trail: {
            VStack(spacing: Tokens.Space.s) {
                Spacer(minLength: 0)
                ways
                save
            }
        }
    }

    private var picture: some View {
        ZStack {
            StoredPicture(file: model.imageURL(photo), small: model.thumbnailURL(photo), ratio: photo.ratio)
                .matchedGeometryEffect(id: reduceMotion ? "open " + photo.id : photo.id, in: space)
                .paper()
                .offset(drag)
                .id(photo.id)
                .transition(turning)
        }
        .contentShape(Rectangle())
        .gesture(swipe)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.caption)
        .accessibilityAddTraits(.isImage)
        .accessibilityAdjustableAction { model.turn($0 == .increment ? 1 : -1) }
    }

    private var turning: AnyTransition {
        guard let edge, !reduceMotion else { return .opacity }
        return .push(from: edge)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { move in
                let isSideways = abs(move.translation.width) > abs(move.translation.height)
                drag = isSideways ? CGSize(width: model.hasNeighbours ? move.translation.width : 0, height: 0) : CGSize(width: 0, height: max(0, move.translation.height))
            }
            .onEnded { move in
                let x = move.predictedEndTranslation.width, y = move.predictedEndTranslation.height
                if abs(x) > abs(y), abs(x) > 120, model.hasNeighbours {
                    edge = x < 0 ? .trailing : .leading
                    model.turn(x < 0 ? 1 : -1)
                } else if y > 160, y > abs(x) {
                    model.close()
                }
                withAnimation(Tokens.Motion.spring) { drag = .zero }
            }
    }

    private var ways: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) { share; Spacer(minLength: Tokens.Space.s); qr; Spacer(minLength: Tokens.Space.s); print }
            VStack(alignment: .leading, spacing: 0) { share; qr; print }
        }
        .buttonStyle(.quiet)
        .disabled(model.isBusy)
    }
    private var share: some View { Button(L("공유"), systemImage: "square.and.arrow.up") { Task { await model.shareOpen() } } }
    private var qr: some View { Button(L("QR로 보내기"), systemImage: "qrcode") { sending = Sending(id: photo.id, model: app.qrSend(photo)) } }
    private var print: some View {
        Button(L("인쇄"), systemImage: "printer") { Task { await app.print(photo) } }.disabled(app.stripPrint.isPrinting)
    }
    private var save: some View { Button(L("사진 저장")) { Task { await model.saveOpen() } }.buttonStyle(.main).disabled(model.isBusy) }
}

/// QR로 보내기: the code, and what is happening. The code stops working when the sheet closes.
private struct SendSheet: View {
    let model: QRSendModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: Tokens.Space.xl) {
                code.frame(width: 232, height: 232)
                Text(model.status).type(.body).foregroundStyle(Tokens.Colors.ink2).multilineTextAlignment(.center)
                    .contentTransition(.opacity).animation(Tokens.Motion.fade, value: model.state)
                if model.state == .failed { Button(L("다시 시도")) { Task { await model.open() } }.buttonStyle(.main).fixedSize() }
            }
            .padding(Tokens.Space.xl)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Tokens.Colors.raised)
            .sheetBar(L("QR로 보내기")) { dismiss() }
        }
        .modifier(SheetSize(width: 420, height: 440))
        .presentationDetents([.medium, .large])
        .task { await model.open() }
        .onDisappear { model.end() }
    }

    @ViewBuilder private var code: some View {
        if let link = model.link { QRPicture(text: link.absoluteString) } else if model.state == .failed { Image(systemName: "wifi.slash").font(.largeTitle).foregroundStyle(Tokens.Colors.ink2) } else { ProgressView() }
    }
}
