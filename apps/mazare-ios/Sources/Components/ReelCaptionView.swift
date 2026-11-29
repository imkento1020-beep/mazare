import SwiftUI

/// Web `ReelCaption` と同様（折りたたみ ⇄ タップで展開／再タップで閉じる）
struct ReelCaptionView: View {
    let text: String
    @State private var expanded = false

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var likelyLong: Bool { trimmed.count > 42 }

    var body: some View {
        if trimmed.isEmpty {
            EmptyView()
        } else if !likelyLong {
            captionText(lineLimit: nil)
        } else if expanded {
            Button {
                expanded = false
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    captionText(lineLimit: nil)
                    Text("閉じる")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(MazareTheme.accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
        } else {
            Button {
                expanded = true
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    captionText(lineLimit: 2)
                    Text("もっと見る")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(MazareTheme.accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
        }
    }

    private func captionText(lineLimit: Int?) -> some View {
        Text(trimmed)
            .font(.subheadline)
            .foregroundStyle(.white.opacity(0.88))
            .lineSpacing(3)
            .multilineTextAlignment(.leading)
            .lineLimit(lineLimit)
            .shadow(color: .black.opacity(0.4), radius: 3, x: 0, y: 1)
    }
}