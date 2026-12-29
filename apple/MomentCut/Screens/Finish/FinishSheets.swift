import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

/// 저장: which file, and what else goes along.
struct FinishSaveSheet: View {
    let model: FinishModel
    /// Closes the window and then does this.
    let then: (@escaping @MainActor () async -> Void) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                    ForEach(Preferences.SaveFormat.allCases, id: \.self) { format in formatRow(format) }
                    film
                    if model.canSaveOriginals { more(model.originalsName) { await model.saveOriginals() } }
                    if model.hasMark { more(L("워터마크 없애기")) { await model.removeMark() } }
                }
                .padding(.horizontal, Tokens.Space.xl)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom) {
                Button(L("사진 저장")) { leave { await model.save() } }.buttonStyle(.main).padding(Tokens.Space.xl)
            }
            .sheetBar(L("저장")) { dismiss() }
        }
        .modifier(SheetSize(width: 420, height: 420))
        .presentationDetents([.medium, .large])
    }

    private func formatRow(_ format: Preferences.SaveFormat) -> some View {
        Button { model.format = format } label: {
            Line(name: SettingsModel.note(format), note: format == .png ? "PNG" : "JPG") {
                Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Tokens.Colors.accent).opacity(model.format == format ? 1 : 0)
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(model.format == format ? .isSelected : [])
    }

    private var film: some View {
        Line(name: L("촬영 영상도 함께"), note: model.filmReason) {
            Toggle(L("촬영 영상도 함께"), isOn: Binding(get: { model.includesFilm && model.filmReason == nil }, set: { model.includesFilm = $0 })).labelsHidden().toggleStyle(.switch)
        }
        .disabled(model.filmReason != nil)
    }

    private func more(_ name: String, _ action: @escaping @MainActor () async -> Void) -> some View {
        Button { leave(action) } label: {
            Line(name: name) { Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(Tokens.Colors.ink2).accessibilityHidden(true) }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func leave(_ action: @escaping @MainActor () async -> Void) { then(action); dismiss() }
}

/// QR로 보내기
struct FinishQRSheet: View {
    let model: QRSendModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if model.state == .failed {
                    Nothing(head: model.status) { Button(L("다시 시도")) { Task { await model.open() } }.buttonStyle(.main) }
                } else {
                    code
                }
            }
            .padding(Tokens.Space.xl)
            .sheetBar(L("QR로 보내기")) { dismiss() }
        }
        .modifier(SheetSize(width: 440, height: 500))
        .presentationDetents([.fraction(0.65), .large])
    }

    private var code: some View {
        VStack(spacing: Tokens.Space.l) {
            Group {
                if let link = model.link {
                    FinishQRCode(text: link.absoluteString).transition(.opacity)
                } else {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(minWidth: 160, maxWidth: 252, minHeight: 160, maxHeight: 252)
            Text(model.state == .ready ? L("받을 폰의 카메라로 비춰 주세요") : model.status).type(.body).contentTransition(.opacity)
            Text(L("다 받을 때까지 이 화면을 열어 두세요")).type(.small).foregroundStyle(Tokens.Colors.ink2)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(Tokens.Motion.fade, value: model.state)
    }
}

/// A QR code, always black on white: other phones have to read it.
struct FinishQRCode: View {
    let text: String

    var body: some View {
        let code = QRCode(text, correction: .medium)
        Canvas { context, size in
            guard let code else { return }
            // Four empty modules around it belong to the code.
            let side: CGFloat = min(size.width, size.height) / CGFloat(code.count + 8)
            var dark = Path()
            for row in 0..<code.count {
                for column in 0..<code.count where code.isDark(row, column) {
                    dark.addRect(CGRect(x: CGFloat(column + 4) * side, y: CGFloat(row + 4) * side, width: side, height: side))
                }
            }
            context.fill(dark, with: .color(.black), style: FillStyle(antialiased: false))
        }
        .background(.white)
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(L("QR 코드"))
        .accessibilityAddTraits(.isImage)
    }
}

/// 더 만들기: everything that can be made of the strip.
struct FinishMoreSheet: View {
    let model: FinishModel
    let then: (@escaping @MainActor () async -> Void) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.place) private var place

    var body: some View {
        NavigationStack {
            List {
                Group {
                    if model.canCompare { row(L("작년과 나란히 보기"), "square.split.2x1", nil) { await model.openComparison() } }
                    ForEach(model.extras) { extra in row(extra.name, extra.symbol, model.reason(extra)) { await model.open(extra) } }
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollBounceBehavior(.basedOnSize)
            .sheetBar(L("더 만들기")) { dismiss() }
        }
        .modifier(SheetSize(width: 460, height: 480))
        .presentationDetents([.fraction(0.65), .large])
    }

    private func row(_ name: String, _ symbol: String, _ reason: String?, _ action: @escaping @MainActor () async -> Void) -> some View {
        Button { then(action); dismiss() } label: {
            HStack(spacing: Tokens.Space.l) {
                Image(systemName: symbol).frame(width: 24).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name)
                    if let reason { Text(reason).type(.small).foregroundStyle(Tokens.Colors.ink2) }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(Tokens.Colors.ink2).accessibilityHidden(true)
            }
            .type(.body)
            .frame(minHeight: place.control)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
