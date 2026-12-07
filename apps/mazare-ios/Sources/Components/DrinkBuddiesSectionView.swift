import SwiftUI

struct DrinkBuddiesSectionView: View {
    let userId: String

    @State private var buddies: [DrinkBuddyRepository.BuddyRow] = []
    @State private var incoming: [DrinkBuddyRepository.BuddyRow] = []
    @State private var error: String?
    @State private var busyId: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("飲み友")
                .font(.headline)
            Text("相互承認した相手だけに「飲み友だけ」投稿が届きます。")
                .font(.caption)
                .foregroundStyle(MazareTheme.muted)

            if let error {
                Text(error)
                    .font(.caption2)
                    .foregroundStyle(.red.opacity(0.9))
            }

            if !incoming.isEmpty {
                Text("届いた申請 \(incoming.count)件")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(MazareTheme.accent)
                ForEach(incoming) { row in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(row.displayName)
                            .font(.subheadline.weight(.bold))
                        HStack {
                            Button("承認") {
                                Task { await respond(otherId: row.buddyId, accept: true) }
                            }
                            .buttonStyle(MazarePrimaryButtonStyle())
                            .disabled(busyId == row.buddyId)
                            Button("辞退") {
                                Task { await respond(otherId: row.buddyId, accept: false) }
                            }
                            .buttonStyle(MazareSecondaryButtonStyle())
                            .disabled(busyId == row.buddyId)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MazareTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }

            if buddies.isEmpty {
                Text("まだ飲み友はいません")
                    .font(.caption)
                    .foregroundStyle(MazareTheme.muted)
            } else {
                ForEach(buddies) { row in
                    HStack {
                        Text(row.displayName)
                            .font(.subheadline.weight(.bold))
                        Spacer()
                        Text("飲み友")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Color(hex: 0x00E87A))
                    }
                    .padding(12)
                    .background(MazareTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
        .padding()
        .background(MazareTheme.card.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .task(id: userId) { await reload() }
    }

    private func reload() async {
        do {
            let result = try await DrinkBuddyRepository.shared.fetchBuddyRows(userId: userId)
            buddies = result.buddies
            incoming = result.incoming
            error = nil
        } catch {
            self.error = UserFacingError.message(for: error, context: .load)
        }
    }

    private func respond(otherId: String, accept: Bool) async {
        busyId = otherId
        defer { busyId = nil }
        do {
            try await DrinkBuddyRepository.shared.respond(userId: userId, otherUserId: otherId, accept: accept)
            await reload()
        } catch {
            self.error = UserFacingError.message(for: error, context: .load)
        }
    }
}