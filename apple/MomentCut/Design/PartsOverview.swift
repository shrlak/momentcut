import MomentEngine
import MomentPlatform
import SwiftUI

/// All shared controls on one page, to look at after a change of the design.
struct PartsOverview: View {
    @State private var edition = 0
    @State private var count = 4
    @State private var guide = true
    @State private var light = 0.4
    @State private var colour = "#f7f1e6"
    @Environment(\.place) private var place
    private let frames = ["ivory", "ink", "claret", "sage", "sky", "white"].map { cfgFromPreset("mc_\($0)", "basic") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Space.xl) {
                Title(verbatim: "아이보리")
                HStack(alignment: .top, spacing: Tokens.Space.xl) {
                    StripView(frame: frames[0]).frame(height: 476).paper()
                    VStack(alignment: .leading, spacing: Tokens.Space.l) {
                        Segments("종류", [(0, "일반"), (1, "생일")], value: $edition)
                        ValueMenu(text: Text(verbatim: "\(count)컷")) { ForEach([1, 4, 6, 8, 9], id: \.self) { n in Button("\(n)") { count = n } } }
                        Button("전체 보기") {}.buttonStyle(.quiet)
                        Button("닫기", systemImage: "xmark") {}.labelStyle(.iconOnly).buttonStyle(.floating)
                    }
                }
                HStack(spacing: Tokens.Space.s) {
                    ForEach(frames.indices, id: \.self) { i in StripView(frame: frames[i]).frame(height: 84).thumb(chosen: i == 0) }
                }
                Line(name: "얼굴 안내선", note: "사진에는 나오지 않아요") { Toggle("얼굴 안내선", isOn: $guide).labelsHidden() }
                ValueSlider(name: "밝기", value: $light)
                Colours(colours: ["#f7f1e6", "#ffffff", "#16202b", "#7a1f2e", "#c9d3bd", "#cfdff0"], chosen: colour) { colour = $0 }
                Button("촬영 시작") {}.buttonStyle(.main)
                Button("취소") {}.buttonStyle(.main(.plain))
                Button("계정 삭제") {}.buttonStyle(.main(.risk))
            }
            .padding(place.margin)
        }
        .tint(Tokens.Colors.accent)
        .background(Tokens.Colors.paper)
    }
}

#Preview { PartsOverview() }
