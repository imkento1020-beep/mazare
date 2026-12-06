import SwiftUI

struct PostListCard: View {
    let post: VibePost
    var onSelect: (() -> Void)?

    var body: some View {
        Group {
            if let onSelect {
                Button(action: onSelect) {
                    cardContent
                }
                .buttonStyle(.plain)
            } else {
                cardContent
            }
        }
    }

    private var cardContent: some View {
        HStack(alignment: .top, spacing: 12) {
            mediaThumb
            VStack(alignment: .leading, spacing: 6) {
                if let shop = post.shops {
                    Text(shop.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(MazareTheme.foreground)
                        .lineLimit(1)
                }
                Text(post.comment)
                    .font(.caption)
                    .foregroundStyle(MazareTheme.muted)
                    .lineLimit(3)
                if let name = post.authorDisplayName {
                    Text(name)
                        .font(.caption2)
                        .foregroundStyle(MazareTheme.accent.opacity(0.9))
                }
                if onSelect != nil {
                    Text("タップで投稿を表示")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(MazareTheme.accent)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(MazareTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: MazareTheme.cornerRadius, style: .continuous))
    }

    @ViewBuilder
    private var mediaThumb: some View {
        PostGridThumbnailView(post: post)
            .frame(width: 64, height: 80)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}