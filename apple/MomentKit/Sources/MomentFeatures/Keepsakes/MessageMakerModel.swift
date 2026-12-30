import Foundation
import MomentServices
import Observation

/// Plays one recording: the button, the time and the bar.
@MainActor @Observable public final class MessagePlayback {
    public enum State: Equatable { case empty, loading, ready, playing, unplayable }
    public private(set) var state = State.empty
    /// Seconds.
    public private(set) var position = 0.0
    public private(set) var duration = 0.0
    @ObservationIgnored let device: any PlayerDevice
    @ObservationIgnored private var ticking: Task<Void, Never>?
    init(_ device: any PlayerDevice) { self.device = device }

    public var isPlaying: Bool { state == .playing }
    public var buttonText: String { isPlaying ? L("일시 정지") : L("재생") }
    /// "0:03 / 0:12"
    public var timeText: String { AppText.clock(position * 1000) + " / " + AppText.clock(duration * 1000) }
    public var progress: Double { duration > 0 ? min(1, position / duration) : 0 }

    func load(_ data: Data, mime: String, milliseconds: Double) async {
        unload()
        state = .loading; duration = milliseconds / 1000
        device.onEnd = { [weak self] in self?.ended() }
        do { try await device.load(data, mime: mime); if state == .loading { state = .ready } } catch { state = .unplayable }
    }
    /// Plays or pauses. false when the system refused to play.
    @discardableResult public func toggle() -> Bool {
        if isPlaying { pause(); return true }
        guard state == .ready else { return false }
        guard device.play() else { return false }
        state = .playing
        ticking = Task { [weak self] in
            while !Task.isCancelled { self?.tick(); try? await Task.sleep(for: .milliseconds(100)) }
        }
        return true
    }
    public func pause() { guard isPlaying else { return }; device.pause(); tick(); ticking?.cancel(); state = .ready }
    func unload() { ticking?.cancel(); device.unload(); state = .empty; position = 0 }
    private func tick() { position = min(duration, device.position) }
    private func ended() { ticking?.cancel(); position = 0; if isPlaying { state = .ready } }
}

/// 목소리·영상 메시지: record, upload, and a QR in a corner of the photo that plays it.
///
/// There is one of these for the whole app, because the message stays on the photo after the sheet has closed.
@MainActor @Observable public final class MessageMakerModel {
    public enum Step: Equatable {
        case choosing
        /// Waiting for permission and for the microphone to run.
        case starting
        case recording
        /// Recorded, to be listened to.
        case review
        case attached
    }
    public enum Status: String, Codable, Sendable { case local, uploading, uploaded, failed }
    public struct Attached: Codable, Equatable, Sendable {
        public var kind: MessageKind
        public var mime: String
        public var milliseconds: Int
        public internal(set) var id: String?
        public internal(set) var expiresAt: Millis = 0
        public internal(set) var status = Status.local
        /// What went wrong with the upload.
        public internal(set) var problem = ""
        /// The recording is on this device (not for one that was chosen from the list).
        public internal(set) var hasRecording = true
        var ownerID: String?
        /// The photo on the play page, to send it only when it changed; "server" = one of an earlier day.
        var pagePhoto = ""
        /// A photo with this QR was saved; a new shoot then starts without it.
        var wasUsed = false
    }
    struct Options: Codable, Equatable { var pos = MessagePlate.Corner.right, size = MessagePlate.Size.normal, photo = false }
    private static let key = "momentcut:message", attachedKey = "momentcut:message:attached", file = "message/recording"

    public private(set) var step = Step.choosing
    public private(set) var kind = MessageKind.voice
    /// Seconds recorded so far.
    public private(set) var elapsed = 0.0
    /// 0…1 for the level display.
    public private(set) var level = 0.0
    /// Red text under the button.
    public private(set) var problem: String?
    /// Microphone or camera are switched off for the app; offer `openSettings()`.
    public private(set) var isDenied = false
    public private(set) var recording: Recording?
    public private(set) var attached: Attached?
    public private(set) var isDeleting = false
    public private(set) var limits = MessageLimits()
    public let playback: MessagePlayback
    private var options: Options { didSet { if options != oldValue { store.store(options, Self.key) } } }

