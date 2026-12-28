import SwiftUI
import UIKit

/// 通知ベルと投稿者行で共有するトップ余白（`HomeReelsView` overlay と `HomeReelPage` で同値）。
private enum HomeReelTopChrome {
    static let safeTopPadding: CGFloat = 6
    static let rowHeight: CGFloat = 32
    static let horizontalPadding: CGFloat = 14
    /// タブバー直上のすき間（pt）。デバイス共通の見た目用。
    static let bottomMetaGap: CGFloat = 12
}

/// 画面下端からタブバー上端までの距離 + ギャップ（オーバーレイをタブに隠さない）。
private func homeReelBottomOverlayInset(measuredClearance: CGFloat) -> CGFloat {
    max(measuredClearance, HomeReelChromeMetrics.fallbackTabBarClearance)
}

/// 投稿者行・通知ベル共通（`ignoresSafeArea` 下で Geometry の top が 0 になりがち）。
private func homeReelTopOverlayInset(geometrySafeTop: CGFloat) -> CGFloat {
    let statusBar = max(geometrySafeTop, HomeReelChromeMetrics.keyWindowSafeTop)
    return statusBar + HomeReelTopChrome.safeTopPadding
}

/// 1 投稿 = 物理画面の高さ（セーフエリア内の Geometry 高さは使わない）。
private func homeReelPageHeight() -> CGFloat {
    let windowHeight = HomeReelChromeMetrics.keyWindowBoundsHeight
    return windowHeight > 1 ? windowHeight : 800
}

private enum HomeReelChromeMetrics {
    static var keyWindow: UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.flatMap(\.windows).first { $0.isKeyWindow }
    }

    static var keyWindowSafeTop: CGFloat {
        keyWindow?.safeAreaInsets.top ?? 0
    }

    static var keyWindowSafeBottom: CGFloat {
        keyWindow?.safeAreaInsets.bottom ?? 0
    }

    /// `TabView` + `ignoresSafeArea` 時に Geometry の height が 0 になる実機向けフォールバック。
    static var keyWindowBoundsHeight: CGFloat {
        let height = keyWindow?.bounds.height ?? 0
        return height > 1 ? height : 0
    }

    static var fallbackTabBarClearance: CGFloat {
        49 + keyWindowSafeBottom + HomeReelTopChrome.bottomMetaGap
    }

    static var standaloneBottomOverlayInset: CGFloat {
        keyWindowSafeBottom + HomeReelTopChrome.bottomMetaGap + 8
    }

    /// ウィンドウ下端からタブバー上端まで + メタ用ギャップ（実測優先）。
    static func measureTabBarClearanceFromBottom() -> CGFloat {
        guard let window = keyWindow,
              let tabBar = findTabBar(in: window)
        else { return fallbackTabBarClearance }

        let tabTop = tabBar.convert(tabBar.bounds, to: window).minY
        let windowBottom = window.bounds.maxY
        guard tabTop > 1, windowBottom > tabTop else { return fallbackTabBarClearance }
        return (windowBottom - tabTop) + HomeReelTopChrome.bottomMetaGap
    }

    static func findTabBar(in view: UIView) -> UITabBar? {
        if let tabBar = view as? UITabBar { return tabBar }
        for sub in view.subviews {
            if let tabBar = findTabBar(in: sub) { return tabBar }
        }
        return nil
    }
}

/// レイアウト後に実際の `UITabBar` 高さを拾い、機種差に追従する。
private struct HomeReelTabBarHeightReader: UIViewRepresentable {
    @Binding var height: CGFloat

    func makeCoordinator() -> Coordinator {
        Coordinator(height: $height)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        DispatchQueue.main.async {
            context.coordinator.publish(from: uiView)
        }
    }

    final class Coordinator {
        let height: Binding<CGFloat>

        init(height: Binding<CGFloat>) {
            self.height = height
        }

        func publish(from anchor: UIView) {
            let measured = HomeReelChromeMetrics.measureTabBarClearanceFromBottom()
            if abs(height.wrappedValue - measured) > 0.5 {
                height.wrappedValue = measured
            }
        }
    }
}

