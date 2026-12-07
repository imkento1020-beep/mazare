import SwiftUI

@MainActor
final class VibePostCommentSheetModel: ObservableObject {
    @Published var comments: [VibePostComment] = []
    @Published var draft = ""
    @Published var loading = false
    @Published var sending = false
    @Published var error: String?

    let vibePostId: String

    init(vibePostId: String) {
        self.vibePostId = vibePostId
    }

    func load() async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            comments = try await CommentRepository.shared.fetchComments(vibePostId: vibePostId)
        } catch {
            self.error = UserFacingError.message(for: error, context: .send)
        }
    }

    func send(userId: String?) async -> Int? {
        guard let userId else {
            error = "コメントにはログインが必要です"
            return nil
        }
        sending = true
        error = nil
        defer { sending = false }
        do {
            let row = try await CommentRepository.shared.insertComment(
                vibePostId: vibePostId,
                userId: userId,
                content: draft
            )
            comments.append(row)
            draft = ""
            return comments.count
        } catch {
            self.error = UserFacingError.message(for: error, context: .send)
            return nil
        }
    }
}

struct VibePostCommentSheetView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model: VibePostCommentSheetModel
    var onCountChange: (Int) -> Void

    init(vibePostId: String, onCountChange: @escaping (Int) -> Void) {
        _model = StateObject(wrappedValue: VibePostCommentSheetModel(vibePostId: vibePostId))
        self.onCountChange = onCountChange
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if model.loading && model.comments.isEmpty {
                    Spacer()
                    ProgressView().tint(MazareTheme.accent)
                    Spacer()
                } else {
                    List(model.comments) { row in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(row.authorDisplayName ?? "ゲスト")
                                .font(.caption.weight(.bold))
                            Text(row.content)
                                .font(.subheadline)
                        }
                        .listRowBackground(MazareTheme.card)
                    }
                    .scrollContentBackground(.hidden)
                }

                HStack(spacing: 8) {
                    TextField("コメントを入力…", text: $model.draft, axis: .vertical)
                        .lineLimit(1 ... 4)
                        .padding(10)
                        .background(MazareTheme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Button {
                        Task {
                            if let count = await model.send(userId: appState.userId) {
                                onCountChange(count)
                            }
                        }
                    } label: {
                        if model.sending {
                            ProgressView().tint(MazareTheme.accent)
                        } else {
                            Image(systemName: "paperplane.fill")
                                .foregroundStyle(MazareTheme.accent)
                        }
                    }
                    .disabled(model.sending || model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding()
            }
            .background(MazareTheme.background)
            .navigationTitle("コメント")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
            .task { await model.load() }
            .overlay(alignment: .bottom) {
                if let error = model.error {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .padding(.bottom, 8)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}