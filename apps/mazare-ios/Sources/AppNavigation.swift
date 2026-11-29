import Foundation

/// タブ切替と「探す」へのディープリンク（ホームのハッシュタグなど）
@MainActor
final class AppNavigation: ObservableObject {
    @Published var selectedTab: MainTab = .home
    @Published private(set) var searchQuery: String = ""
    @Published private(set) var searchMode: SearchMode = .posts
    /// 同じタブ上でも検索を更新するときのトリガー
    @Published private(set) var searchFocusRevision = 0

    func openSearch(forHashtag raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let withoutHash = trimmed.hasPrefix("#") ? String(trimmed.dropFirst()) : trimmed
        searchQuery = withoutHash
        searchMode = .posts
        searchFocusRevision += 1
        selectedTab = .search
    }

    func clearSearchQuery() {
        searchQuery = ""
        searchFocusRevision += 1
    }
}