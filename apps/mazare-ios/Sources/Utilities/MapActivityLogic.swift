import Foundation

enum MapActivityMetric: String, CaseIterable, Identifiable {
    case posts
    case checkins

    var id: String { rawValue }

    var label: String {
        switch self {
        case .posts: return "投稿数"
        case .checkins: return "チェックイン"
        }
    }
}

enum MapActivityWindow: String, CaseIterable, Identifiable {
    case h1
    case h3
    case h24

    var id: String { rawValue }

    var label: String {
        switch self {
        case .h1: return "1時間以内"
        case .h3: return "3時間以内"
        case .h24: return "24時間以内"
        }
    }

    var windowMs: TimeInterval {
        switch self {
        case .h1: return 60 * 60
        case .h3: return 3 * 60 * 60
        case .h24: return 24 * 60 * 60
        }
    }
}

struct MapShopActivity: Identifiable {
    let shopId: String
    let shop: Shop
    let postCount: Int
    let latestPostId: String?

    var id: String { shopId }
}

enum MapActivityLogic {
    static func buildFromPosts(_ posts: [VibePost], window: MapActivityWindow) -> [MapShopActivity] {
        let now = Date()
        let cutoff = now.addingTimeInterval(-window.windowMs)

        var byShop: [String: (shop: Shop, posts: [VibePost])] = [:]

        for post in posts {
            guard let shop = post.shops else { continue }
            guard let postedAt = post.postedAt, let date = parseISO8601(postedAt) else { continue }
            guard date >= cutoff, date <= now else { continue }
            var bucket = byShop[post.shopId] ?? (shop, [])
            bucket.posts.append(post)
            byShop[post.shopId] = bucket
        }

        return byShop.map { shopId, entry in
            let sorted = entry.posts.sorted {
                ($0.postedAt ?? "") > ($1.postedAt ?? "")
            }
            return MapShopActivity(
                shopId: shopId,
                shop: entry.shop,
                postCount: entry.posts.count,
                latestPostId: sorted.first?.id
            )
        }
        .filter { $0.postCount > 0 }
        .sorted { $0.postCount > $1.postCount }
    }

    private static func parseISO8601(_ raw: String) -> Date? {
        let formatters: [ISO8601DateFormatter] = {
            let withFraction = ISO8601DateFormatter()
            withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let plain = ISO8601DateFormatter()
            plain.formatOptions = [.withInternetDateTime]
            return [withFraction, plain]
        }()
        for f in formatters {
            if let d = f.date(from: raw) { return d }
        }
        return nil
    }

    static func buildFromCheckins(shops: [Shop], counts: [String: Int]) -> [MapShopActivity] {
        shops.compactMap { shop in
            let count = counts[shop.id] ?? 0
            guard count > 0, shop.coordinate != nil else { return nil }
            return MapShopActivity(shopId: shop.id, shop: shop, postCount: count, latestPostId: nil)
        }
        .sorted { $0.postCount > $1.postCount }
    }
}