import MomentFeatures
import MomentServices
import SwiftUI

/// 글자: what is printed under the photos. The four lines of every day come first, the finer ones follow.
struct EditTextTray: View {
    @Bindable var model: EditModel
    @Binding var isTyping: Bool
    @State private var showsStamp = false
    private enum Field { case name, age, title, message, brand }
    @FocusState private var focus: Field?
    @Environment(\.place) private var place

    var body: some View {
        EditScroll(spacing: place == .phone ? 4 : Tokens.Space.s) {
            fields
            EditMenuLine(name: L("글꼴"), options: model.fonts) { model.choose(font: $0) }
            date
            weather
            more
        }
        .onChange(of: focus) { isTyping = focus != nil && place == .phone; model.endStep() }
        .onDisappear { isTyping = false }
        .sheet(isPresented: $showsStamp) { EditStampSheet(stamp: model.stamp) }
    }

    @ViewBuilder private var fields: some View {
        if model.isBirthday {
            HStack(spacing: Tokens.Space.s) {
                EditField(prompt: L("이름"), text: $model.birthdayName).focused($focus, equals: .name)
                EditField(prompt: L("나이"), text: $model.birthdayAge).focused($focus, equals: .age).frame(maxWidth: 110)
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
            }
        }
        EditField(prompt: L("이름이나 한마디"), text: $model.title).focused($focus, equals: .title).accessibilityLabel(L("제목"))
    }

    private var date: some View {
        Line(name: L("날짜")) {
            HStack(spacing: 14) {
                EditOptionMenu(name: L("날짜 모양"), options: model.dateFormats, none: L("끔")) { model.choose(dateFormat: $0) }
                Toggle(L("날짜"), isOn: $model.showsDate).labelsHidden().toggleStyle(.switch)
            }
        }
    }
    private var weather: some View {
        @Bindable var stamp = model.stamp
        return Line(name: L("날씨")) {
            HStack(spacing: 14) {
                if stamp.isOn { Button(L("도장 고치기")) { showsStamp = true }.buttonStyle(.quiet).transition(.opacity) }
                Toggle(L("날씨"), isOn: $stamp.isOn).labelsHidden().toggleStyle(.switch).accessibilityHint(L("날짜와 날씨가 든 도장을 찍어요"))
            }
        }
        .animation(Tokens.Motion.fade, value: stamp.isOn)
    }

    @ViewBuilder private var more: some View {
        EditField(prompt: L("작은 글씨 한 줄"), text: $model.message).focused($focus, equals: .message)
        EditColourLine(name: L("제목 색"), hex: $model.titleColor)
        EditColourLine(name: L("작은 글씨 색"), hex: $model.textColor)
        Line(name: L("맨 아래 글씨")) { Toggle(L("맨 아래 글씨"), isOn: $model.showsBrand).labelsHidden().toggleStyle(.switch) }
        if model.showsBrand { EditField(prompt: "Moment Cut", text: $model.brand).focused($focus, equals: .brand).accessibilityLabel(L("맨 아래 글씨")) }
    }
}

/// The page of 설정 › 사진과 저장, opened beside the strip.
private struct EditStampSheet: View {
    let stamp: StampModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.place) private var place

    var body: some View {
        NavigationStack {
            StampPage(model: stamp)
                .padding(.horizontal, place == .phone ? 0 : Tokens.Space.xl)
                .sheetBar(L("날짜 도장")) { dismiss() }
        }
        .modifier(SheetSize(width: 460, height: 620))
    }
}
