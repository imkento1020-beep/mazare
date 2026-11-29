import Foundation

struct DrinkLogMonthStats {
    let postCount: Int
    let totalDrinks: Int
    let uniqueShopCount: Int
    let topArea: String?
    let activeDays: Int
}

enum DrinkLogStatsLogic {
    private static let areaKeywords = [
        "代官山", "自由が丘", "三軒茶屋", "下北沢", "表参道", "神楽坂", "新橋", "渋谷", "池袋", "上野",
        "浅草", "赤坂", "品川", "吉祥寺", "六本木", "恵比寿", "中目黒", "銀座", "秋葉原", "高円寺",
    ].sorted { $0.count > $1.count }

    static func extractArea(from address: String?) -> String? {
        guard let address, !address.isEmpty else { return nil }
        for keyword in areaKeywords where address.contains(keyword) {
            return keyword
        }
        return nil
    }

    private static func drinkUnits(post: VibePost) -> Int {
        if let cups = post.drinkCups, cups > 0 { return cups }
        if let name = post.drinkName, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return 1
        }
        return 0
    }

    static func computeMonthStats(posts: [VibePost], now: Date = .now) -> DrinkLogMonthStats {
        let monthPosts = posts.filter { MazareDates.isInCurrentMonthJST(iso: $0.postedAt, now: now) }
        var shopIds = Set<String>()
        var dayKeys = Set<String>()
        var areaCounts: [String: Int] = [:]
        var totalDrinks = 0

        for post in monthPosts {
            shopIds.insert(post.shopId)
            if let iso = post.postedAt, let date = MazareDates.parseISO(iso) {
                dayKeys.insert(MazareDates.dayKeyJST(from: date))
            }
            totalDrinks += drinkUnits(post: post)
            if let area = extractArea(from: post.shops?.address) {
                areaCounts[area, default: 0] += 1
            }
        }

        let topArea = areaCounts.max(by: { $0.value < $1.value })?.key

        return DrinkLogMonthStats(
            postCount: monthPosts.count,
            totalDrinks: totalDrinks,
            uniqueShopCount: shopIds.count,
            topArea: topArea,
            activeDays: dayKeys.count
        )
    }

    static func groupPostsByDayJST(posts: [VibePost]) -> [String: [VibePost]] {
        var map: [String: [VibePost]] = [:]
        for post in posts {
            guard let iso = post.postedAt, let date = MazareDates.parseISO(iso) else { continue }
            let key = MazareDates.dayKeyJST(from: date)
            map[key, default: []].append(post)
        }
        for key in map.keys {
            map[key]?.sort { ($0.postedAt ?? "") > ($1.postedAt ?? "") }
        }
        return map
    }
}