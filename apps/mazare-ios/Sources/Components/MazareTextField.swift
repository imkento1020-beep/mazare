import SwiftUI

struct MazareTextField: View {
    let title: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(MazareTheme.muted)
            TextField("", text: $text, prompt: Text(title).foregroundColor(MazareTheme.muted.opacity(0.6)))
                .textInputAutocapitalization(.never)
                .keyboardType(keyboard)
                .autocorrectionDisabled()
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(MazareTheme.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 13)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
                .foregroundStyle(MazareTheme.foreground)
        }
    }
}

struct MazareSecureField: View {
    let title: String
    @Binding var text: String
    @Binding var visible: Bool

    init(title: String, text: Binding<String>, visible: Binding<Bool> = .constant(false)) {
        self.title = title
        _text = text
        _visible = visible
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(MazareTheme.muted)
            HStack {
                Group {
                    if visible {
                        TextField("", text: $text)
                    } else {
                        SecureField("", text: $text)
                    }
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                Button {
                    visible.toggle()
                } label: {
                    Image(systemName: visible ? "eye.slash" : "eye")
                        .foregroundStyle(MazareTheme.muted)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(MazareTheme.card)
            .overlay(
                RoundedRectangle(cornerRadius: 13)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
            .foregroundStyle(MazareTheme.foreground)
        }
    }
}