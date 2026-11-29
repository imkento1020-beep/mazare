import Foundation

enum PostFormatters {
    static func relativePostedAt(_ iso: String?) -> String? {
        guard let iso, let date = parseISO8601(iso) else { return nil }
        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 60 { return "たった今" }
        if seconds < 3600 { return "\(seconds / 60)分前" }
        if seconds < 86_400 { return "\(seconds / 3600)時間前" }
        return "\(seconds / 86_400)日前"
    }

    private static func parseISO8601(_ raw: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: raw) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: raw)
    }

    static func vibeScaleLabel(_ value: String?) -> String? {
        switch value {
        case "solo": return "ひとり"
        case "small": return "少人数"
        case "lively": return "にぎやか"
        default: return nil
        }
    }
}