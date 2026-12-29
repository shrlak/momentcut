#if canImport(WebRTC)
import AVFoundation
import CoreImage
import Foundation
import ImageIO
import MomentFeatures
import MomentServices
import WebRTC

// Connections between two devices with WebRTC (package stasel/WebRTC), so that an app and the website can meet.
// `PeerSignalling` carries the offers; here are the connections themselves. Everything but the pictures happens on the main actor.

@MainActor public final class LivePeerNetwork: PeerNetwork {
    public init() {}
    /// Hears which paths are found and tried. Only `peer-check` listens.
    public static var trace: ((String) -> Void)?
    public func host(_ id: String?, servers: [IceServer]) -> any PeerHost { LivePeerHost(id, servers) }
    public func join(_ id: String, servers: [IceServer]) -> any PeerLink { LivePeerLink(joining: id, servers) }
}

private func onMain(_ work: @escaping @MainActor () -> Void) { DispatchQueue.main.async { MainActor.assumeIsolated(work) } }

private enum Web {
    static let factory: RTCPeerConnectionFactory = {
        RTCInitializeSSL()
        return RTCPeerConnectionFactory(encoderFactory: RTCDefaultVideoEncoderFactory(), decoderFactory: RTCDefaultVideoDecoderFactory())
    }()
    static var constraints: RTCMediaConstraints { RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil) }
    static let mostBits = NSNumber(value: 1_000_000)
    static func signalling() -> PeerSignalling { PeerSignalling(transport: URLSessionTransport()) { URLSessionPeerSocket() } }
}

// MARK: - host

@MainActor final class LivePeerHost: PeerHost {
    var onEvent: ((PeerHostEvent) -> Void)?
    private let signalling = Web.signalling()
    private let servers: [IceServer]
    private var links: [LivePeerLink] = []

    init(_ id: String?, _ servers: [IceServer]) {
        self.servers = servers
        signalling.onSignal = { [weak self] signal in MainActor.assumeIsolated { self?.hear(signal) } }
        Task { [signalling] in await signalling.start(id: id) }
    }
    private func hear(_ signal: PeerSignal) {
        switch signal {
        case .open(let id): onEvent?(.open(id: id))
        case .lost: onEvent?(.lost)
        case .failed(let failure): onEvent?(.failed(failure))
        case .unavailable: break
        case .left(let peer): links.filter { $0.peer == peer }.forEach { $0.end(nil) }
        case .offer(let peer, let connection, .data, let sdp):
            guard !links.contains(where: { $0.owns(connection) }) else { return }
            let link = LivePeerLink(from: peer, servers, signalling)
            link.onOver = { [weak self, weak link] in self?.links.removeAll { $0 === link } }
            links.append(link)
            onEvent?(.link(link))
            link.accept(connection, sdp)
        case .offer(let peer, let connection, .media, let sdp): links.last { $0.peer == peer }?.ring(connection, sdp)
        case .answer(_, let connection, _, _), .candidate(_, let connection, _, _): links.first { $0.owns(connection) }?.hear(signal)
        }
    }
    func reconnect() { signalling.reconnect() }
    func close() {
        onEvent = nil
        signalling.close()
        links.forEach { $0.close() }
    }
}

// MARK: - connection

@MainActor final class LivePeerLink: PeerLink {
    let peer: String
    private(set) var isOpen = false
    var onEvent: ((PeerEvent) -> Void)? { didSet { deliver() } }
    var unsent: Int { data?.unsent ?? 0 }
    /// For the host's list
    var onOver: (() -> Void)?
    private let servers: [IceServer], signalling: PeerSignalling
    /// The side that joined has its own line to the connection server.
    private let joined: Bool
    private var data: PeerPipe?, media: PeerPipe?
    private var ringing: (connection: String, sdp: String)?
    private var eye: OwnEye?, friend: FriendEye?
    private var held: [PeerEvent] = [], isOver = false, isDelivering = false

    init(from peer: String, _ servers: [IceServer], _ signalling: PeerSignalling) {
        self.peer = peer; self.servers = servers; self.signalling = signalling
        joined = false
    }
    init(joining peer: String, _ servers: [IceServer]) {
        self.peer = peer; self.servers = servers
        let own = Web.signalling()
        signalling = own
        joined = true
        own.onSignal = { [weak self] signal in MainActor.assumeIsolated { self?.hear(signal) } }
        Task { await own.start(id: nil) }
    }

