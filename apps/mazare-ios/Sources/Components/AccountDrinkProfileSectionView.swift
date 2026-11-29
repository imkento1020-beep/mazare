import SwiftUI

@MainActor
final class AccountDrinkProfileViewModel: ObservableObject {
    let userId: String
    @Published var favoriteDrink = ""
    @Published var strength: DrinkingStrength?
    @Published var favoriteAreas = ""
    @Published var loading = false
    @Published var saving = false
    @Published var error: String?
    @Published var saved = false
    @Published var migrationRequired = false

    init(userId: String) {
        self.userId = userId
    }

    func load() async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            let data = try await ProfileRepository.shared.fetchDrinkProfile(userId: userId)
            migrationRequired = data.migrationRequired
            favoriteDrink = data.profile.favoriteDrink ?? ""
            strength = data.profile.drinkingStrengthLevel
            favoriteAreas = data.profile.favoriteDrinkAreas ?? ""
        } catch {
            self.error = error.localizedDescription
        }
    }

    func save() async {
        saving = true
        error = nil
        saved = false
        defer { saving = false }
        do {
            try await ProfileRepository.shared.updateDrinkProfile(
                userId: userId,
                favoriteDrink: favoriteDrink,
                strength: strength,
                favoriteAreas: favoriteAreas
            )
            saved = true
            migrationRequired = false
        } catch let err as ProfileRepository.DrinkProfileError {
            migrationRequired = err.migrationRequired
            error = err.localizedDescription
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct AccountDrinkProfileSectionView: View {
  let userId: String
  @StateObject private var model: AccountDrinkProfileViewModel

  init(userId: String) {
    self.userId = userId
    _model = StateObject(wrappedValue: AccountDrinkProfileViewModel(userId: userId))
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("飲みプロフィール")
        .font(.headline)
      Text("つながりやすさの参考に。公開プロフィールにも反映されます。")
        .font(.caption)
        .foregroundStyle(MazareTheme.muted)

      if model.migrationRequired {
        Text("データベースに列がありません。supabase/profile-drink-prefs.sql の実行が必要です。")
          .font(.caption2)
          .foregroundStyle(.orange)
          .padding(10)
          .background(Color.orange.opacity(0.12))
          .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
      }

      if model.loading {
        ProgressView().tint(MazareTheme.accent)
      } else {
        fieldLabel("好きなお酒")
        TextField("例: ハイボール、ニューヨーク", text: $model.favoriteDrink)
          .padding(12)
          .background(MazareTheme.card)
          .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

        fieldLabel("飲みの強さ")
        Text("マザったときのペース感の目安です（お酒の種類や体調とは別）。")
          .font(.caption2)
          .foregroundStyle(MazareTheme.muted)
        VStack(spacing: 8) {
          ForEach(DrinkingStrength.allCases) { level in
            let active = model.strength == level
            Button {
              model.strength = active ? nil : level
            } label: {
              VStack(alignment: .leading, spacing: 2) {
                Text("\(level.rawValue). \(level.label)")
                  .font(.subheadline.weight(.bold))
                  .foregroundStyle(active ? Color(hex: 0x00E87A) : MazareTheme.foreground)
                Text(level.hint)
                  .font(.caption2)
                  .foregroundStyle(MazareTheme.muted)
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(12)
              .background(active ? Color(hex: 0x00E87A).opacity(0.12) : MazareTheme.card)
              .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                  .stroke(active ? Color(hex: 0x00E87A).opacity(0.5) : Color.white.opacity(0.08))
              )
              .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
          }
        }

        fieldLabel("よく飲みに行くエリア")
        TextField(
          "例: 渋谷・代官山、横浜関内",
          text: $model.favoriteAreas,
          axis: .vertical
        )
        .lineLimit(2 ... 4)
        .padding(12)
        .background(MazareTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

        Button {
          Task { await model.save() }
        } label: {
          Text(model.saving ? "保存中…" : "飲みプロフィールを保存")
        }
        .buttonStyle(MazarePrimaryButtonStyle())
        .disabled(model.saving || model.migrationRequired)

        if model.saved {
          Text("保存しました")
            .font(.caption.weight(.bold))
            .foregroundStyle(Color(hex: 0x00E87A))
            .frame(maxWidth: .infinity)
        }
        if let error = model.error {
          Text(error)
            .font(.caption2)
            .foregroundStyle(.red.opacity(0.9))
        }
      }
    }
    .padding()
    .background(MazareTheme.card.opacity(0.6))
    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    .task(id: userId) { await model.load() }
  }

  private func fieldLabel(_ title: String) -> some View {
    Text(title)
      .font(.caption.weight(.bold))
      .foregroundStyle(MazareTheme.muted)
  }
}