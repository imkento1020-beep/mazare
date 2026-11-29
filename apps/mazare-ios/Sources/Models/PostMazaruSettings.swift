import Foundation

struct PostMazaruSettings: Hashable {
    var mode: String?
    var details: MazaruDetails

    static func initial() -> PostMazaruSettings {
        PostMazaruSettings(mode: nil, details: MazaruDetails())
    }

    var hasSelection: Bool {
        mode == "mazaru" || mode == "mazaranai"
    }

    func mergeAttitudeForSubmit() -> String? {
        switch mode {
        case "mazaru": return "open"
        case "mazaranai": return "closed"
        default: return nil
        }
    }
}

enum MazaruPicklists {
    static let genderMix: [(id: String, label: String)] = [
        ("balanced", "半々くらい"),
        ("mostly_men", "男性多め"),
        ("mostly_women", "女性多め"),
        ("not_say", "指定しない"),
    ]

    static let moods: [(id: String, label: String, hint: String)] = [
        ("lively", "わいわい系", "盛り上がり優先"),
        ("conversation", "会話重視", "落ち着いて話したい"),
    ]

    static let meetups: [(id: String, label: String)] = [
        ("here", "この店で合流"),
        ("can_move", "移動できる"),
        ("either", "どちらでも"),
    ]

    static let headcounts = [1, 2, 3, 4, 5, 6, 7, 8, 10]
}