    // MARK: events

    private func tell(_ event: PeerEvent) { held.append(event); deliver() }
    /// In their order, also when the listener sets another listener.
    private func deliver() {
        guard !isDelivering else { return }
        isDelivering = true
        while let onEvent, !held.isEmpty { onEvent(held.removeFirst()) }
        isDelivering = false
    }

    // MARK: signals

    func owns(_ connection: String) -> Bool { data?.id == connection || media?.id == connection || ringing?.connection == connection }

    func hear(_ signal: PeerSignal) {
        switch signal {
        case .open: if joined, data == nil { data = pipe(PeerSignalling.newConnection(.data), .data); data?.call() }
        case .lost: mend()
        case .failed(let failure): if !isOpen { end(failure) }
        case .unavailable(let id): if id == peer, !isOpen { end(.unavailable) }
        case .left(let id): if id == peer { end(nil) }
        case .answer(_, let connection, _, let sdp): pipe(connection)?.take(.answer, sdp)
        case .candidate(_, let connection, _, let candidate): pipe(connection)?.add(candidate)
        // Nobody calls a device that only joined.
        case .offer: break
        }
    }
    private func pipe(_ connection: String) -> PeerPipe? { [data, media].compactMap { $0 }.first { $0.id == connection } }
    private func mend() {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            if let self, !isOver { signalling.reconnect() }
        }
    }

    /// The other side opens the data channel.
    func accept(_ connection: String, _ sdp: String) {
        guard !isOver, data == nil else { return }
        data = pipe(connection, .data)
        data?.take(.offer, sdp)
    }
    /// The other side calls with its camera. Answered as soon as the own camera is there.
    func ring(_ connection: String, _ sdp: String) {
        guard !isOver, media == nil, ringing == nil else { return }
        ringing = (connection, sdp)
        answer()
    }
    private func answer() {
        guard let ringing, eye != nil else { return }
        self.ringing = nil
        media = pipe(ringing.connection, .media)
        media?.take(.offer, ringing.sdp)
    }

    private func pipe(_ id: String, _ channel: PeerChannel) -> PeerPipe? {
        let made = PeerPipe(id, channel, peer, servers, signalling)
        guard let made else { end(.negotiation); return nil }
        if channel == .media, let eye { made.send(eye.track) }
        made.onOpen = { [weak self] in
            guard let self, !isOpen, !isOver else { return }
            isOpen = true
            tell(.open)
        }
        made.onMessage = { [weak self] buffer in
            guard let self, !isOver else { return }
            tell(buffer.isBinary ? .bytes(buffer.data) : .text(String(decoding: buffer.data, as: UTF8.self)))
        }
        made.onTrack = { [weak self] track in self?.watch(track) }
        made.onEnd = { [weak self] failure in
            guard let self else { return }
            end(isOpen ? nil : failure)
        }
        return made
    }
    private func watch(_ track: RTCVideoTrack) {
        guard friend == nil, !isOver else { return }
        friend = FriendEye(track) { [weak self] feed in if let self, !isOver { tell(.video(feed)) } }
    }

    // MARK: the model's side

    func send(_ text: String) { if isOpen { data?.send(RTCDataBuffer(data: Data(text.utf8), isBinary: false)) } }
    func send(_ bytes: Data) { if isOpen { data?.send(RTCDataBuffer(data: bytes, isBinary: true)) } }

    func show(_ camera: any VideoFeed) {
        guard !isOver, let camera = camera as? PictureFeed else { return }
        if let eye { eye.look(at: camera); return }
        let eye = OwnEye()
        self.eye = eye
        eye.look(at: camera)
        if joined {
            media = pipe(PeerSignalling.newConnection(.media), .media)
            media?.call()
        } else { answer() }
    }

    /// Over from outside.
    func end(_ failure: PeerFailure?) {
        guard !isOver else { return }
        shut()
        finish()
        tell(.closed(failure))
    }
    func close() {
        guard !isOver else { return }
        shut()
        onEvent = nil; held = []
        Task {
            // What was handed over leaves first.
            let latest = ContinuousClock.now + .milliseconds(250)
            while unsent > 0, ContinuousClock.now < latest { try? await Task.sleep(for: .milliseconds(20)) }
            try? await Task.sleep(for: .milliseconds(40))
            finish()
        }
    }
    private func shut() {
        isOver = true; isOpen = false; ringing = nil
        eye?.look(at: nil)
        friend?.stop()
    }
    private func finish() {
        data?.close(); media?.close()
        data = nil; media = nil; eye = nil; friend = nil
        if joined { signalling.close() }
        onOver?(); onOver = nil
    }
}

