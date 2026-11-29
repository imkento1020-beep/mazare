import Foundation
import Supabase

@MainActor
final class ContactRepository {
    static let shared = ContactRepository()
    private let client = SupabaseService.shared.client

    func createContactRequest(
        fromUserId: String,
        toUserId: String,
        vibePostId: String,
        shopId: String,
        message: String
    ) async throws {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ContactError.messageRequired }
        guard fromUserId != toUserId else { throw ContactError.cannotContactSelf }

        struct Prior: Decodable { let id: String }
        if let prior: Prior = try? await client
            .from("contact_requests")
            .select("id")
            .eq("from_user_id", value: fromUserId)
            .eq("to_user_id", value: toUserId)
            .maybeSingle()
            .execute()
            .value {
            _ = prior
            throw ContactError.alreadyContacted
        }

        struct Insert: Encodable {
            let from_user_id: String
            let to_user_id: String
            let vibe_post_id: String
            let shop_id: String
            let message: String
        }

        try await client
            .from("contact_requests")
            .insert(
                Insert(
                    from_user_id: fromUserId,
                    to_user_id: toUserId,
                    vibe_post_id: vibePostId,
                    shop_id: shopId,
                    message: String(trimmed.prefix(280))
                )
            )
            .execute()
    }

    func fetchContactCounts(postIds: [String]) async -> [String: Int] {
        guard !postIds.isEmpty else { return [:] }
        struct Row: Decodable { let vibePostId: String; enum CodingKeys: String, CodingKey { case vibePostId = "vibe_post_id" } }
        var counts: [String: Int] = Dictionary(uniqueKeysWithValues: postIds.map { ($0, 0) })
        do {
            let rows: [Row] = try await client
                .from("contact_requests")
                .select("vibe_post_id")
                .in("vibe_post_id", values: postIds)
                .execute()
                .value
            for row in rows {
                counts[row.vibePostId, default: 0] += 1
            }
        } catch {
            return counts
        }
        return counts
    }

    func fetchContactedAuthorIds(userId: String) async -> Set<String> {
        struct Row: Decodable { let toUserId: String; enum CodingKeys: String, CodingKey { case toUserId = "to_user_id" } }
        guard !userId.isEmpty else { return [] }
        do {
            let rows: [Row] = try await client
                .from("contact_requests")
                .select("to_user_id")
                .eq("from_user_id", value: userId)
                .execute()
                .value
            return Set(rows.map(\.toUserId))
        } catch {
            return []
        }
    }

    func fetchIncomingPending(userId: String, limit: Int = 30) async throws -> [ContactRequest] {
        var rows: [ContactRequest] = try await client
            .from("contact_requests")
            .select("id, from_user_id, to_user_id, vibe_post_id, shop_id, message, status, created_at, responded_at")
            .eq("to_user_id", value: userId)
            .eq("status", value: "pending")
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .value

        let fromIds = Set(rows.map(\.fromUserId))
        let shopIds = Set(rows.map(\.shopId))
        let names = await fetchDisplayNames(ids: Array(fromIds))
        let shops = await fetchShopNames(ids: Array(shopIds))

        for index in rows.indices {
            rows[index].fromDisplayName = names[rows[index].fromUserId]
            rows[index].shopName = shops[rows[index].shopId]
        }
        return rows
    }

    func respond(requestId: String, recipientUserId: String, accept: Bool) async throws {
        struct Update: Encodable {
            let status: String
            let responded_at: String
        }
        try await client
            .from("contact_requests")
            .update(Update(status: accept ? "accepted" : "declined", responded_at: ISO8601DateFormatter().string(from: Date())))
            .eq("id", value: requestId)
            .eq("to_user_id", value: recipientUserId)
            .execute()
    }

    func ensureThread(contactRequestId: String) async throws -> String {
        struct Params: Encodable { let p_request_id: String }
        let threadId: String = try await client
            .rpc("ensure_contact_thread", params: Params(p_request_id: contactRequestId))
            .execute()
            .value
        return threadId
    }

    func fetchThreads(userId: String, limit: Int = 40) async throws -> [ContactThreadSummary] {
        struct Req: Decodable {
            let id: String
            let fromUserId: String
            let toUserId: String
            let shopId: String
            let status: String
            let createdAt: String?

            enum CodingKeys: String, CodingKey {
                case id, status
                case fromUserId = "from_user_id"
                case toUserId = "to_user_id"
                case shopId = "shop_id"
                case createdAt = "created_at"
            }
        }

        let accepted: [Req] = try await client
            .from("contact_requests")
            .select("id, from_user_id, to_user_id, shop_id, status, created_at")
            .eq("status", value: "accepted")
            .or("from_user_id.eq.\(userId),to_user_id.eq.\(userId)")
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .value

        guard !accepted.isEmpty else { return [] }

        let requestIds = accepted.map(\.id)
        struct ThreadRow: Decodable {
            let id: String
            let contactRequestId: String
            let createdAt: String

            enum CodingKeys: String, CodingKey {
                case id
                case contactRequestId = "contact_request_id"
                case createdAt = "created_at"
            }
        }

        let threads: [ThreadRow] = try await client
            .from("contact_threads")
            .select("id, contact_request_id, created_at")
            .in("contact_request_id", values: requestIds)
            .execute()
            .value

        let threadByRequest = Dictionary(uniqueKeysWithValues: threads.map { ($0.contactRequestId, $0) })
        let threadIds = threads.map(\.id)

        struct MsgRow: Decodable {
            let threadId: String
            let body: String
            let createdAt: String

            enum CodingKeys: String, CodingKey {
                case body
                case threadId = "thread_id"
                case createdAt = "created_at"
            }
        }

        var lastByThread: [String: MsgRow] = [:]
        if !threadIds.isEmpty {
            let messages: [MsgRow] = try await client
                .from("contact_messages")
                .select("thread_id, body, created_at")
                .in("thread_id", values: threadIds)
                .order("created_at", ascending: false)
                .execute()
                .value
            for msg in messages where lastByThread[msg.threadId] == nil {
                lastByThread[msg.threadId] = msg
            }
        }

        let otherIds = Set(accepted.map { $0.fromUserId == userId ? $0.toUserId : $0.fromUserId })
        let shopIds = Set(accepted.map(\.shopId))
        let names = await fetchDisplayNames(ids: Array(otherIds))
        let shops = await fetchShopNames(ids: Array(shopIds))

        var summaries: [ContactThreadSummary] = []
        for req in accepted {
            guard let thread = threadByRequest[req.id] else { continue }
            let otherId = req.fromUserId == userId ? req.toUserId : req.fromUserId
            let last = lastByThread[thread.id]
            summaries.append(
                ContactThreadSummary(
                    threadId: thread.id,
                    contactRequestId: req.id,
                    otherUserId: otherId,
                    otherDisplayName: names[otherId],
                    shopId: req.shopId,
                    shopName: shops[req.shopId],
                    lastMessageBody: last?.body,
                    lastMessageAt: last?.createdAt,
                    threadCreatedAt: thread.createdAt
                )
            )
        }

        summaries.sort { a, b in
            let aT = a.lastMessageAt ?? a.threadCreatedAt
            let bT = b.lastMessageAt ?? b.threadCreatedAt
            return aT > bT
        }
        return summaries
    }

    func fetchMessages(threadId: String, limit: Int = 200) async throws -> [ContactMessage] {
        var rows: [ContactMessage] = try await client
            .from("contact_messages")
            .select("id, thread_id, sender_user_id, body, created_at")
            .eq("thread_id", value: threadId)
            .order("created_at", ascending: true)
            .limit(limit)
            .execute()
            .value

        let senderIds = Set(rows.map(\.senderUserId))
        let names = await fetchDisplayNames(ids: Array(senderIds))
        for index in rows.indices {
            rows[index].senderDisplayName = names[rows[index].senderUserId]
        }
        return rows
    }

    func sendMessage(threadId: String, senderUserId: String, body: String) async throws {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ContactError.messageRequired }

        struct Row: Encodable {
            let thread_id: String
            let sender_user_id: String
            let body: String
        }

        try await client
            .from("contact_messages")
            .insert(Row(thread_id: threadId, sender_user_id: senderUserId, body: String(trimmed.prefix(2000))))
            .execute()
    }

    private func fetchDisplayNames(ids: [String]) async -> [String: String] {
        guard !ids.isEmpty else { return [:] }
        struct Row: Decodable { let id: String; let displayName: String?; enum CodingKeys: String, CodingKey { case id; case displayName = "display_name" } }
        do {
            let rows: [Row] = try await client.from("profiles").select("id, display_name").in("id", values: ids).execute().value
            var map: [String: String] = [:]
            for row in rows {
                if let name = row.displayName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
                    map[row.id] = name
                }
            }
            return map
        } catch {
            return [:]
        }
    }

    private func fetchShopNames(ids: [String]) async -> [String: String] {
        guard !ids.isEmpty else { return [:] }
        struct Row: Decodable { let id: String; let name: String }
        do {
            let rows: [Row] = try await client.from("shops").select("id, name").in("id", values: ids).execute().value
            return Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.name) })
        } catch {
            return [:]
        }
    }
}

enum ContactError: LocalizedError {
    case messageRequired
    case cannotContactSelf
    case alreadyContacted
    case notOpenForContact
    case requiresRegistration

    var errorDescription: String? {
        switch self {
        case .messageRequired: return "メッセージを入力してください"
        case .cannotContactSelf: return "自分の投稿には連絡できません"
        case .alreadyContacted: return "このユーザーにはすでに連絡済みです"
        case .notOpenForContact: return "この投稿者は今夜の合流・連絡を受け付けていません"
        case .requiresRegistration: return "連絡するにはログイン（正式登録）が必要です"
        }
    }
}