import SwiftUI

struct SignupView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var form = SignUpForm()
    @State private var loading = false
    @State private var errorText: String?
    @State private var showPassword = false
    @State private var ageConfirmed = false
    @State private var termsAccepted = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("アカウント作成")
                    .font(.title.bold())
                    .foregroundStyle(MazareTheme.foreground)
                Text("mazareへようこそ。アカウントを作成して始めましょう。")
                    .font(.subheadline)
                    .foregroundStyle(MazareTheme.muted)

                MazareTextField(title: "ユーザー名", text: $form.username)
                Text("マイページや来店記録などに表示されます（32文字以内）")
                    .font(.caption)
                    .foregroundStyle(MazareTheme.muted)

                MazareTextField(title: "メールアドレス", text: $form.email, keyboard: .emailAddress)
                MazareSecureField(title: "パスワード", text: $form.password, visible: $showPassword)

                Text("あなたは？")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(MazareTheme.foreground)

                ForEach(UserRole.allCases) { role in
                    RoleCard(role: role, selected: form.role == role) {
                        form.role = role
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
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
                    Text(errorText).font(.footnote).foregroundStyle(.red)
                }

                Button {
                    Task { await submit() }
                } label: {
                    if loading {
                        ProgressView().tint(.white)
                    } else {
                        Text("アカウントを作成")
                    }
                }
                .buttonStyle(MazarePrimaryButtonStyle())
                .disabled(loading || !ageConfirmed || !termsAccepted)
            }
            .padding(24)
        }
        .background(MazareTheme.background)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func submit() async {
        guard ageConfirmed, termsAccepted else {
            errorText = "20歳以上の確認と規約への同意が必要です。"
            return
        }
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            try await AuthRepository.shared.signUp(form: form)
            if let userId = try? await SupabaseService.shared.client.auth.session.user.id.uuidString {
                try? await ProfileRepository.shared.recordAccountCompliance(userId: userId)
            }
            dismiss()
        } catch {
            errorText = UserFacingError.message(for: error, context: .signup)
        }
    }
}

struct RoleCard: View {
    let role: UserRole
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Text(role.title)
                    .font(.headline)
                    .foregroundStyle(MazareTheme.foreground)
                Text(role.subtitle)
                    .font(.caption)
                    .foregroundStyle(MazareTheme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(MazareTheme.card)
            .overlay(
                RoundedRectangle(cornerRadius: MazareTheme.cornerRadius)
                    .stroke(selected ? MazareTheme.accent : Color.white.opacity(0.12), lineWidth: selected ? 2 : 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: MazareTheme.cornerRadius))
        }
        .buttonStyle(.plain)
    }
}