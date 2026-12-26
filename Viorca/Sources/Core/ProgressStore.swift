import Foundation

/// Offline favorites, mastery scores, daily timer and practice streak — port of Android `ProgressStore.java`.
final class ProgressStore: ObservableObject {
    static let masteryThreshold = 85

    private let defaults = UserDefaults.standard
    private let prefixFav = "viorca_fav:"
    private let prefixBest = "viorca_best:"
    private let keyTodayDate = "viorca_today_date"
    private let keyTodaySec = "viorca_today_sec"
    private let keyTotalSec = "viorca_total_sec"
    private let keyStreak = "viorca_streak_days"
    private let keyLastDay = "viorca_last_day"

    @Published private(set) var revision = 0

    func isFavorite(_ title: String) -> Bool {
        guard !title.isEmpty else { return false }
        return defaults.bool(forKey: prefixFav + title)
    }

    @discardableResult
    func toggleFavorite(_ title: String) -> Bool {
        guard !title.isEmpty else { return false }
        let next = !isFavorite(title)
        if next {
            defaults.set(true, forKey: prefixFav + title)
        } else {
            defaults.removeObject(forKey: prefixFav + title)
        }
        revision += 1
        return next
    }

    func favoriteCount(in songs: [ScoreItem]) -> Int {
        songs.reduce(0) { $0 + (isFavorite($1.title) ? 1 : 0) }
    }

    func bestPercent(_ title: String) -> Int {
        guard !title.isEmpty, defaults.object(forKey: prefixBest + title) != nil else { return -1 }
        return defaults.integer(forKey: prefixBest + title)
    }

    func isMastered(_ title: String) -> Bool {
        bestPercent(title) >= Self.masteryThreshold
    }

    func masteredCount(in songs: [ScoreItem]) -> Int {
        songs.reduce(0) { $0 + (isMastered($1.title) ? 1 : 0) }
    }

    func recordResult(_ title: String, percent: Int) {
        guard !title.isEmpty else { return }
        let clamped = max(0, min(100, percent))
        if clamped > bestPercent(title) {
            defaults.set(clamped, forKey: prefixBest + title)
            revision += 1
        }
    }

    func addPracticeSeconds(_ seconds: Int) {
        guard seconds >= 3 else { return }
        let today = dayKey(Date())
        let yesterday = dayKey(Date().addingTimeInterval(-86_400))
        let savedDate = defaults.string(forKey: keyTodayDate) ?? ""
        var todaySec = savedDate == today ? defaults.integer(forKey: keyTodaySec) : 0
        todaySec += seconds

        let lastDay = defaults.string(forKey: keyLastDay) ?? ""
        var streak = defaults.integer(forKey: keyStreak)
        if today == lastDay {
            streak = max(1, streak)
        } else if yesterday == lastDay {
            streak = max(1, streak) + 1
        } else {
            streak = 1
        }
        let totalSec = defaults.integer(forKey: keyTotalSec) + seconds

        defaults.set(today, forKey: keyTodayDate)
        defaults.set(todaySec, forKey: keyTodaySec)
        defaults.set(totalSec, forKey: keyTotalSec)
        defaults.set(today, forKey: keyLastDay)
        defaults.set(streak, forKey: keyStreak)
        revision += 1
    }

    var todayMinutes: Int {
        guard defaults.string(forKey: keyTodayDate) == dayKey(Date()) else { return 0 }
        let sec = defaults.integer(forKey: keyTodaySec)
        return sec > 0 ? max(1, Int((Double(sec) / 60.0).rounded())) : 0
    }

    var totalMinutes: Int {
        let sec = max(defaults.integer(forKey: keyTotalSec), defaults.integer(forKey: keyTodaySec))
        return sec > 0 ? max(1, Int((Double(sec) / 60.0).rounded())) : 0
    }

    var streakDays: Int {
        let today = dayKey(Date())
        let yesterday = dayKey(Date().addingTimeInterval(-86_400))
        let lastDay = defaults.string(forKey: keyLastDay) ?? ""
        if lastDay == today || lastDay == yesterday {
            return defaults.integer(forKey: keyStreak)
        }
        return 0
    }

    private func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}
