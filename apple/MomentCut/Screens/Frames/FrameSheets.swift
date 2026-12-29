import MomentFeatures
import MomentServices
import SwiftUI

/// What can be done with a frame of 내 프레임, in the order of the menu.
enum FrameAction: CaseIterable, Identifiable {
    case shoot, edit, rename, duplicate, code, save, upload, delete
    var id: Self { self }
    var name: String {
        switch self {
        case .shoot: L("이 프레임으로 찍기")
        case .edit: L("고치기")
        case .rename: L("이름 바꾸기")
        case .duplicate: L("복제")
        case .code: L("공유 코드 만들기")
        case .save: L("파일로 저장")
        case .upload: L("마켓에 올리기")
        case .delete: L("지우기")
        }
    }
    var symbol: String {
        switch self {
        case .shoot: "camera"
        case .edit: "pencil"
        case .rename: "character.cursor.ibeam"
        case .duplicate: "plus.square.on.square"
        case .code: "link"
        case .save: "square.and.arrow.down"
        case .upload: "storefront"
        case .delete: "trash"
        }
    }
}

/// The actions as buttons, for the sheet and for the menu under a long press.
struct FrameActions: View {
    let frame: SavedFrame
    let act: (FrameAction, SavedFrame) -> Void

    var body: some View {
        ForEach(FrameAction.allCases) { action in
            Button(action.name, systemImage: action.symbol, role: action == .delete ? .destructive : nil) { act(action, frame) }
        }
    }
}

struct FrameMenuSheet: View {
    let frame: SavedFrame
    let act: (FrameAction, SavedFrame) -> Void

    var body: some View {
        FrameListSheet(title: frame.name, height: 540, macHeight: 440) {
            ForEach(FrameAction.allCases) { action in
                Button { act(action, frame) } label: {
                    Label(action.name, systemImage: action.symbol)
                        .foregroundStyle(action == .delete ? Tokens.Colors.danger : Tokens.Colors.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
            }
        }
    }
}

/// A list of things to do in a sheet: system rows without lines.
struct FrameListSheet<Rows: View, Foot: View>: View {
    let title: String
    let height: CGFloat
    let macHeight: CGFloat
    let rows: Rows
    let foot: Foot
    @Environment(\.dismiss) private var dismiss
    @Environment(\.place) private var place

    init(title: String, height: CGFloat, macHeight: CGFloat, @ViewBuilder rows: () -> Rows, @ViewBuilder foot: () -> Foot) {
        self.title = title; self.height = height; self.macHeight = macHeight; self.rows = rows(); self.foot = foot()
    }
    init(title: String, height: CGFloat, macHeight: CGFloat, @ViewBuilder rows: () -> Rows) where Foot == EmptyView {
        self.init(title: title, height: height, macHeight: macHeight, rows: rows, foot: { EmptyView() })
    }

    var body: some View {
        NavigationStack {
            List {
                rows
                    .type(.body)
                    .buttonStyle(.plain)
                    .frame(minHeight: place == .mac ? 32 : 40)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                foot
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .sheetBar(title) { dismiss() }
        }
        .modifier(SheetSize(width: 440, height: place == .mac ? macHeight : height))
        #if os(iOS)
        .presentationDetents(place == .phone ? [.height(height), .large] : [.large])
        #endif
    }
}

/// 프레임 만들기: four ways to begin.
struct NewFrameSheet: View {
    enum Way { case current, blank, file, code }
    let model: FramesModel
    let act: (Way) -> Void
    @Environment(AppModel.self) private var app

    var body: some View {
        FrameListSheet(title: L("프레임 만들기"), height: 370, macHeight: 320) {
            row(.current, L("지금 프레임에서 시작"), note: currentName) { StripView(frame: app.shooting.frame).frame(width: 24, height: 44) }
            row(.blank, L("빈 프레임에서 시작")) { Rectangle().fill(.white).frame(width: 15, height: 44).overlay(Rectangle().stroke(Tokens.Colors.line, lineWidth: 1)) }
            row(.file, L("파일이나 그림 불러오기")) { Image(systemName: "square.and.arrow.up") }
            row(.code, L("공유 코드 입력")) { Image(systemName: "link") }
        } foot: {
            Text(model.placeText ?? model.countText).type(.small).foregroundStyle(Tokens.Colors.ink2)
        }
    }

    private var currentName: String { (app.shooting as? ShootModel)?.home.shown.name ?? "" }

    private func row(_ way: Way, _ name: String, note: String = "", @ViewBuilder lead: () -> some View) -> some View {
        Button { act(way) } label: {
            HStack(spacing: Tokens.Space.m) {
                lead().frame(width: 28).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name)
                    if !note.isEmpty { Text(note).type(.small).foregroundStyle(Tokens.Colors.ink2) }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(Tokens.Colors.ink2).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
    }
}

/// 공유 코드 of a frame, to send or to copy.
struct FrameCodeSheet: View {
    let model: FramesModel
    let frame: SavedFrame
    let copy: () -> Void

    var body: some View {
        let code = model.code(of: frame)
        SheetPage(title: L("공유 코드"), width: 420, height: 350) {
            VStack(alignment: .leading, spacing: Tokens.Space.l) {
                Text(code ?? L("코드를 만들지 못했어요"))
                    .font(.system(.title3, design: .monospaced).weight(.semibold))
                    .lineLimit(2).truncationMode(.middle)
                    .frame(maxWidth: .infinity, minHeight: 84)
                    .padding(.horizontal, Tokens.Space.l)
                    .background(Tokens.Colors.fill, in: RoundedRectangle(cornerRadius: 16))
                    .accessibilityLabel(L("공유 코드"))
                HStack {
                    Text(L("코드를 받은 사람은 이 프레임을 무료로 써요")).type(.small).foregroundStyle(Tokens.Colors.ink2)
                    Spacer(minLength: Tokens.Space.s)
                    Button(L("복사"), action: copy).buttonStyle(.quiet).disabled(code == nil)
                }
            }
        } action: {
            if let code { ShareLink(item: code) { Text(L("코드 보내기")) }.buttonStyle(.main) }
        }
    }
}

/// 공유 코드 입력
struct EnterCodeSheet: View {
    @Binding var code: String
    let bringIn: () -> Void

    var body: some View {
        SheetPage(title: L("공유 코드 입력"), width: 420, height: 300) {
            VStack(alignment: .leading, spacing: Tokens.Space.m) {
                FrameField(hint: L("받은 코드를 붙여 넣어 주세요"), text: $code, lines: 4).autocorrectionDisabled()
                PasteButton(payloadType: String.self) { texts in code = texts.first ?? code }.tint(Tokens.Colors.ink2)
            }
        } action: {
            Button(L("프레임 불러오기"), action: bringIn).buttonStyle(.main).disabled(code.isEmpty)
        }
    }
}
