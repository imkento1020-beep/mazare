import SwiftUI

@MainActor
final class UserPublicProfileViewModel: ObservableObject {
    let userId: String
    @Published var profile: MazareProfile?
    @Published var posts: [VibePost] = []
    @Published var loading = true
    @Published var error: String?

    init(userId: String) {
        self.userId = userId
    }

    func load(viewerId: String?) async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            profile = try await ProfileRepository.shared.fetchProfile(userId: userId)
            var loaded = try await ProfileRepository.shared.fetchUserGuestPosts(userId: userId)
            if viewerId != userId {
                var buddyIds = Set<String>()
                if let viewerId {
                    buddyIds = try await DrinkBuddyRepository.shared.fetchAcceptedBuddyIds(userId: viewerId)
                }
                loaded = PostAudienceFilter.filter(posts: loaded, viewerId: viewerId, buddyIds: buddyIds)
            }
            posts = loaded
        } catch {
            self.error = UserFacingError.message(for: error, context: .load)
        }
    }
}

struct UserPublicProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState
    @StateObject private var model: UserPublicProfileViewModel

    init(userId: String) {
        _model = StateObject(wrappedValue: UserPublicProfileViewModel(userId: userId))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if model.loading && model.profile == nil {
                    ProgressView().tint(MazareTheme.accent)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                } else if let profile = model.profile {
                    hero(profile)
                    if let viewerId = appState.userId, viewerId != profile.id {
                        DrinkBuddyProfileActionView(
                            viewerId: viewerId,
                            profileUserId: profile.id,
                            displayName: profile.displayLabel
                        )
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("飲みプロフィール")
                            .font(.headline)
                        ProfileDrinkSummaryView(profile: profile)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MazareTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Text("投稿 \(model.posts.count)")
                        .font(.headline)
                    if model.posts.isEmpty {
                        Text("まだ投稿がありません")
                            .font(.footnote)
                            .foregroundStyle(MazareTheme.muted)
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(model.posts) { post in
                                PostListCard(post: post)
                            }
                        }
                    }
                } else {
                    Text("プロフィールが見つかりませんでした")
                        .foregroundStyle(MazareTheme.muted)
                }
                if let error = model.error {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red.opacity(0.9))
                }
            }
            .padding()
        }
        .background(MazareTheme.background)
        .navigationTitle(model.profile?.displayLabel ?? "プロフィール")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("閉じる") { dismiss() }
            }
        }
        .task { await model.load(viewerId: appState.userId) }
        .refreshable { await model.load(viewerId: appState.userId) }
    }

    private func hero(_ profile: MazareProfile) -> some View {
        HStack(spacing: 14) {
            if let raw = profile.profileImage, let url = URL(string: raw) {
                RemoteFillImage(url: url)
                    .frame(width: 72, height: 72)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(MazareTheme.accent)
                    .frame(width: 72, height: 72)
                    .overlay {
                        Text(profile.displayLabel.prefix(1).uppercased())
                            .font(.title.weight(.black))
                            .foregroundStyle(.white)
                    }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(profile.displayLabel)
                    .font(.title3.weight(.bold))
                if let bio = profile.bio, !bio.isEmpty {
                    Text(bio)
                        .font(.subheadline)
                        .foregroundStyle(MazareTheme.muted)
                }
            }
            Spacer()
        }
    }
}