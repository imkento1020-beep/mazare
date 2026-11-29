import SwiftUI
import UIKit

enum MazareLogoSize {
    case sm, md, lg

    var height: CGFloat {
        switch self {
        case .sm: return 11
        case .md: return 15
        case .lg: return 20
        }
    }
}

struct MazareLogoView: View {
    var size: MazareLogoSize = .md

    var body: some View {
        Group {
            if let uiImage = UIImage(named: "mazare-logo", in: .main, with: nil) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
            } else {
                Text("mazare")
                    .font(.system(size: size.height, weight: .heavy, design: .rounded))
                    .foregroundStyle(MazareTheme.foreground)
            }
        }
        .frame(height: size.height)
        .accessibilityLabel("mazare")
    }
}