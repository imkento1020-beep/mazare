import SwiftUI

@MainActor
final class MessagesInboxViewModel: ObservableObject {
    @Published var threads: [ContactThreadSummary] = []
    @Published var loading = false
    @Published var error: String?

    func load(userId: String?) async {
        guard let userId else { return }
        loading = true
        error = nil
        defer { loading = false }
        do {
            threads = try await ContactRepository.shared.fetchThreads(userId: userId)
        } catch {
            self.error = UserFacingError.message(for: error, context: .load)
        }
    }
}

struct MessagesInboxView: View {
    @EnvironmentObject private var appState: AppState
    @StateObject private var model = MessagesInboxViewModel()

    var body: some View {
        Group {
            if !appState.isRegisteredUser {
                VStack(spacing: 12) {
                    Text("メッセージには正式登録が必要です")
                        .font(.subheadline.weight(.bold))
                    Text("メールまたは Google で登録・ログインしてください。")
                        .font(.caption)
                        .foregroundStyle(MazareTheme.muted)
                        .multilineTextAlignment(.center)
                }
                .padding()
            } else if model.loading && model.threads.isEmpty {
                ProgressView().tint(MazareTheme.accent)
            } else if model.threads.isEmpty {
                Text("承諾した連絡の会話がここに表示されます")
                    .font(.footnote)
                    .foregroundStyle(MazareTheme.muted)
                    .multilineTextAlignment(.center)
                    .padding()
            } else {
                List(model.threads) { thread in
                    NavigationLink {
                        ContactThreadView(threadId: thread.threadId, title: thread.otherDisplayName ?? "ゲスト")
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(thread.otherDisplayName ?? "ゲスト")
                                .font(.subheadline.weight(.bold))
                            if let shop = thread.shopName {
                                Text(shop)
                                    .font(.caption)
                                    .foregroundStyle(MazareTheme.muted)
                            }
                            if let last = thread.lastMessageBody {
                                Text(last)
                                    .font(.caption)
                                    .foregroundStyle(MazareTheme.muted)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .listRowBackground(MazareTheme.card)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .background(MazareTheme.background)
        .navigationTitle("メッセージ")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load(userId: appState.userId) }
        .refreshable { await model.load(userId: appState.userId) }
    }
}