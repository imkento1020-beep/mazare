import Foundation

struct MazaruDetails: Codable, Hashable {
    var currentHeadcount: Int?
    var currentGenderMix: String?
    var currentMenCount: Int?
    var currentWomenCount: Int?
    var mergeMaxHeadcount: Int?
    var mergeGenderMix: String?
    var mergeMenCount: Int?
    var mergeWomenCount: Int?
    var mergeMood: String?
    var mergeMeetup: String?
}

enum MergeContextLogic {
    static func effectiveMazaru(mode: String?, details: MazaruDetails?) -> (mode: String?, details: MazaruDetails) {
        let parsedDetails = details ?? MazaruDetails()
        let parsedMode = mode
        if parsedMode == "mazaru" || parsedMode == "mazaranai" {
            return (parsedMode, parsedDetails)
        }
        if !detailRows(details: parsedDetails).isEmpty {
            return ("mazaru", parsedDetails)
        }
        return (parsedMode, parsedDetails)
    }

    static func mergeAttitude(
        mode: String?,
        details: MazaruDetails?,
        authorMergeAttitude: String?
    ) -> String? {
        let mazaru = effectiveMazaru(mode: mode, details: details)
        if mazaru.mode == "mazaru" { return "open" }
        if mazaru.mode == "mazaranai" { return nil }
        if authorMergeAttitude == "open" || authorMergeAttitude == "closed" {
            return authorMergeAttitude
        }
        return nil
    }

    static func feedIntentLabel(mode: String?, mergeAttitude: String?) -> String? {
        let mazaru = effectiveMazaru(mode: mode, details: nil)
        if mazaru.mode == "mazaru" { return "合流OK" }
        if mazaru.mode == "mazaranai" { return nil }
        switch mergeAttitude {
        case "open": return "合流OK"
        case "closed": return "今夜は自分のペース"
        default: return nil
        }
    }

    static func feedIntentIsOpen(mode: String?, mergeAttitude: String?) -> Bool {
        if mode == "mazaru" || mergeAttitude == "open" { return true }
        return false
    }

    static func shouldShowMergeChip(post: VibePost) -> Bool {
        if post.mazaruMode == "mazaranai" { return false }
        if post.mazaruMode == "mazaru" { return true }
        if post.authorMergeAttitude != nil { return true }
        return !detailRows(details: post.mazaruDetails).isEmpty
    }

    static func detailRows(details: MazaruDetails?) -> [(String, String)] {
        guard let details else { return [] }
        var rows: [(String, String)] = []
        if let n = details.currentHeadcount { rows.append(("いまの人数", "\(n)人")) }
        if let label = genderCountsDisplay(
            men: details.currentMenCount,
            women: details.currentWomenCount,
            legacy: details.currentGenderMix
        ) {
            rows.append(("いまの人数（男女）", label))
        }
        if let n = details.mergeMaxHeadcount { rows.append(("合流後の最大人数", "\(n)人まで")) }
        if MazareFeatureFlags.mazaruGenderPreferenceEnabled,
           let label = genderCountsDisplay(
            men: details.mergeMenCount,
            women: details.mergeWomenCount,
            legacy: details.mergeGenderMix
        ) {
            rows.append(("求める人数（男女）", label))
        }
        if let m = details.mergeMood { rows.append(("今夜の飲みの気分", mergeMoodLabel(m))) }
        if let m = details.mergeMeetup { rows.append(("どこで合流する？", mergeMeetupLabel(m))) }
        return rows.filter { !$0.1.isEmpty }
    }

    static func genderCountsLabel(men: Int?, women: Int?) -> String? {
        let m = men ?? 0
        let w = women ?? 0
        guard m > 0 || w > 0 else { return nil }
        var parts: [String] = []
        if m > 0 { parts.append("男性\(m)") }
        if w > 0 { parts.append("女性\(w)") }
        return parts.joined(separator: "・")
    }

    static func genderCountsDisplay(men: Int?, women: Int?, legacy: String?) -> String? {
        if let counts = genderCountsLabel(men: men, women: women) { return counts }
        guard let legacy else { return nil }
        return genderMixLabel(legacy)
    }

    static func genderMixLabel(_ id: String) -> String {
        switch id {
        case "balanced": return "半々くらい"
        case "mostly_men": return "男性多め"
        case "mostly_women": return "女性多め"
        case "not_say": return "指定しない"
        default: return id
        }
    }

    static func mergeMoodLabel(_ id: String) -> String {
        id == "conversation" ? "会話重視" : "わいわい系"
    }

    static func mergeMeetupLabel(_ id: String) -> String {
        switch id {
        case "here": return "この店で合流"
        case "can_move": return "移動できる"
        case "either": return "どちらでも"
        default: return id
        }
    }
}