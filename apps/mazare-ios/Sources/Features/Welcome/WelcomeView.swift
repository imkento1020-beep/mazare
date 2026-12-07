import SwiftUI

struct WelcomeView: View {
    @State private var showLogin = false
    @State private var showSignup = false
    @State private var guestLoading = false
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Spacer(minLength: 24)
                MazareLogoView(size: .lg)
                    .padding(.top, 8)
                Text("今夜のいちばん熱い場所へ")
                    .font(.title2.bold())
                    .foregroundStyle(MazareTheme.foreground)
                    .multilineTextAlignment(.center)
                    .padding(.top, 16)
                Text("アカウントを作成するか、ログインして mazare をはじめましょう。")
                    .font(.subheadline)
                    .foregroundStyle(MazareTheme.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.top, 8)

                VStack(spacing: 12) {
                    Button("新規アカウントを作成") { showSignup = true }
                        .buttonStyle(MazarePrimaryButtonStyle())
                    Button("ログイン") { showLogin = true }
                        .buttonStyle(MazareSecondaryButtonStyle())
                    Button {
                        Task { await continueGuest() }
                    } label: {
                        if guestLoading {
                            ProgressView().tint(MazareTheme.muted)
                        } else {
                            Text("あとで登録（ゲストで見る）")
                        }
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(MazareTheme.muted)
                    .padding(.top, 8)
                }
                .padding(.horizontal, 24)
                .padding(.top, 40)

                if let errorText {
                    Text(errorText)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .padding(.top, 12)
                }

                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(MazareTheme.background)
            .navigationDestination(isPresented: $showLogin) {
                LoginView()
            }
            .navigationDestination(isPresented: $showSignup) {
                SignupView()
            }
        }
    }

    private func continueGuest() async {
        guestLoading = true
        errorText = nil
        defer { guestLoading = false }
        do {
            try await AuthRepository.shared.continueAsGuest()
        } catch {
            errorText = UserFacingError.message(for: error, context: .auth)
        }
    }
}