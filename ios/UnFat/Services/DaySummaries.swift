import Foundation
import SwiftData

/// Entries of one day grouped by meal, in meal order; empty meals are left out.
struct MealGroup: Identifiable {
    let meal: Meal
    let entries: [FoodEntry]
    let totals: DayTotals
    var id: Meal { meal }
}

/// Last-7-days numbers for the Today summary card.
struct WeeklySummary: Equatable {
    /// Average kcal over the days that have at least one entry; nil when none.
    var averageKcal: Double?
    var loggedDays: Int
    /// Logged days within ±10 % of the target (0 when there is no target).
    var onTargetDays: Int
    var sessions: Int
}

enum DaySummaries {
    static func groupByMeal(_ entries: [FoodEntry]) -> [MealGroup] {
        Meal.allCases.compactMap { meal in
            let items = entries.filter { $0.meal == meal }
            return items.isEmpty ? nil : MealGroup(meal: meal, entries: items, totals: FoodLogService.totals(of: items))
        }
    }

    /// The 7 calendar days ending today (inclusive).
    static func weekly(
        entries: [FoodEntry],
        sessionDates: [Date],
        targetKcal: Double,
        trainingBonusKcal: Double = 0,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> WeeklySummary {
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        let end = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let kcalByDay = Dictionary(grouping: entries.filter { $0.loggedAt >= start && $0.loggedAt < end }) {
            calendar.startOfDay(for: $0.loggedAt)
        }.mapValues { $0.reduce(0) { $0 + $1.kcal } }
        let total = kcalByDay.values.reduce(0, +)
        let trainedDays = Set(sessionDates.map { calendar.startOfDay(for: $0) })
        let onTarget = targetKcal > 0 ? kcalByDay.filter { day, kcal in
            let target = targetKcal + (trainedDays.contains(day) ? max(0, trainingBonusKcal) : 0)
            return abs(kcal - target) <= target * 0.1
        }.count : 0
        return WeeklySummary(
            averageKcal: kcalByDay.isEmpty ? nil : total / Double(kcalByDay.count),
            loggedDays: kcalByDay.count,
            onTargetDays: onTarget,
            sessions: sessionDates.filter { $0 >= start && $0 < end }.count
        )
    }
}

/// Daily water intake; one `WaterDay` per calendar day.
enum WaterService {
    static let goalKey = "waterGoalMl"
    static let glassKey = "waterGlassMl"
    static let defaultGoalMl = 2500
    static let defaultGlassMl = 250

    /// Adds `ml` (negative removes) to the day's total, never below 0.
    static func add(ml: Int, to day: Date = .now, in context: ModelContext, calendar: Calendar = .current) throws {
        let start = calendar.startOfDay(for: day)
        let existing = try context.fetch(FetchDescriptor<WaterDay>(predicate: #Predicate { $0.day == start })).first
        let record = existing ?? WaterDay(day: start)
        if existing == nil { context.insert(record) }
        record.ml = max(0, record.ml + ml)
        try context.save()
    }
}
