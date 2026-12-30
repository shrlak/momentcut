import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

/// 사진 받기: files come straight from the other device. Each one can be saved as soon as it is complete.
struct ReceiveView: View {
    let model: ReceiveModel
    @Environment(AppModel.self) private var app
    private let empty = cfgFromPreset("mc_ivory", "basic")

    var body: some View {
        if case .failed(let text) = model.state, model.files.isEmpty {
            ReceivedProblem(title: L("사진을 받지 못했어요"), text: text) { model.retry() }
        } else {
            ReceivedPage(title: model.state == .done ? L("사진이 왔어요") : L("사진을 받고 있어요")) { picture } note: { note } actions: { saving }
                .animation(Tokens.Motion.fade, value: model.state)
        }
    }

    private var photo: SendFile? { model.files.first { model.kind($0) == .photo } ?? model.files.first { model.kind($0) == .moving } }

    private var picture: some View {
        ZStack {
            if let photo {
                StoredPicture(key: "received \(photo.name) \(photo.data.count)") { photo.data }.paper().transition(.opacity)
            } else {
                StripView(frame: empty).paper()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(photo == nil ? L("사진이 올 자리") : L("받은 네컷 사진"))
        .accessibilityAddTraits(.isImage)
    }

    @ViewBuilder private var note: some View {
        switch model.state {
        case .connecting, .receiving:
            ProgressView(value: model.progress) { Text(model.status).type(.small).foregroundStyle(Tokens.Colors.ink2) }.tint(Tokens.Colors.accent)
                .animation(Tokens.Motion.fade, value: model.progress)
            Text(L("보내는 기기의 화면을 켜 두세요")).type(.small).foregroundStyle(Tokens.Colors.ink2)
        case .done:
            ForEach(model.files.filter { !model.note($0).isEmpty }) { NoteText(model.note($0)) }
        case .failed(let text):
            NoteText(text)
            Button(L("다시 시도하기")) { model.retry() }.buttonStyle(.quiet)
        }
    }

    private var saving: some View {
        ForEach(model.files) { file in
            Button { Task { await model.save(file) } } label: {
                HStack(spacing: Tokens.Space.s) {
                    if model.saved.contains(file.name) { Image(systemName: "checkmark") }
                    Text(name(file))
                }
            }
            .buttonStyle(.main(file.name == photo?.name ? .main : .plain))
            .disabled(app.saver.isSaving)
        }
    }

    private func name(_ file: SendFile) -> String {
        if model.saved.contains(file.name) { return L("저장했어요") }
        return switch model.kind(file) {
        case .photo: L("사진 저장")
        case .film: L("영상도 저장")
        case .moving: L("움직이는 사진도 저장")
        }
    }
}
