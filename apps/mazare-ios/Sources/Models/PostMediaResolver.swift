import Foundation

enum PostMediaKind: Equatable {
    case none
    case image(URL)
    case video(URL)
}

enum PostMediaResolver {
    /// グリッド / 一覧用（軽量サムネ・ポスター URL）
    /// 一覧・グリッド用の画像 URL 候補（順に試す）
    static func gridThumbnailImageURLs(post: VibePost) -> [URL] {
        var ordered: [String] = []
        var seen = Set<String>()

        func append(_ raw: String?) {
            let t = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard isRenderable(t), !seen.contains(t) else { return }
            seen.insert(t)
            ordered.append(t)
        }

        switch resolve(post: post) {
        case .image(let url):
            if let thumb = StorageMediaUrls.imageThumbURL(fullURLString: url.absoluteString) {
                append(thumb.absoluteString)
            }
            append(url.absoluteString)
        case .video(let url):
            if let poster = StorageMediaUrls.videoPosterURL(videoURLString: url.absoluteString) {
                append(poster.absoluteString)
            }
        case .none:
            break
        }

        for raw in (post.images ?? []).filter(isRenderable) {
            if let thumb = StorageMediaUrls.imageThumbURL(fullURLString: raw) {
                append(thumb.absoluteString)
            }
            append(raw)
        }

        if let videoRaw = post.videoURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           isRenderable(videoRaw),
           let poster = StorageMediaUrls.videoPosterURL(videoURLString: videoRaw) {
            append(poster.absoluteString)
        }

        for shopUrl in [post.shops?.cachedPhotoURL, post.shops?.coverImage].compactMap({ $0 }) {
            append(shopUrl)
        }

        return ordered.compactMap { URL(string: $0) }
    }

    static func primaryVideoURL(post: VibePost) -> URL? {
        if case .video(let url) = resolve(post: post) {
            return url
        }
        let videoRaw = post.videoURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard isRenderable(videoRaw) else { return nil }
        return URL(string: videoRaw)
    }

    static func gridPreview(post: VibePost) -> PostMediaKind {
        let full = resolve(post: post)
        switch full {
        case .image(let url):
            if let thumb = StorageMediaUrls.imageThumbURL(fullURLString: url.absoluteString) {
                return .image(thumb)
            }
            return full
        case .video(let url):
            if let poster = StorageMediaUrls.videoPosterURL(videoURLString: url.absoluteString) {
                return .image(poster)
            }
            return full
        case .none:
            return .none
        }
    }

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

    /// ホーム・リール内カルーセル用スライド（動画 → 画像の順）
    static func carouselSlides(post: VibePost) -> [URL] {
        let images = (post.images ?? []).filter(isRenderable)
        let videoRaw = post.videoURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        var urls: [URL] = []
        if !videoRaw.isEmpty, isRenderable(videoRaw), let u = URL(string: videoRaw) {
            urls.append(u)
        }
        for raw in images {
            guard let u = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)) else { continue }
            if !urls.contains(u) { urls.append(u) }
        }
        if urls.isEmpty, case .image(let u) = resolve(post: post) {
            urls.append(u)
        } else if urls.isEmpty, case .video(let u) = resolve(post: post) {
            urls.append(u)
        }
        return urls
    }

    static func isVideoURL(_ url: URL, post: VibePost) -> Bool {
        let videoRaw = post.videoURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return url.absoluteString == videoRaw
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