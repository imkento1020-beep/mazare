import SwiftUI

enum MainTab: String, CaseIterable, Identifiable {
    case home, map, post, search, myPage

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "ホーム"
        case .map: return "地図"
        case .post: return "投稿"
        case .search: return "探す"
        case .myPage: return "マイページ"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .map: return "map.fill"
        case .post: return "camera.fill"
        case .search: return "magnifyingglass"
        case .myPage: return "person.fill"
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject private var appNavigation: AppNavigation
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var notificationUnread: NotificationUnreadStore

    var body: some View {
        TabView(selection: $appNavigation.selectedTab) {
            HomeReelsView()
                .toolbar(.hidden, for: .navigationBar)
                .toolbarBackground(.hidden, for: .tabBar)
                .ignoresSafeArea(.container, edges: .vertical)
                .tag(MainTab.home)
                .tabItem { Label(MainTab.home.title, systemImage: MainTab.home.systemImage) }

            MapExploreView()
                .tag(MainTab.map)
                .tabItem { Label(MainTab.map.title, systemImage: MainTab.map.systemImage) }

            GuestPostView()
                .tag(MainTab.post)
                .tabItem { Label(MainTab.post.title, systemImage: MainTab.post.systemImage) }

            SearchExploreView()
                .tag(MainTab.search)
                .tabItem { Label(MainTab.search.title, systemImage: MainTab.search.systemImage) }

            MyPageView()
                .tag(MainTab.myPage)
                .tabItem { Label(MainTab.myPage.title, systemImage: MainTab.myPage.systemImage) }
                .badge(notificationUnread.unreadCount)
        }
        .tint(MazareTheme.accent)
        .task(id: appState.userId) {
            if appState.isRegisteredUser, let userId = appState.userId {
                notificationUnread.setActive(userId: userId)
            } else {
                notificationUnread.setActive(userId: nil)
            }
        }
    }
}