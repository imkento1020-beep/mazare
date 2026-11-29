import Foundation
import Supabase

@MainActor
final class ShopRepository {
    static let shared = ShopRepository()
    private let client = SupabaseService.shared.client

    private let listSelects = [
        "id, name, address, genre, open_hours, latitude, longitude, nearest_station, cached_photo_url, cover_image, description",
        "id, name, address, genre, open_hours, latitude, longitude, nearest_station, cached_photo_url",
        "id, name, address, genre, open_hours, latitude, longitude",
        "id, name, address, genre, open_hours",
    ]

    private let detailSelects = [
        "id, name, address, genre, open_hours, latitude, longitude, nearest_station, cached_photo_url, cover_image, description",
        "id, name, address, genre, open_hours, latitude, longitude, nearest_station, cached_photo_url",
        "id, name, address, genre, open_hours, latitude, longitude",
        "id, name, address, genre, open_hours",
    ]

    func fetchAll() async throws -> [Shop] {
        var last: Error?
        for select in listSelects {
            do {
                return try await client.from("shops").select(select).order("name").execute().value
            } catch {
                last = error
            }
        }
        throw last ?? URLError(.cannotLoadFromNetwork)
    }

    func fetchShop(id: String) async throws -> Shop? {
        for select in detailSelects {
            do {
                let row: Shop = try await client
                    .from("shops")
                    .select(select)
                    .eq("id", value: id)
                    .single()
                    .execute()
                    .value
                return row
            } catch {
                continue
            }
        }
        return nil
    }

    private func fetchGuestPostsRaw(shopId: String, limit: Int = 60) async throws -> [VibePost] {
        let select = """
        id, shop_id, comment, moods, images, video_url, posted_at, hashtags, media_type, is_guest_post, author_id
        """
        return try await client
            .from("vibe_posts")
            .select(select)
            .eq("shop_id", value: shopId)
            .eq("is_guest_post", value: true)
            .lte("posted_at", value: ISO8601DateFormatter().string(from: Date()))
            .order("posted_at", ascending: false)
            .limit(limit)
            .execute()
            .value
    }

    func fetchShopPostsTonight(shopId: String, limit: Int = 30) async throws -> [VibePost] {
        var posts = try await fetchGuestPostsRaw(shopId: shopId, limit: limit)
        posts = posts.filter { MazareDates.isPostedTonightJST(iso: $0.postedAt) }
        posts = try await HomeFeedRepository.shared.attachAuthorsPublic(posts)
        return posts
    }

    func fetchShopPostsAll(shopId: String, limit: Int = 60) async throws -> [VibePost] {
        var posts = try await fetchGuestPostsRaw(shopId: shopId, limit: limit)
        posts = try await HomeFeedRepository.shared.attachAuthorsPublic(posts)
        return posts
    }

    func fetchShopPosts(shopId: String, limit: Int = 30) async throws -> [VibePost] {
        try await fetchShopPostsTonight(shopId: shopId, limit: limit)
    }

    func searchShops(query: String, in shops: [Shop]) -> [Shop] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return shops }
        return shops.filter { shop in
            shop.name.lowercased().contains(q)
                || (shop.address?.lowercased().contains(q) ?? false)
                || (shop.nearestStation?.lowercased().contains(q) ?? false)
                || shop.genre?.display.lowercased().contains(q) == true
        }
    }
}