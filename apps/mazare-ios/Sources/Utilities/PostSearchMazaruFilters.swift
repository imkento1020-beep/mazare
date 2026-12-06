import Foundation

enum MergeMaxHeadcountSearchFilter: String, CaseIterable, Identifiable {
    case any
    case upTo4 = "up_to_4"
    case fiveTo8 = "5_to_8"
    case ninePlus = "9_plus"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .any: return "指定なし"
        case .upTo4: return "〜4人まで"
        case .fiveTo8: return "5〜8人"
        case .ninePlus: return "9人以上"
        }
    }
}

struct PostMazaruSearchFilterState: Equatable {
    var mergeAttitudes: Set<String> = []
    var mergeMoods: Set<String> = []
    var mergeMeetups: Set<String> = []
    var mergeGenderMix: Set<String> = []
    var mergeMaxHeadcount: MergeMaxHeadcountSearchFilter = .any

    var hasMazaruDetailFilters: Bool {
        let gender = MazareFeatureFlags.mazaruGenderPreferenceEnabled && !mergeGenderMix.isEmpty
        return !mergeMoods.isEmpty
            || !mergeMeetups.isEmpty
            || gender
            || mergeMaxHeadcount != .any
    }
}

enum PostSearchMazaruFilters {
    static func mergeAttitude(for post: VibePost) -> String? {
        let mazaru = MergeContextLogic.effectiveMazaru(mode: post.mazaruMode, details: post.mazaruDetails)
        if mazaru.mode == "mazaru" { return "open" }
        if mazaru.mode == "mazaranai" { return "closed" }
        return MergeContextLogic.mergeAttitude(
            mode: post.mazaruMode,
            details: post.mazaruDetails,
            authorMergeAttitude: post.authorMergeAttitude
        )
    }

    static func effectiveMergeGenderMix(_ details: MazaruDetails) -> String? {
        if let legacy = details.mergeGenderMix, !legacy.isEmpty { return legacy }
        let men = details.mergeMenCount ?? 0
        let women = details.mergeWomenCount ?? 0
        if men <= 0, women <= 0 { return nil }
        if men > 0, women > 0, abs(men - women) <= 1 { return "balanced" }
        if men > women { return "mostly_men" }
        if women > men { return "mostly_women" }
        return "not_say"
    }

    static func matchesMaxHeadcount(_ value: Int?, filter: MergeMaxHeadcountSearchFilter) -> Bool {
        switch filter {
        case .any: return true
        case .upTo4:
            guard let value else { return false }
            return value <= 4
        case .fiveTo8:
            guard let value else { return false }
            return (5 ... 8).contains(value)
        case .ninePlus:
            guard let value else { return false }
            return value >= 9
        }
    }

    static func matchesMazaruDetails(post: VibePost, filters: PostMazaruSearchFilterState) -> Bool {
        guard filters.hasMazaruDetailFilters else { return true }
        let mazaru = MergeContextLogic.effectiveMazaru(mode: post.mazaruMode, details: post.mazaruDetails)
        let details = mazaru.details

        if !filters.mergeMoods.isEmpty {
            guard let mood = details.mergeMood, filters.mergeMoods.contains(mood) else { return false }
        }
        if !filters.mergeMeetups.isEmpty {
            guard let meet = details.mergeMeetup, filters.mergeMeetups.contains(meet) else { return false }
        }
        if MazareFeatureFlags.mazaruGenderPreferenceEnabled, !filters.mergeGenderMix.isEmpty {
            guard let mix = effectiveMergeGenderMix(details), filters.mergeGenderMix.contains(mix) else {
                return false
            }
        }
        if !matchesMaxHeadcount(details.mergeMaxHeadcount, filter: filters.mergeMaxHeadcount) {
            return false
        }
        return true
    }

    static func matches(post: VibePost, filters: PostMazaruSearchFilterState) -> Bool {
        if !filters.mergeAttitudes.isEmpty {
            guard let attitude = mergeAttitude(for: post),
                  filters.mergeAttitudes.contains(attitude) else { return false }
        }
        return matchesMazaruDetails(post: post, filters: filters)
    }
}