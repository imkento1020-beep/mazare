import SwiftUI

struct MyPostGridView: View {
    let posts: [VibePost]
    @State private var reelPresentation: VibePostReelPresentation?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 3)

    var body: some View {
        if posts.isEmpty {
            Text("まだない → 今夜いちばん乗りで投稿しよう")
                .font(.footnote)
                .foregroundStyle(MazareTheme.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
        } else {
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(posts) { post in
                    Button {
                        reelPresentation = VibePostReelPresentation(posts: posts, startPostId: post.id)
                    } label: {
                        PostGridThumbnailView(post: post)
                    }
                    .buttonStyle(.plain)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .background(MazareTheme.card)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .fullScreenCover(item: $reelPresentation) { presentation in
                VibePostReelViewer(posts: presentation.posts, startPostId: presentation.startPostId)
            }
        }
    }
}