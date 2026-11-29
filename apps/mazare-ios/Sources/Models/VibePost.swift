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
}