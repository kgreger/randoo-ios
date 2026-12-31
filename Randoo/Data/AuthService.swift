import Foundation
import Observation

struct Session: Codable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date
    var email: String?
}

enum AuthError: LocalizedError {
    case invalidCredentials
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidCredentials: String(localized: "auth.invalidCredentials")
        case .server(let message): message
        }
    }
}

/// Email and password sign-in against Supabase Auth (GoTrue), with the
/// session kept in the keychain and refreshed shortly before it expires.
@MainActor
@Observable
final class AuthService {
    private(set) var session: Session?
    private static let keychainAccount = "session"

    /// The server refused the session. The rider stays in the app with the
    /// saved plans and has to sign in again to load anything new.
    private(set) var needsSignIn = UserDefaults.standard.bool(forKey: AuthService.needsSignInKey) {
        didSet { UserDefaults.standard.set(needsSignIn, forKey: Self.needsSignInKey) }
    }
    private static let needsSignInKey = "needsSignIn"

    var isSignedIn: Bool { session != nil }

    init() {
        if let data = Keychain.load(Self.keychainAccount),
           let stored = try? JSONDecoder().decode(Session.self, from: data) {
            session = stored
        }
    }

    func signIn(email: String, password: String) async throws {
        let body = ["email": email, "password": password]
        session = try await tokenRequest(grantType: "password", body: body)
        needsSignIn = false
        persist()
    }

    func rejectSession() { needsSignIn = true }

    func signOut() {
        let token = session?.accessToken
        session = nil
        needsSignIn = false
        Keychain.delete(Self.keychainAccount)
        PlanCache.clearAll()
        if let token {
            var request = URLRequest(url: AppConfig.supabaseURL.appending(path: "auth/v1/logout"))
            request.httpMethod = "POST"
            request.setValue(AppConfig.supabaseKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            Task.detached { _ = try? await URLSession.shared.data(for: request) }
        }
    }

    /// A token that is still valid for at least a minute, refreshing it first
    /// when needed. Nil when signed out or the refresh was refused.
    func validAccessToken() async throws -> String? {
        guard let current = session, !needsSignIn else { return nil }
        if current.expiresAt.timeIntervalSinceNow > 60 { return current.accessToken }
        do {
            var refreshed = try await tokenRequest(
                grantType: "refresh_token", body: ["refresh_token": current.refreshToken])
            refreshed.email = refreshed.email ?? current.email
            session = refreshed
            persist()
            return refreshed.accessToken
        } catch AuthError.invalidCredentials {
            rejectSession()
            return nil
        }
    }

    private func persist() {
        guard let session, let data = try? JSONEncoder().encode(session) else { return }
        Keychain.save(data, for: Self.keychainAccount)
    }

    private struct TokenResponse: Decodable {
        let access_token: String
        let refresh_token: String
        let expires_in: Double
        let user: User?
        struct User: Decodable { let email: String? }
    }

    private func tokenRequest(grantType: String, body: [String: String]) async throws -> Session {
        var components = URLComponents(
            url: AppConfig.supabaseURL.appending(path: "auth/v1/token"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "grant_type", value: grantType)]
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(AppConfig.supabaseKey, forHTTPHeaderField: "apikey")
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 400 || status == 401 { throw AuthError.invalidCredentials }
        guard (200..<300).contains(status) else {
            throw AuthError.server(String(data: data, encoding: .utf8) ?? "HTTP \(status)")
        }
        let token = try JSONDecoder().decode(TokenResponse.self, from: data)
        return Session(
            accessToken: token.access_token,
            refreshToken: token.refresh_token,
            expiresAt: Date().addingTimeInterval(token.expires_in),
            email: token.user?.email)
    }
}
