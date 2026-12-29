import Foundation
import MomentEngine
import MomentServices
import Observation

/// Brings event albums online, one photo at a time, oldest first, and deletes there what was deleted here. One instance for the whole app, because it
/// goes on while no album is open. Every finished photo is remembered at once, so an interrupted upload continues later.
@MainActor @Observable public final class EventUploader {
    /// The event being uploaded now.
    public private(set) var busy: String?
    /// The last problem of an event, for its album screen.
    public private(set) var problems: [String: String] = [:]

    private let store: EventStore, service: OnlineAlbumService, tools: any ImageTools, announcer: any Announcer, isSignedIn: () -> Bool, sleep: EventSleep
    private var queue: [(event: String, byHand: Bool)] = []
    private var retrying: Task<Void, Never>?

    public init(store: EventStore, service: OnlineAlbumService, tools: any ImageTools, announcer: any Announcer, isSignedIn: @escaping () -> Bool, sleep: @escaping EventSleep = eventSleep) {
        self.store = store; self.service = service; self.tools = tools; self.announcer = announcer; self.isSignedIn = isSignedIn; self.sleep = sleep
    }

    /// Photos that are not online yet.
    public func waiting(_ event: String) -> Int {
        let done = store.event(event)?.uploaded ?? [:]
        return store.photos(event).filter { done[$0.id] == nil }.count
    }

    /// The album changed: sends new photos (when "새 사진 자동으로 올리기" is on) and deletes removed ones.
    public func photosChanged(_ event: String) {
        guard store.event(event)?.album != nil else { return }
        Task { await sleep(0.4); await run(event, byHand: false) }
    }
    /// When the app opens, when the network is back, and after a login.
    public func resume() async { for event in store.events where event.album != nil { await run(event.id, byHand: false) } }
    /// "새 사진 올리기"
    public func upload(_ event: String) async { await run(event, byHand: true) }

    private func run(_ event: String, byHand: Bool) async {
        queue.append((event, byHand))
        guard busy == nil else { return }
        while !queue.isEmpty {
            let next = queue.removeFirst()
            busy = next.event
            await work(next.event, next.byHand)
        }
        busy = nil
    }

    private func work(_ id: String, _ byHand: Bool) async {
        guard isSignedIn(), store.event(id)?.album != nil else { return }
        problems[id] = nil
        var skipped = Set<String>(), album = ""
        do {
            while let event = store.event(id), let online = event.album {
                album = online.id
                if online.isOver(at: Date()) { throw APIError("expired") }
                if let gone = event.toDelete.first {
                    try await service.delete(album: online.id, photo: gone)
                    store.update(id) { $0.toDelete.removeAll { $0 == gone } }
                    continue
                }
                guard byHand || event.autoUpload, let photo = store.photos(id).last(where: { event.uploaded[$0.id] == nil && !skipped.contains($0.id) }) else { break }
                do {
                    let sent = try await service.upload(try await jpeg(store.url(photo, of: id)), to: online.id)
                    // Meanwhile the album or the photo may have been deleted here.
                    guard store.event(id)?.album?.id == online.id else { continue }
                    let still = store.photos(id).contains { $0.id == photo.id }
                    store.update(id) { if still { $0.uploaded[photo.id] = sent } else { $0.toDelete.append(sent) } }
                } catch let error as APIError where ["too_large", "bad_request"].contains(error.code) {
                    // One photo the server does not take must not hold up the others.
                    skipped.insert(photo.id)
                    problems[id] = EventTexts.online(error)
                }
            }
            if byHand { announcer.say(problems[id] ?? L("모두 올렸어요")) }
        } catch {
            let error = error as? APIError ?? APIError("")
            var text = EventTexts.online(error)
            if error.code == "not_found" {
                // Also the answer for somebody else's album: only forget it when nobody can open it any more.
                if await isGone(album) { forget(id, album) } else { text = EventTexts.online(APIError("not_owner")) }
            }
            problems[id] = text
            if byHand { announcer.say(text) }
            if error.isOffline || ["rate_limited", "storage_busy", "server"].contains(error.code) { retry(id, after: error.retryAfter ?? 30) }
        }
    }
    private func isGone(_ album: String) async -> Bool {
        do { _ = try await service.view(album); return false } catch { return (error as? APIError)?.code == "not_found" }
    }
    private func forget(_ id: String, _ album: String) {
        guard store.event(id)?.album?.id == album else { return }
        store.update(id) { $0.album = nil; $0.uploaded = [:]; $0.toDelete = [] }
    }
    private func retry(_ event: String, after seconds: Double) {
        retrying?.cancel()
        retrying = Task { [weak self, sleep] in
            await sleep(seconds)
            if !Task.isCancelled { await self?.run(event, byHand: false) }
        }
    }

    private struct Box: @unchecked Sendable { let image: any CanvasImage }
    private func jpeg(_ file: URL) async throws -> Data {
        let tools = tools
        return try await Task.detached {
            guard let data = try? Data(contentsOf: file) else { throw APIError("bad_request") }
            if data.count <= OnlineAlbumService.maxBytes, data.starts(with: [0xff, 0xd8, 0xff]) { return data }
            guard let image = tools.decode(data) else { throw APIError("bad_request") }
            return try OnlineAlbumService.jpeg(from: data, sides: (image.pixelWidth, image.pixelHeight)) { side, quality in tools.jpeg(tools.fitted(image, side: side), quality: quality) }
        }.value
    }
}

/// Texts that several event screens share.
enum EventTexts {
    static func online(_ error: Error) -> String {
        switch (error as? APIError)?.code {
        case "rate_limited": L("요청이 너무 많아요. 잠시 뒤 다시 해 주세요.")
        case "daily_limit": L("오늘 올릴 수 있는 양을 다 썼어요. 내일 다시 올려 주세요.")
        case "storage_full": L("온라인 앨범 저장 공간이 가득 찼어요.")
        case "album_full": L("이 앨범에 올릴 수 있는 사진 수를 다 채웠어요.")
        case "too_many_albums": L("온라인 앨범은 10개까지 만들 수 있어요. 안 쓰는 앨범을 지워 주세요.")
        case "account_required": L("로그인한 계정으로만 온라인 앨범을 만들 수 있어요.")
        case "not_configured": L("온라인 앨범은 아직 준비 중이에요.")
        case "not_found": L("온라인 앨범을 찾지 못했어요. 기간이 지나 지워졌을 수 있어요.")
        case "not_owner": L("이 앨범을 만든 계정으로 로그인해 주세요.")
        case "expired": L("온라인 앨범 기간이 끝났어요.")
        case "network", "timeout": L("서버에 연결하지 못했어요. 인터넷 연결을 확인해 주세요.")
        case "too_large": L("사진이 너무 커요.")
        default: L("잠시 뒤 다시 해 주세요.")
        }
    }
    /// "2027. 3. 29.", in English "3/29/2027", as the website writes it.
    static func day(_ date: Date) -> String {
        let d = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return Localizer.shared.language == .en ? "\(d.month!)/\(d.day!)/\(d.year!)" : "\(d.year!). \(d.month!). \(d.day!)."
    }
    /// "2026-12-25"
    static func isoDay(_ date: Date) -> String {
        let d = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", d.year!, d.month!, d.day!)
    }
    static func line(_ parts: [String]) -> String { parts.filter { !$0.isEmpty }.joined(separator: " · ") }
    /// "001"
    static func number(_ n: Int) -> String { String(format: "%03d", n) }
}
