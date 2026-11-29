import Foundation
import Supabase

@MainActor
final class TrendingRepository {
    static let shared = TrendingRepository()
    private let client = SupabaseService.shared.client

    func fetchTonightTags(limit: Int = 30) async throws -> [TrendingTag] {
        let window = MazareDates.tonightInterestWindow()
        let formatter = ISO8601DateFormatter()

        struct Row: Decodable { let hashtags: [String]? }

        let rows: [Row] = try await client
            .from("vibe_posts")
            .select("hashtags, posted_at")
            .gte("posted_at", value: formatter.string(from: window.start))
            .lt("posted_at", value: formatter.string(from: window.end))
            .eq("is_guest_post", value: true)
            .execute()
            .value

        var counts: [String: Int] = [:]
        for row in rows {
            for raw in row.hashtags ?? [] {
                let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !t.isEmpty else { continue }
                let tag = t.hasPrefix("#") ? t : "#\(t)"
                counts[tag, default: 0] += 1
            }
        }

        return counts
            .map { TrendingTag(tag: $0.key, count: $0.value) }
            .sorted { $0.count > $1.count }
            .prefix(limit)
            .map { $0 }
    }

    func fetchPosts(forTag tag: String) async throws -> [VibePost] {
        let normalized = tag.hasPrefix("#") ? tag : "#\(tag)"
        let posts = try await HomeFeedRepository.shared.fetchFeed(limit: 80)
        return posts.filter { post in
            (post.hashtags ?? []).contains { $0.caseInsensitiveCompare(normalized) == .orderedSame }
        }
    }
}