import SwiftUI

struct VisitedShopsSheetView: View {
    let shops: [VisitedShopSummary]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if shops.isEmpty {
                    Text("まだない → 投稿すると並ぶよ")
                        .foregroundStyle(MazareTheme.muted)
                } else {
                    ForEach(shops) { shop in
                        NavigationLink(value: shop.shopId) {
                            HStack {
                                Text(shop.name)
                                    .font(.subheadline.weight(.bold))
                                Spacer()
                                Text("\(shop.visitCount)回")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(MazareTheme.muted)
                            }
                        }
                    }
                }
            }
            .navigationTitle("行ったお店")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
            .navigationDestination(for: String.self) { shopId in
                ShopDetailView(shopId: shopId)
            }
        }
    }
}