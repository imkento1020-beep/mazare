import Foundation

struct MazareProfile: Codable, Identifiable {
    let id: String
    var displayName: String?
    var bio: String?
    var profileImage: String?
    let userType: String?
    var favoriteDrink: String?
    var drinkingStrength: Int?
    var favoriteDrinkAreas: String?

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case bio
        case profileImage = "profile_image"
        case userType = "user_type"
        case favoriteDrink = "favorite_drink"
        case drinkingStrength = "drinking_strength"
        case favoriteDrinkAreas = "favorite_drink_areas"
    }

    var displayLabel: String {
        let name = displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? "ゲスト" : name
    }

    var drinkingStrengthLevel: DrinkingStrength? {
        DrinkProfileLogic.normalizeStrength(drinkingStrength)
    }

    var drinkingStrengthLabel: String? {
        drinkingStrengthLevel?.label
    }

    var hasDrinkProfile: Bool {
        (favoriteDrink?.isEmpty == false)
            || drinkingStrengthLabel != nil
            || (favoriteDrinkAreas?.isEmpty == false)
    }
}

struct TonightInterest: Identifiable, Decodable, Hashable {
    let id: String
    let shopId: String
    let vibePostId: String
    let createdAt: String?
    let note: String?

    enum CodingKeys: String, CodingKey {
        case id
        case shopId = "shop_id"
        case vibePostId = "vibe_post_id"
        case createdAt = "created_at"
        case note
    }
}

struct TrendingTag: Identifiable, Hashable {
    let tag: String
    let count: Int

    var id: String { tag }
}