private struct HomeReelsEmptyState: View {
    var onPost: () -> Void
    var onReload: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 0)
            Text("まだ投稿がありません")
                .font(.title3.weight(.bold))
                .foregroundStyle(MazareTheme.foreground)
            Text("今夜の様子を、一番に投稿しよう。\n「探す」タブにも投稿が出るか確認できます。")
                .font(.subheadline)
                .foregroundStyle(MazareTheme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button("投稿する", action: onPost)
                .buttonStyle(MazarePrimaryButtonStyle())
                .padding(.horizontal, 48)
            Button("再読み込み", action: onReload)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(MazareTheme.accent)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

@MainActor
final class HomeReelsViewModel: ObservableObject {
    @Published var posts: [VibePost] = []
    @Published var loading = false
    @Published var error: String?

    func load(social: HomeFeedSocialState, userId: String?) async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            posts = try await HomeFeedRepository.shared.fetchFeed(viewerUserId: userId)
            await social.refresh(posts: posts, userId: userId)
        } catch {
            self.error = UserFacingError.message(for: error, context: .load)
        }
    }
}

struct HomeReelsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var appNavigation: AppNavigation
    @StateObject private var model = HomeReelsViewModel()
    @StateObject private var social = HomeFeedSocialState()

    var body: some View {
        homeContent
            .overlay(alignment: .topTrailing) {
                if appState.isRegisteredUser {
                    NotificationInboxToolbarButton()
                        .padding(.trailing, HomeReelTopChrome.horizontalPadding)
                        .padding(.top, homeReelTopOverlayInset(geometrySafeTop: 0))
                }
            }
    }

    @ViewBuilder
    private var homeContent: some View {
        ZStack {
            MazareTheme.background.ignoresSafeArea()
            if model.loading && model.posts.isEmpty {
                ProgressView().tint(MazareTheme.accent)
            } else if let error = model.error, model.posts.isEmpty {
                VStack(spacing: 12) {
                    Text("読み込みに失敗しました")
                        .font(.headline)
                        .foregroundStyle(MazareTheme.foreground)
                    Text(error).font(.footnote).foregroundStyle(MazareTheme.muted)
                    Button("再試行") {
                        Task { await model.load(social: social, userId: appState.userId) }
                    }
                        .buttonStyle(MazarePrimaryButtonStyle())
                        .padding(.horizontal, 48)
                }
            } else if model.posts.isEmpty {
                HomeReelsEmptyState {
                    appNavigation.selectedTab = .post
                } onReload: {
                    Task { await model.load(social: social, userId: appState.userId) }
                }
            } else {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0) {
                        ForEach(model.posts) { post in
                            HomeReelPage(post: post)
                                .environmentObject(social)
                                .frame(height: homeReelPageHeight())
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollIndicators(.hidden)
                .ignoresSafeArea(.container, edges: .vertical)
            }
        }
        .ignoresSafeArea(.container, edges: .vertical)
        .task(id: appState.userId) {
            LocationService.shared.requestWhenInUse()
            LocationService.shared.refresh()
            await model.load(social: social, userId: appState.userId)
        }
        .refreshable {
            await model.load(social: social, userId: appState.userId)
        }
    }
}

