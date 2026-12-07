import SwiftUI

struct DrinkBuddyProfileActionView: View {
    let viewerId: String?
    let profileUserId: String
    let displayName: String

    @State private var status: DrinkBuddyUIStatus = .loading
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        Group {
            if let viewerId, viewerId != profileUserId {
                content(viewerId: viewerId)
            }
        }
        .task(id: viewerId) {
            guard let viewerId, viewerId != profileUserId else { return }
            status = await DrinkBuddyRepository.shared.uiStatus(viewerId: viewerId, profileUserId: profileUserId)
        }
    }

    @ViewBuilder
    private func content(viewerId: String) -> some View {
        switch status {
        case .loading:
            ProgressView().tint(Color(hex: 0x00E87A))
        case .accepted:
            Text("飲み友")
                .font(.caption.weight(.black))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color(hex: 0x00E87A).opacity(0.12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0x00E87A).opacity(0.4)))
                .foregroundStyle(Color(hex: 0x00E87A))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        case .pendingOut:
            Text("飲み友申請を送信済み")
                .font(.caption.weight(.bold))
                .foregroundStyle(MazareTheme.muted)
                .frame(maxWidth: .infinity)
        case .pendingIn:
            HStack(spacing: 8) {
                Button("承認") {
                    Task { await respond(viewerId: viewerId, accept: true) }
                }
                .buttonStyle(MazarePrimaryButtonStyle())
                .disabled(busy)
                Button("辞退") {
                    Task { await respond(viewerId: viewerId, accept: false) }
                }
                .buttonStyle(MazareSecondaryButtonStyle())
                .disabled(busy)
            }
        case .none:
            Button {
                Task { await request(viewerId: viewerId) }
            } label: {
                Text("\(displayName)さんを飲み友に追加")
            }
            .buttonStyle(MazareSecondaryButtonStyle())
            .disabled(busy || status == .loading)
        }

        if let error {
            Text(error)
                .font(.caption2)
                .foregroundStyle(.red.opacity(0.9))
        }
    }

    private func request(viewerId: String) async {
        busy = true
        error = nil
        defer { busy = false }
        do {
            try await DrinkBuddyRepository.shared.request(fromUserId: viewerId, toUserId: profileUserId)
            status = .pendingOut
        } catch {
            self.error = UserFacingError.message(for: error, context: .save)
        }
    }

    private func respond(viewerId: String, accept: Bool) async {
        busy = true
        error = nil
        defer { busy = false }
        do {
            try await DrinkBuddyRepository.shared.respond(userId: viewerId, otherUserId: profileUserId, accept: accept)
            status = accept ? .accepted : .none
        } catch {
            self.error = UserFacingError.message(for: error, context: .save)
        }
    }
}