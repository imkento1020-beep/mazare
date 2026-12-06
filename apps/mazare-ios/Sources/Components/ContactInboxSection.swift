import SwiftUI

@MainActor
final class ContactInboxViewModel: ObservableObject {
    @Published var items: [ContactRequest] = []
    @Published var loading = false
    @Published var error: String?
    @Published var actingId: String?
    @Published var openThread: ThreadRoute?

    func load(userId: String?) async {
        guard let userId else { return }
        loading = true
        error = nil
        defer { loading = false }
        do {
            items = try await ContactRepository.shared.fetchIncomingPending(userId: userId)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func respond(userId: String, requestId: String, accept: Bool) async {
        actingId = requestId
        defer { actingId = nil }
        do {
            try await ContactRepository.shared.respond(requestId: requestId, recipientUserId: userId, accept: accept)
            if accept {
                let threadId = try await ContactRepository.shared.ensureThread(contactRequestId: requestId)
                openThread = ThreadRoute(id: threadId)
            }
            items.removeAll { $0.id == requestId }
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct ContactInboxSection: View {
    @EnvironmentObject private var appState: AppState
    @StateObject private var model = ContactInboxViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("届いた連絡")
                .font(.subheadline.weight(.black))
            Text("あなたの投稿に送られた合流の申請です。承諾するとDMでやり取りできます。")
                .font(.caption)
                .foregroundStyle(MazareTheme.muted)

            if model.loading {
                ProgressView().tint(MazareTheme.accent)
            } else if model.items.isEmpty {
                Text("今夜はまだ届いていません")
                    .font(.caption)
                    .foregroundStyle(MazareTheme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(MazareTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                ForEach(model.items) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(item.fromDisplayName ?? "ゲスト") · \(item.shopName ?? "お店")")
                            .font(.subheadline.weight(.bold))
                        Text(item.message)
                            .font(.caption)
                            .foregroundStyle(MazareTheme.muted)
                        HStack(spacing: 8) {
                            Button {
                                Task {
                                    guard let uid = appState.userId else { return }
                                    await model.respond(userId: uid, requestId: item.id, accept: true)
                                }
                            } label: {
                                Text("承諾")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(MazarePrimaryButtonStyle())
                            .disabled(model.actingId == item.id)

                            Button {
                                Task {
                                    guard let uid = appState.userId else { return }
                                    await model.respond(userId: uid, requestId: item.id, accept: false)
                                }
                            } label: {
                                Text("辞退")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(MazareSecondaryButtonStyle())
                            .disabled(model.actingId == item.id)
                        }
                    }
                    .padding(14)
                    .background(Color(hex: 0x00E87A).opacity(0.06))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(hex: 0x00E87A).opacity(0.25)))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }

            if let error = model.error {
                Text(error).font(.caption2).foregroundStyle(.red.opacity(0.9))
            }
        }
        .task { await model.load(userId: appState.userId) }
        .refreshable { await model.load(userId: appState.userId) }
        .navigationDestination(item: $model.openThread) { route in
            ContactThreadView(threadId: route.id, title: "メッセージ")
        }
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

struct ThreadRoute: Identifiable, Hashable {
    let id: String
}