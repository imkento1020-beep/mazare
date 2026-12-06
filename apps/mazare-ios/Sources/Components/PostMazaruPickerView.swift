import SwiftUI

struct PostMazaruPickerView: View {
    @Binding var settings: PostMazaruSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("今夜、近くの人と合流したいかどうかを選べます。")
                .font(.caption)
                .foregroundStyle(MazareTheme.muted)

            HStack(spacing: 10) {
                modeCard(mode: "mazaru", title: "マザる", subtitle: "近くにいる人に合流できることを伝えます", accent: Color(hex: 0x00E87A))
                modeCard(mode: "mazaranai", title: "マザらない", subtitle: "今夜は内輪で飲みます（投稿のみ）", accent: MazareTheme.muted)
            }

            if settings.mode == "mazaru" {
                VStack(alignment: .leading, spacing: 16) {
                    sectionLabel("今の状況")
                    headcountPicker(
                        label: "いまの人数（トータル）",
                        value: settings.details.currentHeadcount
                    ) { settings.details.currentHeadcount = toggleHeadcount(settings.details.currentHeadcount, $0) }
                    genderCountPicker(
                        label: "いまの人数（男女）",
                        men: settings.details.currentMenCount,
                        women: settings.details.currentWomenCount
                    ) { men, women in
                        settings.details.currentMenCount = men
                        settings.details.currentWomenCount = women
                        settings.details.currentGenderMix = nil
                    }

                    Divider().overlay(Color.white.opacity(0.08))

                    sectionLabel("合流のイメージ")
                    headcountPicker(
                        label: "合流後の最大人数（目安）",
                        value: settings.details.mergeMaxHeadcount
                    ) { settings.details.mergeMaxHeadcount = toggleHeadcount(settings.details.mergeMaxHeadcount, $0) }
                    if MazareFeatureFlags.mazaruGenderPreferenceEnabled {
                        genderCountPicker(
                            label: "求める人数（男女）",
                            men: settings.details.mergeMenCount,
                            women: settings.details.mergeWomenCount
                        ) { men, women in
                            settings.details.mergeMenCount = men
                            settings.details.mergeWomenCount = women
                            settings.details.mergeGenderMix = nil
                        }
                    }

                    Text("今夜の飲みの気分")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(MazareTheme.foreground)
                    HStack(spacing: 8) {
                        ForEach(MazaruPicklists.moods, id: \.id) { mood in
                            Button {
                                settings.details.mergeMood =
                                    settings.details.mergeMood == mood.id ? nil : mood.id
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(mood.label).font(.caption.weight(.bold))
                                    Text(mood.hint).font(.caption2).foregroundStyle(MazareTheme.muted)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(settings.details.mergeMood == mood.id ? MazareTheme.accent.opacity(0.12) : MazareTheme.card)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(settings.details.mergeMood == mood.id ? MazareTheme.accent.opacity(0.5) : Color.white.opacity(0.1), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    sectionLabel("どこで合流する？")
                    FlowChipRow(
                        options: MazaruPicklists.meetups.map(\.label),
                        selected: settings.details.mergeMeetup.flatMap { meetup in
                            MazaruPicklists.meetups.first(where: { $0.id == meetup })?.label
                        }
                    ) { label in
                        let id = MazaruPicklists.meetups.first(where: { $0.label == label })?.id
                        settings.details.mergeMeetup = settings.details.mergeMeetup == id ? nil : id
                    }
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color(hex: 0x00E87A).opacity(0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color(hex: 0x00E87A).opacity(0.2), lineWidth: 1)
                )
            }
        }
    }

    private func modeCard(mode: String, title: String, subtitle: String, accent: Color) -> some View {
        let active = settings.mode == mode
        return Button {
            if settings.mode != mode {
                settings.mode = mode
                if mode != "mazaru" {
                    settings.details = MazaruDetails()
                }
            }
        } label: {
            VStack(spacing: 6) {
                Image(systemName: mode == "mazaru" ? "person.2.fill" : "moon.zzz.fill")
                    .font(.title2)
                    .foregroundStyle(accent)
                Text(title).font(.subheadline.weight(.black))
                Text(subtitle)
                    .font(.caption2)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(MazareTheme.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(active ? accent.opacity(0.12) : MazareTheme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(active ? accent.opacity(0.5) : Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption2.weight(.heavy))
            .tracking(1.2)
            .foregroundStyle(MazareTheme.muted)
    }

    private func headcountPicker(label: String, value: Int?, onPick: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.caption.weight(.bold))
            FlexibleChipRow {
                ForEach(MazaruPicklists.headcounts, id: \.self) { n in
                    let active = value == n
                    Button {
                        onPick(n)
                    } label: {
                        Text("\(n)人\(n == 10 ? "+" : "")")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(active ? MazareTheme.accent.opacity(0.2) : MazareTheme.card))
                            .overlay(Capsule().stroke(active ? MazareTheme.accent.opacity(0.55) : Color.white.opacity(0.1)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func genderCountPicker(
        label: String,
        men: Int?,
        women: Int?,
        onUpdate: @escaping (Int?, Int?) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(label).font(.caption.weight(.bold))
            genderCountRow(title: "男性", value: men) { next in
                onUpdate(next, women)
            }
            genderCountRow(title: "女性", value: women) { next in
                onUpdate(men, next)
            }
        }
    }

    private func genderCountRow(
        title: String,
        value: Int?,
        onPick: @escaping (Int?) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(MazareTheme.muted)
            FlexibleChipRow {
                ForEach(0 ... 10, id: \.self) { n in
                    let active = value == n
                    Button {
                        onPick(active ? nil : n)
                    } label: {
                        Text("\(n)人")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(active ? MazareTheme.accent.opacity(0.2) : MazareTheme.card))
                            .overlay(Capsule().stroke(active ? MazareTheme.accent.opacity(0.55) : Color.white.opacity(0.1)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func toggleHeadcount(_ current: Int?, _ next: Int) -> Int? {
        current == next ? nil : next
    }

    private func toggleString(_ current: String?, _ next: String) -> String? {
        current == next ? nil : next
    }
}

private struct FlexibleChipRow<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        FlowLayout(spacing: 8) {
            content()
        }
    }
}

private struct FlowChipRow: View {
    let options: [String]
    let selected: String?
    let onTap: (String) -> Void

    var body: some View {
        FlexibleChipRow {
            ForEach(options, id: \.self) { label in
                let active = selected == label
                Button {
                    onTap(label)
                } label: {
                    Text(label)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(active ? MazareTheme.accent.opacity(0.2) : MazareTheme.card))
                        .overlay(Capsule().stroke(active ? MazareTheme.accent.opacity(0.55) : Color.white.opacity(0.1)))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}