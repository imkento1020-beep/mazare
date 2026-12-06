import Foundation

enum AccountAPIError: LocalizedError {
    case notSignedIn
    case server(String)

    var errorDescription: String? {
        switch self {
        case .notSignedIn: return "ログインしてね"
        case .server(let message): return message
        }
    }
}

@MainActor
final class AccountAPIClient {
    static let shared = AccountAPIClient()
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 45
        session = URLSession(configuration: config)
    }

    func deleteAccount(accessToken: String) async throws {
        guard var components = URLComponents(url: MazareAPIConfig.webBaseURL, resolvingAgainstBaseURL: false) else {
            print("[AccountAPIClient] invalid web base URL")
            throw AccountAPIError.server("うまくつながれなかった")
        }
        let path = "api/account/delete"
        components.path = components.path.hasSuffix("/")
            ? components.path + path
            : components.path + "/" + path
        guard let url = components.url else {
            print("[AccountAPIClient] failed to build delete URL")
            throw AccountAPIError.server("うまくつながれなかった")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue(MazareAPIConfig.nativeUserAgent, forHTTPHeaderField: "User-Agent")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["confirm": true])

        let (data, response) = try await session.data(for: request)
        struct Payload: Decodable { let error: String? }
        let decoded = try? JSONDecoder().decode(Payload.self, from: data)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw AccountAPIError.server(decoded?.error ?? "アカウントの削除に失敗しました")
        }
    }
}