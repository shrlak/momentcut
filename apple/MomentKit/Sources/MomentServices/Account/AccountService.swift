import Foundation

extension Date {
    /// The server counts milliseconds since 1970.
    init(milliseconds: Double) { self.init(timeIntervalSince1970: milliseconds / 1000) }
    var milliseconds: Double { (timeIntervalSince1970 * 1000).rounded() }
}

/// 프로필 as the server keeps it. It is never stored on the device.
public struct Profile: Codable, Equatable, Sendable {
    /// Name, birthday and contact e-mail are saved once and then locked.
    public struct Locked: Codable, Equatable, Sendable { public var name, birthday, contactEmail: Bool }
    public var name: String
    /// "data:image/jpeg;base64,…" or ""
    public var photo: String
    /// "+821012345678", or bare digits from an old version, or ""
    public var phone: String
    public var contactEmail: String
    /// "YYYY-MM-DD" or ""
    public var birthday: String
    public var sellerName: String
    public var sellerAgreedAt: Double?
    public var locked: Locked
    public var photoData: Data? { photo.split(separator: ",").last.flatMap { photo.isEmpty ? nil : Data(base64Encoded: String($0)) } }
    public var hasLocked: Bool { locked.name || locked.birthday || locked.contactEmail }
}

/// The yearly gift: given by the server on the birthday, 30 days after the birthday was saved at the earliest.
public struct BirthdayGift: Codable, Equatable, Sendable {
    public struct Granted: Codable, Equatable, Sendable { public var year, credits: Int; public var seen: Bool }
    /// Moments per year
    public var credits: Int
    /// The day from which a gift is possible (milliseconds)
    public var eligibleFrom: Double?
    /// Sent for 7 days after the gift.
    public var granted: Granted?
    public var justGranted: Bool
}

/// Answer of `profile-get`.
public struct ProfileAnswer: Decodable, Sendable {
    public struct Login: Decodable, Sendable { public var provider: String?; public var email: String }
    public struct Balance: Decodable, Sendable { public var balance, earned: Int }
    public var profile: Profile
    public var login: Login
    public var wallet: Balance
    public var birthday: BirthdayGift?
}

/// What `profile-update` may carry; only fields that are set are sent.
public struct ProfileChanges: Encodable, Equatable, Sendable {
    public var name, birthday, contactEmail, phone, sellerName: String?
    /// true or not sent: the agreement cannot be taken back in the app.
    public var sellerAgree: Bool?
    public init() {}
    public var isEmpty: Bool { self == ProfileChanges() }
}

/// 광고성 정보 수신 동의, one answer for each channel with its date (정보통신망법 제50조).
public struct Consents: Codable, Equatable, Sendable {
    public struct Answer: Codable, Equatable, Sendable {
        public var on: Bool
        public var at: Double?
        public var date: Date? { at.map(Date.init(milliseconds:)) }
    }
    public var sms, email: Answer
    /// false until the person has answered once, on any device
    public var asked: Bool
}

/// What came back from the login page.
public enum LoginReturn: Equatable, Sendable { case ticket(String), failed(String) }

/// Login over the server's login page, profile, consents, birthday gift and deletion.
public final class AccountService: @unchecked Sendable {
    private struct Pending: Codable { var provider: LoginProvider; var verifier: String; var at: Date }
    private struct LoginTime: Codable { var uid: String; var at: Date }
    private struct Redeemed: Decodable { var provider: LoginProvider; var idToken, rawNonce, displayName, customToken, photoURL: String? }
    private static let pendingKey = "momentcut:login-pending", timeKey = "momentcut:login-time", cleanedKey = "momentcut:deleted-data", askedKey = "momentcut:consent-asked:"
    private static let pendingLife: TimeInterval = 15 * 60
    /// The largest profile photo the app sends (the server takes 64 KB).
    public static let photoLimit = 60 * 1024, photoSide = 256

    public let api: APIClient
    private let store: any KeyValueStore
    private let secrets: any SecretStore
    private let now: @Sendable () -> Date
    private let lock = NSLock()
    private var usedTickets: Set<String> = []

    public init(api: APIClient, store: any KeyValueStore, secrets: any SecretStore, now: @escaping @Sendable () -> Date = { Date() }) {
        self.api = api; self.store = store; self.secrets = secrets; self.now = now
    }

    // MARK: Login

    /// Starts a login and returns the page to open. It is good for 15 minutes, also after a restart of the app.
    public func startLogin(_ provider: LoginProvider) -> URL {
        let pkce = PKCE()
        secrets.setSecret(try? JSONEncoder().encode(Pending(provider: provider, verifier: pkce.verifier, at: now())), for: Self.pendingKey)
        return URL(string: AppConfig.apiBase.absoluteString + "/auth/start?provider=\(provider.rawValue)&return=native&challenge=\(pkce.challenge)")!
    }
    public func forgetLogin() { secrets.setSecret(nil, for: Self.pendingKey) }

