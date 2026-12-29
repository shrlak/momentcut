import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// 마켓에 올리기, and changing what is in the market already.
struct MarketUploadView: View {
    @Bindable var model: MarketUploadModel
    @State private var asksSeller = false

    var body: some View {
        switch model.state {
        case .loading: ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let text, _):
            Nothing(head: L("지금은 올릴 수 없어요"), text: text) { Button(L("다시 시도")) { Task { await model.load() } }.buttonStyle(.main(.plain)) }
        case .ready:
            if model.isEmpty {
                Nothing(head: L("올릴 프레임이 없어요"), text: model.emptyText) { Button(L("프레임 만들기")) { Task { await model.makeFrame() } }.buttonStyle(.main) }
            } else { form }
        }
    }

    private var form: some View {
        FramePage(title: model.editing == nil ? L("마켓에 올리기") : L("마켓 프레임 고치기"), phoneHeight: 330) { picture } about: { fields } action: { send }
            .sheet(isPresented: $asksSeller) { SellerSheet(model: model) }
            // The account can sell now; what is left to say stands on the page.
            .onChange(of: model.needsSeller) { if !model.needsSeller { asksSeller = false } }
            .onAppear { if Show.is("market-seller") { asksSeller = true } }
    }

    private var chosen: SavedFrame? { model.frames.first { $0.id == model.picked } }

    @ViewBuilder private var picture: some View {
        if let chosen {
            StripView(frame: chosen.cfg).accessibilityElement().accessibilityLabel(chosen.name).accessibilityAddTraits(.isImage)
        } else {
            Rectangle().fill(Tokens.Colors.fill).aspectRatio(1 / 3, contentMode: .fit).accessibilityHidden(true)
        }
    }

    @ViewBuilder private var fields: some View {
        FrameField(hint: L("프레임 이름"), text: $model.title)
        FrameField(hint: L("어떤 프레임인가요"), text: $model.about, lines: 4)
        FrameField(hint: L("태그 (예: 봄, 초록)"), text: $model.tags)
        Line(name: L("가격")) { Segments(L("가격"), model.prices.map { ($0, model.priceTitle($0)) }, value: $model.price) }
        Line(name: L("프레임")) {
            ValueMenu(text: chosen?.name ?? L("파일은 그대로")) {
                if model.editing != nil { Button(L("파일은 그대로")) { model.pick(nil) } }
                ForEach(model.frames) { frame in Button(frame.name) { model.pick(frame) } }
            }
        }
        Toggle(isOn: $model.madeItMyself) { Text(L("내가 직접 만들었고, 다른 사람의 캐릭터·로고·사진·글꼴 그림을 허락 없이 쓰지 않았어요.")).type(.small) }.toggleStyle(.switch)
        if let note = model.pictureNote { Text(note).type(.small).foregroundStyle(Tokens.Colors.ink2) }
        if model.price > 0 { Text(model.payoutNote).type(.small).foregroundStyle(Tokens.Colors.ink2) }
    }

    private var send: some View {
        VStack(spacing: Tokens.Space.s) {
            if !model.message.isEmpty, !asksSeller { Text(model.message).type(.small).multilineTextAlignment(.center) }
            Button(model.sendTitle) { if model.needsSeller { asksSeller = true } else { Task { await model.send() } } }
                .buttonStyle(.main)
                .disabled(model.isBusy || !model.madeItMyself)
        }
    }
}

/// 판매자 등록: once, before the first frame goes into the market. The frame follows right away.
private struct SellerSheet: View {
    @Bindable var model: MarketUploadModel
    @Environment(\.openURL) private var openURL

    var body: some View {
        SheetPage(title: L("판매자 등록"), width: 460, height: 400) {
            VStack(alignment: .leading, spacing: Tokens.Space.m) {
                FrameField(hint: L("판매자 이름"), text: $model.sellerName)
                Text(L("프레임 옆에 보이는 이름이에요")).type(.small).foregroundStyle(Tokens.Colors.ink2)
                if model.needsTerms {
                    Line(name: L("판매자 약관에 동의해요")) { Toggle(L("판매자 약관에 동의해요"), isOn: $model.agreesToTerms).labelsHidden().toggleStyle(.switch) }
                }
                Button { openURL(model.termsURL) } label: {
                    Line(name: L("판매자 약관 보기")) { Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(Tokens.Colors.ink2) }.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if !model.message.isEmpty { Text(model.message).type(.small) }
            }
        } action: {
            Button(L("판매자 등록")) { Task { await model.send() } }.buttonStyle(.main).disabled(model.isBusy)
        }
    }
}
