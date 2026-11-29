import Foundation
import Supabase

enum DrinkBuddyUIStatus: Equatable {
    case loading
    case none
    case pendingOut
    case pendingIn
    case accepted
}

@MainActor
final class DrinkBuddyRepository {
    static let shared = DrinkBuddyRepository()
    private let client = SupabaseService.shared.client

    private func pairIds(_ userId: String, _ otherId: String) -> (String, String) {
        userId < otherId ? (userId, otherId) : (otherId, userId)
    }

    func fetchAcceptedBuddyIds(userId: String) async throws -> Set<String> {
        struct Row: Decodable {
            let userA: String
            let userB: String
            enum CodingKeys: String, CodingKey {
                case userA = "user_a"
                case userB = "user_b"
            }
        }

        let rows: [Row] = try await client
            .from("drink_buddy_links")
            .select("user_a, user_b")
            .eq("status", value: "accepted")
            .or("user_a.eq.\(userId),user_b.eq.\(userId)")
            .execute()
            .value

        return Set(rows.map { $0.userA == userId ? $0.userB : $0.userA })
    }

    func uiStatus(viewerId: String, profileUserId: String) async -> DrinkBuddyUIStatus {
        if viewerId == profileUserId { return .accepted }
        do {
            let (status, requestedBy) = try await linkStatus(viewerId: viewerId, otherId: profileUserId)
            switch status {
            case "accepted": return .accepted
            case "pending":
                return requestedBy == viewerId ? .pendingOut : .pendingIn
            default: return .none
            }
        } catch {
            return .none
        }
    }

    func request(fromUserId: String, toUserId: String) async throws {
        guard fromUserId != toUserId else {
            throw NSError(domain: "DrinkBuddy", code: 1, userInfo: [NSLocalizedDescriptionKey: "自分自身には申請できません"])
        }
        let (userA, userB) = pairIds(fromUserId, toUserId)

        struct Existing: Decodable { let status: String }
        if let existing: Existing = try? await client
            .from("drink_buddy_links")
            .select("status")
            .eq("user_a", value: userA)
            .eq("user_b", value: userB)
            .maybeSingle()
            .execute()
            .value {
            if existing.status == "accepted" {
                throw NSError(domain: "DrinkBuddy", code: 2, userInfo: [NSLocalizedDescriptionKey: "すでに飲み友です"])
            }
            if existing.status == "pending" {
                throw NSError(domain: "DrinkBuddy", code: 3, userInfo: [NSLocalizedDescriptionKey: "申請済みです"])
            }
        }

        struct Insert: Encodable {
            let user_a: String
            let user_b: String
            let requested_by: String
            let status: String
            let responded_at: String?
        }

        try await client
            .from("drink_buddy_links")
            .upsert(
                Insert(
                    user_a: userA,
                    user_b: userB,
                    requested_by: fromUserId,
                    status: "pending",
                    responded_at: nil
                ),
                onConflict: "user_a,user_b"
            )
            .execute()
        await NotificationRepository.shared.notifyDrinkBuddyRequested(userA: userA, userB: userB)
    }

    func respond(userId: String, otherUserId: String, accept: Bool) async throws {
        let (userA, userB) = pairIds(userId, otherUserId)
        let status = accept ? "accepted" : "declined"
        struct Payload: Encodable {
            let status: String
            let responded_at: String
        }
        try await client
            .from("drink_buddy_links")
            .update(Payload(status: status, responded_at: ISO8601DateFormatter().string(from: Date())))
            .eq("user_a", value: userA)
            .eq("user_b", value: userB)
            .eq("status", value: "pending")
            .neq("requested_by", value: userId)
            .execute()
    }

    private func linkStatus(viewerId: String, otherId: String) async throws -> (String?, String?) {
        let (userA, userB) = pairIds(viewerId, otherId)
        struct Row: Decodable {
            let status: String
            let requestedBy: String
            enum CodingKeys: String, CodingKey {
                case status
                case requestedBy = "requested_by"
            }
        }
        let row: Row? = try await client
            .from("drink_buddy_links")
            .select("status, requested_by")
            .eq("user_a", value: userA)
            .eq("user_b", value: userB)
            .maybeSingle()
            .execute()
            .value
        return (row?.status, row?.requestedBy)
    }

    struct BuddyRow: Identifiable {
        var id: String { buddyId }
        let buddyId: String
        let displayName: String
        let status: String
        let isIncoming: Bool
    }

    func fetchBuddyRows(userId: String) async throws -> (buddies: [BuddyRow], incoming: [BuddyRow]) {
        struct Link: Decodable {
            let userA: String
            let userB: String
            let requestedBy: String
            let status: String
            enum CodingKeys: String, CodingKey {
                case userA = "user_a"
                case userB = "user_b"
                case requestedBy = "requested_by"
                case status
            }
        }

        let links: [Link] = try await client
            .from("drink_buddy_links")
            .select("user_a, user_b, requested_by, status")
            .or("user_a.eq.\(userId),user_b.eq.\(userId)")
            .order("created_at", ascending: false)
            .execute()
            .value

        let buddyIds = links.map { $0.userA == userId ? $0.userB : $0.userA }
        struct Profile: Decodable {
            let id: String
            let displayName: String?
            enum CodingKeys: String, CodingKey {
                case id
                case displayName = "display_name"
            }
        }

        let profiles: [Profile] = buddyIds.isEmpty ? [] : try await client
            .from("profiles")
            .select("id, display_name")
            .in("id", values: buddyIds)
            .execute()
            .value

        let nameMap = Dictionary(uniqueKeysWithValues: profiles.map { row in
            (row.id, (row.displayName?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "ゲスト")
        })

        var buddies: [BuddyRow] = []
        var incoming: [BuddyRow] = []
        for link in links {
            let buddyId = link.userA == userId ? link.userB : link.userA
            let name = nameMap[buddyId] ?? "ゲスト"
            let row = BuddyRow(buddyId: buddyId, displayName: name, status: link.status, isIncoming: false)
            if link.status == "accepted" {
                buddies.append(row)
            } else if link.status == "pending", link.requestedBy != userId {
                incoming.append(BuddyRow(buddyId: buddyId, displayName: name, status: link.status, isIncoming: true))
            }
        }
        return (buddies, incoming)
    }
}