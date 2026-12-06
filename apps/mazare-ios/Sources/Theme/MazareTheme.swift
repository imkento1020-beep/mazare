import SwiftUI

/// 見た目の比較用。`legacy` = 従来（紫みのあるダーク）、`refreshed` = 投稿画面リデザイン基準。
enum MazareThemePalette {
    case legacy
    case refreshed
}

enum MazareTheme {
  /// ここだけ切り替えるとアプリ全体のトークンが変わります（Before/After 比較用）。
    static var palette: MazareThemePalette = .refreshed

    static var background: Color {
        switch palette {
        case .legacy:
            return Color(red: 8 / 255, green: 8 / 255, blue: 16 / 255)
        case .refreshed:
            return Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255) // #1C1C1E
        }
    }

    static var foreground: Color {
        switch palette {
        case .legacy:
            return Color(red: 238 / 255, green: 234 / 255, blue: 244 / 255)
        case .refreshed:
            return Color(red: 1, green: 1, blue: 1)
        }
    }

    static var muted: Color {
        switch palette {
        case .legacy:
            return Color(red: 153 / 255, green: 148 / 255, blue: 168 / 255)
        case .refreshed:
            return Color(red: 142 / 255, green: 142 / 255, blue: 147 / 255) // #8E8E93
        }
    }

    static var accent: Color {
        Color(red: 255 / 255, green: 74 / 255, blue: 28 / 255) // #FF4A1C
    }

    static var card: Color {
        switch palette {
        case .legacy:
            return Color(red: 17 / 255, green: 17 / 255, blue: 24 / 255)
        case .refreshed:
            return Color(red: 44 / 255, green: 44 / 255, blue: 46 / 255) // #2C2C2E
        }
    }

    static let cornerRadius: CGFloat = 14

    /// メインボタン専用（グラデーションはここだけ）
    static var primaryButtonGradient: LinearGradient {
        LinearGradient(
            colors: [
                accent,
                Color(red: 255 / 255, green: 120 / 255, blue: 48 / 255),
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}