import Foundation

enum MazareDates {
    private static var jst: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return calendar
    }

    static func tonightInterestWindow(now: Date = .now) -> (start: Date, end: Date) {
        let parts = jst.dateComponents([.year, .month, .day, .hour], from: now)
        guard let year = parts.year, let month = parts.month, let day = parts.day, let hour = parts.hour else {
            return (now, now)
        }

        if hour >= 17 {
            let tomorrow = jst.date(byAdding: .day, value: 1, to: jstDate(year: year, month: month, day: day))!
            let t = jst.dateComponents([.year, .month, .day], from: tomorrow)
            return (
                jstDateTime(year: year, month: month, day: day, hour: 17),
                jstDateTime(year: t.year!, month: t.month!, day: t.day!, hour: 5)
            )
        }

        let yesterday = jst.date(byAdding: .day, value: -1, to: jstDate(year: year, month: month, day: day))!
        let y = jst.dateComponents([.year, .month, .day], from: yesterday)
        return (
            jstDateTime(year: y.year!, month: y.month!, day: y.day!, hour: 17),
            jstDateTime(year: year, month: month, day: day, hour: 5)
        )
    }

    private static func jstDate(year: Int, month: Int, day: Int) -> Date {
        jst.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private static func jstDateTime(year: Int, month: Int, day: Int, hour: Int) -> Date {
        jst.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: 0))!
    }

    static func jstDayComponents(from date: Date) -> (year: Int, month: Int, day: Int) {
        let c = jst.dateComponents([.year, .month, .day], from: date)
        return (c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func dayKeyJST(from date: Date) -> String {
        let p = jstDayComponents(from: date)
        return String(format: "%d-%02d-%02d", p.year, p.month, p.day)
    }

    static func parseISO(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let f1 = ISO8601DateFormatter()
        f1.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f1.date(from: raw) { return d }
        let f2 = ISO8601DateFormatter()
        f2.formatOptions = [.withInternetDateTime]
        if let d = f2.date(from: raw) { return d }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "Asia/Tokyo")
        df.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
        return df.date(from: raw)
    }

    static func calendarMonthMeta(now: Date = .now) -> (year: Int, month: Int, startWeekday: Int, daysInMonth: Int) {
        let p = jstDayComponents(from: now)
        guard let first = jst.date(from: DateComponents(year: p.year, month: p.month, day: 1)),
              let range = jst.range(of: .day, in: .month, for: first) else {
            return (p.year, p.month, 0, 30)
        }
        let weekday = jst.component(.weekday, from: first)
        let startWeekday = weekday - 1
        return (p.year, p.month, startWeekday, range.count)
    }

    /// posted_at が今夜の時間帯（JST 17:00〜翌6:00）に入るか
    static func isPostedTonightJST(iso: String?, now: Date = .now) -> Bool {
        guard let iso, let posted = parseISO(iso) else { return false }
        let window = tonightPostWindow(now: now)
        let t = posted.timeIntervalSince1970
        return t >= window.start.timeIntervalSince1970 && t < window.end.timeIntervalSince1970
    }

  private static func tonightPostWindow(now: Date) -> (start: Date, end: Date) {
        let parts = jstDayComponents(from: now)
        let hour = jst.component(.hour, from: now)
        if hour >= 17 {
            let tomorrow = jst.date(byAdding: .day, value: 1, to: jstDate(year: parts.year, month: parts.month, day: parts.day))!
            let t = jstDayComponents(from: tomorrow)
            return (
                jstDateTime(year: parts.year, month: parts.month, day: parts.day, hour: 17),
                jstDateTime(year: t.year, month: t.month, day: t.day, hour: 6)
            )
        }
        if hour < 6 {
            let yesterday = jst.date(byAdding: .day, value: -1, to: jstDate(year: parts.year, month: parts.month, day: parts.day))!
            let y = jstDayComponents(from: yesterday)
            return (
                jstDateTime(year: y.year, month: y.month, day: y.day, hour: 17),
                jstDateTime(year: parts.year, month: parts.month, day: parts.day, hour: 6)
            )
        }
        let tomorrow = jst.date(byAdding: .day, value: 1, to: jstDate(year: parts.year, month: parts.month, day: parts.day))!
        let t = jstDayComponents(from: tomorrow)
        return (
            jstDateTime(year: parts.year, month: parts.month, day: parts.day, hour: 17),
            jstDateTime(year: t.year, month: t.month, day: t.day, hour: 6)
        )
    }

    static func isInCurrentMonthJST(iso: String?, now: Date = .now) -> Bool {
        guard let iso, let date = parseISO(iso) else { return false }
        let a = jstDayComponents(from: date)
        let b = jstDayComponents(from: now)
        return a.year == b.year && a.month == b.month
    }
}