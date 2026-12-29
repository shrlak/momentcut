import Foundation
import MomentServices
import Observation

/// A message that arrived by QR or link.
@MainActor @Observable public final class MessageOpenModel: Identifiable {
    public enum State: Equatable {
        case loading, ready
        /// `canRetry` is false when the address is wrong or the message is gone.
        case failed(title: String, text: String, canRetry: Bool)
    }
    public let id: String
    public private(set) var state = State.loading
    public private(set) var message: UploadedMessage?
    /// The photo that was sent along, as JPEG bytes.
    public private(set) var photo: Data?
    /// Something to say under the button: playing was refused, or this device cannot play the recording.
    public private(set) var problem: String?
    public let playback: MessagePlayback
    @ObservationIgnored private var recording: Data?
    @ObservationIgnored private let messages: MessageService
    @ObservationIgnored private let sharing: any SharingDevice
    @ObservationIgnored private let outbox: Outbox

    public init(_ id: String, messages: MessageService, player: any PlayerDevice, sharing: any SharingDevice, outbox: Outbox) {
        self.id = id; self.messages = messages; self.sharing = sharing; self.outbox = outbox; playback = MessagePlayback(player)
    }

    public var titleText: String { message?.kind == .video ? L("영상 편지가 도착했어요") : L("목소리 메시지가 도착했어요") }
    public var hintText: String { message?.kind == .video ? L("버튼을 눌러 봐 주세요.") : L("버튼을 눌러 들어 주세요.") }
    public var untilText: String { message.map { L("{0}에 남긴 메시지 · {1}까지 열 수 있어요", KeepsakeText.day($0.createdAt), KeepsakeText.day($0.expiresAt)) } ?? "" }
    /// The device cannot play it; offer the page of the website and the file.
    public var needsBrowser: Bool { playback.state == .unplayable }
    public var webPage: URL { KeepsakeLink.message(id).url }

    /// Loads everything; nothing plays until the button is pressed.
    public func load() async {
        guard KeepsakeLink.isServerID(id) else { state = .failed(title: L("메시지를 찾지 못했어요"), text: L("QR 주소가 올바르지 않아요."), canRetry: false); return }
        state = .loading; problem = nil
        let info: UploadedMessage, data: Data
        do {
            info = try await messages.open(id)
            data = try await messages.recording(id)
        } catch {
            switch (error as? APIError)?.code {
            case "not_found": state = .failed(title: L("메시지를 찾지 못했어요"), text: L("기간이 지났거나 보낸 사람이 지웠을 수 있어요."), canRetry: false)
            case "rate_limited": state = .failed(title: L("메시지를 불러오지 못했어요"), text: L("잠시 뒤 다시 열어 주세요."), canRetry: true)
            default: state = .failed(title: L("메시지를 불러오지 못했어요"), text: L("인터넷 연결을 확인하고 다시 열어 주세요."), canRetry: true)
            }
            return
        }
        message = info; recording = data
        if info.photo == true { photo = try? await messages.photo(id) }
        await playback.load(data, mime: info.mime, milliseconds: info.durationMs ?? 0)
        if needsBrowser { problem = L("이 기기에서는 재생이 안 될 수 있어요. 브라우저로 열거나 파일로 받아 주세요.") }
        state = .ready
    }
    public func togglePlay() {
        guard !needsBrowser else { return }
        problem = playback.toggle() ? nil : L("재생하지 못했어요. 한 번 더 눌러 주세요.")
    }
    /// 파일로 받기
    public func saveFile() async {
        guard let recording, let message, let file = try? outbox.only(recording, name: "MomentCut-message." + message.fileExtension, type: message.mime) else { return }
        if await sharing.deliver([file]) == .failed { problem = L("저장하지 못했어요") }
    }
    public func close() { playback.unload() }
}
