import MomentFeatures
import MomentServices
import SwiftUI

/// 설정 › 계정 › 구매와 판매
struct TradePage: View {
    private enum Side: Hashable { case bought, sold }
    @State private var side = Side.bought
    @Environment(AppModel.self) private var app

    var body: some View {
        SettingsBody(L("구매와 판매")) {
            Segments(L("구매와 판매"), [(Side.bought, L("구매")), (Side.sold, L("판매"))], value: $side, full: true)
            switch side {
            case .bought: BoughtFrames(model: app.ownedFrames)
            case .sold: SoldFrames(model: app.sales)
            }
        }
        .modifier(MarketPages(market: app.market, isFront: app.section == .settings))
    }
}

private struct BoughtFrames: View {
    let model: OwnedFramesModel

    var body: some View {
        SettingsLoad(model.state, retry: model.load) { items in
            if let text = model.emptyText {
                MarketInvitation(text: text)
            } else {
                VStack(alignment: .leading, spacing: Tokens.Space.l) {
                    SettingsRows {
                        ForEach(items) { item in
                            MarketRow(id: item.id, picture: model.pictureURL(item), name: item.title, note: model.lineText(item))
                                .contextMenu { Button(L("내 프레임에 넣기"), systemImage: "plus") { Task { await model.addToMine(item) } } }
                                .disabled(model.adding != nil)
                        }
                    }
                    SettingsNote(model.message.isEmpty ? model.note : model.message)
                }
            }
        }
        .task { await model.load() }
    }
}

private struct SoldFrames: View {
    let model: SalesModel

    var body: some View {
        SettingsLoad(model.state, retry: model.load) { _ in
            if let text = model.emptyText {
                MarketInvitation(text: text)
            } else {
                VStack(alignment: .leading, spacing: Tokens.Space.xl) {
                    SettingsRows {
                        SettingsValue(name: L("판매 수익"), value: model.earnedText)
                        SettingsValue(name: L("판매 건수"), value: model.countText)
                    }
                    OptionGroup(L("올린 프레임")) {
                        SettingsRows {
                            ForEach(model.listings) { one in
                                MarketRow(id: one.id, picture: model.pictureURL(one), name: one.title, note: model.priceText(one), value: model.resultText(one))
                            }
                        }
                    }
                    if !model.recent.isEmpty { recent }
                    SettingsNote(model.note)
                }
            }
        }
        .task { await model.load() }
    }

    private var recent: some View {
        OptionGroup(L("최근 판매")) {
            SettingsRows {
                ForEach(model.recent) { sale in
                    SettingsValue(name: sale.title, note: AppText.numbers(model.date(sale)) + " · " + model.detailText(sale), value: model.shareText(sale))
                }
            }
        }
    }
}

/// Nothing bought or sold yet: on to the market.
private struct MarketInvitation: View {
    let text: String
    @Environment(AppModel.self) private var app

    var body: some View {
        Nothing(head: text) { Button(L("프레임 보기")) { app.select(.frame) }.buttonStyle(.main) }.padding(.top, 80)
    }
}

/// A frame of the market; it opens its page.
private struct MarketRow: View {
    let id: String
    let picture: URL?
    let name: String
    let note: String
    var value = ""
    @Environment(AppModel.self) private var app

    var body: some View {
        Button { Task { await app.market.open(id) } } label: {
            HStack(spacing: 14) {
                AsyncImage(url: picture) { $0.resizable().scaledToFit() } placeholder: { Rectangle().fill(Tokens.Colors.fill).frame(width: 18) }
                    .frame(width: 34, height: 50)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).type(.body)
                    Text(note).type(.small).foregroundStyle(Tokens.Colors.ink2)
                }
                Spacer(minLength: Tokens.Space.m)
                if !value.isEmpty { Text(value).type(.small).foregroundStyle(Tokens.Colors.ink2) }
                SettingsArrow()
            }
            .multilineTextAlignment(.leading)
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsPress())
        .accessibilityElement(children: .combine)
    }
}
