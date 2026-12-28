import Foundation
import Supabase

private struct ProfileRow: Decodable {
    let id: String
    let displayName: String?
    let profileImage: String?

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case profileImage = "profile_image"
    }
}

@MainActor
final class HomeFeedRepository {
    static let shared = HomeFeedRepository()

    private let client = SupabaseService.shared.client

    private static let shopFull =
        "shops ( id, name, address, genre, open_hours, latitude, longitude, nearest_station, cached_photo_url, cover_image )"
    private static let shopLegacy =
        "shops ( id, name, address, genre, open_hours, latitude, longitude, cached_photo_url )"
    private static let shopMinimal =
        "shops ( id, name, address, genre, open_hours, latitude, longitude )"

    /// Web `fetchHomeReelsFeed` と同様（存在しないカラムを順に外す）
    private let selectVariants: [String]

    init() {
        let coreFull = """
        id, shop_id, comment, moods, images, video_url, posted_at, hashtags, media_type, is_guest_post, author_id,
        stop_number, visit_order, drink_name, drink_cups, party_size, audience,
        mazaru_mode, mazaru_details, author_merge_attitude, author_vibe_scale
        """
        let coreMid = """
        id, shop_id, comment, moods, images, video_url, posted_at, hashtags, media_type, is_guest_post, author_id,
        stop_number, visit_order, drink_name, drink_cups, party_size, audience,
        author_merge_attitude, author_vibe_scale
        """
        let coreBase = """
        id, shop_id, comment, moods, images, video_url, posted_at, hashtags, media_type, is_guest_post, author_id,
        stop_number, drink_cups, party_size, audience
        """
        let coreLegacy = """
        id, shop_id, comment, moods, images, video_url, posted_at, hashtags, is_guest_post, author_id,
        stop_number, drink_cups, party_size
        """
        let corePostsOnly = """
        id, shop_id, comment, moods, images, video_url, posted_at, hashtags, media_type, is_guest_post, author_id,
        party_size, audience
        """

        selectVariants = [
            "\(coreFull), \(Self.shopFull)",
            "\(coreMid), \(Self.shopFull)",
            "\(coreBase), \(Self.shopLegacy)",
            "\(coreLegacy), \(Self.shopMinimal)",
            "\(corePostsOnly)",
        ]
    }

    func fetchFeed(limit: Int = 50, viewerUserId: String? = nil) async throws -> [VibePost] {
        var lastError: Error?

        for select in selectVariants {
            do {
                var posts: [VibePost] = try await client
                    .from("vibe_posts")
                    .select(select)
                    .eq("is_guest_post", value: true)
                    .order("posted_at", ascending: false)
                    .limit(limit)
                    .execute()
                    .value

                posts = try await attachAuthors(posts)

                var buddyIds = Set<String>()
                if let viewerUserId {
                    buddyIds =
                        (try? await DrinkBuddyRepository.shared.fetchAcceptedBuddyIds(userId: viewerUserId))
                        ?? []
                }
                posts = PostAudienceFilter.filter(posts: posts, viewerId: viewerUserId, buddyIds: buddyIds)
                return posts
            } catch {
                lastError = error
            }
        }

        throw lastError ?? URLError(.cannotLoadFromNetwork)
    }

    func attachAuthorsPublic(_ posts: [VibePost]) async throws -> [VibePost] {
        try await attachAuthors(posts)
    }

    private func attachAuthors(_ posts: [VibePost]) async throws -> [VibePost] {
        let ids = Set(posts.compactMap(\.authorId))
        guard !ids.isEmpty else { return posts }

        let profiles: [ProfileRow] = try await client
            .from("profiles")
            .select("id, display_name, profile_image")
            .in("id", values: Array(ids))
            .execute()
            .value

        let map = Dictionary(uniqueKeysWithValues: profiles.map { row in
            (
                row.id,
                (
                    name: (row.displayName?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
                        $0.isEmpty ? nil : $0
                    } ?? "ゲスト",
                    image: row.profileImage
                )
            )
        })

        return posts.map { post in
            guard let authorId = post.authorId, let profile = map[authorId] else {
                return post
            }
            var copy = post
            copy.authorDisplayName = profile.name
            copy.authorProfileImage = profile.image
            return copy
        }
    }
}