import SwiftUI

struct ShopRowCard: View {
    let shop: Shop

    var body: some View {
        HStack(spacing: 12) {
            shopThumb
            VStack(alignment: .leading, spacing: 4) {
                Text(shop.name)
                    .font(.headline)
                    .foregroundStyle(MazareTheme.foreground)
                    .lineLimit(1)
                if !shop.genreDisplay.isEmpty {
                    Text(shop.genreDisplay)
                        .font(.caption)
                        .foregroundStyle(MazareTheme.muted)
                        .lineLimit(1)
                }
                if let station = shop.nearestStation, !station.isEmpty {
                    Label(station, systemImage: "mappin.and.ellipse")
                        .font(.caption2)
                        .foregroundStyle(MazareTheme.muted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(MazareTheme.muted)
        }
        .padding(12)
        .background(MazareTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: MazareTheme.cornerRadius, style: .continuous))
    }

    @ViewBuilder
    private var shopThumb: some View {
        if let url = shop.photoURL {
            RemoteFillImage(url: url)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(MazareTheme.background)
                .frame(width: 56, height: 56)
                .overlay {
                    Image(systemName: "building.2.fill")
                        .foregroundStyle(MazareTheme.accent.opacity(0.7))
                }
        }
    }
}

extension Shop {
    var genreDisplay: String {
        genre?.display ?? ""
    }
}