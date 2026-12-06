import Foundation

enum MazareFeatureFlags {
    /// 未設定時は true。MazareSecrets の FEATURE_MAZARU_GENDER_PREFERENCE が "false" のときだけオフ。
    static var mazaruGenderPreferenceEnabled: Bool {
        let raw = MazareAPIConfig.featureFlag("FEATURE_MAZARU_GENDER_PREFERENCE")
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.isEmpty { return true }
        return trimmed != "false" && trimmed != "0"
    }
}