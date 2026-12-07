import SwiftUI

private enum DrinkLogDisplayMode: String, CaseIterable, Identifiable {
    case grid = "グリッド"
    case calendar = "カレンダー"
    var id: String { rawValue }
}

private enum MyPageTab: String, CaseIterable, Identifiable {
    case messages = "メッセージ"
    case tonight = "今夜"
    case journal = "飲みログ"
    case account = "アカウント"

    var id: String { rawValue }
}

@MainActor
final class MyPageViewModel: ObservableObject {
    @Published var profile: MazareProfile?
    @Published var tonightInterests: [UserInterestRow] = []
    @Published var myPosts: [VibePost] = []
    @Published var pendingContacts = 0
    @Published var loading = false
    @Published var error: String?
    @Published var editName = ""
    @Published var editBio = ""
    @Published var saving = false

    func reloadTonightInterests(userId: String) async {
        tonightInterests = await ProfileRepository.shared.fetchTonightInterests(userId: userId)
    }

    func load(userId: String?) async {
        guard let userId else { return }
        loading = true
        error = nil
        defer { loading = false }
        do {
            profile = try await ProfileRepository.shared.fetchProfile(userId: userId)
            editName = profile?.displayName ?? ""
            editBio = profile?.bio ?? ""

            async let postsTask = ProfileRepository.shared.fetchUserGuestPosts(userId: userId)
            async let tonightTask = ProfileRepository.shared.fetchTonightInterests(userId: userId)
            async let inboxTask = ContactRepository.shared.fetchIncomingPending(userId: userId)

            var loadedPosts = try await postsTask
            loadedPosts = try await HomeFeedRepository.shared.attachAuthorsPublic(loadedPosts)
            myPosts = loadedPosts
            tonightInterests = await tonightTask
            let inbox = try await inboxTask
            pendingContacts = inbox.count
        } catch {
            self.error = UserFacingError.message(for: error, context: .load)
        }
    }

    func save(userId: String?) async {
        guard let userId else { return }
        saving = true
        defer { saving = false }
        do {
            try await ProfileRepository.shared.updateDisplayName(userId: userId, displayName: editName)
            try await ProfileRepository.shared.updateBio(userId: userId, bio: editBio)
            await load(userId: userId)
        } catch {
            self.error = UserFacingError.message(for: error, context: .save)
        }
    }
}

