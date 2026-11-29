import SwiftUI

enum SearchMode: String, CaseIterable, Identifiable {
    case shops = "お店"
    case posts = "投稿"
    case tonight = "今夜"
    case trending = "トレンド"

    var id: String { rawValue }
}

@MainActor
final class SearchExploreViewModel: ObservableObject {
    @Published var mode: SearchMode = .shops
    @Published var query = ""
    @Published var shops: [Shop] = []
    @Published var posts: [VibePost] = []
    @Published var tonight: [TonightInterest] = []
    @Published var tonightShops: [String: Shop] = [:]
    @Published var tags: [TrendingTag] = []
    @Published var tagPosts: [VibePost] = []
    @Published var selectedTag: String?
    @Published var loading = false
    @Published var error: String?

    func load(userId: String?) async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            async let shopsTask = ShopRepository.shared.fetchAll()
            async let postsTask = HomeFeedRepository.shared.fetchFeed(limit: 60)
            shops = try await shopsTask
            posts = try await postsTask
            if let userId {
                let interests = try await InterestRepository.shared.fetchTonightInterests(userId: userId)
                tonight = interests
                let shopMap = Dictionary(uniqueKeysWithValues: shops.map { ($0.id, $0) })
                tonightShops = Dictionary(
                    uniqueKeysWithValues: interests.compactMap { item in
                        guard let shop = shopMap[item.shopId] else { return nil }
                        return (item.id, shop)
                    }
                )
            }
            tags = try await TrendingRepository.shared.fetchTonightTags()
        } catch {
            self.error = error.localizedDescription
        }
    }

    var filteredShops: [Shop] {
        ShopRepository.shared.searchShops(query: query, in: shops).prefix(40).map { $0 }
    }

    var filteredPosts: [VibePost] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return Array(posts.prefix(30)) }
        return posts.filter {
            $0.comment.lowercased().contains(q)
                || ($0.hashtags ?? []).joined(separator: " ").lowercased().contains(q)
                || ($0.shops?.name.lowercased().contains(q) ?? false)
        }
    }

    func selectTag(_ tag: String) async {
        selectedTag = tag
        do {
            tagPosts = try await TrendingRepository.shared.fetchPosts(forTag: tag)
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct SearchExploreView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var appNavigation: AppNavigation
    @StateObject private var model = SearchExploreViewModel()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("モード", selection: $model.mode) {
                    ForEach(SearchMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                if model.mode != .tonight && model.mode != .trending {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(MazareTheme.muted)
                        TextField("キーワード", text: $model.query)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .foregroundStyle(MazareTheme.foreground)
                    }
                    .padding(12)
                    .background(MazareTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal)
                }

                content
            }
            .background(MazareTheme.background)
            .navigationTitle("探す")
            .task { await model.load(userId: appState.userId) }
            .refreshable { await model.load(userId: appState.userId) }
            .onAppear { applyNavigationSearch() }
            .onDisappear { appNavigation.clearSearchQuery(); model.query = "" }
            .onChange(of: appNavigation.searchFocusRevision) { _, _ in
                applyNavigationSearch()
            }
        }
    }

    private func applyNavigationSearch() {
        let q = appNavigation.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty {
            model.query = ""
            model.selectedTag = nil
            model.tagPosts = []
            return
        }
        model.mode = appNavigation.searchMode
        model.query = q
    }

    @ViewBuilder
    private var content: some View {
        if model.loading && model.shops.isEmpty {
            Spacer()
            ProgressView().tint(MazareTheme.accent)
            Spacer()
        } else {
            ScrollView {
                LazyVStack(spacing: 10) {
                    switch model.mode {
                    case .shops:
                        ForEach(model.filteredShops) { shop in
                            NavigationLink(value: shop.id) {
                                ShopRowCard(shop: shop)
                            }
                            .buttonStyle(.plain)
                        }
                    case .posts:
                        ForEach(model.filteredPosts) { post in
                            PostListCard(post: post)
                        }
                    case .tonight:
                        tonightList
                    case .trending:
                        trendingList
                    }
                }
                .padding()
            }
            .navigationDestination(for: String.self) { shopId in
                ShopDetailView(shopId: shopId)
            }
        }
    }

    @ViewBuilder
    private var tonightList: some View {
        if appState.userId == nil {
            Text("ログインすると今夜の行くかもを表示できます")
                .font(.footnote)
                .foregroundStyle(MazareTheme.muted)
        } else if model.tonight.isEmpty {
            Text("今夜の行くかもはまだありません")
                .font(.footnote)
                .foregroundStyle(MazareTheme.muted)
        } else {
            ForEach(model.tonight) { item in
                if let shop = model.tonightShops[item.id] {
                    NavigationLink(value: shop.id) {
                        ShopRowCard(shop: shop)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var trendingList: some View {
        Text("今夜のトレンドタグ")
            .font(.headline)
            .foregroundStyle(MazareTheme.foreground)
            .frame(maxWidth: .infinity, alignment: .leading)

        ForEach(model.tags) { tag in
            Button {
                Task { await model.selectTag(tag.tag) }
            } label: {
                HStack {
                    Text(tag.tag)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(MazareTheme.foreground)
                    Spacer()
                    Text("\(tag.count)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(MazareTheme.accent)
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(model.selectedTag == tag.tag ? MazareTheme.accent.opacity(0.15) : MazareTheme.card)
                )
            }
            .buttonStyle(.plain)
        }

        if let selected = model.selectedTag {
            Text("\(selected) の投稿")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(MazareTheme.foreground)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
            ForEach(model.tagPosts) { post in
                PostListCard(post: post)
            }
        }
    }
}