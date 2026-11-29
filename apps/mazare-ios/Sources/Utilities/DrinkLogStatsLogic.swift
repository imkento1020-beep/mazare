import Foundation

struct DrinkLogMonthStats {
    let postCount: Int
    let uniqueShopCount: Int
    let topArea: String?
    let activeDays: Int
}

struct DrinkLogLifetimeStats {
    let totalPosts: Int
    let uniqueShopCount: Int
    let activeDays: Int
    let topArea: String?
}

struct VisitedShopSummary: Identifiable, Hashable {
    var id: String { shopId }
    let shopId: String
    let name: String
    let visitCount: Int
    let lastVisitedAt: String?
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

    private static func aggregate(posts: [VibePost]) -> (shops: Set<String>, days: Set<String>, areas: [String: Int]) {
        var shopIds = Set<String>()
        var dayKeys = Set<String>()
        var areaCounts: [String: Int] = [:]

        for post in posts {
            shopIds.insert(post.shopId)
            if let iso = post.postedAt, let date = MazareDates.parseISO(iso) {
                dayKeys.insert(MazareDates.dayKeyJST(from: date))
            }
            if let area = extractArea(from: post.shops?.address) {
                areaCounts[area, default: 0] += 1
            }
        }
        return (shopIds, dayKeys, areaCounts)
    }

    private static func topArea(_ counts: [String: Int]) -> String? {
        counts.max(by: { $0.value < $1.value })?.key
    }

    static func computeLifetimeStats(posts: [VibePost]) -> DrinkLogLifetimeStats {
        let agg = aggregate(posts: posts)
        return DrinkLogLifetimeStats(
            totalPosts: posts.count,
            uniqueShopCount: agg.shops.count,
            activeDays: agg.days.count,
            topArea: topArea(agg.areas)
        )
    }

    static func computeMonthStats(posts: [VibePost], year: Int, month: Int) -> DrinkLogMonthStats {
        let monthPosts = posts.filter { isInMonth(iso: $0.postedAt, year: year, month: month) }
        let agg = aggregate(posts: monthPosts)
        return DrinkLogMonthStats(
            postCount: monthPosts.count,
            uniqueShopCount: agg.shops.count,
            topArea: topArea(agg.areas),
            activeDays: agg.days.count
        )
    }

    static func listVisitedShops(posts: [VibePost]) -> [VisitedShopSummary] {
        var map: [String: VisitedShopSummary] = [:]
        for post in posts {
            let name = post.shops?.name ?? "お店"
            if let existing = map[post.shopId] {
                map[post.shopId] = VisitedShopSummary(
                    shopId: post.shopId,
                    name: name,
                    visitCount: existing.visitCount + 1,
                    lastVisitedAt: maxOptionalISO(existing.lastVisitedAt, post.postedAt)
                )
            } else {
                map[post.shopId] = VisitedShopSummary(
                    shopId: post.shopId,
                    name: name,
                    visitCount: 1,
                    lastVisitedAt: post.postedAt
                )
            }
        }
        return map.values.sorted {
            if $0.visitCount != $1.visitCount { return $0.visitCount > $1.visitCount }
            return ($0.lastVisitedAt ?? "") > ($1.lastVisitedAt ?? "")
        }
    }

    private static func maxOptionalISO(_ a: String?, _ b: String?) -> String? {
        switch (a, b) {
        case let (x?, y?):
            return x > y ? x : y
        case (nil, let y?):
            return y
        case (let x?, nil):
            return x
        default:
            return nil
        }
    }

    private static func isInMonth(iso: String?, year: Int, month: Int) -> Bool {
        guard let iso, let date = MazareDates.parseISO(iso) else { return false }
        let p = MazareDates.jstDayComponents(from: date)
        return p.year == year && p.month == month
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

    static func calendarMonthMeta(year: Int, month: Int) -> (year: Int, month: Int, startWeekday: Int, daysInMonth: Int) {
        var jst = Calendar(identifier: .gregorian)
        jst.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        guard let first = jst.date(from: DateComponents(year: year, month: month, day: 1)),
              let range = jst.range(of: .day, in: .month, for: first) else {
            return (year, month, 0, 30)
        }
        let weekday = jst.component(.weekday, from: first)
        return (year, month, weekday - 1, range.count)
    }
}