struct MyPageView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var notificationUnread: NotificationUnreadStore
    @StateObject private var model = MyPageViewModel()
    @State private var tab: MyPageTab = .messages
    @State private var drinkLogMode: DrinkLogDisplayMode = .grid
    @State private var showDeleteAccountConfirm = false
    @State private var deletingAccount = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                profileHeader
                    .padding(.horizontal)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                Picker("タブ", selection: $tab) {
                    ForEach(MyPageTab.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                Group {
                    switch tab {
                    case .messages:
                        messagesTab
                    case .tonight:
                        tonightTab
                    case .journal:
                        journalTab
                    case .account:
                        accountTab
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(MazareTheme.background)
            .navigationTitle("マイページ")
            .navigationBarTitleDisplayMode(.inline)
            .task(id: appState.userId) {
                guard appState.isReady else { return }
                await model.load(userId: appState.userId)
            }
            .refreshable {
                guard let userId = appState.userId else { return }
                await model.load(userId: userId)
            }
            .onChange(of: tab) { _, newTab in
                guard newTab == .tonight, let userId = appState.userId else { return }
                Task { await model.reloadTonightInterests(userId: userId) }
            }
            .alert("アカウントを削除しますか？", isPresented: $showDeleteAccountConfirm) {
                Button("削除する", role: .destructive) {
                    Task { await deleteAccount() }
                }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("プロフィールや投稿など、アカウントに紐づくデータは削除されます。この操作は取り消せません。")
            }
        }
    }

    private var profileHeader: some View {
        HStack(spacing: 14) {
            if let raw = model.profile?.profileImage, let url = URL(string: raw) {
                RemoteFillImage(url: url)
                    .frame(width: 56, height: 56)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(MazareTheme.accent)
                    .frame(width: 56, height: 56)
                    .overlay {
                        Text(model.profile?.displayLabel.prefix(1).uppercased() ?? "ゲ")
                            .font(.title3.weight(.black))
                            .foregroundStyle(.white)
                    }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(model.profile?.displayLabel ?? "ゲスト")
                    .font(.title3.weight(.bold))
                if let bio = model.profile?.bio, !bio.isEmpty {
                    Text(bio)
                        .font(.caption)
                        .foregroundStyle(MazareTheme.muted)
                        .lineLimit(2)
                }
                if !appState.isRegisteredUser {
                    Text("連絡・メッセージにはアカウント登録が必要です")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }
            Spacer()
        }
    }

    private var messagesTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if model.pendingContacts > 0 {
                    Text("未承認の連絡 \(model.pendingContacts) 件")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(MazareTheme.accent)
                }
                ContactInboxSection()
                NavigationLink {
                    MessagesInboxView()
                } label: {
                    HStack {
                        Label("メッセージ一覧", systemImage: "bubble.left.and.bubble.right.fill")
                            .font(.subheadline.weight(.bold))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(MazareTheme.muted)
                    }
                    .padding(14)
                    .background(MazareTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(!appState.isRegisteredUser)
                .opacity(appState.isRegisteredUser ? 1 : 0.5)
            }
            .padding()
        }
    }

    private var tonightTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if model.tonightInterests.isEmpty {
                    Text("今夜の「行くかも」はまだありません")
                        .foregroundStyle(MazareTheme.muted)
                        .font(.footnote)
                        .padding()
                } else {
                    ForEach(model.tonightInterests) { row in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(row.shopName ?? "お店")
                                .font(.subheadline.weight(.bold))
                            if let comment = row.postComment, !comment.isEmpty {
                                Text(comment)
                                    .font(.caption)
                                    .foregroundStyle(MazareTheme.muted)
                                    .lineLimit(3)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(MazareTheme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
            .padding()
        }
    }

    private var journalTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                let lifetime = DrinkLogStatsLogic.computeLifetimeStats(posts: model.myPosts)
                let shops = DrinkLogStatsLogic.listVisitedShops(posts: model.myPosts)
                DrinkLogStatsCardView(lifetime: lifetime, visitedShops: shops)

                Picker("表示", selection: $drinkLogMode) {
                    ForEach(DrinkLogDisplayMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .zIndex(1)

                Group {
                    switch drinkLogMode {
                    case .grid:
                        MyPostGridView(posts: model.myPosts)
                    case .calendar:
                        DrinkLogCalendarView(posts: model.myPosts)
                    }
                }
            }
            .padding()
        }
    }

    private func deleteAccount() async {
        deletingAccount = true
        defer { deletingAccount = false }
        do {
            guard let session = try? await SupabaseService.shared.client.auth.session else {
                model.error = "ログインが必要です"
                return
            }
            try await AccountAPIClient.shared.deleteAccount(accessToken: session.accessToken)
            await appState.signOut()
        } catch {
            model.error = UserFacingError.message(for: error, context: .delete)
        }
    }

    private var accountTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                NavigationLink {
                    NotificationsInboxView()
                } label: {
                    HStack {
                        Label("通知", systemImage: "bell.fill")
                            .font(.subheadline.weight(.bold))
                        Spacer()
                        if notificationUnread.unreadCount > 0 {
                            Text(
                                notificationUnread.unreadCount > 99
                                    ? "99+"
                                    : "\(notificationUnread.unreadCount)"
                            )
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(MazareTheme.accent))
                        }
                        Image(systemName: "chevron.right")
                            .foregroundStyle(MazareTheme.muted)
                    }
                    .padding(14)
                    .background(MazareTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(!appState.isRegisteredUser)
                .opacity(appState.isRegisteredUser ? 1 : 0.5)

                if let userId = appState.userId {
                    DrinkBuddiesSectionView(userId: userId)
                    AccountDrinkProfileSectionView(userId: userId)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("プロフィール編集")
                        .font(.headline)

                    TextField("表示名", text: $model.editName)
                        .padding(12)
                        .background(MazareTheme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    TextField("ひとこと（100字）", text: $model.editBio, axis: .vertical)
                        .lineLimit(2 ... 4)
                        .padding(12)
                        .background(MazareTheme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Button {
                        Task { await model.save(userId: appState.userId) }
                    } label: {
                        Text(model.saving ? "保存中…" : "保存")
                    }
                    .buttonStyle(MazarePrimaryButtonStyle())
                    .disabled(model.saving)
                }

                Button("ログアウト") {
                    Task { await appState.signOut() }
                }
                .buttonStyle(MazareSecondaryButtonStyle())

                if appState.isRegisteredUser {
                    Button("アカウントを削除") {
                        showDeleteAccountConfirm = true
                    }
                    .font(.caption)
                    .foregroundStyle(MazareTheme.muted)
                    .padding(.top, 4)
                }

                if let error = model.error {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red.opacity(0.9))
                }
            }
            .padding()
        }
    }
}