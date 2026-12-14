import Foundation

/// One food record reduced to what the nutrition history needs.
public struct IntakeRecord: Sendable, Hashable {
    public let date: Date
    public let name: String
    public let kcal: Double
    public let proteinG: Double
    public let carbsG: Double
    public let fatG: Double

    public init(date: Date, name: String, kcal: Double, proteinG: Double, carbsG: Double, fatG: Double) {
        self.date = date
        self.name = name
        self.kcal = kcal
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
    }
}

/// Totals of one logged day.
public struct DayTotals: Sendable, Hashable {
    public let day: Date
    public let kcal: Double
    public let proteinG: Double
    public let carbsG: Double
    public let fatG: Double
}

/// Mean daily totals over a day, week or month (logged days only).
public struct IntakeBucket: Sendable, Hashable {
    public let start: Date
    public let meanKcal: Double
    public let meanProteinG: Double
    public let meanCarbsG: Double
    public let meanFatG: Double
    public let loggedDays: Int
}

public struct FoodFrequency: Sendable, Hashable {
    public let name: String
    public let count: Int
    public let totalKcal: Double
}

/// Nutrition history aggregates. A day exists only when it has records, so unlogged days never
/// dilute a mean. Invalid records (non-finite or negative values) are ignored.
public enum NutritionHistory {
    public enum Granularity: Sendable { case day, week, month }

    /// Fraction of target a day may deviate and still count as on target.
    public static let adherenceTolerance = 0.10

    public static func dayTotals(_ records: [IntakeRecord], calendar: Calendar = .current) -> [DayTotals] {
        var sums: [Date: (Double, Double, Double, Double)] = [:]
        for r in records where [r.kcal, r.proteinG, r.carbsG, r.fatG].allSatisfy({ $0.isFinite && $0 >= 0 }) {
            let day = calendar.startOfDay(for: r.date)
            let old = sums[day] ?? (0, 0, 0, 0)
            sums[day] = (old.0 + r.kcal, old.1 + r.proteinG, old.2 + r.carbsG, old.3 + r.fatG)
        }
        return sums.map { DayTotals(day: $0.key, kcal: $0.value.0, proteinG: $0.value.1, carbsG: $0.value.2, fatG: $0.value.3) }
            .sorted { $0.day < $1.day }
    }

    /// Buckets by day, week (calendar's first weekday) or month, oldest first.
    public static func buckets(_ days: [DayTotals], by granularity: Granularity, calendar: Calendar = .current) -> [IntakeBucket] {
        func start(of day: Date) -> Date {
            switch granularity {
            case .day: return calendar.startOfDay(for: day)
            case .week: return calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? day
            case .month: return calendar.dateInterval(of: .month, for: day)?.start ?? day
            }
        }
        return Dictionary(grouping: days, by: { start(of: $0.day) }).map { key, group in
            let n = Double(group.count)
            return IntakeBucket(
                start: key,
                meanKcal: group.map(\.kcal).reduce(0, +) / n,
                meanProteinG: group.map(\.proteinG).reduce(0, +) / n,
                meanCarbsG: group.map(\.carbsG).reduce(0, +) / n,
                meanFatG: group.map(\.fatG).reduce(0, +) / n,
                loggedDays: group.count
            )
        }.sorted { $0.start < $1.start }
    }

    /// Mean over all logged days, nil when there are none.
    public static func average(_ days: [DayTotals]) -> IntakeBucket? {
        guard let first = days.first else { return nil }
        let n = Double(days.count)
        return IntakeBucket(
            start: first.day,
            meanKcal: days.map(\.kcal).reduce(0, +) / n,
            meanProteinG: days.map(\.proteinG).reduce(0, +) / n,
            meanCarbsG: days.map(\.carbsG).reduce(0, +) / n,
            meanFatG: days.map(\.fatG).reduce(0, +) / n,
            loggedDays: days.count
        )
    }

    /// Share (0...1) of logged days within `adherenceTolerance` of the target. Nil without a target or days.
    public static func adherence(_ days: [DayTotals], targetKcal: Double) -> Double? {
        guard targetKcal > 0, !days.isEmpty else { return nil }
        let hits = days.filter { abs($0.kcal - targetKcal) <= targetKcal * adherenceTolerance }.count
        return Double(hits) / Double(days.count)
    }

    /// Most logged foods by number of entries (ties: more kcal first, then name).
    public static func topFoods(_ records: [IntakeRecord], limit: Int = 5) -> [FoodFrequency] {
        var map: [String: (Int, Double)] = [:]
        for r in records where r.kcal.isFinite && r.kcal >= 0 && !r.name.isEmpty {
            let old = map[r.name] ?? (0, 0)
            map[r.name] = (old.0 + 1, old.1 + r.kcal)
        }
        return map.map { FoodFrequency(name: $0.key, count: $0.value.0, totalKcal: $0.value.1) }
            .sorted { ($0.count, $0.totalKcal, $1.name) > ($1.count, $1.totalKcal, $0.name) }
            .prefix(max(limit, 0)).map { $0 }
    }
}

/// One finished workout reduced to what the workout stats need.
public struct WorkoutRecord: Sendable, Hashable {
    public let start: Date
    public let durationSeconds: Double
    public let volumeKg: Double

    public init(start: Date, durationSeconds: Double, volumeKg: Double) {
        self.start = start
        self.durationSeconds = durationSeconds
        self.volumeKg = volumeKg
    }
}

public struct WeekVolume: Sendable, Hashable {
    public let weekStart: Date
    public let volumeKg: Double
    public let sessions: Int
}

