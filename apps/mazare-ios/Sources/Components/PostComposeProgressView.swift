import SwiftUI

enum PostComposeStep: Int, CaseIterable, Identifiable {
    case shop
    case media
    case finish

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .shop: return "お店"
        case .media: return "写真・動画"
        case .finish: return "詳細"
        }
    }
}

struct PostComposeProgressView: View {
    let current: PostComposeStep

    var body: some View {
        HStack(spacing: 8) {
            ForEach(PostComposeStep.allCases) { step in
                HStack(spacing: 8) {
                    Text(step.title)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(stepForeground(step))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(stepBackground(step))
                        )
                    if step != .finish {
                        Rectangle()
                            .fill(step.rawValue < current.rawValue ? MazareTheme.accent.opacity(0.5) : Color.white.opacity(0.12))
                            .frame(width: 16, height: 1)
                    }
                }
            }
        }
        .padding(.vertical, 8)
    }

    private func stepForeground(_ step: PostComposeStep) -> Color {
        if step == current { return .white }
        if step.rawValue < current.rawValue { return MazareTheme.accent }
        return MazareTheme.muted
    }

    private func stepBackground(_ step: PostComposeStep) -> Color {
        if step == current { return MazareTheme.accent }
        if step.rawValue < current.rawValue { return MazareTheme.accent.opacity(0.2) }
        return Color.white.opacity(0.06)
    }
}