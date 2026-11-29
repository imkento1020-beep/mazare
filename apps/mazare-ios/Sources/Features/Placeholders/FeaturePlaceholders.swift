import SwiftUI

struct MapPlaceholderView: View {
    var body: some View {
        FeatureBuildingView(title: "地図", subtitle: "Google Maps SDK — 実装進行中")
    }
}

struct PostPlaceholderView: View {
    var body: some View {
        FeatureBuildingView(title: "投稿", subtitle: "ゲスト投稿フロー — 実装進行中")
    }
}

struct SearchPlaceholderView: View {
    var body: some View {
        FeatureBuildingView(title: "探す", subtitle: "検索・今夜・トレンド — 実装進行中")
    }
}

struct FeatureBuildingView: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 12) {
            Text(title).font(.title2.bold()).foregroundStyle(MazareTheme.foreground)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(MazareTheme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(MazareTheme.background)
    }
}