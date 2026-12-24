import Foundation

/// The tMate servers to choose from at login, like the web client's environments.
struct ServerEnvironment: Identifiable, Hashable {
    let id: String
    let name: String
    let url: String

    static let production = ServerEnvironment(id: "production", name: "Produktiv",
                                              url: "https://tmate.weiss-konrad.de/api/v1/")
    /// The docker compose setup or `go run .` on this Mac (reachable from the simulator).
    static let local = ServerEnvironment(id: "local", name: "Lokal", url: "http://localhost:8085/api/v1/")

    static let all = [production, local]

    /// Accepts a host or a full URL and makes sure it ends in `/api/v1/`.
    static func normalizedURL(_ input: String) -> URL? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if !text.contains("://") { text = "https://" + text }
        if !text.hasSuffix("/") { text += "/" }
        if !text.hasSuffix("api/v1/") { text += "api/v1/" }
        guard let url = URL(string: text), url.host != nil else { return nil }
        return url
    }
}
