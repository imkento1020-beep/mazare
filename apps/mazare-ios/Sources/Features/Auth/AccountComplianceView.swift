import SwiftUI

struct AccountComplianceView: View {
    @State private var ageConfirmed = false
    @State private var termsAccepted = false
    @State private var submitting = false
    @State private var errorText: String?
    let userId: String
    var onCompleted: () -> Void

  var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("ご利用前の確認")
                    .font(.title.bold())
                    .foregroundStyle(MazareTheme.foreground)
                Text("mazare は酒類に関連するサービスです。続行する前に以下をご確認ください。")
                    .font(.subheadline)
                    .foregroundStyle(MazareTheme.muted)

                VStack(alignment: .leading, spacing: 14) {
                    Toggle(isOn: $ageConfirmed) {
                        Text("私は20歳以上です")
                            .font(.subheadline)
                            .foregroundStyle(MazareTheme.foreground)
                    }
                    .toggleStyle(.switch)
                    .tint(MazareTheme.accent)

                    Toggle(isOn: $termsAccepted) {
                        Text("利用規約とプライバシーポリシーに同意します")
                            .font(.subheadline)
                            .foregroundStyle(MazareTheme.foreground)
                    }
                    .toggleStyle(.switch)
                    .tint(MazareTheme.accent)
                }
                .padding(16)
                .background(MazareTheme.card)
                .clipShape(RoundedRectangle(cornerRadius: MazareTheme.cornerRadius))

                if let errorText {
                    Text(errorText)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                Button {
                    Task { await submit() }
                } label: {
                    Text(submitting ? "保存中…" : "同意して続ける")
                }
                .buttonStyle(MazarePrimaryButtonStyle())
                .disabled(submitting || !ageConfirmed || !termsAccepted)
            }
            .padding(24)
        }
        .background(MazareTheme.background)
    }

    private func submit() async {
        submitting = true
        errorText = nil
        defer { submitting = false }
        do {
            try await ProfileRepository.shared.recordAccountCompliance(userId: userId)
            onCompleted()
        } catch {
            errorText = UserFacingError.message(for: error, context: .save)
        }
    }
}