import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// 받은 메시지: nothing plays until the button is pressed.
struct MessageOpenView: View {
    let model: MessageOpenModel
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL

    var body: some View {
        Group {
            if case .failed(let title, let text, let canRetry) = model.state {
                ReceivedProblem(title: canRetry ? title : L("링크를 열 수 없어요"), text: text, retry: canRetry ? { Task { await model.load() } } : nil)
            } else {
                ReceivedPage(title: model.state == .ready ? model.titleText : L("메시지를 여는 중이에요")) { picture } note: { note } actions: { actions }
            }
        }
        .animation(Tokens.Motion.fade, value: model.state)
        .task { if model.state == .loading { await model.load() } }
    }

    private var isVideo: Bool { model.message?.kind == .video }

    private var picture: some View {
        ZStack {
            if isVideo, model.playback.isPlaying || model.playback.progress > 0 {
                FilmFrame { PlayerPicture(app.devices.player) }
            } else if let photo = model.photo {
                StoredPicture(key: "message \(model.id)") { photo }.paper().accessibilityLabel(L("메시지와 함께 온 네컷"))
            } else if model.state == .ready {
                Image(systemName: isVideo ? "video" : "mic").font(.system(size: 72, weight: .light)).foregroundStyle(Tokens.Colors.ink2).accessibilityHidden(true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    @ViewBuilder private var note: some View {
        if model.state == .ready {
            VStack(spacing: Tokens.Space.m) {
                if !model.needsBrowser {
                    SoundBars(progress: model.playback.progress)
                    Text(model.playback.timeText).type(.small).monospacedDigit().foregroundStyle(Tokens.Colors.ink2)
                }
                if let problem = model.problem { NoteText(problem).multilineTextAlignment(.center) }
                Button(L("파일 저장"), systemImage: "arrow.down.to.line") { Task { await model.saveFile() } }.buttonStyle(.quiet)
                Text(model.untilText).type(.small).foregroundStyle(Tokens.Colors.ink2).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private var actions: some View {
        if model.needsBrowser {
            Button(L("브라우저로 열기")) { openURL(model.webPage) }.buttonStyle(.main)
        } else {
            Button(model.playback.isPlaying ? L("일시 정지") : isVideo ? L("영상 보기") : L("메시지 듣기")) { model.togglePlay() }.buttonStyle(.main).disabled(model.state != .ready)
        }
    }
}

/// How far the message has played. The shape is a drawing, not the loudness.
private struct SoundBars: View {
    let progress: Double
    private static let heights: [CGFloat] = [10, 18, 30, 44, 26, 38, 52, 40, 22, 34, 48, 54, 42, 28, 46, 30, 18, 36, 24, 14, 26, 40, 20, 12]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Self.heights.indices, id: \.self) { i in
                Capsule().fill(Double(i) < progress * Double(Self.heights.count) ? Tokens.Colors.accent : Tokens.Colors.fill).frame(width: 5, height: Self.heights[i])
            }
        }
        .frame(height: 56)
        .animation(Tokens.Motion.fade, value: progress)
        .accessibilityHidden(true)
    }
}
