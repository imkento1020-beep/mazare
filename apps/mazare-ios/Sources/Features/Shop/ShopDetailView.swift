import SwiftUI

enum ShopPostScope: String, CaseIterable, Identifiable {
    case tonight = "今夜"
    case all = "これまで"
    var id: String { rawValue }
}

@MainActor
final class ShopDetailViewModel: ObservableObject {
    let shopId: String
    let sourceVibePostId: String?

    @Published var shop: Shop?
    @Published var tonightPosts: [VibePost] = []
    @Published var allPosts: [VibePost] = []
    @Published var postScope: ShopPostScope = .tonight
    @Published var interestCount = 0
    @Published var userInterested = false
    @Published var loading = true
    @Published var error: String?
    @Published var interestBusy = false

    init(shopId: String, sourceVibePostId: String? = nil) {
        self.shopId = shopId
        self.sourceVibePostId = sourceVibePostId
    }

    var displayedPosts: [VibePost] {
        postScope == .tonight ? tonightPosts : allPosts
    }

    var interestPostId: String? {
        sourceVibePostId ?? tonightPosts.first?.id ?? allPosts.first?.id
    }

    func load(userId: String?) async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            shop = try await ShopRepository.shared.fetchShop(id: shopId)
            async let tonightTask = ShopRepository.shared.fetchShopPostsTonight(shopId: shopId)
            async let allTask = ShopRepository.shared.fetchShopPostsAll(shopId: shopId)
            tonightPosts = try await tonightTask
            allPosts = try await allTask
            if let postId = interestPostId {
                interestCount = await InterestRepository.shared.fetchInterestCount(vibePostId: postId)
                if let userId {
                    userInterested = await InterestRepository.shared.hasInterest(userId: userId, vibePostId: postId)
                }
            }
        } catch {
            self.error = UserFacingError.message(for: error, context: .load)
        }
    }

    func toggleInterest(userId: String?) async {
        guard let userId, let postId = interestPostId else {
            error = "「行くかも」にはログインが必要です"
            return
        }
        interestBusy = true
        defer { interestBusy = false }
        do {
            let next = !userInterested
            try await InterestRepository.shared.setInterest(
                userId: userId,
                shopId: shopId,
                vibePostId: postId,
                active: next
            )
            userInterested = next
            interestCount = max(0, interestCount + (next ? 1 : -1))
        } catch {
            self.error = UserFacingError.message(for: error, context: .load)
        }
    }
}

struct ShopDetailView: View {
    @EnvironmentObject private var appState: AppState
    @StateObject private var model: ShopDetailViewModel
    @State private var reelPresentation: VibePostReelPresentation?

    init(shopId: String, sourceVibePostId: String? = nil) {
        _model = StateObject(wrappedValue: ShopDetailViewModel(shopId: shopId, sourceVibePostId: sourceVibePostId))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                interestBar
                postsSection
            }
            .padding()
        }
        .background(MazareTheme.background)
        .navigationTitle(model.shop?.name ?? "お店")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load(userId: appState.userId) }
        .refreshable { await model.load(userId: appState.userId) }
        .fullScreenCover(item: $reelPresentation) { presentation in
            VibePostReelViewer(posts: presentation.posts, startPostId: presentation.startPostId)
        }
    }

    @ViewBuilder
    private var header: some View {
        if let shop = model.shop {
            VStack(alignment: .leading, spacing: 8) {
                if let url = shop.photoURL {
                    RemoteFillImage(url: url)
                        .frame(height: 200)
                        .clipShape(RoundedRectangle(cornerRadius: MazareTheme.cornerRadius, style: .continuous))
                }
                if !shop.genreDisplay.isEmpty {
                    Text(shop.genreDisplay)
                        .font(.subheadline)
                        .foregroundStyle(MazareTheme.muted)
                }
                if let address = shop.address {
                    Label(address, systemImage: "mappin")
                        .font(.caption)
                        .foregroundStyle(MazareTheme.muted)
                }
                if let hours = shop.openHours {
                    Label(hours, systemImage: "clock")
                        .font(.caption)
                        .foregroundStyle(MazareTheme.muted)
                }
                if let description = shop.description, !description.isEmpty {
                    Text(description)
                        .font(.footnote)
                        .foregroundStyle(MazareTheme.foreground.opacity(0.9))
                }
            }
        } else if model.loading {
            ProgressView().tint(MazareTheme.accent)
        }
    }

    @ViewBuilder
    private var interestBar: some View {
        HStack {
            Text("\(model.interestCount)人が行くかも")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(MazareTheme.foreground)
            Spacer()
            Button {
                Task { await model.toggleInterest(userId: appState.userId) }
            } label: {
                Text(model.userInterested ? "行くかも済み" : "今夜行くかも")
                    .font(.subheadline.weight(.bold))
            }
            .buttonStyle(MazarePrimaryButtonStyle())
            .disabled(model.interestBusy || model.interestPostId == nil)
            .opacity(model.interestPostId == nil ? 0.45 : 1)
        }
    }

    @ViewBuilder
    private var postsSection: some View {
        Text("みんなの投稿")
            .font(.headline)
            .foregroundStyle(MazareTheme.foreground)

        Picker("期間", selection: $model.postScope) {
            ForEach(ShopPostScope.allCases) { scope in
                Text(scope.rawValue).tag(scope)
            }
        }
        .pickerStyle(.segmented)

        if model.displayedPosts.isEmpty {
            Text(model.postScope == .tonight ? "今夜の投稿はまだありません" : "投稿はまだありません")
                .font(.footnote)
                .foregroundStyle(MazareTheme.muted)
        } else {
            ForEach(model.displayedPosts) { post in
                PostListCard(post: post) {
                    reelPresentation = VibePostReelPresentation(
                        posts: model.displayedPosts,
                        startPostId: post.id
                    )
                }
            }
        }
        if let error = model.error {
            Text(error)
                .font(.footnote)
                .foregroundStyle(.red.opacity(0.9))
        }
    }
}