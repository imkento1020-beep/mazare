import SwiftUI

struct DrinkLogStatsCardView: View {
    let lifetime: DrinkLogLifetimeStats
    let visitedShops: [VisitedShopSummary]
    @State private var shopsOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("あなたの飲みログ")
                    .font(.subheadline.weight(.black))
                    .foregroundStyle(MazareTheme.foreground)
                Spacer()
                Text("\(lifetime.activeDays)日外出")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(MazareTheme.accent)
            }

            HStack(spacing: 0) {
                statCell(label: "累計投稿", value: "\(lifetime.totalPosts)")
                Button {
                    shopsOpen = true
                } label: {
                    statCell(label: "訪問店", value: "\(lifetime.uniqueShopCount)")
                }
                .buttonStyle(.plain)
                statCell(label: "投稿日数", value: "\(lifetime.activeDays)")
            }
            .padding(.vertical, 8)

            VStack(alignment: .leading, spacing: 4) {
                Text("よく行くエリア")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(MazareTheme.muted)
                Text(lifetime.topArea ?? "—")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(MazareTheme.foreground)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(MazareTheme.background)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .padding(14)
        .background(MazareTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .sheet(isPresented: $shopsOpen) {
            VisitedShopsSheetView(shops: visitedShops)
        }
    }

    private func statCell(label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3.weight(.black))
                .foregroundStyle(MazareTheme.foreground)
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(MazareTheme.muted)
        }
        .frame(maxWidth: .infinity)
    }
}