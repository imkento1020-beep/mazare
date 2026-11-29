import Foundation
import Supabase

@MainActor
final class ProfileRepository {
    static let shared = ProfileRepository()
    private let client = SupabaseService.shared.client

    func ensureGuestProfile(userId: String) async {
        struct Row: Encodable { let id: String; let user_type: String }
        _ = try? await client
            .from("profiles")
            .upsert(Row(id: userId, user_type: "guest"), onConflict: "id", ignoreDuplicates: true)
            .execute()
    }

    func fetchProfile(userId: String) async throws -> MazareProfile {
        await ensureGuestProfile(userId: userId)

        let selects = [
            "id, user_type, profile_image, display_name, bio",
            "id, user_type, profile_image, display_name",
            "id, user_type, display_name",
        ]

        for select in selects {
            do {
                if let row: MazareProfile = try await client
                    .from("profiles")
                    .select(select)
                    .eq("id", value: userId)
                    .maybeSingle()
                    .execute()
                    .value {
                    return row
                }
            } catch {
                continue
            }
        }

        return MazareProfile(id: userId, displayName: nil, bio: nil, profileImage: nil, userType: "guest")
    }

    func updateDisplayName(userId: String, displayName: String) async throws {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        struct Row: Encodable { let id: String; let user_type: String; let display_name: String }
        try await client
            .from("profiles")
            .upsert(Row(id: userId, user_type: "guest", display_name: trimmed), onConflict: "id")
            .execute()
    }

    func updateBio(userId: String, bio: String) async throws {
        let trimmed = String(bio.trimmingCharacters(in: .whitespacesAndNewlines).prefix(100))
        struct Payload: Encodable { let bio: String }
        try await client
            .from("profiles")
            .update(Payload(bio: trimmed))
            .eq("id", value: userId)
            .execute()
    }

    func fetchUserGuestPosts(userId: String, limit: Int = 120) async throws -> [VibePost] {
        let select = """
        id, shop_id, comment, moods, images, video_url, posted_at, hashtags, media_type, is_guest_post, author_id,
        stop_number, party_size, drink_name, drink_cups, audience,
        shops ( id, name, address, genre, open_hours, latitude, longitude, nearest_station )
        """
        return try await client
            .from("vibe_posts")
            .select(select)
            .eq("author_id", value: userId)
            .order("posted_at", ascending: false)
            .limit(limit)
            .execute()
            .value
    }

    func fetchTonightInterests(userId: String) async -> [UserInterestRow] {
        let window = MazareDates.tonightInterestWindow()
        let formatter = ISO8601DateFormatter()
        struct NestedShop: Decodable { let name: String? }
        struct NestedPost: Decodable {
            let comment: String?
            let shops: NestedShop?
        }
        struct Row: Decodable {
            let id: String
            let shopId: String
            let vibePostId: String
            let createdAt: String?
            let note: String?
            let vibePosts: NestedPost?

            enum CodingKeys: String, CodingKey {
                case id, note
                case shopId = "shop_id"
                case vibePostId = "vibe_post_id"
                case createdAt = "created_at"
                case vibePosts = "vibe_posts"
            }
        }

        do {
            let rows: [Row] = try await client
                .from("interests")
                .select("id, shop_id, vibe_post_id, created_at, note, vibe_posts(comment, shops(name))")
                .eq("user_id", value: userId)
                .gte("created_at", value: formatter.string(from: window.start))
                .lt("created_at", value: formatter.string(from: window.end))
                .order("created_at", ascending: false)
                .execute()
                .value

            return rows.map {
                UserInterestRow(
                    id: $0.id,
                    shopId: $0.shopId,
                    vibePostId: $0.vibePostId,
                    createdAt: $0.createdAt,
                    note: $0.note,
                    shopName: $0.vibePosts?.shops?.name,
                    postComment: $0.vibePosts?.comment
                )
            }
        } catch {
            return []
        }
    }

    func fetchInterestStats(userId: String) async -> (total: Int, visitedShops: Int) {
        async let interestCount = fetchInterestCount(userId: userId)
        async let visited = countVisitedShops(userId: userId)
        return (await interestCount, await visited)
    }

    func countVisitedShops(userId: String) async -> Int {
        struct Row: Decodable { let shopId: String; enum CodingKeys: String, CodingKey { case shopId = "shop_id" } }
        do {
            let rows: [Row] = try await client
                .from("checkins")
                .select("shop_id")
                .eq("user_id", value: userId)
                .execute()
                .value
            return Set(rows.map(\.shopId)).count
        } catch {
            return 0
        }
    }

    func fetchInterestCount(userId: String) async -> Int {
        do {
            let rows: [TonightInterest] = try await client
                .from("interests")
                .select("id, shop_id, vibe_post_id, created_at")
                .eq("user_id", value: userId)
                .execute()
                .value
            return rows.count
        } catch {
            return 0
        }
    }
}