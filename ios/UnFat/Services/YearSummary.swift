import Foundation
import UnFatCore

/// Numbers behind the "Yıl özeti" screen. Pure: the view feeds it plain values.
struct YearSummary: Equatable {
    var year: Int
    var workouts = 0
    var volumeKg: Double = 0
    var trainingSeconds: Double = 0
    var loggedDays = 0
    /// Mean intake over the days that have at least one entry.
    var meanKcal: Double?
    /// Longest run of consecutive days with a food entry.
    var longestLoggingStreak = 0
    var startKg: Double?
    var endKg: Double?

    var weightChangeKg: Double? {
        guard let startKg, let endKg else { return nil }
        return endKg - startKg
    }

    var isEmpty: Bool { workouts == 0 && loggedDays == 0 && startKg == nil }

    /// `weights` and `kcalByDay` may hold other years; only `year` counts.
    /// shortcut: raw first/last weigh-in, not the smoothed trend; fine for a yearly headline.
    static func make(
        year: Int,
        workouts: [WorkoutRecord],
        weights: [(date: Date, kg: Double)],
        kcalByDay: [Date: Double],
        calendar: Calendar
    ) -> YearSummary {
        var summary = YearSummary(year: year)
        let inYear = { (date: Date) in calendar.component(.year, from: date) == year }

        let sessions = workouts.filter { inYear($0.start) }
        summary.workouts = sessions.count
        summary.volumeKg = sessions.reduce(0) { $0 + $1.volumeKg }
        summary.trainingSeconds = sessions.reduce(0) { $0 + $1.durationSeconds }

        let days = kcalByDay.filter { inYear($0.key) && $0.value > 0 }.keys.map { calendar.startOfDay(for: $0) }.sorted()
        summary.loggedDays = days.count
        if !days.isEmpty {
            summary.meanKcal = days.reduce(0) { $0 + (kcalByDay[$1] ?? 0) } / Double(days.count)
        }
        var run = 0
        var previous: Date?
        for day in days {
            if let previous, calendar.date(byAdding: .day, value: 1, to: previous) == day { run += 1 } else { run = 1 }
            summary.longestLoggingStreak = max(summary.longestLoggingStreak, run)
            previous = day
        }

        let sortedWeights = weights.filter { inYear($0.date) }.sorted { $0.date < $1.date }
        summary.startKg = sortedWeights.first?.kg
        summary.endKg = sortedWeights.last?.kg
        return summary
    }
}
