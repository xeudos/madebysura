import Foundation

/// A positive moment to show after a session: a record, a streak, a milestone.
struct Celebration: Identifiable, Equatable {
    enum Kind: String { case record, streak, goal, milestone, first }
    let id: String
    let kind: Kind
    let icon: String
    let title: String
    let detail: String
}

/// Works out records, streaks and milestones from the log. Pure, so it is easy to test.
enum Achievements {
    static let sessionMilestones = [1, 5, 10, 25, 50, 75, 100, 150, 200, 300, 500]
    static let volumeMilestones: [Double] = [10_000, 25_000, 50_000, 100_000, 250_000, 500_000, 1_000_000]

    static var calendar: Calendar = {
        var c = Calendar(identifier: .iso8601)
        c.timeZone = .current
        return c
    }()

    static func weekStart(_ date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    static func activeDays(_ logs: [SessionLog], now: Date = Date()) -> Set<Date> {
        let start = weekStart(now)
        return Set(logs.filter { $0.date >= start && $0.date <= now }
            .map { calendar.startOfDay(for: $0.date) })
    }

    static func sessionsThisWeek(_ logs: [SessionLog], now: Date = Date()) -> Int {
        let start = weekStart(now)
        return logs.filter { $0.date >= start && $0.date <= now.addingTimeInterval(1) }.count
    }

    /// Weeks in a row with at least one session, counting back from this week
    /// (or from last week, if you have not trained yet this week).
    static func weekStreak(_ logs: [SessionLog], now: Date = Date()) -> Int {
        let weeks = Set(logs.map { weekStart($0.date) })
        var cursor = weekStart(now)
        if !weeks.contains(cursor) {
            guard let previous = calendar.date(byAdding: .weekOfYear, value: -1, to: cursor) else { return 0 }
            cursor = previous
        }
        var streak = 0
        while weeks.contains(cursor) {
            streak += 1
            guard let previous = calendar.date(byAdding: .weekOfYear, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return streak
    }

    /// Best weight ever per exercise name (lower-cased), rehab and assisted work left out.
    static func bests(_ logs: [SessionLog]) -> [String: Double] {
        var result: [String: Double] = [:]
        for log in logs where log.kind == .gym {
            for entry in log.exercises where !entry.isRehab && entry.kind != .assist && entry.kind != .bodyweight {
                let key = entry.name.lowercased()
                result[key] = max(result[key] ?? 0, entry.topWeight)
            }
        }
        return result
    }

    static func totalVolume(_ logs: [SessionLog]) -> Double { logs.reduce(0) { $0 + $1.volume } }

    static func personalRecords(in log: SessionLog, before previous: [SessionLog]) -> [Celebration] {
        guard log.kind == .gym else { return [] }
        let old = bests(previous)
        return log.exercises.compactMap { entry in
            guard !entry.isRehab, entry.kind != .assist, entry.kind != .bodyweight,
                  let best = old[entry.name.lowercased()], entry.topWeight > best else { return nil }
            return Celebration(id: "pr-\(entry.name)", kind: .record, icon: "trophy.fill",
                               title: "New record · \(entry.name)",
                               detail: "\(entry.kind.format(entry.topWeight)), up from \(formatKg(best)) kg")
        }
    }

    /// Everything worth celebrating once `log` is added to `previous`.
    static func celebrations(for log: SessionLog, previous: [SessionLog], weeklyGoal: Int, now: Date = Date()) -> [Celebration] {
        var result = personalRecords(in: log, before: previous)
        let all = previous + [log]

        let count = all.filter { $0.kind == log.kind }.count
        let activity: String
        switch log.kind {
        case .gym: activity = "gym session"
        case .run: activity = "run"
        case .bouldering: activity = "bouldering session"
        case .timer: activity = "timer session"
        }
        if count == 1 {
            result.append(Celebration(id: "first-\(log.kind.rawValue)", kind: .first, icon: "sparkles",
                                      title: "First \(activity) logged",
                                      detail: "Every streak starts with one."))
        } else if sessionMilestones.contains(count) {
            result.append(Celebration(id: "count-\(count)", kind: .milestone, icon: "star.circle.fill",
                                      title: "\(count) \(activity)s",
                                      detail: "That's \(count) times you showed up."))
        }

        let thisWeek = sessionsThisWeek(all, now: now)
        if weeklyGoal > 0 && thisWeek == weeklyGoal && sessionsThisWeek(previous, now: now) < weeklyGoal {
            result.append(Celebration(id: "goal", kind: .goal, icon: "target",
                                      title: "Weekly goal reached",
                                      detail: "\(weeklyGoal) of \(weeklyGoal) sessions this week."))
        }

        let streak = weekStreak(all, now: now)
        let firstThisWeek = sessionsThisWeek(previous, now: now) == 0
        if streak >= 2 && firstThisWeek && thisWeek > 0 {
            result.append(Celebration(id: "streak", kind: .streak, icon: "flame.fill",
                                      title: "\(streak) weeks in a row",
                                      detail: "Your streak keeps going."))
        }

        let before = totalVolume(previous)
        let after = before + log.volume
        if let crossed = volumeMilestones.last(where: { before < $0 && after >= $0 }) {
            result.append(Celebration(id: "volume", kind: .milestone, icon: "scalemass.fill",
                                      title: "\(formatThousands(crossed)) kg lifted in total",
                                      detail: "Every set counts."))
        }
        return result
    }

    static let cheers = ["Strong work!", "That's how it's done.", "Nice session!", "You showed up. That's the win.",
                         "Another one in the books.", "Well done!", "Solid work today."]

    static func cheer(_ seed: Int) -> String { cheers[abs(seed) % cheers.count] }
}

func formatThousands(_ value: Double) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.groupingSeparator = "."
    formatter.maximumFractionDigits = 0
    return formatter.string(from: NSNumber(value: value)) ?? String(Int(value))
}
