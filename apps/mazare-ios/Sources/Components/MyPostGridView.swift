import SwiftUI

struct MyPostGridView: View {
    let posts: [VibePost]

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 3)

    var body: some View {
        if posts.isEmpty {
            Text("まだ投稿がありません")
                .font(.footnote)
                .foregroundStyle(MazareTheme.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
        } else {
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(posts) { post in
                    gridCell(post: post)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .background(MazareTheme.card)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    @ViewBuilder
    private func gridCell(post: VibePost) -> some View {
        let media = PostMediaResolver.resolve(post: post)
        Group {
            switch media {
            case .image(let url):
                RemoteFillImage(url: url)
            case .video:
                MazareTheme.background.overlay {
                    Image(systemName: "play.fill")
                        .foregroundStyle(.white)
                }
            case .none:
                MazareTheme.card
            }
        }
        .aspectRatio(1, contentMode: .fill)
        .clipped()
    }
}