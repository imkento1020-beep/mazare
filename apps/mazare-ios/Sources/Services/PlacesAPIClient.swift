import Foundation

enum PlacesAPIError: LocalizedError {
    case invalidURL
    case server(String)
    case empty

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "お店の取得に失敗しました。もう一度お試しください。"
        case .server(let message):
            if message.unicodeScalars.contains(where: {
                switch $0.value {
                case 0x3040 ... 0x30FF, 0x3400 ... 0x9FFF: return true
                default: return false
                }
            }) {
                return message
            }
            return "お店の取得に失敗しました。もう一度お試しください。"
        case .empty: return "近くに飲食店が見つかりませんでした。検索でお店を選んでください。"
        }
    }
}

@MainActor
final class PlacesAPIClient {
    static let shared = PlacesAPIClient()
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 45
        session = URLSession(configuration: config)
    }

    func fetchNearby(latitude: Double, longitude: Double, limit: Int = 8) async throws -> [PlaceSummary] {
        try await postPlaces(
            path: "api/places/nearby",
            body: [
                "latitude": latitude,
                "longitude": longitude,
                "radiusMeters": 1200,
                "limit": limit,
            ]
        )
    }

    func searchPlaces(query: String) async throws -> [PlaceSummary] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            throw PlacesAPIError.server("2文字以上で検索してください")
        }
        return try await postPlaces(path: "api/places/search", body: ["query": trimmed])
    }

    private func postPlaces(path: String, body: [String: Any]) async throws -> [PlaceSummary] {
        guard var components = URLComponents(url: MazareAPIConfig.webBaseURL, resolvingAgainstBaseURL: false) else {
            throw PlacesAPIError.invalidURL
        }
        components.path = components.path.hasSuffix("/") ? components.path + path : components.path + "/" + path
        guard let url = components.url else { throw PlacesAPIError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(MazareAPIConfig.nativeUserAgent, forHTTPHeaderField: "User-Agent")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        struct Payload: Decodable {
            let places: [PlaceSummary]?
            let error: String?
        }
        let decoded = try JSONDecoder().decode(Payload.self, from: data)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw PlacesAPIError.server(decoded.error ?? "お店の取得に失敗しました")
        }
        if let message = decoded.error, !message.isEmpty {
            throw PlacesAPIError.server(message)
        }
        let places = decoded.places ?? []
        if places.isEmpty { throw PlacesAPIError.empty }
        return places
    }
}