struct HomeReelPage: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var appNavigation: AppNavigation
    @EnvironmentObject private var social: HomeFeedSocialState
    @ObservedObject private var location = LocationService.shared
    let post: VibePost
    /// メインタブ上ではタブバー分を空ける。モーダルリールでは `false`。
    var reservesTabBarClearance: Bool = true

    @State private var postLiked = false
    @State private var likeCount = 0
    @State private var likeBusy = false
    @State private var commentCount = 0
    @State private var commentsOpen = false
    @State private var contactOpen = false
    @State private var contactBusy = false
    @State private var contactError: String?
    @State private var likeError: String?
    @State private var shopSheet = false
    @State private var authorProfileOpen = false
    /// 画面下端からタブバー上端まで（レイアウト後に実測更新）
    @State private var tabBarClearance: CGFloat = HomeReelChromeMetrics.fallbackTabBarClearance

    private var shareURL: URL {
        MazareAPIConfig.webBaseURL.appending(path: "shop/\(post.shopId)")
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                reelBackground
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    LinearGradient(
                        colors: [.black.opacity(0.55), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 110)
                    Spacer()
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)

                VStack(spacing: 0) {
                    Spacer()
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .black.opacity(0.12), location: 0.2),
                            .init(color: .black.opacity(0.82), location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: min(360, geo.size.height * 0.46))
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)

                VStack {
                    topOverlay
                        .padding(.horizontal, HomeReelTopChrome.horizontalPadding)
                        .padding(.top, homeReelTopOverlayInset(geometrySafeTop: geo.safeAreaInsets.top))
                    Spacer(minLength: 0)
                    HStack(alignment: .bottom, spacing: 8) {
                        bottomMeta
                            .frame(maxWidth: .infinity, alignment: .leading)
                        actionRail
                    }
                    .padding(.horizontal, HomeReelTopChrome.horizontalPadding)
                    .padding(
                        .bottom,
                        reservesTabBarClearance
                            ? homeReelBottomOverlayInset(measuredClearance: tabBarClearance)
                            : HomeReelChromeMetrics.standaloneBottomOverlayInset
                    )
                    .background {
                        if reservesTabBarClearance {
                            HomeReelTabBarHeightReader(height: $tabBarClearance)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .task { await refreshPostMeta() }
        .sheet(isPresented: $shopSheet) {
            NavigationStack {
                ShopDetailView(shopId: post.shopId, sourceVibePostId: post.id)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("閉じる") { shopSheet = false }
                        }
                    }
            }
        }
        .sheet(isPresented: $commentsOpen) {
            VibePostCommentSheetView(vibePostId: post.id) { count in
                commentCount = count
            }
            .environmentObject(appState)
        }
        .sheet(isPresented: $authorProfileOpen) {
            if let authorId = post.authorId {
                NavigationStack {
                    UserPublicProfileView(userId: authorId)
                }
            }
        }
    }

    private var topOverlay: some View {
        let when = PostFormatters.relativePostedAt(post.postedAt)
        let avatarSize = HomeReelTopChrome.rowHeight

        return VStack(alignment: .leading, spacing: 2) {
            Button {
                guard post.authorId != nil else { return }
                authorProfileOpen = true
            } label: {
                HStack(alignment: .center, spacing: 10) {
                    authorAvatar(size: avatarSize)
                    Text(post.authorDisplayName ?? "ゲスト")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .shadow(color: .black.opacity(0.45), radius: 3, x: 0, y: 1)
                    Spacer(minLength: 0)
                }
                .frame(height: HomeReelTopChrome.rowHeight, alignment: .center)
            }
            .buttonStyle(.plain)
            .disabled(post.authorId == nil)

            if let when {
                Text(when)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.78))
                    .padding(.leading, avatarSize + 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(
            .trailing,
            appState.isRegisteredUser
                ? HomeReelTopChrome.horizontalPadding + HomeReelTopChrome.rowHeight
                : 0
        )
    }

    @ViewBuilder
    private func authorAvatar(size: CGFloat) -> some View {
        let initial = (post.authorDisplayName ?? "ゲ").prefix(1).uppercased()
        if let raw = post.authorProfileImage, let url = URL(string: raw) {
            RemoteFillImage(url: url)
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1.5))
        } else {
            Circle()
                .fill(MazareTheme.accent)
                .frame(width: size, height: size)
                .overlay {
                    Text(initial)
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(.white)
                }
                .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1.5))
        }
    }

    private var bottomMeta: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let shop = post.shops {
                Button {
                    shopSheet = true
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(shop.name)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.leading)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
                .buttonStyle(.plain)

                if let label = PostLocationFormatting.locationLabel(user: location.coordinate, shop: shop) {
                    Label(label, systemImage: "mappin")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.82))
                }
            }

            PostMergeContextChip(
                post: post,
                contactAllowed: contactAllowed,
                contacted: contacted,
                contactBusy: contactBusy,
                onContact: presentContactSheet
            )

            if let party = post.partySize, party >= 1 {
                Text("\(party)人で飲み中")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.88))
            }

            FeedCaptionAndHashtagsBlock(
                comment: post.comment,
                hashtags: post.hashtags
            ) { tag in
                appNavigation.openSearch(forHashtag: tag)
            }

            if let likeError {
                Text(likeError).font(.caption2).foregroundStyle(.orange)
            }
            if let contactError {
                Text(contactError).font(.caption2).foregroundStyle(.orange)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var contactAllowed: Bool {
        PostContactLogic.isOpenForContact(post: post)
    }

    private var contacted: Bool {
        guard let authorId = post.authorId else { return false }
        return social.contactedAuthorIds.contains(authorId)
    }

    private var contactCount: Int {
        social.contactCounts[post.id, default: 0]
    }

    private var actionRail: some View {
        VStack(spacing: 20) {
            likeButton
            commentButton
            if contactAllowed {
                contactButton
            }
            shareButton
        }
    }

    private var likeButton: some View {
        Button {
            Task { await toggleLike() }
        } label: {
            ReelsSideActionLabel(
                systemImage: postLiked ? "heart.fill" : "heart",
                title: likeCount > 0 ? nil : "いいね",
                count: likeCount > 0 ? likeCount : nil,
                accent: postLiked ? MazareTheme.accent : .white
            )
        }
        .disabled(likeBusy)
        .opacity(appState.userId == nil ? 0.45 : 1)
    }

    private var commentButton: some View {
        Button {
            commentsOpen = true
        } label: {
            ReelsSideActionLabel(
                systemImage: "bubble.right",
                title: commentCount > 0 ? nil : "コメント",
                count: commentCount > 0 ? commentCount : nil,
                accent: .white
            )
        }
    }

    private var shareButton: some View {
        ShareLink(item: shareURL, subject: Text(post.shops?.name ?? "mazare")) {
            ReelsSideActionLabel(
                systemImage: "square.and.arrow.up",
                title: "シェア",
                count: nil,
                accent: .white
            )
        }
    }

    private func presentContactSheet() {
        if !appState.isRegisteredUser {
            contactError = UserFacingError.message(for: ContactError.requiresRegistration, context: .send)
            return
        }
        if contacted {
            contactError = UserFacingError.message(for: ContactError.alreadyContacted, context: .send)
            return
        }
        if post.authorId == appState.userId {
            contactError = UserFacingError.message(for: ContactError.cannotContactSelf, context: .send)
            return
        }
        contactOpen = true
    }

    private var contactButton: some View {
        Button {
            presentContactSheet()
        } label: {
            ReelsSideActionLabel(
                systemImage: contacted ? "paperplane.fill" : "paperplane",
                title: contacted ? "連絡済" : "連絡",
                count: contactCount > 0 ? contactCount : nil,
                accent: contacted ? Color(hex: 0x00E87A) : .white
            )
        }
        .disabled(contactBusy || contacted)
        .opacity(appState.userId == nil ? 0.45 : 1)
        .sheet(isPresented: $contactOpen) {
            ContactPostSheetView(
                shopName: post.shops?.name ?? "お店",
                authorName: post.authorDisplayName ?? "ゲスト",
                submitting: contactBusy
            ) { message in
                Task { await submitContact(message: message) }
            }
        }
    }

    private func refreshPostMeta() async {
        likeCount = await InterestRepository.shared.fetchInterestCount(vibePostId: post.id)
        commentCount = await CommentRepository.shared.fetchCommentCount(vibePostId: post.id)
        if let userId = appState.userId {
            postLiked = await InterestRepository.shared.hasInterest(userId: userId, vibePostId: post.id)
        }
    }

    private func toggleLike() async {
        guard let userId = appState.userId else { return }
        likeBusy = true
        likeError = nil
        defer { likeBusy = false }
        do {
            let next = !postLiked
            try await InterestRepository.shared.setInterest(
                userId: userId,
                shopId: post.shopId,
                vibePostId: post.id,
                active: next
            )
            postLiked = next
            likeCount = max(0, likeCount + (next ? 1 : -1))
        } catch {
            likeError = UserFacingError.message(for: error, context: .save)
        }
    }

    private func submitContact(message: String) async {
        guard let fromId = appState.userId,
              let toId = post.authorId,
              let shopId = post.shops?.id else { return }
        contactBusy = true
        contactError = nil
        defer { contactBusy = false }
        do {
            try await ContactRepository.shared.createContactRequest(
                fromUserId: fromId,
                toUserId: toId,
                vibePostId: post.id,
                shopId: shopId,
                message: message
            )
            social.markContacted(authorId: toId, postId: post.id)
            contactOpen = false
        } catch {
            contactError = UserFacingError.message(for: error, context: .send)
        }
    }

    @ViewBuilder
    private var reelBackground: some View {
        PostMediaCarouselView(post: post, isActive: true)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
    }
}

private struct ReelsSideActionLabel: View {
    let systemImage: String
    var title: String?
    var count: Int?
    var accent: Color = .white

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.system(size: 26, weight: .regular))
                .shadow(color: .black.opacity(0.55), radius: 5, x: 0, y: 2)
            if let count {
                Text("\(count)")
                    .font(.caption.weight(.bold))
                    .shadow(color: .black.opacity(0.5), radius: 3, x: 0, y: 1)
            } else if let title {
                Text(title)
                    .font(.system(size: 9, weight: .bold))
                    .multilineTextAlignment(.center)
                    .frame(width: 48)
                    .shadow(color: .black.opacity(0.5), radius: 3, x: 0, y: 1)
            }
        }
        .foregroundStyle(accent)
        .frame(width: 48)
    }
}

private extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}