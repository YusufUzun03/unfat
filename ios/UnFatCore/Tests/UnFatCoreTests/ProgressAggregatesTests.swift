import Foundation
import Testing
@testable import UnFatCore

@Suite("Progress aggregates")
struct ProgressAggregatesTests {
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }
    private func date(_ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        cal.date(from: DateComponents(timeZone: cal.timeZone, year: 2026, month: m, day: d, hour: h))!
    }
    private func rec(_ m: Int, _ d: Int, _ name: String, _ kcal: Double, p: Double = 0, c: Double = 0, f: Double = 0) -> IntakeRecord {
        IntakeRecord(date: date(m, d), name: name, kcal: kcal, proteinG: p, carbsG: c, fatG: f)
    }

    @Test func dayTotalsSumAndSkipInvalid() {
        let days = NutritionHistory.dayTotals([
            rec(3, 2, "a", 300, p: 10), rec(3, 2, "b", 200, p: 5), rec(3, 3, "c", 500),
            rec(3, 3, "bad", -1), rec(3, 4, "nan", .nan),
        ], calendar: cal)
        #expect(days.map(\.kcal) == [500, 500])
        #expect(days[0].proteinG == 15)
    }

    @Test func weeklyAndMonthlyBucketsAverageLoggedDays() {
        // Mon 2 Mar and Tue 3 Mar share a week; Mon 9 Mar is the next; 1 Apr another month.
        let days = NutritionHistory.dayTotals([
            rec(3, 2, "a", 2000), rec(3, 3, "a", 1000), rec(3, 9, "a", 1500), rec(4, 1, "a", 1800),
        ], calendar: cal)
        let weeks = NutritionHistory.buckets(days, by: .week, calendar: cal)
        #expect(weeks.map(\.meanKcal) == [1500, 1500, 1800])
        #expect(weeks[0].loggedDays == 2)
        let months = NutritionHistory.buckets(days, by: .month, calendar: cal)
        #expect(months.map(\.meanKcal) == [1500, 1800])
        #expect(months[0].loggedDays == 3)
        #expect(NutritionHistory.buckets(days, by: .day, calendar: cal).count == 4)
    }

    @Test func averageAndAdherence() {
        let days = NutritionHistory.dayTotals([
            rec(3, 2, "a", 2000, p: 100), rec(3, 3, "a", 2150), rec(3, 4, "a", 2600), rec(3, 5, "a", 1700),
        ], calendar: cal)
        #expect(NutritionHistory.average(days)?.meanKcal == 2112.5)
        // Target 2000, tolerance 200: 2000 and 2150 hit; 2600 and 1700 miss.
        #expect(NutritionHistory.adherence(days, targetKcal: 2000) == 0.5)
        #expect(NutritionHistory.adherence(days, targetKcal: 0) == nil)
        #expect(NutritionHistory.adherence([], targetKcal: 2000) == nil)
        #expect(NutritionHistory.average([]) == nil)
    }

    @Test func topFoodsOrderByCountThenKcal() {
        let top = NutritionHistory.topFoods([
            rec(3, 2, "yumurta", 70), rec(3, 3, "yumurta", 70), rec(3, 4, "yumurta", 70),
            rec(3, 2, "pilav", 300), rec(3, 3, "pilav", 300), rec(3, 4, "ekmek", 80), rec(3, 4, "çay", 0),
        ], limit: 3)
        #expect(top.map(\.name) == ["yumurta", "pilav", "ekmek"])
        #expect(top[0].count == 3)
        #expect(top[1].totalKcal == 600)
    }

    @Test func weeklyVolumeAndStreak() {
        let w = [
            WorkoutRecord(start: date(3, 2), durationSeconds: 3600, volumeKg: 5000),
            WorkoutRecord(start: date(3, 4), durationSeconds: 3000, volumeKg: 4000),
            WorkoutRecord(start: date(3, 16), durationSeconds: 1800, volumeKg: 2000),
            WorkoutRecord(start: date(3, 23), durationSeconds: 1800, volumeKg: 1000),
        ]
        let weeks = WorkoutStats.weekly(w, calendar: cal)
        #expect(weeks.map(\.volumeKg) == [9000, 2000, 1000])
        #expect(weeks.map(\.sessions) == [2, 1, 1])
        #expect(WorkoutStats.totalSeconds(w) == 10_200)
        // Week of 23 Mar and 16 Mar are consecutive; 9 Mar is empty.
        #expect(WorkoutStats.streakWeeks(w, now: date(3, 25), calendar: cal) == 2)
        // Nothing yet in the week of 30 Mar: the streak is still alive from last week.
        #expect(WorkoutStats.streakWeeks(w, now: date(3, 31), calendar: cal) == 2)
        // Two empty weeks break it.
        #expect(WorkoutStats.streakWeeks(w, now: date(4, 14), calendar: cal) == 0)
        #expect(WorkoutStats.streakWeeks([], now: date(3, 25), calendar: cal) == 0)
    }

    @Test func sessionsPerWeek() {
        let w = [WorkoutRecord(start: date(3, 2), durationSeconds: 1, volumeKg: 1),
                 WorkoutRecord(start: date(3, 9), durationSeconds: 1, volumeKg: 1),
                 WorkoutRecord(start: date(3, 16), durationSeconds: 1, volumeKg: 1)]
        #expect(WorkoutStats.sessionsPerWeek(w, now: date(3, 23)) == 3.0 / 3.0)
        #expect(WorkoutStats.sessionsPerWeek([], now: date(3, 23)) == 0)
    }

    @Test func distributionSharesSumToOne() {
        let d = WorkoutStats.distribution(["chest": 6, "back": 3, "quads": 1, "core": 0])
        #expect(d.map(\.muscle) == ["chest", "back", "quads"])
        #expect(abs(d.map(\.share).reduce(0, +) - 1) < 1e-9)
        #expect(d[0].share == 0.6)
        #expect(WorkoutStats.distribution([:]).isEmpty)
    }

    @Test func bmiAndCategories() throws {
        let bmi = try #require(GoalProjection.bmi(weightKg: 80, heightCm: 180))
        #expect(abs(bmi - 24.691) < 0.001)
        #expect(GoalProjection.category(bmi: 18.4) == .underweight)
        #expect(GoalProjection.category(bmi: 24.9) == .normal)
        #expect(GoalProjection.category(bmi: 25) == .overweight)
        #expect(GoalProjection.category(bmi: 30) == .obese)
        #expect(GoalProjection.bmi(weightKg: 0, heightCm: 180) == nil)
    }

    @Test func goalEta() {
        #expect(GoalProjection.weeksToTarget(currentKg: 90, targetKg: 80, weeklyRateKg: -0.5) == 20)
        #expect(GoalProjection.weeksToTarget(currentKg: 70, targetKg: 75, weeklyRateKg: 0.25) == 20)
        #expect(GoalProjection.weeksToTarget(currentKg: 90, targetKg: 80, weeklyRateKg: 0.3) == nil)
        #expect(GoalProjection.weeksToTarget(currentKg: 90, targetKg: 80, weeklyRateKg: 0) == nil)
        #expect(GoalProjection.weeksToTarget(currentKg: 80, targetKg: 80, weeklyRateKg: -0.5) == nil)
        #expect(GoalProjection.weeksToTarget(currentKg: 100, targetKg: 60, weeklyRateKg: -0.05) == nil)
        #expect(GoalProjection.weeklyRate(changeKg: -2, days: 28) == -0.5)
        #expect(GoalProjection.weeklyRate(changeKg: 1, days: 0) == nil)
    }

    @Test func measurementChange() {
        let pts = [MeasurementPoint(date: date(3, 1), value: 90), MeasurementPoint(date: date(3, 20), value: 88),
                   MeasurementPoint(date: date(2, 1), value: 95)]
        #expect(MeasurementStats.change(pts, since: date(2, 1)) == -7)
        #expect(MeasurementStats.change(pts, since: date(3, 2)) == nil)
    }
}

