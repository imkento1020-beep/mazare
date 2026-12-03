import SwiftUI

/// Web `MyPostGrid` 相当のサムネイル（1:1・軽量 URL 優先）
struct PostGridThumbnailView: View {
    let post: VibePost

    private func shopFallbackURL() -> URL? {
        for raw in [post.shops?.cachedPhotoURL, post.shops?.coverImage].compactMap({ $0 }) {
            let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard t.hasPrefix("http://") || t.hasPrefix("https://"),
                  let url = URL(string: t) else { continue }
            return url
        }
        return nil
    }

    var body: some View {
        let preview = PostMediaResolver.gridPreview(post: post)
        let full = PostMediaResolver.resolve(post: post)
        let shopFallback = shopFallbackURL()
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                ZStack {
                    switch preview {
                    case .image(let previewURL):
                        let fullImage: URL? = {
                            if case .image(let u) = full, u != previewURL { return u }
                            return nil
                        }()
                        let fallback = fullImage ?? shopFallback
                        RemoteFillImage(url: previewURL, fallbackURL: fallback)
                    case .video(let url):
                        if let poster = StorageMediaUrls.videoPosterURL(videoURLString: url.absoluteString) {
                            RemoteFillImage(url: poster, fallbackURL: shopFallback)
                        } else if let shopFallback {
                            RemoteFillImage(url: shopFallback, fallbackURL: nil)
                        } else {
                            placeholder
                        }
                    case .none:
                        if let shopFallback {
                            RemoteFillImage(url: shopFallback, fallbackURL: nil)
                        } else {
                            placeholder
                        }
                    }
                    if case .video = full {
                        Image(systemName: "play.fill")
                            .font(.caption2)
                            .foregroundStyle(.white)
                            .padding(6)
                            .background(.black.opacity(0.55))
                            .clipShape(Circle())
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                            .padding(5)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .clipped()
    }

    private var placeholder: some View {
        ZStack {
            MazareTheme.background
            VStack(spacing: 6) {
                Image(systemName: "wineglass")
                    .font(.title3)
                    .foregroundStyle(MazareTheme.accent.opacity(0.6))
                if let name = post.shops?.name {
                    Text(name)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(MazareTheme.muted)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 4)
                }
            }
        }
    }
}