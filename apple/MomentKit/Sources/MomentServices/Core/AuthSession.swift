import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The person using the app. Everyone has an account from the first server call on; until login it is an anonymous one.
public struct User: Codable, Equatable, Sendable {
    public var id: String
    public var isAnonymous: Bool
    public var provider: LoginProvider?
    public var name = ""
    public var email = ""
    public var photo = ""
    public init(id: String, isAnonymous: Bool, provider: LoginProvider? = nil, name: String = "", email: String = "", photo: String = "") {
        self.id = id; self.isAnonymous = isAnonymous; self.provider = provider; self.name = name; self.email = email; self.photo = photo
    }
}

/// Firebase login over its REST interface: anonymous start, Google and Kakao login, token renewal, sign-out, deletion.
public actor AuthSession {
    struct Tokens: Codable { var id: String; var refresh: String; var expires: Date; var user: User }
    private static let key = "momentcut:firebase"
    private let transport: any HTTPTransport
    private let secrets: any SecretStore
    private var tokens: Tokens?
    /// Who was signed in when the app started, known without waiting.
    public nonisolated let savedUser: User?
    private var starting: Task<Tokens, any Error>?
    private var renewing: Task<Tokens, any Error>?
    private var listeners: [UUID: AsyncStream<User?>.Continuation] = [:]

    public init(transport: any HTTPTransport, secrets: any SecretStore) {
        self.transport = transport; self.secrets = secrets
        let saved = secrets.secret(Self.key).flatMap { try? JSONDecoder().decode(Tokens.self, from: $0) }
        tokens = saved; savedUser = saved?.user
    }

    public var user: User? { tokens?.user }

    /// The current user now and after every change.
    public func users() -> AsyncStream<User?> {
        let id = UUID()
        return AsyncStream { continuation in
            listeners[id] = continuation
            continuation.yield(tokens?.user)
            continuation.onTermination = { _ in Task { await self.drop(id) } }
        }
    }
    private func drop(_ id: UUID) { listeners[id] = nil }

    /// A valid token. Starts an anonymous account when there is none.
    public func token() async throws -> String {
        guard let tokens else { return try await anonymous().id }
        return tokens.expires > Date().addingTimeInterval(60) ? tokens.id : try await renewedToken()
    }

    /// A new token in place of one that ran out or was refused. If the account is gone (deleted on another device), a new anonymous one starts;
    /// a server that does not answer now changes nothing.
    public func renewedToken() async throws -> String {
        do { return try await renew().id } catch let error as APIError {
            guard error.code == "auth" else { throw error }
            save(nil)
            return try await anonymous().id
        }
    }

    /// Finishes a Google login. An anonymous account becomes this account when it is new; otherwise the app switches to it.
    public func signIn(provider: LoginProvider, idToken: String, rawNonce: String? = nil, name: String = "") async throws -> User {
        var post = "id_token=\(idToken)&providerId=\(provider == .google ? "google.com" : "apple.com")"
        if let rawNonce { post += "&nonce=\(rawNonce)" }
        var body: [String: Any] = ["requestUri": "http://localhost", "postBody": post, "returnSecureToken": true, "returnIdpCredential": true]
        if let tokens, tokens.user.isAnonymous { body["idToken"] = tokens.id }
        do { return try await finish(provider, identity("accounts:signInWithIdp", body), name) } catch let error as APIError {
            guard body["idToken"] != nil, ["FEDERATED_USER_ID_ALREADY_LINKED", "EMAIL_EXISTS", "TOKEN_EXPIRED", "INVALID_ID_TOKEN", "USER_NOT_FOUND"].contains(where: error.message.hasPrefix) else { throw error }
            body["idToken"] = nil
            return try await finish(provider, identity("accounts:signInWithIdp", body), name)
        }
    }
    /// Finishes a Kakao login (the server hands out a Firebase custom token).
    public func signIn(customToken: String, provider: LoginProvider, name: String, photo: String) async throws -> User {
        var user = try await finish(provider, identity("accounts:signInWithCustomToken", ["token": customToken, "returnSecureToken": true]), name)
        if user.photo.isEmpty { user.photo = photo; tokens?.user = user; save(tokens) }
        return user
    }
    private func finish(_ provider: LoginProvider, _ answer: [String: Any], _ name: String) async throws -> User {
        // Firebase answers 200 with an error word when the Google account already belongs to another user.
        if let message = answer["errorMessage"] as? String { throw APIError("auth", message: message) }
        guard let id = answer["idToken"] as? String, let refresh = answer["refreshToken"] as? String else { throw APIError("auth") }
        let info = try? await identity("accounts:lookup", ["idToken": id])
        let record = (info?["users"] as? [[String: Any]])?.first ?? answer
        let user = User(id: record["localId"] as? String ?? "", isAnonymous: false, provider: provider,
                        name: record["displayName"] as? String ?? name, email: record["email"] as? String ?? "", photo: record["photoUrl"] as? String ?? "")
        save(Tokens(id: id, refresh: refresh, expires: Self.expiry(answer["expiresIn"]), user: user))
        return user
    }

    public func signOut() { save(nil) }

    /// Deletes the login itself. The server has removed the account's data before.
    public func deleteLogin() async throws {
        guard let tokens else { return }
        let id = tokens.expires > Date().addingTimeInterval(60) ? tokens.id : try await renew().id
        _ = try await identity("accounts:delete", ["idToken": id])
        save(nil)
    }

    private func anonymous() async throws -> Tokens {
        if let starting { return try await starting.value }
        let task = Task {
            let answer = try await identity("accounts:signUp", ["returnSecureToken": true])
            guard let id = answer["idToken"] as? String, let refresh = answer["refreshToken"] as? String, let uid = answer["localId"] as? String else { throw APIError("auth") }
            return Tokens(id: id, refresh: refresh, expires: Self.expiry(answer["expiresIn"]), user: User(id: uid, isAnonymous: true))
        }
        starting = task
        defer { starting = nil }
        let made = try await task.value
        save(made)
        return made
    }

    private func renew() async throws -> Tokens {
        if let renewing { return try await renewing.value }
        guard let old = tokens else { return try await anonymous() }
        let task = Task {
            var request = URLRequest(url: URL(string: "https://securetoken.googleapis.com/v1/token?key=" + AppConfig.firebaseKey)!, timeoutInterval: AppConfig.requestTimeout)
            request.httpMethod = "POST"
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            request.httpBody = Data(("grant_type=refresh_token&refresh_token=" + old.refresh).utf8)
            let answer = try await json(request)
            guard let id = answer["id_token"] as? String, let refresh = answer["refresh_token"] as? String else { throw APIError("auth") }
            return Tokens(id: id, refresh: refresh, expires: Self.expiry(answer["expires_in"]), user: old.user)
        }
        renewing = task
        defer { renewing = nil }
        let made = try await task.value
        // Someone may have signed out or in while the request was running.
        if tokens?.user.id == made.user.id { save(made) }
        return made
    }

    private func save(_ new: Tokens?) {
        let changed = tokens?.user != new?.user
        tokens = new
        secrets.setSecret(new.flatMap { try? JSONEncoder().encode($0) }, for: Self.key)
        if changed { listeners.values.forEach { $0.yield(new?.user) } }
    }
    private static func expiry(_ seconds: Any?) -> Date {
        Date().addingTimeInterval((seconds as? String).flatMap(Double.init) ?? (seconds as? NSNumber)?.doubleValue ?? 3600)
    }
    private func identity(_ method: String, _ body: [String: Any]) async throws -> [String: Any] {
        var request = URLRequest(url: URL(string: "https://identitytoolkit.googleapis.com/v1/\(method)?key=\(AppConfig.firebaseKey)")!, timeoutInterval: AppConfig.requestTimeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return try await json(request)
    }
    private func json(_ request: URLRequest) async throws -> [String: Any] {
        let (data, response) = try await transport.send(request)
        let answer = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        if (200..<300).contains(response.statusCode) { return answer }
        let word = (answer["error"] as? [String: Any])?["message"] as? String ?? ""
        throw APIError(response.statusCode == 429 || word.hasPrefix("TOO_MANY") ? "rate_limited" : response.statusCode >= 500 ? "server" : "auth", status: response.statusCode, message: word)
    }
}
