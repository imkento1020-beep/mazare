import Foundation

enum DrinkingStrength: Int, CaseIterable, Identifiable, Codable {
    case barely = 1
    case light = 2
    case normal = 3
    case strong = 4
    case veryStrong = 5

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .barely: return "ほぼ飲めない"
        case .light: return "軽め"
        case .normal: return "ふつう"
        case .strong: return "強め"
        case .veryStrong: return "かなり強い"
        }
    }

    var hint: String {
        switch self {
        case .barely: return "ノンアル中心。お酒は勧めなくて大丈夫"
        case .light: return "1〜2杯で十分。深追いはいらない派"
        case .normal: return "二次会まで、普通のペースで付き合える"
        case .strong: return "長めの飲みでもペースを落とさない"
        case .veryStrong: return "飲み切り・最後までいける"
        }
    }
}

enum DrinkProfileLogic {
    static func normalizeStrength(_ raw: Int?) -> DrinkingStrength? {
        guard let raw, (1 ... 5).contains(raw) else { return nil }
        return DrinkingStrength(rawValue: raw)
    }

    static func favoriteDrink(_ text: String) -> String? {
        let trimmed = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        return trimmed.isEmpty ? nil : trimmed
    }

    static func favoriteAreas(_ text: String) -> String? {
        let trimmed = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(120))
        return trimmed.isEmpty ? nil : trimmed
    }
}