public enum WorkoutStats {
    /// Volume and session count per calendar week, oldest first; weeks without sessions are omitted.
    public static func weekly(_ workouts: [WorkoutRecord], calendar: Calendar = .current) -> [WeekVolume] {
        Dictionary(grouping: workouts) { calendar.dateInterval(of: .weekOfYear, for: $0.start)?.start ?? $0.start }
            .map { WeekVolume(weekStart: $0.key, volumeKg: $0.value.map(\.volumeKg).reduce(0, +), sessions: $0.value.count) }
            .sorted { $0.weekStart < $1.weekStart }
    }

    /// Consecutive weeks with at least one session, ending this week, or last week while this
    /// week has none yet (so the streak survives until the week is over).
    public static func streakWeeks(_ workouts: [WorkoutRecord], now: Date, calendar: Calendar = .current) -> Int {
        let weeks = Set(weekly(workouts, calendar: calendar).map(\.weekStart))
        guard var cursor = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return 0 }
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

    public static func totalSeconds(_ workouts: [WorkoutRecord]) -> Double {
        workouts.map(\.durationSeconds).filter { $0.isFinite && $0 > 0 }.reduce(0, +)
    }

    /// Mean sessions per week over the weeks from the first workout to `now` (at least one week).
    public static func sessionsPerWeek(_ workouts: [WorkoutRecord], now: Date) -> Double {
        guard let first = workouts.map(\.start).min() else { return 0 }
        let weeks = max(now.timeIntervalSince(first) / (7 * 86_400), 1)
        return Double(workouts.count) / weeks
    }

    /// Share of each muscle in the weekly-set totals, largest first. Empty without sets.
    public static func distribution(_ sets: [String: Double]) -> [(muscle: String, share: Double)] {
        let total = sets.values.reduce(0, +)
        guard total > 0 else { return [] }
        return sets.filter { $0.value > 0 }.map { ($0.key, $0.value / total) }
            .sorted { ($0.1, $1.0) > ($1.1, $0.0) }
    }
}

public enum BMICategory: Sendable, Hashable { case underweight, normal, overweight, obese }

/// Goal projection from the trend weight.
public enum GoalProjection {
    public static func bmi(weightKg: Double, heightCm: Double) -> Double? {
        guard weightKg > 0, heightCm > 0, weightKg.isFinite, heightCm.isFinite else { return nil }
        let m = heightCm / 100
        return weightKg / (m * m)
    }

    public static func category(bmi: Double) -> BMICategory {
        switch bmi {
        case ..<18.5: .underweight
        case ..<25: .normal
        case ..<30: .overweight
        default: .obese
        }
    }

    /// Weeks until the target at the observed weekly rate (kg/week, signed). Nil when the rate is
    /// zero, points away from the target or the target is already reached; capped at 520 weeks.
    public static func weeksToTarget(currentKg: Double, targetKg: Double, weeklyRateKg: Double) -> Double? {
        let gap = targetKg - currentKg
        guard gap != 0, weeklyRateKg != 0, (gap > 0) == (weeklyRateKg > 0) else { return nil }
        let weeks = gap / weeklyRateKg
        return weeks <= 520 ? weeks : nil
    }

    /// Observed rate in kg/week from a trend change over `days` days.
    public static func weeklyRate(changeKg: Double, days: Int) -> Double? {
        days > 0 ? changeKg / Double(days) * 7 : nil
    }
}

public struct MeasurementPoint: Sendable, Hashable {
    public let date: Date
    public let value: Double

    public init(date: Date, value: Double) {
        self.date = date
        self.value = value
    }
}

public enum MeasurementStats {
    /// Latest value minus the first one on or after `since`; nil with fewer than two points there.
    public static func change(_ points: [MeasurementPoint], since: Date) -> Double? {
        let inWindow = points.filter { $0.date >= since }.sorted { $0.date < $1.date }
        guard inWindow.count >= 2, let first = inWindow.first, let last = inWindow.last else { return nil }
        return last.value - first.value
    }
}

/// Training load next to the weight trend, for the weekly check-in.
public struct TrainingLoad: Sendable, Equatable {
    public let sessions: Int
    public let volumeKg: Double
    /// Relative change of the last 7 days' volume against the mean of the 3 weeks before; nil without that baseline.
    public let volumeChange: Double?
    /// Weight is dropping while lifting volume fell clearly: the deficit may be too deep.
    public let deficitMayBeTooDeep: Bool

    /// shortcut: volume is the strength proxy (no per-lift e1RM trend); upgrade if it misfires on deloads.
    public static func make(
        workouts: [WorkoutRecord],
        trendChangeKg: Double?,
        now: Date
    ) -> TrainingLoad {
        let day: TimeInterval = 86_400
        let recent = workouts.filter { $0.start > now.addingTimeInterval(-7 * day) && $0.start <= now }
        let prior = workouts.filter { $0.start > now.addingTimeInterval(-28 * day) && $0.start <= now.addingTimeInterval(-7 * day) }
        let volume = recent.map(\.volumeKg).reduce(0, +)
        let priorMean = prior.map(\.volumeKg).reduce(0, +) / 3
        let change = priorMean > 0 ? volume / priorMean - 1 : nil
        let dropping = (trendChangeKg ?? 0) <= -0.25
        return TrainingLoad(
            sessions: recent.count,
            volumeKg: volume,
            volumeChange: change,
            deficitMayBeTooDeep: dropping && (change ?? 0) <= -0.15
        )
    }
}
