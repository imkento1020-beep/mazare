import SwiftUI

/// 1投稿内の写真・動画（横スワイプ）。投稿間の縦リールとは別。
struct PostMediaCarouselView: View {
    let post: VibePost
    var isActive: Bool = true

    private var urls: [URL] { PostMediaResolver.carouselSlides(post: post) }

    var body: some View {
        if urls.isEmpty {
            MazareTheme.card
        } else if urls.count == 1, let url = urls.first {
            slide(url: url)
        } else {
            TabView {
                ForEach(Array(urls.enumerated()), id: \.offset) { index, url in
                    slide(url: url)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .automatic))
        }
    }

    @ViewBuilder
    private func slide(url: URL) -> some View {
        Group {
            if PostMediaResolver.isVideoURL(url, post: post) {
                LoopingPostVideoView(url: url)
                    .opacity(isActive ? 1 : 0.35)
            } else {
                RemoteFillImage(url: url)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }
}