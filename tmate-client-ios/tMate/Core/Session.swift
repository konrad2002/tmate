import Foundation
import Observation

/// Login state: server URL, token and the current user.
@Observable
final class Session {
    enum State {
        case loggedOut
        case loading
        case loggedIn(User)
    }

    private(set) var state: State = .loggedOut
    private(set) var api: APIClient
    /// Set when the session ended on its own (expired token), shown on the login screen.
    var logoutReason: String?

    private static let tokenKey = "token"
    private static let serverKey = "serverURL"

    var serverURL: String {
        UserDefaults.standard.string(forKey: Self.serverKey) ?? ServerEnvironment.production.url
    }

    var user: User? {
        if case .loggedIn(let user) = state { return user }
        return nil
    }

    init() {
        let url = URL(string: UserDefaults.standard.string(forKey: Self.serverKey) ?? "")
            ?? URL(string: ServerEnvironment.production.url)!
        api = APIClient(baseURL: url)

        if let token = Keychain.read(Self.tokenKey), !Self.isExpired(token) {
            api.token = token
            state = .loading
        }
        configureAPI()
    }

    /// Set when the user for a stored token could not be loaded (offline, server down).
    private(set) var restoreError: String?

    /// Loads the user for a stored token at app start.
    func restore() async {
        guard case .loading = state else { return }
        restoreError = nil
        do {
            state = .loggedIn(try await api.me())
        } catch APIError.unauthorized {
            logout(reason: APIError.unauthorized.errorDescription)
        } catch {
            // keep the token, the user can retry once the server is reachable
            restoreError = error.localizedDescription
        }
    }

    func login(server: URL, username: String, password: String) async throws {
        let api = APIClient(baseURL: server)
        let token: String
        do {
            token = try await api.login(username: username, password: password)
        } catch APIError.server(let status, _) where status == 500 {
            // the server answers wrong credentials with a 500 ("user not found" / "invalid password")
            throw LoginError.invalidCredentials
        }
        api.token = token
        let user = try await api.me()

        UserDefaults.standard.set(server.absoluteString, forKey: Self.serverKey)
        Keychain.write(token, for: Self.tokenKey)
        self.api = api
        configureAPI()
        logoutReason = nil
        state = .loggedIn(user)
    }

    func refreshUser() async {
        if let user = try? await api.me() {
            state = .loggedIn(user)
        }
    }

    func logout(reason: String? = nil) {
        Keychain.delete(Self.tokenKey)
        api.token = nil
        logoutReason = reason
        state = .loggedOut
    }

    private func configureAPI() {
        api.onUnauthorized = { [weak self] in
            self?.logout(reason: APIError.unauthorized.errorDescription)
        }
    }

    private static func isExpired(_ token: String) -> Bool {
        guard let expiry = JWT.expiry(of: token) else { return false }
        return expiry < .now
    }
}

enum LoginError: LocalizedError {
    case invalidCredentials
    case invalidServer

    var errorDescription: String? {
        switch self {
        case .invalidCredentials: "Benutzername oder Passwort ist falsch."
        case .invalidServer: "Die Server-Adresse ist ungültig."
        }
    }
}
