import SwiftUI

@MainActor
final class ShopDetailViewModel: ObservableObject {
    let shopId: String
    let sourceVibePostId: String?

    @Published var shop: Shop?
    @Published var posts: [VibePost] = []
    @Published var interestCount = 0
    @Published var userInterested = false
    @Published var loading = true
    @Published var error: String?
    @Published var interestBusy = false

    init(shopId: String, sourceVibePostId: String? = nil) {
        self.shopId = shopId
        self.sourceVibePostId = sourceVibePostId
    }

    var interestPostId: String? {
        sourceVibePostId ?? posts.first?.id
    }

    func load(userId: String?) async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            shop = try await ShopRepository.shared.fetchShop(id: shopId)
            posts = try await ShopRepository.shared.fetchShopPosts(shopId: shopId)
            if let postId = interestPostId {
                interestCount = await InterestRepository.shared.fetchInterestCount(vibePostId: postId)
                if let userId {
                    userInterested = await InterestRepository.shared.hasInterest(userId: userId, vibePostId: postId)
                }
            }
        } catch {
            self.error = error.localizedDescription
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
            self.error = error.localizedDescription
        }
    }
}

struct ShopDetailView: View {
    @EnvironmentObject private var appState: AppState
    @StateObject private var model: ShopDetailViewModel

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
        Text("今夜の投稿")
            .font(.headline)
            .foregroundStyle(MazareTheme.foreground)
        if model.posts.isEmpty {
            Text("まだ投稿がありません")
                .font(.footnote)
                .foregroundStyle(MazareTheme.muted)
        } else {
            ForEach(model.posts) { post in
                PostListCard(post: post)
            }
        }
        if let error = model.error {
            Text(error)
                .font(.footnote)
                .foregroundStyle(.red.opacity(0.9))
        }
    }
}