// MARK: - one peer connection

/// PeerJS uses two of these for a friend: one for the data channel, one for the cameras. Its own state is only touched on the main thread.
private final class PeerPipe: NSObject, RTCPeerConnectionDelegate, RTCDataChannelDelegate, @unchecked Sendable {
    let id: String
    var onOpen: (@MainActor () -> Void)?
    var onMessage: (@MainActor (RTCDataBuffer) -> Void)?
    var onTrack: (@MainActor (RTCVideoTrack) -> Void)?
    var onEnd: (@MainActor (PeerFailure?) -> Void)?
    private let channel: PeerChannel, peer: String, signalling: PeerSignalling
    private var web: RTCPeerConnection!
    private var line: RTCDataChannel?
    private var sender: RTCRtpSender?
    /// Own candidates wait until the other side has got the offer or the answer.
    private var waiting: [PeerCandidate] = [], isDescribed = false, isClosed = false

    init?(_ id: String, _ channel: PeerChannel, _ peer: String, _ servers: [IceServer], _ signalling: PeerSignalling) {
        self.id = id; self.channel = channel; self.peer = peer; self.signalling = signalling
        super.init()
        let settings = RTCConfiguration()
        settings.iceServers = servers.filter { !$0.urls.isEmpty }.map { RTCIceServer(urlStrings: $0.urls, username: $0.username, credential: $0.credential) }
        settings.iceCandidatePoolSize = 4
        settings.sdpSemantics = .unifiedPlan
        guard let web = Web.factory.peerConnection(with: settings, constraints: Web.constraints, delegate: self) else { return nil }
        self.web = web
    }

    var unsent: Int { Int(line?.bufferedAmount ?? 0) }
    func send(_ buffer: RTCDataBuffer) { _ = line?.sendData(buffer) }
    func send(_ track: RTCVideoTrack) { sender = web.add(track, streamIds: ["camera"]); limit() }
    /// The website does the same: a camera needs no more, and mobile data is dear.
    private func limit() {
        guard let sender else { return }
        let parameters = sender.parameters
        parameters.encodings.forEach { $0.maxBitrateBps = Web.mostBits }
        sender.parameters = parameters
    }

    // MARK: offer and answer

    func call() {
        if channel == .data {
            let settings = RTCDataChannelConfiguration()
            settings.isOrdered = true
            line = web.dataChannel(forLabel: id, configuration: settings)
            line?.delegate = self
        }
        web.offer(for: Web.constraints) { [weak self] offer, _ in onMain { self?.describe(offer) } }
    }
    func take(_ type: RTCSdpType, _ sdp: String) {
        web.setRemoteDescription(RTCSessionDescription(type: type, sdp: sdp)) { [weak self] error in
            onMain {
                guard let self, !self.isClosed else { return }
                guard error == nil else { self.over(.negotiation); return }
                self.signalling.ready(self.id)
                if type == .offer { self.web.answer(for: Web.constraints) { [weak self] answer, _ in onMain { self?.describe(answer) } } }
            }
        }
    }
    @MainActor private func describe(_ own: RTCSessionDescription?) {
        guard !isClosed else { return }
        guard let own else { over(.negotiation); return }
        web.setLocalDescription(own) { [weak self] error in
            onMain {
                guard let self, !self.isClosed else { return }
                guard error == nil else { self.over(.negotiation); return }
                if own.type == .offer { self.signalling.offer(to: self.peer, connection: self.id, channel: self.channel, sdp: own.sdp) } else {
                    self.signalling.answer(to: self.peer, connection: self.id, channel: self.channel, sdp: own.sdp)
                }
                self.isDescribed = true
                self.waiting.forEach { self.signalling.candidate(to: self.peer, connection: self.id, channel: self.channel, $0) }
                self.waiting = []
                self.limit()
            }
        }
    }
    @MainActor func add(_ candidate: PeerCandidate) {
        guard !isClosed else { return }
        trace("theirs", candidate.candidate)
        // One path that does not work is no reason to give up; the others are tried.
        web.add(RTCIceCandidate(sdp: candidate.candidate, sdpMLineIndex: Int32(candidate.sdpMLineIndex ?? 0), sdpMid: candidate.sdpMid)) { _ in }
    }
    @MainActor private func trace(_ what: String, _ candidate: String = "") {
        LivePeerNetwork.trace?("\(channel.rawValue) \(what) " + candidate.split(separator: " ").dropFirst(2).prefix(6).joined(separator: " "))
    }