    /// Reads momentcut://auth/callback?ticket=… or ?error=…; nil for every other address.
    public static func loginReturn(_ url: URL) -> LoginReturn? {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false), url.absoluteString.lowercased().hasPrefix(AppConfig.callbackURL) else { return nil }
        let value = { (name: String) in parts.queryItems?.first { $0.name == name }?.value }
        if let word = value("error") { return .failed(word) }
        guard let ticket = value("ticket"), ticket.count == 43, ticket.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return .failed("bad_request") }
        return .ticket(ticket)
    }

    /// Exchanges the ticket for a login; nil when this ticket was already used (the address can arrive twice).
    public func finishLogin(ticket: String) async throws -> User? {
        guard lock.withLock({ usedTickets.insert(ticket).inserted }) else { return nil }
        let pending = secrets.secret(Self.pendingKey).flatMap { try? JSONDecoder().decode(Pending.self, from: $0) }
        forgetLogin()
        guard let pending, now().timeIntervalSince(pending.at) < Self.pendingLife else { throw APIError("login_expired") }
        let answer: Redeemed = try await api.call("auth-redeem", ["ticket": ticket, "verifier": pending.verifier])
        let user: User
        if let token = answer.customToken {
            user = try await api.session.signIn(customToken: token, provider: answer.provider, name: answer.displayName ?? "", photo: answer.photoURL ?? "")
        } else if let token = answer.idToken {
            user = try await api.session.signIn(provider: answer.provider, idToken: token, rawNonce: answer.rawNonce, name: answer.displayName ?? "")
        } else { throw APIError("auth") }
        store.store(LoginTime(uid: user.id, at: now()), Self.timeKey)
        return user
    }

    // MARK: Deletion

    /// Firebase deletes a login only within 5 minutes after signing in; half a minute is kept for the calls.
    public func signedInRecently(_ uid: String) -> Bool {
        guard let last = store.value(LoginTime.self, Self.timeKey) else { return false }
        return last.uid == uid && now().timeIntervalSince(last.at) < 4.5 * 60
    }
    /// The server's part is done for this account. It must not be asked again: it refuses the account from then on.
    public func isCleaned(_ uid: String) -> Bool { store.value(String.self, Self.cleanedKey) == uid }

    /// Removes everything the server has about the account. true: the login is gone as well.
    public func deleteData(of uid: String) async throws -> Bool {
        struct Body: Encodable { var confirm = "DELETE"; var clientDeletesAuth = true }
        struct Answer: Decodable { var authDeleted: Bool? }
        let answer: Answer = try await api.call("delete-account", Body())
        // The core starts a new anonymous account when the login is no longer valid; then nothing of this account was deleted.
        guard await api.session.user?.id == uid else { throw APIError("auth") }
        store.store(uid, Self.cleanedKey)
        return answer.authDeleted ?? true
    }
    /// Deletes the login itself. Error "login_too_old": the person must sign in once more.
    public func deleteLogin() async throws {
        do { try await api.session.deleteLogin() } catch let error as APIError {
            if error.message.hasPrefix("USER_NOT_FOUND") { await api.session.signOut(); return }
            if ["CREDENTIAL_TOO_OLD", "TOKEN_EXPIRED", "INVALID_ID_TOKEN"].contains(where: error.message.hasPrefix) { throw APIError("login_too_old") }
            throw error
        }
    }

    // MARK: Profile

    public func profile() async throws -> ProfileAnswer { try await api.call("profile-get") }
    public func update(_ changes: ProfileChanges) async throws -> Profile {
        struct Answer: Decodable { var profile: Profile }
        return try await api.call("profile-update", changes, as: Answer.self).profile
    }
    /// Empty data removes the photo. Returns the photo as the profile carries it.
    public func setPhoto(_ jpeg: Data) async throws -> String {
        struct Answer: Decodable { var photo: String }
        let data = try await api.upload("profile-photo", jpeg, type: "image/jpeg")
        guard let answer = try? JSONDecoder().decode(Answer.self, from: data) else { throw APIError("server") }
        return answer.photo
    }

    // MARK: Consents and birthday

    public func consents() async throws -> Consents { try await api.call("consent-get") }
    /// nil leaves a channel as it is; the two are never tied together.
    public func setConsents(sms: Bool? = nil, email: Bool? = nil) async throws -> Consents {
        struct Body: Encodable { var sms, email: Bool? }
        return try await api.call("consent-set", Body(sms: sms, email: email))
    }
    public func wasAskedForConsent(_ uid: String) -> Bool { store.data(Self.askedKey + uid) != nil }
    public func rememberAskedForConsent(_ uid: String) { store.set(Data("1".utf8), for: Self.askedKey + uid) }

    /// Also gives the gift when today is the day. `seen`: the year whose greeting was shown, so no other device shows it again.
    public func birthday(seen year: Int? = nil) async throws -> BirthdayGift {
        struct Body: Encodable { var seen: Int? }
        struct Answer: Decodable { var birthday: BirthdayGift }
        return try await api.call("birthday-check", Body(seen: year), as: Answer.self).birthday
    }
}
