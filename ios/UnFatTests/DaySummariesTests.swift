import Foundation
import SwiftData
import Testing
@testable import UnFat

@Suite("Day summaries")
@MainActor
struct DaySummariesTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private func entry(kcal: Double, at date: Date) -> FoodEntry {
        FoodEntry.quickAdd(name: "x", kcal: kcal, loggedAt: date)
    }

    @Test func defaultMealFollowsHour() {
        let expected: [(Int, Meal)] = [(3, .snack), (8, .breakfast), (13, .lunch), (16, .snack), (19, .dinner), (23, .snack)]
        for (hour, meal) in expected {
            #expect(Meal.defaultMeal(for: date(6, hour), calendar: calendar) == meal)
        }
    }

    @Test func overrideWinsOverTime() {
        let item = entry(kcal: 100, at: date(6, 8))
        item.mealRaw = Meal.dinner.rawValue
        #expect(item.meal == .dinner)
        item.mealRaw = "bogus"
        #expect(item.meal == Meal.defaultMeal(for: item.loggedAt))
    }

    @Test func groupsByMealInMealOrderWithTotals() {
        let items = [entry(kcal: 700, at: date(6, 19)), entry(kcal: 200, at: date(6, 8)), entry(kcal: 300, at: date(6, 9))]
        items[0].mealRaw = Meal.dinner.rawValue
        items[1].mealRaw = Meal.breakfast.rawValue
        items[2].mealRaw = Meal.breakfast.rawValue
        let groups = DaySummaries.groupByMeal(items)
        #expect(groups.map(\.meal) == [.breakfast, .dinner])
        #expect(groups.map(\.totals.kcal) == [500, 700])
    }

    @Test func weeklySummaryAveragesLoggedDaysOnly() {
        let now = date(10, 12)
        let items = [
            entry(kcal: 2000, at: date(10, 9)),
            entry(kcal: 1000, at: date(9, 9)),
            entry(kcal: 1000, at: date(9, 12)),
            entry(kcal: 5000, at: date(1, 9)), // outside the 7-day window
        ]
        let week = DaySummaries.weekly(
            entries: items,
            sessionDates: [date(8, 18), date(2, 18)],
            targetKcal: 2000,
            now: now,
            calendar: calendar
        )
        #expect(week.loggedDays == 2)
        #expect(week.averageKcal == 2000)
        #expect(week.onTargetDays == 2)
        #expect(week.sessions == 1)
    }

    @Test func weeklySummaryWithoutDataIsEmpty() {
        let week = DaySummaries.weekly(entries: [], sessionDates: [], targetKcal: 0, now: date(10, 12), calendar: calendar)
        #expect(week.averageKcal == nil)
        #expect(week.loggedDays == 0)
    }

    @Test func waterAddsPerDayAndNeverGoesNegative() throws {
        let container = try ModelContainerFactory.makeInMemory()
        let context = container.mainContext
        try WaterService.add(ml: 250, to: date(6, 9), in: context, calendar: calendar)
        try WaterService.add(ml: 250, to: date(6, 20), in: context, calendar: calendar)
        try WaterService.add(ml: -1000, to: date(7, 9), in: context, calendar: calendar)
        let days = try context.fetch(FetchDescriptor<WaterDay>(sortBy: [SortDescriptor(\.day)]))
        #expect(days.map(\.ml) == [500, 0])
    }
}
