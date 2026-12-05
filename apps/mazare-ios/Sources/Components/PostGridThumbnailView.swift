import SwiftUI

/// Web `MyPostGrid` 相当のサムネイル（1:1・軽量 URL 優先）
struct PostGridThumbnailView: View {
    let post: VibePost

    var body: some View {
        let imageURLs = PostMediaResolver.gridThumbnailImageURLs(post: post)
        let videoURL = PostMediaResolver.primaryVideoURL(post: post)
        let showPlay = videoURL != nil

        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                ZStack {
                    PostGridThumbnailImageLayer(
                        imageURLs: imageURLs,
                        videoFallbackURL: videoURL
                    )
                    if showPlay {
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
}

private struct PostGridThumbnailImageLayer: View {
    let imageURLs: [URL]
    let videoFallbackURL: URL?

    @State private var image: UIImage?
    @State private var imageChainFailed = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if imageChainFailed, let videoFallbackURL {
                RemoteVideoFrameFillImage(videoURL: videoFallbackURL)
            } else if imageChainFailed {
                placeholder
            } else {
                ProgressView().tint(MazareTheme.accent)
            }
        }
        .task(id: taskKey) {
            image = nil
            imageChainFailed = false
            if let loaded = await RemoteImageLoader.loadFirst(from: imageURLs) {
                image = loaded
            } else {
                imageChainFailed = true
            }
        }
    }

    private var taskKey: String {
        (imageURLs.map(\.absoluteString) + [videoFallbackURL?.absoluteString ?? ""]).joined(separator: "|")
    }

    private var placeholder: some View {
        ZStack {
            MazareTheme.background
            Image(systemName: "wineglass")
                .font(.title3)
                .foregroundStyle(MazareTheme.accent.opacity(0.6))
        }
    }
}