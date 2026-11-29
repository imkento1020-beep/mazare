import Foundation
import Supabase

@MainActor
final class CheckinRepository {
    static let shared = CheckinRepository()
    private let client = SupabaseService.shared.client

    func fetchActiveCountsByShop() async throws -> [String: Int] {
        struct Row: Decodable {
            let shopId: String

            enum CodingKeys: String, CodingKey {
                case shopId = "shop_id"
            }
        }

        let now = ISO8601DateFormatter().string(from: Date())
        let rows: [Row] = try await client
            .from("checkins")
            .select("shop_id")
            .gt("expires_at", value: now)
            .execute()
            .value

        var counts: [String: Int] = [:]
        for row in rows {
            counts[row.shopId, default: 0] += 1
        }
        return counts
    }

    func fetchActiveCheckinShopId(userId: String) async -> (shopId: String, name: String)? {
        struct ShopName: Decodable { let name: String? }
        struct Row: Decodable {
            let shopId: String
            let shops: ShopName?

            enum CodingKeys: String, CodingKey {
                case shopId = "shop_id"
                case shops
            }
        }

        let now = ISO8601DateFormatter().string(from: Date())
        do {
            let row: Row = try await client
                .from("checkins")
                .select("shop_id, shops(name)")
                .eq("user_id", value: userId)
                .gt("expires_at", value: now)
                .order("checked_in_at", ascending: false)
                .limit(1)
                .single()
                .execute()
                .value
            let name = row.shops?.name?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (row.shopId, (name?.isEmpty == false) ? name! : "チェックイン中のお店")
        } catch {
            return nil
        }
    }
}