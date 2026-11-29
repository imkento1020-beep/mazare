import Foundation
import Supabase

@MainActor
final class CommentRepository {
    static let shared = CommentRepository()
    private let client = SupabaseService.shared.client

    private static let selectColumns = "id, vibe_post_id, user_id, content, created_at, profiles ( display_name )"

    func fetchComments(vibePostId: String) async throws -> [VibePostComment] {
        struct Row: Decodable {
            let id: String
            let vibe_post_id: String
            let user_id: String
            let content: String
            let created_at: String?
            let profiles: ProfileSnippet?
            struct ProfileSnippet: Decodable { let display_name: String? }
        }

        let rows: [Row] = try await client
            .from("comments")
            .select(Self.selectColumns)
            .eq("vibe_post_id", value: vibePostId)
            .order("created_at", ascending: true)
            .execute()
            .value

        return rows.map {
            VibePostComment(
                id: $0.id,
                vibePostId: $0.vibe_post_id,
                userId: $0.user_id,
                content: $0.content,
                createdAt: $0.created_at,
                authorDisplayName: $0.profiles?.display_name
            )
        }
    }

    func fetchCommentCount(vibePostId: String) async -> Int {
        do {
            let count = try await client
                .from("comments")
                .select("id", head: true, count: .exact)
                .eq("vibe_post_id", value: vibePostId)
                .execute()
                .count
            return count ?? 0
        } catch {
            return 0
        }
    }

    func insertComment(vibePostId: String, userId: String, content: String) async throws -> VibePostComment {
        let trimmed = String(content.trimmingCharacters(in: .whitespacesAndNewlines).prefix(140))
        guard !trimmed.isEmpty else { throw CommentError.empty }

        struct Insert: Encodable {
            let vibe_post_id: String
            let user_id: String
            let content: String
        }

        struct Row: Decodable {
            let id: String
            let vibe_post_id: String
            let user_id: String
            let content: String
            let created_at: String?
            let profiles: Row.ProfileSnippet?
            struct ProfileSnippet: Decodable { let display_name: String? }
        }

        let row: Row = try await client
            .from("comments")
            .insert(Insert(vibe_post_id: vibePostId, user_id: userId, content: trimmed))
            .select(Self.selectColumns)
            .single()
            .execute()
            .value

        return VibePostComment(
            id: row.id,
            vibePostId: row.vibe_post_id,
            userId: row.user_id,
            content: row.content,
            createdAt: row.created_at,
            authorDisplayName: row.profiles?.display_name
        )
    }
}

enum CommentError: LocalizedError {
    case empty

    var errorDescription: String? {
        switch self {
        case .empty: return "コメントを入力してください"
        }
    }
}