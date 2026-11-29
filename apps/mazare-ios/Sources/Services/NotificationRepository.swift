import Foundation
import Supabase

struct AppNotification: Identifiable, Codable, Hashable {
    let id: String
    let userId: String
    let type: String
    let title: String
    let body: String
    let href: String?
    let readAt: String?
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case type, title, body, href
        case readAt = "read_at"
        case createdAt = "created_at"
    }
}

@MainActor
final class NotificationRepository {
    static let shared = NotificationRepository()
    private let client = SupabaseService.shared.client

    func fetch(limit: Int = 50) async throws -> [AppNotification] {
        try await client
            .from("notifications")
            .select("id, user_id, type, title, body, href, read_at, created_at")
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .value
    }

    func unreadCount() async -> Int {
        do {
            let rows: [AppNotification] = try await client
                .from("notifications")
                .select("id")
                .is("read_at", value: nil)
                .execute()
                .value
            return rows.count
        } catch {
            return 0
        }
    }

    func markAllRead() async {
        _ = try? await client
            .from("notifications")
            .update(["read_at": ISO8601DateFormatter().string(from: Date())])
            .is("read_at", value: nil)
            .execute()
    }

    func notifyDrinkBuddyRequested(userA: String, userB: String) async {
        _ = try? await client.rpc(
            "notify_drink_buddy_requested",
            params: ["p_user_a": userA, "p_user_b": userB]
        ).execute()
    }
}