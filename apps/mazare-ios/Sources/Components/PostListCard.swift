import SwiftUI

struct PostListCard: View {
    let post: VibePost

    var body: some View {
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
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(MazareTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: MazareTheme.cornerRadius, style: .continuous))
    }

    @ViewBuilder
    private var mediaThumb: some View {
        switch PostMediaResolver.resolve(post: post) {
        case .image(let url), .video(let url):
            RemoteFillImage(url: url)
                .frame(width: 64, height: 80)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        case .none:
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(MazareTheme.background)
                .frame(width: 64, height: 80)
        }
    }
}