@Suite("Training load")
struct TrainingLoadTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func workout(daysAgo: Double, volume: Double) -> WorkoutRecord {
        WorkoutRecord(start: now.addingTimeInterval(-daysAgo * 86_400), durationSeconds: 3600, volumeKg: volume)
    }

    @Test func fallingVolumeWithFallingWeightFlagsTheDeficit() {
        let load = TrainingLoad.make(
            workouts: [workout(daysAgo: 2, volume: 4000), workout(daysAgo: 10, volume: 6000), workout(daysAgo: 17, volume: 6000), workout(daysAgo: 24, volume: 6000)],
            trendChangeKg: -0.5, now: now)
        #expect(load.sessions == 1)
        #expect(load.deficitMayBeTooDeep)
    }

    @Test func steadyVolumeOrSteadyWeightDoesNot() {
        let history = [workout(daysAgo: 2, volume: 6000), workout(daysAgo: 10, volume: 6000), workout(daysAgo: 17, volume: 6000), workout(daysAgo: 24, volume: 6000)]
        #expect(!TrainingLoad.make(workouts: history, trendChangeKg: -0.5, now: now).deficitMayBeTooDeep)
        let dip = [workout(daysAgo: 2, volume: 1000)] + history.dropFirst()
        #expect(!TrainingLoad.make(workouts: dip, trendChangeKg: 0.1, now: now).deficitMayBeTooDeep)
    }

    @Test func noBaselineMeansNoChange() {
        #expect(TrainingLoad.make(workouts: [workout(daysAgo: 1, volume: 5000)], trendChangeKg: -1, now: now).volumeChange == nil)
    }
}
