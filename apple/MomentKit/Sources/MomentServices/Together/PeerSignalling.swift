import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Why the connection server or a peer could not be reached. The words are those of PeerJS.
public enum PeerFailure: Error, Equatable, Sendable {
    /// The id I asked for does not exist: wrong link, or the other side closed.
    case unavailable
    /// Someone else has my id.
    case idTaken
    /// The connection server could not be reached or refused me.
    case server
    /// The two devices found no way to each other.
    case negotiation
}

/// One WebSocket. The callbacks come in order; after `onClose` nothing more comes.
public protocol PeerSocket: AnyObject {
    var onText: ((String) -> Void)? { get set }
    var onClose: (() -> Void)? { get set }
    func open(_ url: URL)
    func send(_ text: String)
    func close()
}

public enum PeerChannel: String, Sendable { case data, media }

/// A network path one side offers to the other (`RTCIceCandidate.toJSON()`).
public struct PeerCandidate: Equatable, Sendable {
    public var candidate: String
    public var sdpMid: String?
    public var sdpMLineIndex: Int?
    public var usernameFragment: String?
    public init(candidate: String, sdpMid: String? = nil, sdpMLineIndex: Int? = nil, usernameFragment: String? = nil) {
        self.candidate = candidate; self.sdpMid = sdpMid; self.sdpMLineIndex = sdpMLineIndex; self.usernameFragment = usernameFragment
    }
}

/// What the connection server tells this device.
public enum PeerSignal: Equatable, Sendable {
    /// Registered under this id; others can connect now.
    case open(id: String)
    case offer(from: String, connection: String, channel: PeerChannel, sdp: String)
    case answer(from: String, connection: String, channel: PeerChannel, sdp: String)
    case candidate(from: String, connection: String, channel: PeerChannel, PeerCandidate)
    /// This peer has left the server: its connections are over.
    case left(String)
    /// The peer I called does not exist.
    case unavailable(String)
    /// The line to the server is down. Open connections go on; `reconnect()` registers the same id again.
    case lost
    /// Not registered at all; a new start is needed.
    case failed(PeerFailure)
}

/// The signalling part of PeerJS 1.5.5 (the website uses `lib/peerjs.min.js`), so that an app and a browser can meet.
/// It knows nothing about WebRTC: it carries offers, answers and candidates between two devices.
/// Use it from the main actor (or from one queue); it has no lock.
public final class PeerSignalling {
    static let version = "1.5.5", host = "0.peerjs.com:443", heartbeat = 5.0
    public var onSignal: ((PeerSignal) -> Void)?
    /// The id at the server, once known.
    public private(set) var id: String?
    public private(set) var isOnline = false
    private let transport: any HTTPTransport
    private let makeSocket: () -> any PeerSocket
    private let clock: TogetherClock
    /// The same for the whole life, also after a reconnect: it proves that the id is mine.
    private let token = PeerSignalling.random()
    private var socket: (any PeerSocket)?
    private var beat: Task<Void, Never>?
    private var hasBeenOpen = false, isClosed = false
    /// Candidates may arrive before the offer, or before the connection can take them.
    private var early: [String: [PeerSignal]] = [:]
    private var ready: Set<String> = []

    public init(transport: any HTTPTransport, clock: TogetherClock = .real, makeSocket: @escaping () -> any PeerSocket) {
        self.transport = transport; self.clock = clock; self.makeSocket = makeSocket
    }

    /// Registers `id`, or a random id from the server.
    @MainActor public func start(id wanted: String? = nil) async {
        if let wanted { id = wanted } else {
            let stamp = "\(Int(clock.now().timeIntervalSince1970 * 1000))\(Double.random(in: 0..<1))"
            let request = URLRequest(url: URL(string: "https://\(Self.host)/peerjs/id?ts=\(stamp)&version=\(Self.version)")!, timeoutInterval: AppConfig.requestTimeout)
            guard let (data, response) = try? await transport.send(request), response.statusCode == 200, let text = String(data: data, encoding: .utf8), Self.isID(text) else {
                if !isClosed { onSignal?(.failed(.server)) }
                return
            }
            id = text
        }
        if !isClosed { connect() }
    }

    /// Registers the same id again after `.lost`.
    @MainActor public func reconnect() { if !isClosed, socket == nil, id != nil { connect() } }

    @MainActor private func connect() {
        guard let id else { return }
        let socket = makeSocket()
        self.socket = socket
        socket.onText = { [weak self, weak socket] text in if let self, self.socket === socket { self.received(text) } }
        socket.onClose = { [weak self, weak socket] in if let self, self.socket === socket { self.drop(.server) } }
        socket.open(URL(string: "wss://\(Self.host)/peerjs?key=peerjs&id=\(id)&token=\(token)&version=\(Self.version)")!)
        beat = Task { @MainActor [weak self, clock] in
            while (try? await clock.sleep(Self.heartbeat)) != nil { guard let self else { return }; self.post(["type": "HEARTBEAT"]) }
        }
    }

    /// Ends for good.
    public func close() {
        isClosed = true
        shut()
        early = [:]; ready = []
    }
    private func shut() {
        beat?.cancel(); beat = nil
        isOnline = false
        let old = socket
        socket = nil
        old?.onText = nil; old?.onClose = nil
        old?.close()
    }
    /// Like PeerJS: once registered, a broken line can be mended; before that, or with a wrong id, it cannot.
    private func drop(_ failure: PeerFailure) {
        guard !isClosed else { return }
        shut()
        if hasBeenOpen, failure != .idTaken { onSignal?(.lost) } else { onSignal?(.failed(failure)) }
    }

