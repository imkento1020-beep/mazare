import Foundation
import Supabase

@MainActor
final class InterestRepository {
    static let shared = InterestRepository()
    private let client = SupabaseService.shared.client

    func hasInterest(userId: String, vibePostId: String) async -> Bool {
        do {
            struct Row: Decodable { let id: String }
            let row: Row? = try await client
                .from("interests")
                .select("id")
                .eq("user_id", value: userId)
                .eq("vibe_post_id", value: vibePostId)
                .maybeSingle()
                .execute()
                .value
            return row != nil
        } catch {
            return false
        }
    }

    func fetchInterestCount(vibePostId: String) async -> Int {
        do {
            let count = try await client
                .from("interests")
                .select("id", head: true, count: .exact)
                .eq("vibe_post_id", value: vibePostId)
                .execute()
                .count
            return count ?? 0
        } catch {
            return 0
        }
    }

    func setInterest(userId: String, shopId: String, vibePostId: String, active: Bool) async throws {
        if active {
            try await client
                .from("interests")
                .insert([
                    "user_id": userId,
                    "shop_id": shopId,
                    "vibe_post_id": vibePostId,
                ])
                .execute()
        } else {
            try await client
                .from("interests")
                .delete()
                .eq("user_id", value: userId)
                .eq("vibe_post_id", value: vibePostId)
                .execute()
        }
    }

    func fetchTonightInterests(userId: String) async throws -> [TonightInterest] {
        let window = MazareDates.tonightInterestWindow()
        let formatter = ISO8601DateFormatter()

        return try await client
            .from("interests")
            .select("id, shop_id, vibe_post_id, created_at, note")
            .eq("user_id", value: userId)
            .gte("created_at", value: formatter.string(from: window.start))
            .lt("created_at", value: formatter.string(from: window.end))
            .order("created_at", ascending: false)
            .execute()
            .value
    }

    func cancelInterest(interestId: String, userId: String) async throws {
        try await client
            .from("interests")
            .delete()
            .eq("id", value: interestId)
            .eq("user_id", value: userId)
            .execute()
    }
}