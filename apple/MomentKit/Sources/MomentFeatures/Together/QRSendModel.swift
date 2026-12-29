import Foundation
import MomentEngine
import MomentServices
import Observation

/// QR로 보내기: the finished strip goes straight from this device to every phone that scans the code. Nothing is uploaded.
/// Keep one model for the whole editing session: the code goes on working when the sheet is closed.
@MainActor @Observable public final class QRSendModel {
    public enum State: Equatable, Sendable { case off, preparing, ready, sending, sent, broken, failed }
    public private(set) var state = State.off
    /// What the QR code holds.
    public private(set) var link: URL?
    public var status: String {
        switch state {
        case .off: ""
        case .preparing: link == nil ? L("QR을 만드는 중…") : L("다시 연결하는 중…")
        case .ready: L("QR을 찍어 주세요")
        case .sending: L("핸드폰이 연결됐어요. 보내는 중…")
        case .sent: L("보냈어요. 다른 핸드폰도 QR을 찍으면 받을 수 있어요")
        case .broken: L("보내다가 끊겼어요. QR을 다시 찍어 주세요")
        case .failed: L("연결 서버에 닿지 못했어요. 잠시 뒤 다시 눌러 주세요")
        }
    }

    @ObservationIgnored private let rooms: RoomService
    @ObservationIgnored private let network: any PeerNetwork
    @ObservationIgnored private let device: any TogetherDevice
    /// Builds the files at the moment a phone connects, so the newest changes are in them: the strip as PNG, the film of the session,
    /// the moving strip as GIF.
    @ObservationIgnored private let files: @MainActor () async -> [SendFile]
    @ObservationIgnored private let edition: @MainActor () -> String
    @ObservationIgnored private let clock: TogetherClock
    @ObservationIgnored private let timers: TogetherTimers
    @ObservationIgnored private var host: (any PeerHost)?
    /// Hosts that lost the server while a phone was still receiving from them.
    @ObservationIgnored private var retired: [any PeerHost] = []
    @ObservationIgnored private var isOnline = false
    @ObservationIgnored private var phones: [ObjectIdentifier: any PeerLink] = [:]
    @ObservationIgnored private var sending = 0
    @ObservationIgnored private var attempt = 0

    public init(rooms: RoomService, network: any PeerNetwork, device: any TogetherDevice, edition: @escaping @MainActor () -> String, files: @escaping @MainActor () async -> [SendFile], clock: TogetherClock = .real) {
        self.rooms = rooms; self.network = network; self.device = device; self.edition = edition; self.files = files; self.clock = clock
        timers = TogetherTimers(clock)
    }

    /// The sheet opened (again).
    public func open() async {
        device.keepAwake(true, reason: "send")
        if let host {
            if !isOnline { state = .preparing; host.reconnect() } else if sending == 0 { state = .ready }
            return
        }
        guard state != .preparing else { return }
        state = .preparing
        attempt += 1
        let mine = attempt, servers = await rooms.iceServers()
        guard mine == attempt else { return }
        let host = network.host(nil, servers: servers)
        self.host = host
        host.onEvent = { [weak self, weak host] event in
            guard let self, let host, self.host === host else { return }
            switch event {
            case .open(let id):
                isOnline = true
                link = TogetherLink.receive(peerID: id, edition: edition()).url
                if state == .preparing { state = .ready }
            case .link(let link): give(link)
            case .lost: isOnline = false; timers.after(1.5, "reconnect") { [weak host] in host?.reconnect() }
            case .failed:
                // A phone that is receiving does not need the server any more.
                isOnline = false
                self.host = nil; self.link = nil
                if sending == 0 { host.close(); state = .failed } else { retired.append(host) }
            }
        }
    }
    /// The sheet closed; running transfers and the code go on.
    public func close() { if sending == 0 { device.keepAwake(false, reason: "send") } }
    public func appIsBack() { if !isOnline { host?.reconnect() } }
    /// The editing session is over: the code stops working.
    public func end() {
        attempt += 1
        timers.stop()
        phones.values.forEach { $0.onEvent = nil; $0.close() }
        host?.onEvent = nil; host?.close()
        retired.forEach { $0.close() }
        phones = [:]; host = nil; retired = []; isOnline = false; link = nil; state = .off
        device.keepAwake(false, reason: "send")
    }

    /// Every phone gets its own transfer; several at the same time are fine.
    private func give(_ phone: any PeerLink) {
        let key = ObjectIdentifier(phone)
        phones[key] = phone
        phone.onEvent = { [weak self] event in
            guard let self, let phone = phones[key] else { return }
            switch event {
            case .open: Task { await self.send(to: phone) }
            // The phone keeps the connection until it has everything, so only the end of an unfinished one matters.
            case .closed: phones[key] = nil
            default: break
            }
        }
    }
    private func send(to phone: any PeerLink) async {
        let mine = attempt
        state = .sending
        sending += 1
        let files = await files()
        var done = !files.isEmpty && phone.isOpen
        if done {
            phone.send(TransferMessage.files(files.map { .init(name: $0.name, type: $0.type, size: $0.data.count) }).text)
            for file in files { guard await phone.push(file.data, clock) else { done = false; break } }
            if done { phone.send(TransferMessage.done.text) }
        }
        sending -= 1
        if mine == attempt { state = done ? .sent : .broken }
    }
}
