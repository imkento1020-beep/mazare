import SwiftUI

@MainActor
final class ContactThreadViewModel: ObservableObject {
    @Published var messages: [ContactMessage] = []
    @Published var draft = ""
    @Published var loading = false
    @Published var sending = false
    @Published var error: String?

    let threadId: String

    init(threadId: String) {
        self.threadId = threadId
    }

    func load() async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            messages = try await ContactRepository.shared.fetchMessages(threadId: threadId)
        } catch {
            self.error = UserFacingError.message(for: error, context: .load)
        }
    }

    func send(userId: String?) async {
        guard let userId else { return }
        sending = true
        error = nil
        defer { sending = false }
        do {
            try await ContactRepository.shared.sendMessage(threadId: threadId, senderUserId: userId, body: draft)
            draft = ""
            await load()
        } catch {
            self.error = UserFacingError.message(for: error, context: .send)
        }
    }
}

struct ContactThreadView: View {
    @EnvironmentObject private var appState: AppState
    @StateObject private var model: ContactThreadViewModel
    let title: String

    init(threadId: String, title: String) {
        self.title = title
        _model = StateObject(wrappedValue: ContactThreadViewModel(threadId: threadId))
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(model.messages) { message in
                        let isMine = message.senderUserId == appState.userId
                        HStack {
                            if isMine { Spacer(minLength: 40) }
                            VStack(alignment: isMine ? .trailing : .leading, spacing: 4) {
                                Text(message.senderDisplayName ?? "ゲスト")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(MazareTheme.muted)
                                Text(message.body)
                                    .font(.subheadline)
                                    .padding(10)
                                    .background(isMine ? MazareTheme.accent.opacity(0.2) : MazareTheme.card)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            if !isMine { Spacer(minLength: 40) }
                        }
                    }
                }
                .padding()
            }

            if let error = model.error {
                Text(error)
                    .font(.caption2)
                    .foregroundStyle(.red.opacity(0.9))
                    .padding(.horizontal)
            }

            HStack(spacing: 8) {
                TextField("メッセージ", text: $model.draft, axis: .vertical)
                    .lineLimit(1 ... 4)
                    .padding(10)
                    .background(MazareTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                Button {
                    Task { await model.send(userId: appState.userId) }
                } label: {
                    Image(systemName: "paperplane.fill")
                }
                .buttonStyle(MazarePrimaryButtonStyle())
                .disabled(model.sending || model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding()
            .background(MazareTheme.card.opacity(0.95))
        }
        .background(MazareTheme.background)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load() }
    }
}