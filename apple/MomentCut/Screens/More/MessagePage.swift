import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// 메시지: record a voice or a short film, then its code comes onto the strip.
struct MessageMakerPage: View {
    let model: MessageMakerModel
    let finish: FinishModel
    @Environment(AppModel.self) private var app

    var body: some View {
        MakerPage(head: L("메시지")) { preview } tray: { tray } action: { action }
            .animation(Tokens.Motion.fade, value: model.step)
            .toolbar {
                if model.step == .attached { BarEnd { more } }
            }
    }

    /// The strip; while a film is recorded or played, the film.
    @ViewBuilder private var preview: some View {
        if model.kind == .video, model.step == .starting || model.step == .recording {
            FilmFrame { RecorderPicture(app.devices.recorder) }
        } else if (model.attached?.kind ?? model.kind) == .video, model.step == .review || model.playback.isPlaying {
            FilmFrame { PlayerPicture(app.devices.player) }
        } else {
            FinishedStrip(model: finish).paper()
        }
    }

    @ViewBuilder private var tray: some View {
        switch model.step {
        case .choosing, .starting, .recording: recorder
        case .review:
            wave
            HStack { listen; Spacer(minLength: 0); again { model.recordAgain() } }.buttonStyle(.quiet)
            place
            MakerNote(text: model.hint)
        case .attached:
            place
            HStack {
                if model.attached?.hasRecording == true { listen; Spacer(minLength: 0) }
                again { Task { await model.replace() } }
                Spacer(minLength: 0)
                Button(L("빼기"), systemImage: "trash") { Task { await model.detach() } }
            }
            .buttonStyle(.quiet)
            MakerNote(text: model.statusText, isProblem: model.attached?.status == .failed)
        }
    }

    // MARK: recording

    @ViewBuilder private var recorder: some View {
        Segments(L("종류"), [(.voice, L("목소리")), (.video, L("영상"))], value: Binding(get: { model.kind }, set: { kind in Task { await model.choose(kind) } }), full: true)
            .disabled(model.step != .choosing)
        wave
        if let problem = model.problem {
            MakerNote(text: problem, isProblem: true)
            if model.isDenied { Button(L("설정 열기")) { model.openSettings() }.buttonStyle(.quiet) }
        } else if model.step == .choosing {
            MakerNote(text: model.introText + " " + model.privacyText)
        }
    }

    private var wave: some View {
        let limit = Double(model.limits.seconds(model.kind)), isReview = model.step == .review
        return VStack(spacing: Tokens.Space.xs) {
            MessageWave(level: model.level, share: isReview ? model.playback.progress : min(1, model.elapsed / max(1, limit)), isRecording: model.step == .recording)
            HStack(spacing: Tokens.Space.s) {
                Text(verbatim: isReview ? model.playback.timeText : AppText.clock(model.elapsed * 1000)).type(.label).monospacedDigit()
                if !isReview { Text(L("{0}초까지", model.limits.seconds(model.kind))).type(.small).foregroundStyle(Tokens.Colors.ink2) }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var listen: some View {
        Button(model.playback.isPlaying ? L("일시 정지") : L("들어 보기"), systemImage: model.playback.isPlaying ? "pause" : "play") { model.playback.toggle() }
            .disabled(model.playback.state != .ready && model.playback.state != .playing)
    }
    private func again(_ action: @escaping () -> Void) -> some View { Button(L("새로 녹음"), systemImage: "arrow.counterclockwise", action: action) }

    // MARK: on the photo

    @ViewBuilder private var place: some View {
        Line(name: L("QR 위치")) {
            Segments(L("QR 위치"), [(.left, L("왼쪽")), (.right, L("오른쪽"))], value: Binding(get: { model.corner }, set: { model.corner = $0 }))
        }
        Line(name: L("QR 크기")) {
            Segments(L("QR 크기"), [(.normal, L("작게")), (.large, L("크게"))], value: Binding(get: { model.size }, set: { model.size = $0 }))
        }
        Line(name: L("사진도 함께 보여 주기")) {
            Toggle(L("사진도 함께 보여 주기"), isOn: Binding(get: { model.showsPhoto }, set: { isOn in Task { await model.setShowsPhoto(isOn) } })).labelsHidden().toggleStyle(.switch)
        }
    }

    private var more: some View {
        Menu(L("더 보기"), systemImage: "ellipsis") {
            if model.link != nil {
                Button(L("링크 복사"), systemImage: "doc.on.doc") { model.copyLink() }
                Button(L("링크 보내기"), systemImage: "square.and.arrow.up") { Task { await model.shareLink() } }
            }
            if model.attached?.hasRecording == true { Button(L("파일로 저장"), systemImage: "square.and.arrow.down") { Task { await model.saveFile() } } }
            if model.link != nil {
                Button(L("서버에서 지우기"), systemImage: "trash", role: .destructive) { Task { await model.deleteFromServer() } }.disabled(model.isDeleting)
            }
        }
    }

    @ViewBuilder private var action: some View {
        switch model.step {
        case .choosing, .starting:
            Button(model.kind == .video ? L("녹화 시작") : L("녹음 시작")) { Task { await model.startRecording() } }.buttonStyle(.main).disabled(model.step == .starting)
        case .recording:
            Button(model.kind == .video ? L("녹화 멈추기") : L("녹음 멈추기")) { Task { await model.stopRecording() } }.buttonStyle(.main)
        case .review:
            Button(L("사진에 넣기")) { Task { await model.attach() } }.buttonStyle(.main)
        case .attached:
            if model.attached?.status == .failed || model.attached?.status == .local {
                Button(L("다시 올리기")) { Task { await model.retryUpload() } }.buttonStyle(.main).disabled(model.attached?.hasRecording != true)
            } else {
                Button(L("완료")) { finish.closeSheet() }.buttonStyle(.main)
            }
        }
    }
}

/// A film of a video message.
struct FilmFrame<Picture: View>: View {
    @ViewBuilder let picture: Picture

    var body: some View {
        picture
            .aspectRatio(4 / 3, contentMode: .fit)
            .background(.black)
            .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.picture, style: .continuous))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement()
            .accessibilityLabel(L("영상"))
    }
}

/// How loud it was, from left to right over the whole time there is.
private struct MessageWave: View {
    let level: Double
    /// How far the recording or the playing is, 0…1.
    let share: Double
    let isRecording: Bool
    private static let bars = 24
    @State private var heights = [Double](repeating: 0.1, count: MessageWave.bars)

    var body: some View {
        HStack(spacing: Tokens.Space.xs) {
            ForEach(0..<Self.bars, id: \.self) { bar in
                Capsule().fill(Double(bar) < share * Double(Self.bars) ? Tokens.Colors.accent : Tokens.Colors.fill)
                    .frame(width: 5, height: 8 + 52 * CGFloat(heights[bar]))
            }
        }
        .frame(height: 64)
        .animation(Tokens.Motion.press, value: heights)
        .accessibilityHidden(true)
        .onChange(of: isRecording) { if isRecording { heights = [Double](repeating: 0.1, count: Self.bars) } }
        .onChange(of: share) { if isRecording { heights[min(Self.bars - 1, Int(share * Double(Self.bars)))] = max(0.1, level) } }
    }
}
