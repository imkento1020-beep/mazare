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
        case .barely: return "浅め・ソフトドリンク中心"
        case .light: return "ビール1杯で十分"
        case .normal: return "2〜3杯くらい"
        case .strong: return "最後まで楽しめる"
        case .veryStrong: return "〆まで余裕"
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