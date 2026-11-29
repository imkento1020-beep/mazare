import Foundation

struct ContactRequest: Identifiable, Codable, Hashable {
    let id: String
    let fromUserId: String
    let toUserId: String
    let vibePostId: String
    let shopId: String
    let message: String
    let status: String
    let createdAt: String?
    let respondedAt: String?

    var fromDisplayName: String?
    var shopName: String?

    enum CodingKeys: String, CodingKey {
        case id, message, status
        case fromUserId = "from_user_id"
        case toUserId = "to_user_id"
        case vibePostId = "vibe_post_id"
        case shopId = "shop_id"
        case createdAt = "created_at"
        case respondedAt = "responded_at"
    }
}

struct ContactThreadSummary: Identifiable, Hashable {
    let threadId: String
    let contactRequestId: String
    let otherUserId: String
    let otherDisplayName: String?
    let shopId: String
    let shopName: String?
    let lastMessageBody: String?
    let lastMessageAt: String?
    let threadCreatedAt: String

    var id: String { threadId }
}

struct ContactMessage: Identifiable, Codable, Hashable {
    let id: String
    let threadId: String
    let senderUserId: String
    let body: String
    let createdAt: String?

    var senderDisplayName: String?

    enum CodingKeys: String, CodingKey {
        case id, body
        case threadId = "thread_id"
        case senderUserId = "sender_user_id"
        case createdAt = "created_at"
    }
}

struct UserInterestRow: Identifiable, Hashable {
    let id: String
    let shopId: String
    let vibePostId: String
    let createdAt: String?
    let note: String?
    let shopName: String?
    let postComment: String?

    enum CodingKeys: String, CodingKey {
        case id, note
        case shopId = "shop_id"
        case vibePostId = "vibe_post_id"
        case createdAt = "created_at"
    }
}