    // MARK: end

    @MainActor private func over(_ failure: PeerFailure?) { if !isClosed { onEnd?(failure) } }
    func close() {
        guard !isClosed else { return }
        isClosed = true
        onOpen = nil; onMessage = nil; onTrack = nil; onEnd = nil
        signalling.forget(id)
        line?.delegate = nil
        line?.close()
        web.close()
    }

    // MARK: what WebRTC tells, on its own threads

    func peerConnection(_ peerConnection: RTCPeerConnection, didGenerate candidate: RTCIceCandidate) {
        guard !candidate.sdp.isEmpty else { return }
        let found = PeerCandidate(candidate: candidate.sdp, sdpMid: candidate.sdpMid, sdpMLineIndex: Int(candidate.sdpMLineIndex))
        onMain {
            guard !self.isClosed else { return }
            self.trace("own", found.candidate)
            if self.isDescribed { self.signalling.candidate(to: self.peer, connection: self.id, channel: self.channel, found) } else { self.waiting.append(found) }
        }
    }
    func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceConnectionState) {
        onMain { self.trace("ice \(newState.rawValue)") }
        switch newState {
        case .failed: onMain { self.over(.negotiation) }
        case .closed: onMain { self.over(nil) }
        // `disconnected` often mends itself.
        default: break
        }
    }
    func peerConnection(_ peerConnection: RTCPeerConnection, didOpen dataChannel: RTCDataChannel) {
        // At once, not on the main thread: a message may follow immediately.
        dataChannel.delegate = self
        onMain {
            guard !self.isClosed else { return }
            self.line = dataChannel
            if dataChannel.readyState == .open { self.onOpen?() }
        }
    }
    func peerConnection(_ peerConnection: RTCPeerConnection, didAdd rtpReceiver: RTCRtpReceiver, streams mediaStreams: [RTCMediaStream]) {
        guard let track = rtpReceiver.track as? RTCVideoTrack else { return }
        onMain { self.onTrack?(track) }
    }
    func peerConnection(_ peerConnection: RTCPeerConnection, didChange stateChanged: RTCSignalingState) {}
    func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceGatheringState) {}
    func peerConnection(_ peerConnection: RTCPeerConnection, didAdd stream: RTCMediaStream) {}
    func peerConnection(_ peerConnection: RTCPeerConnection, didRemove stream: RTCMediaStream) {}
    func peerConnection(_ peerConnection: RTCPeerConnection, didRemove candidates: [RTCIceCandidate]) {}
    func peerConnectionShouldNegotiate(_ peerConnection: RTCPeerConnection) {}

    func dataChannelDidChangeState(_ dataChannel: RTCDataChannel) {
        let state = dataChannel.readyState
        onMain { if state == .open { self.onOpen?() } else if state == .closed { self.over(nil) } }
    }
    func dataChannel(_ dataChannel: RTCDataChannel, didReceiveMessageWith buffer: RTCDataBuffer) {
        onMain { self.onOpen?(); self.onMessage?(buffer) }
    }
}

// MARK: - pictures

/// The own camera on its way out. Another camera takes over without a new call.
@MainActor private final class OwnEye {
    let track: RTCVideoTrack
    private let source: RTCVideoSource, capturer: RTCVideoCapturer
    private var feed: PictureFeed?
    init() {
        source = Web.factory.videoSource()
        capturer = RTCVideoCapturer(delegate: source)
        track = Web.factory.videoTrack(with: source, trackId: "camera")
    }
    func look(at new: PictureFeed?) {
        guard new !== feed else { return }
        feed?.stopSending(to: self)
        feed = new
        new?.send(to: self) { [source, capturer] picture in
            let time = Int64(CACurrentMediaTime() * 1_000_000_000)
            source.capturer(capturer, didCapture: RTCVideoFrame(buffer: RTCCVPixelBuffer(pixelBuffer: picture), rotation: ._0, timeStampNs: time))
        }
    }
}

