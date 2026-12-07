import SwiftUI

struct LoginView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("ログイン")
                    .font(.title.bold())
                    .foregroundStyle(MazareTheme.foreground)

                MazareTextField(title: "メールアドレス", text: $email, keyboard: .emailAddress)
                MazareSecureField(title: "パスワード", text: $password)

                if let errorText {
                    Text(errorText).font(.footnote).foregroundStyle(.red)
                }

                Button {
                    Task { await submit() }
                } label: {
                    if loading {
                        ProgressView().tint(.white)
                    } else {
                        Text("ログイン")
                    }
                }
                .buttonStyle(MazarePrimaryButtonStyle())
                .disabled(loading)
            }
            .padding(24)
        }
        .background(MazareTheme.background)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func submit() async {
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            try await AuthRepository.shared.signIn(email: email, password: password)
            dismiss()
        } catch {
            errorText = UserFacingError.message(for: error, context: .auth)
        }
    }
}