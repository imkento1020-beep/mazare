import Foundation

struct VibePostComment: Codable, Identifiable, Hashable {
    let id: String
    let vibePostId: String
    let userId: String
    let content: String
    let createdAt: String?
    var authorDisplayName: String?

    enum CodingKeys: String, CodingKey {
        case id, content
        case vibePostId = "vibe_post_id"
        case userId = "user_id"
        case createdAt = "created_at"
        case authorDisplayName = "author_display_name"
    }
}