/// The friend's camera: turns what arrives into upright pictures of a `PictureFeed`.
private final class FriendEye: NSObject, RTCVideoRenderer, @unchecked Sendable {
    private let track: RTCVideoTrack
    private let onFirst: @MainActor (PictureFeed) -> Void
    private let queue = DispatchQueue(label: "friend", qos: .userInteractive)
    private let painter = CIContext(options: [.cacheIntermediates: false, .workingColorSpace: NSNull()])
    private let pool = PicturePool()
    private let lock = NSLock()
    private var isBusy = false
    /// Only on the main actor
    private var feed: PictureFeed?, isStopped = false

    init(_ track: RTCVideoTrack, onFirst: @escaping @MainActor (PictureFeed) -> Void) {
        self.track = track; self.onFirst = onFirst
        super.init()
        track.add(self)
    }
    @MainActor func stop() { isStopped = true; track.remove(self) }

    func setSize(_ size: CGSize) {}
    func renderFrame(_ frame: RTCVideoFrame?) {
        guard let frame, lock.withLock({ if isBusy { return false }; isBusy = true; return true }) else { return }
        queue.async {
            let picture = autoreleasepool { self.upright(frame) }
            self.lock.withLock { self.isBusy = false }
            if let picture { onMain { self.show(picture) } }
        }
    }
    @MainActor private func show(_ picture: CVPixelBuffer) {
        guard !isStopped else { return }
        if let feed { feed.show(picture, plain: picture); return }
        let feed = PictureFeed()
        self.feed = feed
        feed.show(picture, plain: picture)
        onFirst(feed)
    }

    /// A phone sends its pictures lying down and says how to turn them.
    private func upright(_ frame: RTCVideoFrame) -> CVPixelBuffer? {
        guard let image = read(frame.buffer) else { return nil }
        let turn: CGImagePropertyOrientation = switch frame.rotation {
        case ._90: .right
        case ._180: .down
        case ._270: .left
        default: .up
        }
        let turned = image.oriented(turn), e = turned.extent
        guard e.width >= 2, e.height >= 2, let made = pool.picture(Int(e.width), Int(e.height)) else { return nil }
        painter.render(turned.transformed(by: CGAffineTransform(translationX: -e.minX, y: -e.minY)), to: made, bounds: CGRect(x: 0, y: 0, width: e.width, height: e.height), colorSpace: nil)
        return made
    }
    private func read(_ buffer: any RTCVideoFrameBuffer) -> CIImage? {
        if let native = buffer as? RTCCVPixelBuffer {
            let whole = CIImage(cvPixelBuffer: native.pixelBuffer), w = CGFloat(native.cropWidth), h = CGFloat(native.cropHeight)
            return whole.cropped(to: CGRect(x: CGFloat(native.cropX), y: whole.extent.height - CGFloat(native.cropY) - h, width: w, height: h))
        }
        let planes = buffer.toI420()
        let w = Int(planes.width) & ~1, h = Int(planes.height) & ~1
        var made: CVPixelBuffer?
        CVPixelBufferCreate(nil, w, h, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary, kCVPixelBufferMetalCompatibilityKey: true] as CFDictionary, &made)
        guard let made else { return nil }
        CVBufferSetAttachment(made, kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_601_4, .shouldPropagate)
        CVPixelBufferLockBaseAddress(made, [])
        defer { CVPixelBufferUnlockBaseAddress(made, []) }
        guard let light = CVPixelBufferGetBaseAddressOfPlane(made, 0), let colour = CVPixelBufferGetBaseAddressOfPlane(made, 1)?.assumingMemoryBound(to: UInt8.self) else { return nil }
        let lightRow = CVPixelBufferGetBytesPerRowOfPlane(made, 0), colourRow = CVPixelBufferGetBytesPerRowOfPlane(made, 1)
        for y in 0..<h { memcpy(light + y * lightRow, planes.dataY + y * Int(planes.strideY), w) }
        for y in 0..<h / 2 {
            let u = planes.dataU + y * Int(planes.strideU), v = planes.dataV + y * Int(planes.strideV), to = colour + y * colourRow
            for x in 0..<w / 2 { to[2 * x] = u[x]; to[2 * x + 1] = v[x] }
        }
        return CIImage(cvPixelBuffer: made)
    }
}
#endif
