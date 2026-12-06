import SwiftUI

struct MazarePrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.bold())
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background {
                if MazareTheme.palette == .refreshed {
                    MazareTheme.primaryButtonGradient
                } else {
                    MazareTheme.accent
                }
            }
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: MazareTheme.cornerRadius, style: .continuous))
            .opacity(configuration.isPressed ? 0.92 : 1)
    }
}

struct MazareSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.bold())
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(MazareTheme.card)
            .foregroundStyle(MazareTheme.foreground)
            .overlay(
                RoundedRectangle(cornerRadius: MazareTheme.cornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.92 : 1)
    }
}