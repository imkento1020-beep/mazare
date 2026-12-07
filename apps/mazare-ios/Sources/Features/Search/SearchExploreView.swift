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
    @Published var postMazaruFilters = PostMazaruSearchFilterState()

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
            self.error = UserFacingError.message(for: error, context: .load)
        }
    }

    var filteredShops: [Shop] {
        ShopRepository.shared.searchShops(query: query, in: shops).prefix(40).map { $0 }
    }

    var filteredPosts: [VibePost] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var list = posts
        if !q.isEmpty {
            list = list.filter {
                $0.comment.lowercased().contains(q)
                    || ($0.hashtags ?? []).joined(separator: " ").lowercased().contains(q)
                    || ($0.shops?.name.lowercased().contains(q) ?? false)
            }
        }
        list = list.filter { PostSearchMazaruFilters.matches(post: $0, filters: postMazaruFilters) }
        return Array(list.prefix(60))
    }

    func toggleMergeAttitudeFilter(_ id: String) {
        if postMazaruFilters.mergeAttitudes.contains(id) {
            postMazaruFilters.mergeAttitudes.remove(id)
        } else {
            postMazaruFilters.mergeAttitudes.insert(id)
        }
    }

    func toggleMergeMoodFilter(_ id: String) {
        if postMazaruFilters.mergeMoods.contains(id) {
            postMazaruFilters.mergeMoods.remove(id)
        } else {
            postMazaruFilters.mergeMoods.insert(id)
        }
    }

    func toggleMergeMeetupFilter(_ id: String) {
        if postMazaruFilters.mergeMeetups.contains(id) {
            postMazaruFilters.mergeMeetups.remove(id)
        } else {
            postMazaruFilters.mergeMeetups.insert(id)
        }
    }

    func toggleMergeGenderMixFilter(_ id: String) {
        if postMazaruFilters.mergeGenderMix.contains(id) {
            postMazaruFilters.mergeGenderMix.remove(id)
        } else {
            postMazaruFilters.mergeGenderMix.insert(id)
        }
    }

    func selectTag(_ tag: String) async {
        selectedTag = tag
        do {
            tagPosts = try await TrendingRepository.shared.fetchPosts(forTag: tag)
        } catch {
            self.error = UserFacingError.message(for: error, context: .load)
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
                    if model.mode == .posts {
                        PostSearchFilterPanel(model: model)
                    }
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

private struct PostSearchFilterPanel: View {
    @ObservedObject var model: SearchExploreViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("今夜の気分で絞り込み")
                .font(.subheadline.weight(.black))
                .foregroundStyle(MazareTheme.foreground)

            filterRow(title: "合流ステータス") {
                chip("合流OK", active: model.postMazaruFilters.mergeAttitudes.contains("open")) {
                    model.toggleMergeAttitudeFilter("open")
                }
                chip("今夜は自分のペース", active: model.postMazaruFilters.mergeAttitudes.contains("closed")) {
                    model.toggleMergeAttitudeFilter("closed")
                }
            }

            filterRow(title: "今夜の飲みの気分") {
                chip("わいわい系", active: model.postMazaruFilters.mergeMoods.contains("lively")) {
                    model.toggleMergeMoodFilter("lively")
                }
                chip("会話重視", active: model.postMazaruFilters.mergeMoods.contains("conversation")) {
                    model.toggleMergeMoodFilter("conversation")
                }
            }

            filterRow(title: "どこで合流？") {
                chip("この店で合流", active: model.postMazaruFilters.mergeMeetups.contains("here")) {
                    model.toggleMergeMeetupFilter("here")
                }
                chip("移動できる", active: model.postMazaruFilters.mergeMeetups.contains("can_move")) {
                    model.toggleMergeMeetupFilter("can_move")
                }
                chip("どちらでも", active: model.postMazaruFilters.mergeMeetups.contains("either")) {
                    model.toggleMergeMeetupFilter("either")
                }
            }

            filterRow(title: "合流後の最大人数") {
                ForEach(MergeMaxHeadcountSearchFilter.allCases) { opt in
                    chip(opt.label, active: model.postMazaruFilters.mergeMaxHeadcount == opt) {
                        model.postMazaruFilters.mergeMaxHeadcount = opt
                    }
                }
            }

            if MazareFeatureFlags.mazaruGenderPreferenceEnabled {
                filterRow(title: "求める人数（男女）") {
                    chip("半々くらい", active: model.postMazaruFilters.mergeGenderMix.contains("balanced")) {
                        model.toggleMergeGenderMixFilter("balanced")
                    }
                    chip("男性多め", active: model.postMazaruFilters.mergeGenderMix.contains("mostly_men")) {
                        model.toggleMergeGenderMixFilter("mostly_men")
                    }
                    chip("女性多め", active: model.postMazaruFilters.mergeGenderMix.contains("mostly_women")) {
                        model.toggleMergeGenderMixFilter("mostly_women")
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(MazareTheme.card)
        )
        .padding(.horizontal)
        .padding(.bottom, 4)
    }

    private func filterRow(title: String, @ViewBuilder chips: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(MazareTheme.muted)
            FlowLayout(spacing: 8) {
                chips()
            }
        }
    }

    private func chip(_ label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.caption.weight(.bold))
                .foregroundStyle(active ? Color(red: 0, green: 232 / 255, blue: 122 / 255) : MazareTheme.muted)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(active ? Color.green.opacity(0.12) : Color.white.opacity(0.06))
                        .overlay(
                            Capsule().stroke(
                                active ? Color.green.opacity(0.45) : Color.white.opacity(0.12),
                                lineWidth: 1
                            )
                        )
                )
        }
        .buttonStyle(.plain)
    }
}