    @ObservationIgnored private let messages: MessageService
    @ObservationIgnored private let recorder: any RecorderDevice
    @ObservationIgnored private let sharing: any SharingDevice
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let images: any ImageTools
    @ObservationIgnored private let store: any KeyValueStore
    @ObservationIgnored private let files: FileStore
    @ObservationIgnored private let outbox: Outbox
    @ObservationIgnored private let talk: any Announcer
    @ObservationIgnored private let isEvent: () -> Bool
    @ObservationIgnored private var clock: Task<Void, Never>?
    @ObservationIgnored private var upload: Task<Void, Never>?
    /// Grows with every upload and when the message leaves the photo, so that a late answer is not taken for the message that is there now.
    @ObservationIgnored private var uploadNumber = 0
    @ObservationIgnored private var recordingBegan = Date()
    @ObservationIgnored var now: () -> Date = { Date() }

    public init(messages: MessageService, recorder: any RecorderDevice, player: any PlayerDevice, sharing: any SharingDevice, system: any SystemDevice, images: any ImageTools,
                store: any KeyValueStore, files: FileStore, announcer: any Announcer, isEvent: @escaping () -> Bool = { false }) {
        self.messages = messages; self.recorder = recorder; self.sharing = sharing; self.system = system; self.images = images; self.store = store; self.files = files
        talk = announcer; self.isEvent = isEvent; outbox = Outbox(files: files); playback = MessagePlayback(player)
        options = store.value(Options.self, Self.key) ?? Options()
        // A recording survives closing the app; the upload that was cut off can be started again.
        if var old = store.value(Attached.self, Self.attachedKey) {
            if old.status == .uploading { old.status = .failed; old.problem = L("올리지 못했어요. 잠시 뒤 다시 해 주세요.") }
            old.hasRecording = old.hasRecording && files.exists(Self.file)
            if old.id != nil || old.hasRecording { attached = old; kind = old.kind; step = .attached }
        }
    }

    // MARK: Texts

    /// Guests of an event must never get the host's private message on their photo.
    public var isAvailable: Bool { !isEvent() }
    public var introText: String { L("목소리나 짧은 영상 편지를 남기면 사진에 QR이 들어가요. 찍으면 메시지가 나와요.") }
    public var privacyText: String { L("메시지는 QR이나 링크를 가진 사람만 열 수 있어요. {0}일 뒤 저절로 지워지고, 그 전에 언제든 지울 수 있어요. 계정을 삭제하면 같이 지워져요.", limits.ttlDays) }
    public func name(_ kind: MessageKind) -> String { kind == .video ? L("영상 편지") : L("목소리 메시지") }
    /// "최대 60초"
    public func limitText(_ kind: MessageKind) -> String { L("최대 {0}초", limits.seconds(kind)) }
    public var hint: String {
        switch step {
        case .choosing, .starting: kind == .video ? L("동그란 버튼을 누르면 앞 카메라로 녹화해요.") : L("동그란 버튼을 누르면 녹음을 시작해요.")
        case .recording: kind == .video ? L("녹화하고 있어요. 다 말했으면 멈추기를 눌러요.") : L("녹음하고 있어요. 다 말했으면 멈추기를 눌러요.")
        case .review: L("마음에 들면 “이걸로 넣기”를 눌러요. 서버에 올리고 사진에 QR을 넣어요.")
        case .attached: ""
        }
    }
    /// "0:07 / 1:00"
    public var clockText: String { AppText.clock(elapsed * 1000) + " / " + AppText.clock(Double(limits.seconds(kind)) * 1000) }
    /// "목소리 메시지 · 0:12": of the recording under review or of the message on the photo.
    public var summary: String {
        if step == .review, let recording { return name(kind) + " · " + AppText.clock(Double(recording.milliseconds)) }
        return attached.map { name($0.kind) + " · " + AppText.clock(Double($0.milliseconds)) } ?? ""
    }
    /// One line about the message for the finish screen.
    public var statusText: String {
        guard let attached else { return L("QR을 찍으면 목소리나 짧은 영상 편지가 나와요. 선물용으로 좋아요.") }
        switch attached.status {
        case .uploading: return L("올리는 중이에요… 끝나면 사진에 QR이 들어가요.")
        case .uploaded: return options.pos == .left ? L("QR이 사진 왼쪽 아래에 들어갔어요.") : L("QR이 사진 오른쪽 아래에 들어갔어요.")
        case .failed: return attached.problem
        case .local: return L("아직 올리지 않았어요. 지금은 이 기기에만 있어요.")
        }
    }

