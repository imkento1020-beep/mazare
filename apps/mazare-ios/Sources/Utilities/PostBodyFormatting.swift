import Foundation

enum PostBodyFormatting {
    /// 折りたたみ用。ハッシュタグ列は別 UI でタップ可能にする
    static func commentForDisplay(comment: String, hashtags: [String]?) -> String {
        var text = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        for raw in hashtags ?? [] {
            let tag = normalizeHashtag(raw)
            guard !tag.isEmpty else { continue }
            text = text
                .replacingOccurrences(of: " \(tag)", with: "")
                .replacingOccurrences(of: tag, with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return text
    }

    /// Web `formatGuestPostBodyForDisplay` と同様
    static func displayBody(comment: String, hashtags: [String]?) -> String {
        let text = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        let tags = (hashtags ?? [])
            .map { normalizeHashtag($0) }
            .filter { !$0.isEmpty }

        guard !tags.isEmpty else { return text }

        let missing = tags.filter { !text.contains($0) }
        if missing.isEmpty { return text }

        let suffix = missing.joined(separator: " ")
        return text.isEmpty ? suffix : "\(text) \(suffix)"
    }

    static func normalizeHashtag(_ raw: String) -> String {
        var t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return "" }
        if t.hasPrefix("#") {
            return t
        }
        return "#\(t)"
    }
}