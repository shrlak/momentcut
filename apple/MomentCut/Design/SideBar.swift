#if os(macOS)
import MomentFeatures
import MomentServices
import SwiftUI

/// The list at the side of a Mac window: the five sections, or the tools while a strip is decorated or a frame is made. The chosen row is soft
/// and its words take the accent colour; a list of the system would fill the row with it.
struct SideBar: View {
    let app: AppModel

    var body: some View {
        VStack(spacing: 2) {
            if case .studio(let work) = app.cover, let studio = work as? StudioModel {
                rows(StudioModel.Tool.allCases, studio.tool, name: \.name) { Image(systemName: $0.symbol) } choose: { studio.show($0) }
            } else if let editor {
                rows(EditModel.Tool.allCases, editor.tool, name: \.name, spoken: { $0 == .doodle ? editor.doodleLabel : $0.name }) { Image(systemName: $0.symbol) } choose: { editor.tool = $0 }
            } else {
                rows(AppSection.allCases, app.section, name: \.title) { $0.icon } choose: { app.select($0) }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.top, Tokens.Space.s)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(AppSection.barLabel)
        .accessibilityAddTraits(.isTabBar)
    }

    private var editor: EditModel? { app.showsTools ? (app.shooting as? ShootModel)?.work as? EditModel : nil }

    private func rows<Item: Hashable, Icon: View>(_ items: [Item], _ chosen: Item, name: @escaping (Item) -> String, spoken: ((Item) -> String)? = nil, @ViewBuilder icon: @escaping (Item) -> Icon,
                                                  choose: @escaping (Item) -> Void) -> some View {
        ForEach(items, id: \.self) { item in
            Button { choose(item) } label: {
                HStack(spacing: 10) {
                    icon(item).frame(width: 20)
                    Text(name(item)).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .type(.label)
                .fontWeight(item == chosen ? .semibold : nil)
                .foregroundStyle(item == chosen ? Tokens.Colors.accent : Tokens.Colors.ink)
                .padding(.horizontal, 10)
                .frame(minHeight: 34)
                .background(item == chosen ? Tokens.Colors.fill : .clear, in: RoundedRectangle(cornerRadius: 9))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel((spoken ?? name)(item))
            .accessibilityAddTraits(item == chosen ? .isSelected : [])
        }
    }
}

extension AppModel {
    /// 꾸미기 is open: its tools take the place of the sections.
    var showsTools: Bool { section == .shoot && shooting.place == .edit && cover == nil }
    /// The camera, the event screens and pages opened by a link have the whole window.
    var showsSideBar: Bool {
        if case .studio = cover { return true }
        return showsTabs || showsTools
    }
}

/// While this is in the window, the window is dark: its buttons stand on the black of the camera. Sheets keep their own look.
struct DarkWindow: NSViewRepresentable {
    final class Watch: NSView {
        private weak var darkened: NSWindow?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window == nil { darkened?.appearance = nil } else { window?.appearance = NSAppearance(named: .darkAqua) }
            darkened = window
        }
        /// The next page is there already when this one goes.
        func leave() { darkened?.appearance = nil; darkened = nil }
    }
    func makeNSView(context: Context) -> Watch { Watch() }
    func updateNSView(_ view: Watch, context: Context) {}
    static func dismantleNSView(_ view: Watch, coordinator: ()) { view.leave() }
}
#endif