    // MARK: Recording

    /// 목소리 / 영상 편지. A finished recording that was not used yet is only thrown away after a question.
    public func choose(_ new: MessageKind) async {
        guard new != kind, step == .choosing || step == .review else { return }
        if step == .review { guard await discardQuestion() else { return }; forgetRecording() }
        kind = new; problem = nil
    }
    public func startRecording() async {
        guard step == .choosing, isAvailable else { return }
        step = .starting; problem = nil; isDenied = false; elapsed = 0; level = 0
        do { try await recorder.start(kind) } catch {
            step = .choosing
            switch error as? RecorderProblem {
            case .denied: isDenied = true; problem = kind == .video ? L("카메라와 마이크를 쓸 수 있게 허용해 주세요.") : L("마이크를 쓸 수 있게 허용해 주세요.")
            case .noDevice: problem = kind == .video ? L("카메라나 마이크를 찾지 못했어요.") : L("마이크를 찾지 못했어요.")
            default: problem = L("녹음을 시작하지 못했어요. 다시 해 주세요.")
            }
            return
        }
        // The sheet was closed while the permission question was open.
        guard step == .starting else { recorder.cancel(); return }
        step = .recording; recordingBegan = now()
        clock = Task { [weak self] in
            while !Task.isCancelled { try? await Task.sleep(for: .milliseconds(50)); if !Task.isCancelled { await self?.tick() } }
        }
    }
    /// The clock of a running recording. It stops by itself at the limit.
    func tick() async {
        guard step == .recording else { return }
        elapsed = min(Double(limits.seconds(kind)), now().timeIntervalSince(recordingBegan)); level = recorder.level
        if elapsed >= Double(limits.seconds(kind)) { await stopRecording() }
    }
    public func stopRecording() async {
        guard step == .recording else { return }
        step = .starting
        clock?.cancel(); level = 0
        let made = await recorder.stop()
        guard var made, made.milliseconds >= 800, made.data.count >= 200 else { step = .choosing; problem = L("너무 짧아요. 다시 녹음해 주세요."); return }
        guard made.data.count <= limits.bytes(kind) else { step = .choosing; problem = L("파일이 너무 커요. 조금 더 짧게 녹음해 주세요."); return }
        made.milliseconds = min(made.milliseconds, limits.seconds(kind) * 1000)
        recording = made; step = .review
        await playback.load(made.data, mime: made.mime, milliseconds: Double(made.milliseconds))
    }
    /// 다시 하기: back to the recorder.
    public func recordAgain() { if step == .review { forgetRecording() } }
    private func forgetRecording() { recording = nil; playback.unload(); step = .choosing; elapsed = 0 }
    private func discardQuestion() async -> Bool { await talk.ask(Question(L("녹음한 메시지를 버릴까요?"), action: L("버리기"))) }
    public func openSettings() { system.openAppSettings() }

    // MARK: On the photo

