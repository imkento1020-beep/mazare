import Foundation

enum PostMediaKind: Equatable {
    case none
    case image(URL)
    case video(URL)
}

enum PostMediaResolver {
  private static func isRenderable(_ raw: String) -> Bool {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.hasPrefix("http://") || t.hasPrefix("https://")
    }

    static func resolve(post: VibePost) -> PostMediaKind {
        let images = (post.images ?? []).filter(isRenderable)
        let videoRaw = post.videoURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let videoURL: URL? = {
            guard !videoRaw.isEmpty, isRenderable(videoRaw) else { return nil }
            return URL(string: videoRaw)
        }()

        let kind = parseMediaType(post.mediaType, imageCount: images.count, hasVideo: videoURL != nil)

        if kind == "mixed", let first = images.first, let url = URL(string: first) {
            return .image(url)
        }
        if (kind == "video" || (kind == nil && videoURL != nil && images.isEmpty)), let url = videoURL {
            return .video(url)
        }
        if let first = images.first, let url = URL(string: first.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return .image(url)
        }

        for shopUrl in [post.shops?.cachedPhotoURL, post.shops?.coverImage].compactMap({ $0 }) {
            guard isRenderable(shopUrl),
                  let url = URL(string: shopUrl.trimmingCharacters(in: .whitespacesAndNewlines)) else { continue }
            return .image(url)
        }

        return .none
    }

    private static func parseMediaType(_ raw: String?, imageCount: Int, hasVideo: Bool) -> String? {
        if hasVideo, imageCount > 0 { return "mixed" }
        if raw == "mixed" { return "mixed" }
        if raw == "image" || raw == "video" { return raw }
        if hasVideo { return "video" }
        if imageCount > 0 { return "image" }
        return nil
    }
}