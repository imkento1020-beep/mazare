import Foundation

@MainActor
final class MapActivityRepository {
    static let shared = MapActivityRepository()

    func fetchMapPosts(limit: Int = 200) async throws -> [VibePost] {
        try await HomeFeedRepository.shared.fetchFeed(limit: limit)
    }
}