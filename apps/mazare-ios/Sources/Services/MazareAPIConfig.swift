import Foundation

enum MazareAPIConfig {
    private static let secrets: [String: String] = {
        if let url = Bundle.main.url(forResource: "MazareSecrets", withExtension: "plist"),
           let data = try? Data(contentsOf: url),
           let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
           let dict = plist as? [String: String] {
            return dict
        }
        return [:]
    }()

    /// スマホ Web と同じ `/api/places/*` を呼ぶためのベース URL（`npm run ios:prepare` で生成）
    static var webBaseURL: URL {
        let raw =
            secrets["MAZARE_WEB_BASE_URL"]
            ?? (Bundle.main.object(forInfoDictionaryKey: "MAZARE_WEB_BASE_URL") as? String)
        let fallback = "https://mazare.app"
        let value = (raw?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) ? raw! : fallback
        guard let url = URL(string: value) else {
            return URL(string: fallback)!
        }
        return url
    }

    static let nativeUserAgent = "MazareNative/iOS"

    static func featureFlag(_ key: String) -> String {
        if let value = secrets[key], !value.isEmpty { return value }
        if let value = Bundle.main.object(forInfoDictionaryKey: key) as? String {
            return value
        }
        return ""
    }
}