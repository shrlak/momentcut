import Foundation

/// 친구 초대 as the server counts it.
public struct InviteInfo: Decodable, Equatable, Sendable {
    public var enabled: Bool
    public var code: String?
    public var invited, max, perInvite, earned: Int
    /// The website's address; it works in every browser.
    public var link: URL? { code.flatMap { URL(string: AppConfig.website.absoluteString + "?invite=" + $0) } }
}

/// Invite links: my own link, and a friend's code that waits for the first login.
public final class InviteService: Sendable {
    private struct Waiting: Codable { var code: String; var at: Date }
    private static let key = "momentcut:invite"
    private static let life: TimeInterval = 30 * 86_400
    /// Answers after which asking again is useless. Anything else (network, too many calls) keeps the code.
    static let settled: Set = ["self_invite", "already_claimed", "not_new", "invite_full", "invalid_invite", "invites_off", "not_found", "login_required", "bad_request"]
    private let api: APIClient
    private let store: any KeyValueStore
    private let now: @Sendable () -> Date

    public init(api: APIClient, store: any KeyValueStore, now: @escaping @Sendable () -> Date = { Date() }) { self.api = api; self.store = store; self.now = now }

    public func info() async throws -> InviteInfo { try await api.call("invite-get") }

    /// Finds the code in a link or in typed text; nil when there is none.
    public static func code(in text: String) -> String? {
        let found = URLComponents(string: text.trimmingCharacters(in: .whitespacesAndNewlines))?.queryItems?.first { $0.name == "invite" }?.value ?? text
        let code = found.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return (6...16).contains(code.count) && code.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) } ? code : nil
    }
    /// The code that waits for a login, for 30 days.
    public var waiting: String? {
        guard let kept = store.value(Waiting.self, Self.key), now().timeIntervalSince(kept.at) < Self.life else { return nil }
        return kept.code
    }
    public func keep(_ code: String) { store.store(Waiting(code: code, at: now()), Self.key) }

    /// Claims the waiting code; nil when none waits. Returns the Moments received.
    public func claim() async throws -> Int? {
        struct Answer: Decodable { var credited: Int }
        guard let code = waiting else { return nil }
        do {
            let answer: Answer = try await api.call("invite-claim", ["code": code])
            store.set(nil, for: Self.key)
            return answer.credited
        } catch let error as APIError {
            if Self.settled.contains(error.code) { store.set(nil, for: Self.key) }
            throw error
        }
    }
}
