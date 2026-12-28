import SwiftUI

struct VibePostReelPresentation: Identifiable {
    let id: String
    let posts: [VibePost]
    let startPostId: String

    init(posts: [VibePost], startPostId: String) {
        self.posts = posts
        self.startPostId = startPostId
        self.id = startPostId
    }
}

/// ホームと同じ `HomeReelPage` で投稿を縦スワイプ表示
struct VibePostReelViewer: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState
    let posts: [VibePost]
    let startPostId: String

    @StateObject private var social = HomeFeedSocialState()
    @State private var selection: String

    init(posts: [VibePost], startPostId: String) {
        self.posts = posts
        self.startPostId = startPostId
        _selection = State(initialValue: startPostId)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            TabView(selection: $selection) {
                ForEach(posts) { post in
                    HomeReelPage(post: post, reservesTabBarClearance: false)
                        .environmentObject(social)
                        .tag(post.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(10)
                    .background(.black.opacity(0.45))
                    .clipShape(Circle())
            }
            .padding(.leading, 16)
            .safeAreaPadding(.top, 8)
        }
        .background(MazareTheme.background)
        .task {
            await social.refresh(posts: posts, userId: appState.userId)
        }
    }
}