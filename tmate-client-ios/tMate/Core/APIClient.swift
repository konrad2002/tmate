import Foundation

enum APIError: LocalizedError {
    case unauthorized
    case forbidden
    case notFound
    case invalidResponse
    case server(status: Int, message: String?)

    var errorDescription: String? {
        switch self {
        case .unauthorized: "Die Anmeldung ist abgelaufen. Bitte melde dich erneut an."
        case .forbidden: "Dafür fehlt dir die Berechtigung."
        case .notFound: "Nicht gefunden."
        case .invalidResponse: "Unerwartete Antwort vom Server."
        case .server(let status, let message): "Serverfehler (\(status))" + (message.map { ": \($0)" } ?? "")
        }
    }
}

/// HTTP client for the tMate server (`/api/v1`). One method per endpoint the app uses.
final class APIClient {
    let baseURL: URL
    var token: String?

    /// Called on every 401, so the session can log out (like the web app's token interceptor).
    var onUnauthorized: (() -> Void)?

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        return URLSession(configuration: config)
    }()

    init(baseURL: URL, token: String? = nil) {
        self.baseURL = baseURL
        self.token = token
    }

    // MARK: Endpoints

    /// `POST /user/login`: returns the JWT (valid for 24 hours).
    func login(username: String, password: String) async throws -> String {
        let body = try JSONEncoder().encode(["username": username, "password": password])
        return try await request("user/login", method: "POST", body: body, authorized: false)
    }

    func me() async throws -> User {
        try await request("user/me")
    }

    /// `POST /user/me/password`: the body is the plain new password, not JSON.
    func changePassword(_ password: String) async throws {
        let _: JSONValue = try await request("user/me/password", method: "POST", body: Data(password.utf8),
                                             contentType: "text/plain")
    }

    func fields() async throws -> [Field] {
        try await request("field/")
    }

    func specialFields() async throws -> SpecialFields {
        try await request("config/special_fields")
    }

    func members() async throws -> [Member] {
        try await request("member/")
    }

    func member(id: String) async throws -> Member {
        try await request("member/id/\(id)")
    }

    /// `PUT /member/` replaces the whole document: always send the full member.
    func updateMember(_ member: Member) async throws -> Member {
        try await request("member/", method: "PUT", body: try JSONEncoder().encode(member))
    }

    func cardStatus(memberId: String) async throws -> CardStatus {
        try await request("card/member/\(memberId)")
    }

    /// `GET /card/scan/:cardId`: the member a scanned card belongs to.
    func scanCard(_ cardId: String) async throws -> ScannedCard {
        let escaped = cardId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? cardId
        return try await request("card/scan/\(escaped)")
    }

    // MARK: Plumbing

    private func request<T: Decodable>(
        _ path: String,
        method: String = "GET",
        body: Data? = nil,
        contentType: String = "application/json",
        authorized: Bool = true
    ) async throws -> T {
        guard let url = URL(string: path, relativeTo: baseURL) else { throw APIError.invalidResponse }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        if authorized, let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }

        switch http.statusCode {
        case 200..<300:
            do {
                return try JSONDecoder().decode(T.self, from: data)
            } catch {
                print("failed to decode \(method) \(path):", error)
                throw APIError.invalidResponse
            }
        case 401:
            if authorized { onUnauthorized?() }
            throw APIError.unauthorized
        case 403:
            throw APIError.forbidden
        case 404:
            throw APIError.notFound
        default:
            let message = (try? JSONDecoder().decode([String: String].self, from: data))?["message"]
            throw APIError.server(status: http.statusCode, message: message)
        }
    }
}

enum JWT {
    /// Expiry of a JWT, read without checking the signature (the server does that).
    static func expiry(of token: String) -> Date? {
        let parts = token.split(separator: ".")
        guard parts.count == 3 else { return nil }
        var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
        guard let data = Data(base64Encoded: payload),
              let claims = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let exp = claims["exp"] as? Double else { return nil }
        return Date(timeIntervalSince1970: exp)
    }
}
