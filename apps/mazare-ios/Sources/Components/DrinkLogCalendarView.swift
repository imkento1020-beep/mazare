import SwiftUI

private struct DrinkLogDaySelection: Identifiable {
    let id: String
    let label: String
    let posts: [VibePost]
}

struct DrinkLogCalendarView: View {
    let posts: [VibePost]
    @State private var selection: DrinkLogDaySelection?

    private let weekLabels = ["日", "月", "火", "水", "木", "金", "土"]

    var body: some View {
        let meta = MazareDates.calendarMonthMeta()
        let byDay = DrinkLogStatsLogic.groupPostsByDayJST(posts: posts)
        let monthLabel = "\(meta.year)年\(meta.month)月"
        let monthPrefix = String(format: "%d-%02d", meta.year, meta.month)
        let activeDaysThisMonth = byDay.keys.filter { $0.hasPrefix(monthPrefix) }.count

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(monthLabel)
                    .font(.subheadline.weight(.black))
                Spacer()
                Text("今月\(activeDaysThisMonth)日飲みに行った")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color(red: 0, green: 232 / 255, blue: 122 / 255))
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(weekLabels, id: \.self) { w in
                    Text(w)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(MazareTheme.muted)
                        .frame(maxWidth: .infinity)
                }
            }

            let cells = calendarCells(year: meta.year, month: meta.month, startWeekday: meta.startWeekday, daysInMonth: meta.daysInMonth)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        dayCell(day: day, year: meta.year, month: meta.month, count: countForDay(day: day, year: meta.year, month: meta.month, byDay: byDay)) {
                            openDay(day: day, year: meta.year, month: meta.month, byDay: byDay)
                        }
                    } else {
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                    }
                }
            }
        }
        .padding(14)
        .background(MazareTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .sheet(item: $selection) { item in
            NavigationStack {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(item.posts) { post in
                            PostListCard(post: post)
                        }
                    }
                    .padding()
                }
                .background(MazareTheme.background)
                .navigationTitle(item.label)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("閉じる") { selection = nil }
                    }
                }
            }
        }
    }

    private func calendarCells(year: Int, month: Int, startWeekday: Int, daysInMonth: Int) -> [Int?] {
        var cells: [Int?] = Array(repeating: nil, count: startWeekday)
        cells += (1 ... daysInMonth).map(Optional.some)
        return cells
    }

    private func dayKey(day: Int, year: Int, month: Int) -> String {
        String(format: "%d-%02d-%02d", year, month, day)
    }

    private func countForDay(day: Int, year: Int, month: Int, byDay: [String: [VibePost]]) -> Int {
        byDay[dayKey(day: day, year: year, month: month)]?.count ?? 0
    }

    private func openDay(day: Int, year: Int, month: Int, byDay: [String: [VibePost]]) {
        let key = dayKey(day: day, year: year, month: month)
        guard let list = byDay[key], !list.isEmpty else { return }
        selection = DrinkLogDaySelection(
            id: key,
            label: "\(month)月\(day)日の投稿",
            posts: list
        )
    }

    @ViewBuilder
    private func dayCell(day: Int, year: Int, month: Int, count: Int, action: @escaping () -> Void) -> some View {
        let bg: Color = {
            switch count {
            case 0: return Color.white.opacity(0.06)
            case 1: return MazareTheme.accent.opacity(0.35)
            case 2: return MazareTheme.accent.opacity(0.55)
            default: return MazareTheme.accent
            }
        }()

        Button(action: action) {
            VStack(spacing: 2) {
                Text("\(day)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(count > 0 ? Color.white : MazareTheme.muted)
                if count > 0 {
                    Circle()
                        .fill(Color.white.opacity(0.9))
                        .frame(width: 4, height: 4)
                }
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background(bg)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                if count > 0 {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(MazareTheme.accent.opacity(0.4), lineWidth: 1)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(count == 0)
    }
}