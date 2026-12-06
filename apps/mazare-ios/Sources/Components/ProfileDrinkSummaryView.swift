import SwiftUI

struct ProfileDrinkSummaryView: View {
  let profile: MazareProfile

  var body: some View {
    if !profile.hasDrinkProfile {
      Text("まだない → マイページで書いてみよう")
        .font(.footnote)
        .foregroundStyle(MazareTheme.muted)
    } else {
      VStack(alignment: .leading, spacing: 12) {
        if let drink = profile.favoriteDrink, !drink.isEmpty {
          row(title: "好きなお酒", value: drink)
        }
        if let label = profile.drinkingStrengthLabel {
          row(title: "飲みのペース", value: label)
        }
        if let areas = profile.favoriteDrinkAreas, !areas.isEmpty {
          row(title: "よく飲みに行くエリア", value: areas)
        }
      }
    }
  }

  private func row(title: String, value: String) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title)
        .font(.caption.weight(.bold))
        .foregroundStyle(MazareTheme.muted)
      Text(value)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(MazareTheme.foreground)
    }
  }
}