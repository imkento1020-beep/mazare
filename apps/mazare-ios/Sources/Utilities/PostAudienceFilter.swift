import Foundation

enum PostAudience: String, Codable {
    case network
    case buddies
}

extension VibePost {
    var normalizedAudience: PostAudience {
        audience == PostAudience.buddies.rawValue ? .buddies : .network
    }
}

enum PostAudienceFilter {
    static func filter(
        posts: [VibePost],
        viewerId: String?,
        buddyIds: Set<String>
    ) -> [VibePost] {
        posts.filter { post in
            let audience = post.normalizedAudience
            if audience == .network { return true }
            guard let authorId = post.authorId else { return false }
            if let viewerId, viewerId == authorId { return true }
            guard let viewerId else { return false }
            return buddyIds.contains(authorId)
        }
    }
}