    /// 이걸로 넣기: uploads the recording; the QR comes onto the photo when it is there. The upload goes on when the sheet closes.
    public func attach() async {
        guard step == .review, let recording else { return }
        try? files.write(recording.data, Self.file)
        uploadNumber += 1
        attached = Attached(kind: kind, mime: recording.mime, milliseconds: recording.milliseconds)
        self.recording = nil; step = .attached
        await retryUpload()
    }
    /// Sends the recording (again).
    public func retryUpload() async {
        guard let message = attached, message.hasRecording, message.id == nil, message.status != .uploading else { return }
        guard let data = files.read(Self.file) else { attached?.status = .failed; attached?.problem = L("녹음을 찾지 못했어요. 새로 녹음해 주세요."); remember(); return }
        attached?.status = .uploading; attached?.problem = ""; remember()
        uploadNumber += 1
        let number = uploadNumber
        let task = Task { [weak self, messages] in
            do {
                let made = try await messages.create(message.kind, durationMs: message.milliseconds, data: data, mime: message.mime)
                let owner = await messages.userID()
                guard let self, self.uploadNumber == number else {
                    // Taken off the photo meanwhile: nothing that nobody can see any more stays on the server.
                    try? await messages.delete(made.id); return
                }
                self.attached?.id = made.id; self.attached?.expiresAt = made.expiresAt; self.attached?.ownerID = owner; self.attached?.status = .uploaded
                self.talk.say(L("QR을 사진에 넣었어요"))
            } catch {
                guard let self, self.uploadNumber == number else { return }
                self.attached?.status = .failed; self.attached?.problem = MessageService.text(for: error)
            }
            self?.remember()
        }
        upload = task
        await task.value
    }
    /// Waits for a running upload. The finish screen calls it before saving, so that no photo is saved without its QR.
    /// Answers false when the photo has a message but no QR; `statusText` then says why.
    public func waitForUpload() async -> Bool {
        if attached?.status == .uploading { await upload?.value }
        return attached == nil || attached?.status == .uploaded
    }

    /// The QR plate for a photo of this size in layout units; nil when none belongs on it. Drawn after photos and titles, before stickers and doodles.
    public func plate(width: Double, height: Double) -> MessagePlate? {
        guard isAvailable, let attached, attached.status == .uploaded, let link else { return nil }
        return MessagePlate(width: width, height: height, corner: options.pos, size: options.size, url: link, kind: attached.kind)
    }
    /// 오른쪽 아래 / 왼쪽 아래
    public var corner: MessagePlate.Corner { get { options.pos } set { options.pos = newValue } }
    /// 보통 / 크게
    public var size: MessagePlate.Size { get { options.size } set { options.size = newValue } }
    public var sizeText: String { L("인쇄하면 QR이 약 {0}cm예요. 잘 안 찍히면 “크게”를 골라 주세요.", String(format: "%.1f", options.size.centimetres)) }

    /// 재생 화면에 이 사진도 함께 보여 주기. Off until someone switches it on: it puts a copy of the photo on the server.
    public var showsPhoto: Bool { options.photo }
    public func setShowsPhoto(_ on: Bool) async {
        options.photo = on
        guard !on, let id = attached?.id, attached?.pagePhoto.isEmpty == false else { return }
        // Taking a photo back must not fail in silence.
        do { try await messages.setPhoto(nil, for: id); if attached?.id == id { attached?.pagePhoto = ""; remember() } } catch {
            options.photo = true
            talk.say(L("재생 화면에서 사진을 빼지 못했어요. 다시 해 주세요"))
        }
    }
    /// Call it after every way of saving, sharing, copying and printing.
    public func photoWasSaved(_ photo: FinishedPhoto) async {
        guard let message = attached, message.status == .uploaded, let id = message.id else { return }
        attached?.wasUsed = true; remember()
        guard options.photo, message.pagePhoto != photo.signature, let small = images.messageJPEG(photo.image, maxBytes: limits.photoKB * 1024) else { return }
        do { try await messages.setPhoto(small, for: id); if attached?.id == id { attached?.pagePhoto = photo.signature; remember() } } catch { /* the page works without it; the next save tries again */ }
    }

