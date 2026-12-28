import Foundation

struct VibePost: Codable, Identifiable, Hashable {
    let id: String
    let shopId: String
    let comment: String
    let moods: [String]?
    let images: [String]?
    let videoURL: String?
    let postedAt: String?
    let hashtags: [String]?
    let mediaType: String?
    let authorId: String?
    var authorDisplayName: String?
    var authorProfileImage: String?
    let shops: Shop?

    let stopNumber: Int?
    let visitOrder: Int?
    let drinkName: String?
    let drinkCups: Int?
    let partySize: Int?
    let audience: String?

    let mazaruMode: String?
    let mazaruDetails: MazaruDetails?
    let authorMergeAttitude: String?
    let authorVibeScale: String?

    enum CodingKeys: String, CodingKey {
        case id
        case shopId = "shop_id"
        case comment, moods, images, hashtags, shops
        case videoURL = "video_url"
        case postedAt = "posted_at"
        case mediaType = "media_type"
        case authorId = "author_id"
        case authorDisplayName = "author_display_name"
        case authorProfileImage = "author_profile_image"
        case stopNumber = "stop_number"
        case visitOrder = "visit_order"
        case drinkName = "drink_name"
        case drinkCups = "drink_cups"
        case partySize = "party_size"
        case audience
        case mazaruMode = "mazaru_mode"
        case mazaruDetails = "mazaru_details"
        case authorMergeAttitude = "author_merge_attitude"
        case authorVibeScale = "author_vibe_scale"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        shopId = try container.decode(String.self, forKey: .shopId)
        comment = try container.decodeIfPresent(String.self, forKey: .comment) ?? ""
        moods = try container.decodeIfPresent([String].self, forKey: .moods)
        images = try container.decodeIfPresent([String].self, forKey: .images)
        videoURL = try container.decodeIfPresent(String.self, forKey: .videoURL)
        postedAt = try container.decodeIfPresent(String.self, forKey: .postedAt)
        hashtags = try container.decodeIfPresent([String].self, forKey: .hashtags)
        mediaType = try container.decodeIfPresent(String.self, forKey: .mediaType)
        authorId = try container.decodeIfPresent(String.self, forKey: .authorId)
        authorDisplayName = try container.decodeIfPresent(String.self, forKey: .authorDisplayName)
        authorProfileImage = try container.decodeIfPresent(String.self, forKey: .authorProfileImage)
        shops = Self.decodeShop(from: container)
        stopNumber = try container.decodeIfPresent(Int.self, forKey: .stopNumber)
        visitOrder = try container.decodeIfPresent(Int.self, forKey: .visitOrder)
        drinkName = try container.decodeIfPresent(String.self, forKey: .drinkName)
        drinkCups = try container.decodeIfPresent(Int.self, forKey: .drinkCups)
        partySize = try container.decodeIfPresent(Int.self, forKey: .partySize)
        audience = try container.decodeIfPresent(String.self, forKey: .audience)
        mazaruMode = try container.decodeIfPresent(String.self, forKey: .mazaruMode)
        mazaruDetails = try container.decodeIfPresent(MazaruDetails.self, forKey: .mazaruDetails)
        authorMergeAttitude = try container.decodeIfPresent(String.self, forKey: .authorMergeAttitude)
        authorVibeScale = try container.decodeIfPresent(String.self, forKey: .authorVibeScale)
    }

    /// PostgREST の embed が object / 1件配列どちらでも来る。
    private static func decodeShop(from container: KeyedDecodingContainer<CodingKeys>) -> Shop? {
        if let shop = try? container.decode(Shop.self, forKey: .shops) {
            return shop
        }
        if let shops = try? container.decode([Shop].self, forKey: .shops) {
            return shops.first
        }
        return nil
    }
}