    // MARK: messages out

    public func offer(to peer: String, connection: String, channel: PeerChannel, sdp: String) {
        var payload: [String: Any] = ["sdp": ["type": "offer", "sdp": sdp], "type": channel.rawValue, "connectionId": connection]
        // A web host picks its decoder from `serialization`; "raw" is the only one both sides use.
        if channel == .data { payload["label"] = connection; payload["reliable"] = true; payload["serialization"] = "raw" }
        post(["type": "OFFER", "payload": payload, "dst": peer])
    }
    public func answer(to peer: String, connection: String, channel: PeerChannel, sdp: String) {
        post(["type": "ANSWER", "payload": ["sdp": ["type": "answer", "sdp": sdp], "type": channel.rawValue, "connectionId": connection] as [String: Any], "dst": peer])
    }
    public func candidate(to peer: String, connection: String, channel: PeerChannel, _ candidate: PeerCandidate) {
        var c: [String: Any] = ["candidate": candidate.candidate]
        c["sdpMid"] = candidate.sdpMid; c["sdpMLineIndex"] = candidate.sdpMLineIndex; c["usernameFragment"] = candidate.usernameFragment
        post(["type": "CANDIDATE", "payload": ["candidate": c, "type": channel.rawValue, "connectionId": connection] as [String: Any], "dst": peer])
    }
    private func post(_ message: [String: Any]) {
        guard let socket, let data = try? JSONSerialization.data(withJSONObject: message) else { return }
        socket.send(String(decoding: data, as: UTF8.self))
    }

    /// The connection has its remote description: candidates that came before are delivered now, later ones at once.
    public func ready(_ connection: String) {
        ready.insert(connection)
        early.removeValue(forKey: connection)?.forEach { onSignal?($0) }
    }
    /// The connection is over.
    public func forget(_ connection: String) { ready.remove(connection); early[connection] = nil }

    // MARK: messages in

    func received(_ text: String) {
        guard let message = Wire.read(text), let type = message["type"] as? String else { return }
        let from = message["src"] as? String ?? "", payload = message["payload"] as? [String: Any] ?? [:]
        switch type {
        case "OPEN": isOnline = true; hasBeenOpen = true; onSignal?(.open(id: id ?? ""))
        case "ID-TAKEN": drop(.idTaken)
        case "INVALID-KEY", "ERROR": drop(.server)
        case "LEAVE": onSignal?(.left(from))
        case "EXPIRE": onSignal?(.unavailable(from))
        case "OFFER", "ANSWER":
            guard let connection = payload["connectionId"] as? String, let channel = PeerChannel(rawValue: payload["type"] as? String ?? ""), let sdp = (payload["sdp"] as? [String: Any])?["sdp"] as? String else { return }
            onSignal?(type == "OFFER" ? .offer(from: from, connection: connection, channel: channel, sdp: sdp) : .answer(from: from, connection: connection, channel: channel, sdp: sdp))
        case "CANDIDATE":
            guard let connection = payload["connectionId"] as? String, let c = payload["candidate"] as? [String: Any], let line = c["candidate"] as? String, !line.isEmpty else { return }
            let signal = PeerSignal.candidate(from: from, connection: connection, channel: PeerChannel(rawValue: payload["type"] as? String ?? "") ?? .data,
                                              PeerCandidate(candidate: line, sdpMid: c["sdpMid"] as? String, sdpMLineIndex: Wire.int(c["sdpMLineIndex"]), usernameFragment: c["usernameFragment"] as? String))
            // A stranger could send candidates for connections that never come: keep a bounded number.
            if ready.contains(connection) { onSignal?(signal) } else if early.count < 50, early[connection, default: []].count < 100 { early[connection, default: []].append(signal) }
        default: break
        }
    }

    public static func newConnection(_ channel: PeerChannel) -> String { (channel == .data ? "dc_" : "mc_") + random() }
    static func random() -> String { let letters = Array("0123456789abcdefghijklmnopqrstuvwxyz"); return String((0..<11).map { _ in letters.randomElement()! }) }
    static func isID(_ text: String) -> Bool { text.wholeMatch(of: #/[A-Za-z0-9]+(?:[ _-][A-Za-z0-9]+)*/#) != nil }
}

/// The real WebSocket. Its callbacks arrive on the main queue.
public final class URLSessionPeerSocket: PeerSocket, @unchecked Sendable {
    public var onText: ((String) -> Void)?
    public var onClose: (() -> Void)?
    private var task: URLSessionWebSocketTask?
    public init() {}
    public func open(_ url: URL) {
        let task = URLSession.shared.webSocketTask(with: url)
        self.task = task
        task.resume()
        listen(task)
    }
    private func listen(_ task: URLSessionWebSocketTask) {
        task.receive { result in
            DispatchQueue.main.async {
                guard self.task === task else { return }
                switch result {
                case .success(.string(let text)): self.onText?(text)
                case .success: break
                case .failure: self.fail(); return
                }
                if self.task === task { self.listen(task) }
            }
        }
    }
    public func send(_ text: String) {
        let task = task
        task?.send(.string(text)) { error in if error != nil { DispatchQueue.main.async { if self.task === task { self.fail() } } } }
    }
    public func close() { let old = task; task = nil; old?.cancel(with: .goingAway, reason: nil) }
    private func fail() { task = nil; onClose?() }
}
