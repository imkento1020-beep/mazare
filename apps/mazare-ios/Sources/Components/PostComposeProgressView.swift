import SwiftUI

enum PostComposeStep: Int, CaseIterable, Identifiable {
    case shopSearch
    case shopPick
    case media
    case comment
    case merge
    case party
    case audience
    case preview

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .shopSearch, .shopPick: return "お店"
        case .media: return "写真"
        case .comment: return "ひとこと"
        case .merge: return "合流"
        case .party: return "人数"
        case .audience: return "公開"
        case .preview: return "確認"
        }
    }
}

struct PostComposeProgressView: View {
    let current: PostComposeStep

    private var progress: CGFloat {
        CGFloat(current.rawValue + 1) / CGFloat(PostComposeStep.allCases.count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(MazareTheme.muted.opacity(0.25))
                    Capsule()
                        .fill(MazareTheme.accent)
                        .frame(width: max(8, geo.size.width * progress))
                }
            }
            .frame(height: 4)

            Text(current.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(MazareTheme.muted)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }
}