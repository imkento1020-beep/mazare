import SwiftUI

/// コメント＋ハッシュタグをまとめて折りたたみ。展開後のみタグタップで検索へ。
struct FeedCaptionAndHashtagsBlock: View {
    let comment: String
    let hashtags: [String]?
    let onHashtagTap: (String) -> Void

    @State private var expanded = false

    private var commentText: String {
        PostBodyFormatting.commentForDisplay(comment: comment, hashtags: hashtags)
    }

    private var tagList: [String] {
        (hashtags ?? [])
            .map { PostBodyFormatting.normalizeHashtag($0) }
            .filter { !$0.isEmpty }
    }

    private var hasContent: Bool {
        !commentText.isEmpty || !tagList.isEmpty
    }

    private var collapsedPreview: String {
        var parts: [String] = []
        if !commentText.isEmpty {
            parts.append(commentText)
        }
        if !tagList.isEmpty {
            parts.append(tagList.prefix(4).joined(separator: " "))
        }
        return parts.joined(separator: " ")
    }

    var body: some View {
        if !hasContent {
            EmptyView()
        } else if expanded {
            VStack(alignment: .leading, spacing: 8) {
                if !commentText.isEmpty {
                    Text(commentText)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.88))
                        .lineSpacing(3)
                        .multilineTextAlignment(.leading)
                        .shadow(color: .black.opacity(0.4), radius: 3, x: 0, y: 1)
                }

                if !tagList.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(tagList, id: \.self) { tag in
                            Button {
                                onHashtagTap(tag)
                            } label: {
                                Text(tag)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(MazareTheme.accent)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Button {
                    expanded = false
                } label: {
                    Text("閉じる")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(MazareTheme.accent)
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Button {
                expanded = true
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(collapsedPreview)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.88))
                        .lineSpacing(3)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .shadow(color: .black.opacity(0.4), radius: 3, x: 0, y: 1)
                    Text("もっと見る")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(MazareTheme.accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
        }
    }
}