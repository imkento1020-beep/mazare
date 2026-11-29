import Foundation

struct MazareProfile: Codable, Identifiable {
    let id: String
    var displayName: String?
    var bio: String?
    var profileImage: String?
    let userType: String?

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case bio
        case profileImage = "profile_image"
        case userType = "user_type"
    }

    var displayLabel: String {
        let name = displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? "ゲスト" : name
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