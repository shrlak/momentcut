import MomentFeatures
import MomentServices
import SwiftUI

/// 꾸미기: one strip and five tools. iPhone: the tool's tray lies under the strip, above the tools. Wide: it stands right of the strip.
struct EditView: View {
    let shoot: ShootModel
    let model: EditModel
    /// The keyboard is up on iPhone; then the tools make room for the strip.
    @State private var isTyping = false
    /// The strip and the tray share the screen, so the tray grows with the text only up to a point and scrolls inside.
    @ScaledMetric private var trayHeight: CGFloat = 222
    @Environment(\.place) private var place

    var body: some View {
        Group {
            switch place {
            case .phone: phone
            case .wide: stage
            case .mac:
                HStack(spacing: 0) {
                    EditSidebar(model: model)
                    stage
                }
            }
        }
        .toolbar { bar }
        .sensoryFeedback(.selection, trigger: model.tool)
    }

    private var phone: some View {
        VStack(spacing: Tokens.Space.l) {
            EditStrip(model: model).frame(maxWidth: .infinity, maxHeight: .infinity)
            tray.frame(height: isTyping ? 112 : min(trayHeight, 320), alignment: .top)
            if !isTyping { EditToolBar(model: model, showsSymbols: true).transition(.opacity) }
        }
        .padding(.horizontal, place.margin)
        .padding(.top, Tokens.Space.m)
        .padding(.bottom, Tokens.Space.s)
        .animation(Tokens.Motion.fade, value: isTyping)
    }

    private var stage: some View {
        Stage {
            Title(title).animation(Tokens.Motion.fade, value: title)
        } middle: {
            EditStrip(model: model)
        } trail: {
            tray
        }
    }

    private var title: String {
        switch model.tool {
        case .frame:
            switch model.framePart {
            case .frame, .mine: model.home.shown.name
            case .background, .decoration: model.framePart.name
            }
        case .photo: EditModel.name(photo: model.selectedPhoto)
        case .text, .sticker, .doodle: model.tool.name
        }
    }

    private var tray: some View {
        ZStack(alignment: .top) {
            switch model.tool {
            case .frame: EditFrameTray(model: model)
            case .photo: EditPhotoTray(model: model)
            case .text: EditTextTray(model: model, isTyping: $isTyping)
            case .sticker: EditStickerTray(model: model, isTyping: $isTyping)
            case .doodle: EditDoodleTray(model: model)
            }
        }
        .transition(.opacity)
        .animation(Tokens.Motion.fade, value: model.tool)
    }

    // MARK: toolbar

    private var leading: ToolbarItemPlacement {
        #if os(iOS)
        return .topBarLeading
        #else
        return .navigation
        #endif
    }

    @ToolbarContentBuilder private var bar: some ToolbarContent {
        ToolbarItem(placement: leading) {
            Button(L("사진 고르기"), systemImage: "chevron.left") { model.chooseAgain() }.labelStyle(.iconOnly)
        }
        if #available(iOS 26.0, macOS 26.0, *) { ToolbarSpacer(.fixed, placement: leading) }
        ToolbarItemGroup(placement: leading) {
            Button(L("되돌리기"), systemImage: "arrow.uturn.backward") { model.undo() }.labelStyle(.iconOnly).disabled(!model.canUndo)
            Button(L("다시 하기"), systemImage: "arrow.uturn.forward") { model.redo() }.labelStyle(.iconOnly).disabled(!model.canRedo)
        }
        #if os(iOS)
        if place == .wide { ToolbarItem(placement: .principal) { EditToolBar(model: model, showsSymbols: false) } }
        #endif
        BarEnd {
            Button { model.finish() } label: { Text(L("완료")).fontWeight(.semibold).foregroundStyle(Tokens.Colors.onAccent) }
                .buttonStyle(.borderedProminent)
                .tint(Tokens.Colors.accent)
        }
    }
}

extension EditModel.Tool {
    var symbol: String {
        switch self {
        case .frame: "film"
        case .photo: "photo"
        case .text: "textformat"
        case .sticker: "face.smiling"
        case .doodle: "pencil.and.scribble"
        }
    }
}

/// The five tools. They look like the tabs of the app, which make room for them here.
private struct EditToolBar: View {
    let model: EditModel
    let showsSymbols: Bool
    @Namespace private var space
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(EditModel.Tool.allCases, id: \.self) { tool in button(tool) }
        }
        .padding(4)
        .glass()
        .animation(reduceMotion ? Tokens.Motion.fade : Tokens.Motion.spring, value: model.tool)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L("도구"))
        .accessibilityAddTraits(.isTabBar)
    }

    private func button(_ tool: EditModel.Tool) -> some View {
        let isOn = model.tool == tool
        return Button { model.tool = tool } label: {
            label(tool)
                .foregroundStyle(isOn ? Tokens.Colors.accent : Tokens.Colors.ink)
                .background { if isOn { Capsule().fill(Tokens.Colors.fill).matchedGeometryEffect(id: "tool", in: space) } }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tool == .doodle ? model.doodleLabel : tool.name)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    @ViewBuilder private func label(_ tool: EditModel.Tool) -> some View {
        if showsSymbols {
            VStack(spacing: 3) {
                Image(systemName: tool.symbol).font(.system(size: 20)).frame(height: 24)
                Text(tool.name).type(.tab).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
        } else {
            Text(tool.name).type(.tab).lineLimit(1).padding(.horizontal, 20).frame(minHeight: 40)
        }
    }
}

/// On a Mac the tools stand where the sections of the app stood.
private struct EditSidebar: View {
    let model: EditModel

    var body: some View {
        List(selection: Binding<EditModel.Tool?>(get: { model.tool }, set: { if let new = $0 { model.tool = new } })) {
            ForEach(EditModel.Tool.allCases, id: \.self) { tool in
                Label(tool.name, systemImage: tool.symbol)
                    .accessibilityLabel(tool == .doodle ? model.doodleLabel : tool.name)
                    .tag(tool)
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(Tokens.Colors.side, in: RoundedRectangle(cornerRadius: 18))
        .frame(width: 200)
        .padding(Tokens.Space.s)
    }
}
