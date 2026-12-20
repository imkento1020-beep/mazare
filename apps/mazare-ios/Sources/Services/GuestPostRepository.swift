import Foundation
import Supabase
import UIKit

struct GuestPostDraft {
    var shopId: String
    var comment: String
    var hashtags: [String]
    var imageDatas: [Data]
    var videoData: Data?
    var mazaruMode: String?
    var mazaruDetails: MazaruDetails
    var partySize: Int?
    var stopNumber: Int?
    var audience: String = PostAudience.network.rawValue
}

@MainActor
final class GuestPostRepository {
    static let shared = GuestPostRepository()
    private let client = SupabaseService.shared.client
    private let bucket = "post-media"

    func createPost(userId: String, draft: GuestPostDraft) async throws -> String {
        let session = try await client.auth.session
        guard !session.isExpired else {
            throw GuestPostError.sessionExpired
        }

        /// Storage RLS は `(folder)[1] = auth.uid()::text`（小文字）と比較する。
        let authorId = session.user.id.uuidString.lowercased()
        if userId.lowercased() != authorId {
            throw GuestPostError.sessionExpired
        }

        let hasImages = !draft.imageDatas.isEmpty
        let hasVideo = draft.videoData != nil
        guard hasImages || hasVideo else {
            throw GuestPostError.mediaRequired
        }

        var images: [String] = []
        var videoURL: String?
        var mediaType: String?

        if hasImages {
            for (index, data) in draft.imageDatas.prefix(3).enumerated() {
                images.append(try await uploadImage(authorId: authorId, data: data, index: index))
            }
            mediaType = "image"
        }

        if let video = draft.videoData {
            videoURL = try await uploadVideo(authorId: authorId, data: video)
            mediaType = hasImages ? "mixed" : "video"
        }

        let comment = draft.comment.trimmingCharacters(in: .whitespacesAndNewlines).prefix(140)
        let hashtags = normalizeHashtags(draft.hashtags)

        struct InsertRow: Encodable {
            let shop_id: String
            let author_id: String
            let is_guest_post: Bool
            let comment: String
            let moods: [String]
            let hashtags: [String]
            let media_type: String?
            let images: [String]
            let video_url: String?
            let posted_at: String
            let stop_number: Int?
            let party_size: Int?
            let mazaru_mode: String?
            let mazaru_details: MazaruDetails?
            let author_merge_attitude: String?
            let audience: String?
        }

        let attitude: String? = {
            switch draft.mazaruMode {
            case "mazaru": return "open"
            case "mazaranai": return "closed"
            default: return nil
            }
        }()

        let row = InsertRow(
            shop_id: draft.shopId,
            author_id: authorId,
            is_guest_post: true,
            comment: String(comment),
            moods: [],
            hashtags: hashtags,
            media_type: mediaType,
            images: images,
            video_url: videoURL,
            posted_at: ISO8601DateFormatter().string(from: Date()),
            stop_number: draft.stopNumber.map { max(1, min(10, $0)) },
            party_size: draft.partySize,
            mazaru_mode: draft.mazaruMode,
            mazaru_details: draft.mazaruMode == "mazaru" ? draft.mazaruDetails : nil,
            author_merge_attitude: attitude,
            audience: draft.audience
        )

        struct IdRow: Decodable { let id: String }

        do {
            let created: IdRow = try await client
                .from("vibe_posts")
                .insert(row)
                .select("id")
                .single()
                .execute()
                .value
            return created.id
        } catch {
            struct FallbackRow: Encodable {
                let shop_id: String
                let author_id: String
                let is_guest_post: Bool
                let comment: String
                let moods: [String]
                let hashtags: [String]
                let media_type: String?
                let images: [String]
                let video_url: String?
                let posted_at: String
                let stop_number: Int?
                let party_size: Int?
            }

            let fallback = FallbackRow(
                shop_id: row.shop_id,
                author_id: row.author_id,
                is_guest_post: row.is_guest_post,
                comment: row.comment,
                moods: row.moods,
                hashtags: row.hashtags,
                media_type: row.media_type,
                images: row.images,
                video_url: row.video_url,
                posted_at: row.posted_at,
                stop_number: row.stop_number,
                party_size: row.party_size
            )

            let created: IdRow = try await client
                .from("vibe_posts")
                .insert(fallback)
                .select("id")
                .single()
                .execute()
                .value
            return created.id
        }
    }

    private func normalizeHashtags(_ raw: [String]) -> [String] {
        Array(Set(raw.map { tag in
            let t = tag.trimmingCharacters(in: .whitespacesAndNewlines)
            if t.isEmpty { return "" }
            return t.hasPrefix("#") ? t : "#\(t)"
        }.filter { !$0.isEmpty }))
    }

    private func uploadImage(authorId: String, data: Data, index: Int) async throws -> String {
        let jpeg: Data
        if let image = UIImage(data: data), let converted = image.jpegData(compressionQuality: 0.85) {
            jpeg = converted
        } else {
            jpeg = data
        }

        let path = "\(authorId)/\(Int(Date().timeIntervalSince1970 * 1000))-\(index).jpg"
        try await client.storage
            .from(bucket)
            .upload(path, data: jpeg, options: FileOptions(contentType: "image/jpeg", upsert: false))

        if let thumb = ImageThumbGenerator.jpegThumbData(from: jpeg) {
            let thumbPath = StorageMediaUrls.thumbStoragePath(forOriginalPath: path)
            try? await client.storage
                .from(bucket)
                .upload(thumbPath, data: thumb, options: FileOptions(contentType: "image/jpeg", upsert: false))
        }

        return try client.storage.from(bucket).getPublicURL(path: path).absoluteString
    }

    private func uploadVideo(authorId: String, data: Data) async throws -> String {
        let path = "\(authorId)/\(Int(Date().timeIntervalSince1970 * 1000))-video.mov"
        try await client.storage
            .from(bucket)
            .upload(path, data: data, options: FileOptions(contentType: "video/quicktime", upsert: false))

        if let poster = await ImageThumbGenerator.videoPosterData(from: data) {
            let posterPath = StorageMediaUrls.videoPosterStoragePath(forOriginalPath: path)
            try? await client.storage
                .from(bucket)
                .upload(posterPath, data: poster, options: FileOptions(contentType: "image/jpeg", upsert: false))
        }

        return try client.storage.from(bucket).getPublicURL(path: path).absoluteString
    }
}

enum GuestPostError: LocalizedError {
    case mediaRequired
    case sessionExpired

    var errorDescription: String? {
        switch self {
        case .mediaRequired: return "写真または動画を追加してください"
        case .sessionExpired: return "ログインの有効期限が切れています。一度ログアウトしてから再度お試しください。"
        }
    }
}