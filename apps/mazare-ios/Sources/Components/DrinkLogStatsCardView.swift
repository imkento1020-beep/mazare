import SwiftUI

struct DrinkLogStatsCardView: View {
    let totalPosts: Int
    let month: DrinkLogMonthStats

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("今月の飲みログ")
                    .font(.subheadline.weight(.black))
                    .foregroundStyle(MazareTheme.foreground)
                Spacer()
                Text("\(month.activeDays)日外出")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(MazareTheme.accent)
            }

            Text("これまで \(totalPosts) 件の投稿")
                .font(.caption)
                .foregroundStyle(MazareTheme.muted)

            HStack(spacing: 0) {
                statCell(label: "投稿", value: "\(month.postCount)")
                statCell(label: "杯数", value: "\(month.totalDrinks)")
                statCell(label: "訪問店", value: "\(month.uniqueShopCount)")
            }
            .padding(.vertical, 8)

            VStack(alignment: .leading, spacing: 4) {
                Text("よく行くエリア")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(MazareTheme.muted)
                Text(month.topArea ?? "—")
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