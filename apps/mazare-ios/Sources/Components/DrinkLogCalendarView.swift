import SwiftUI

private struct DrinkLogDaySelection: Identifiable {
    let id: String
    let label: String
    let posts: [VibePost]
}

struct DrinkLogCalendarView: View {
    let posts: [VibePost]
    @State private var viewYear: Int
    @State private var viewMonth: Int
    @State private var selection: DrinkLogDaySelection?
    @State private var reelPresentation: VibePostReelPresentation?

    private let weekLabels = ["日", "月", "火", "水", "木", "金", "土"]

    init(posts: [VibePost]) {
        self.posts = posts
        let p = MazareDates.jstDayComponents(from: .now)
        _viewYear = State(initialValue: p.year)
        _viewMonth = State(initialValue: p.month)
    }

    var body: some View {
        let meta = DrinkLogStatsLogic.calendarMonthMeta(year: viewYear, month: viewMonth)
        let monthPosts = posts.filter { post in
            guard let iso = post.postedAt, let date = MazareDates.parseISO(iso) else { return false }
            let p = MazareDates.jstDayComponents(from: date)
            return p.year == viewYear && p.month == viewMonth
        }
        let byDay = DrinkLogStatsLogic.groupPostsByDayJST(posts: monthPosts)
        let monthStats = DrinkLogStatsLogic.computeMonthStats(posts: posts, year: viewYear, month: viewMonth)
        let monthLabel = "\(viewYear)年\(viewMonth)月"

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button { shiftMonth(-1) } label: {
                    Image(systemName: "chevron.left")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(MazareTheme.muted)
                Text(monthLabel)
                    .font(.subheadline.weight(.black))
                Button { shiftMonth(1) } label: {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(MazareTheme.muted)
            }
            .frame(maxWidth: .infinity)

            Text("投稿 \(monthStats.postCount)件・\(monthStats.uniqueShopCount)店・\(monthStats.activeDays)日外出")
                .font(.caption.weight(.bold))
                .foregroundStyle(Color(red: 0, green: 232 / 255, blue: 122 / 255))
                .frame(maxWidth: .infinity)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(weekLabels, id: \.self) { w in
                    Text(w)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(MazareTheme.muted)
                        .frame(maxWidth: .infinity)
                }
            }

            let cells = calendarCells(startWeekday: meta.startWeekday, daysInMonth: meta.daysInMonth)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        dayCell(day: day, count: countForDay(day: day, byDay: byDay)) {
                            openDay(day: day, byDay: byDay)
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
                            PostListCard(post: post) {
                                reelPresentation = VibePostReelPresentation(
                                    posts: item.posts,
                                    startPostId: post.id
                                )
                            }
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
        .fullScreenCover(item: $reelPresentation) { presentation in
            VibePostReelViewer(posts: presentation.posts, startPostId: presentation.startPostId)
        }
    }

    private func shiftMonth(_ delta: Int) {
        var m = viewMonth + delta
        var y = viewYear
        if m < 1 { m = 12; y -= 1 }
        if m > 12 { m = 1; y += 1 }
        viewYear = y
        viewMonth = m
    }

    private func calendarCells(startWeekday: Int, daysInMonth: Int) -> [Int?] {
        var cells: [Int?] = Array(repeating: nil, count: startWeekday)
        cells += (1 ... daysInMonth).map(Optional.some)
        return cells
    }

    private func dayKey(day: Int) -> String {
        String(format: "%d-%02d-%02d", viewYear, viewMonth, day)
    }

    private func countForDay(day: Int, byDay: [String: [VibePost]]) -> Int {
        byDay[dayKey(day: day)]?.count ?? 0
    }

    private func openDay(day: Int, byDay: [String: [VibePost]]) {
        let key = dayKey(day: day)
        guard let list = byDay[key], !list.isEmpty else { return }
        selection = DrinkLogDaySelection(
            id: key,
            label: "\(viewMonth)月\(day)日の投稿",
            posts: list
        )
    }

    @ViewBuilder
    private func dayCell(day: Int, count: Int, action: @escaping () -> Void) -> some View {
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