    public var link: URL? { attached?.id.map { KeepsakeLink.message($0).url } }
    public func copyLink() { if let link { talk.say(system.copy(link.absoluteString) ? L("링크를 복사했어요") : L("링크를 복사하지 못했어요")) } }
    public func shareLink() async { if let link, await sharing.share(ShareContent(url: link)) == .failed { copyLink() } }
    /// 파일로 저장, while the recording is on this device.
    public func saveFile() async {
        guard let attached, attached.hasRecording, let data = files.read(Self.file) else { return }
        let name = "MomentCut-\(attached.kind.rawValue)-\(AppText.stamp(now())).\(MessageService.fileExtension(attached.mime))"
        guard let file = try? outbox.only(data, name: name, type: attached.mime), await sharing.deliver([file]) != .failed else { talk.say(L("저장하지 못했어요")); return }
    }
    /// 새로 녹음. The message on the photo stays until the new one is put in.
    public func replace() async {
        guard step == .attached else { return }
        if attached?.status == .uploaded {
            guard await talk.ask(Question(L("새로 녹음할까요?"), message: L("새로 녹음하면 지금 QR 대신 새 QR이 들어가요."), action: L("새로 녹음"), destructive: false)) else { return }
        }
        playback.unload(); step = .choosing
    }
    /// 빼기: the QR leaves the photo. A message on the server stays there and can be deleted under 갤러리 › 선물.
    public func detach() async {
        guard let message = attached else { return }
        if message.status != .uploaded { guard await discardQuestion() else { return } }
        clear()
        talk.say(message.status == .uploaded ? L("사진에서 뺐어요. 올린 메시지는 갤러리 › 선물에서 지울 수 있어요") : L("메시지를 뺐어요"))
    }
    /// 서버에서 지우기: nobody can open it any more, the recording stays on this device.
    public func deleteFromServer() async {
        guard let id = attached?.id, !isDeleting, await talk.ask(Self.deleteQuestion) else { return }
        isDeleting = true
        defer { isDeleting = false }
        do { try await messages.delete(id); talk.say(L("서버에서 지웠어요")) } catch let error as APIError where error.code == "not_found" { talk.say(L("이미 지워졌어요")) } catch { talk.say(L("지우지 못했어요. 잠시 뒤 다시 해 주세요.")); return }
        messageWasDeleted(id)
    }
    static var deleteQuestion: Question { Question(L("이 메시지를 지울까요?"), message: L("이미 인쇄한 QR도 더 이상 열리지 않아요."), action: L("지우기")) }

    /// The message with this id is gone from the server.
    func messageWasDeleted(_ id: String) { if attached?.id == id { loseServerCopy() } }
    private func loseServerCopy() {
        guard attached?.hasRecording == true else { clear(); return }
        attached?.id = nil; attached?.status = .local; attached?.pagePhoto = ""; attached?.ownerID = nil; attached?.expiresAt = 0
        remember()
    }
    /// 이 사진에 넣기, for a message from the list.
    func use(_ message: UploadedMessage) async {
        if step == .recording || step == .review { guard await discardQuestion() else { return }; clock?.cancel(); recorder.cancel(); forgetRecording() }
        playback.unload(); uploadNumber += 1
        attached = Attached(kind: message.kind, mime: message.mime, milliseconds: Int(message.durationMs ?? 0), id: message.id, expiresAt: message.expiresAt, status: .uploaded,
                            hasRecording: false, ownerID: await messages.userID(), pagePhoto: message.photo == true ? "server" : "")
        kind = message.kind; step = .attached; remember()
        talk.say(L("다음에 꾸미는 사진에 이 QR이 들어가요"))
    }
    func update(_ new: MessageLimits) { limits = new }

    private func clear() { uploadNumber += 1; attached = nil; playback.unload(); files.remove(Self.file); step = .choosing; remember() }
    private func remember() { store.store(attached, Self.attachedKey) }

    // MARK: The sheet and the app

    /// The sheet opens. A recording that is on this device can be played.
    public func open() async {
        guard isAvailable else { return }
        if step == .choosing, recording == nil, attached != nil { step = .attached }
        if step == .attached, let attached, attached.hasRecording, let data = files.read(Self.file) { await playback.load(data, mime: attached.mime, milliseconds: Double(attached.milliseconds)) }
    }
    /// The sheet closes. A running recording is stopped and kept, ready to be listened to when the sheet opens again.
    public func close() async {
        playback.pause()
        if step == .starting { step = .choosing }
        await stopRecording()
    }
    /// A new shoot begins: a message whose QR was already saved on a photo does not come along.
    public func startSession() { if attached?.wasUsed == true { clear() } }
    /// Another person signed in: only the one who uploaded a message can change it, so its QR leaves the photo.
    public func userChanged(_ user: User?) { if let owner = attached?.ownerID, attached?.status == .uploaded, owner != user?.id { loseServerCopy() } }
}
