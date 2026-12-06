#if DEBUG
import Foundation
import SwiftData

/// Realistic sample data for `-UNFAT_SCREEN` screenshot routes, previews and tests:
/// a profile, 6 food entries today, 90 days of weigh-ins (about 1 day in 6 skipped), calorie-only food entries
/// on past days (from 2 days ago), one 3-day program and 8 weeks of progressive sessions (24 sessions).
/// Today's numbers (food entries today, today's weigh-in, the two newest day A / day B sessions) are unchanged.
/// Seed references (`seed:fixture-...`) are placeholders and do not resolve to bundled seed items;
/// every row carries its own display name, so nothing needs to resolve.
@MainActor
enum Fixtures {
    static func populate(_ context: ModelContext, now: Date = .now, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        insertProfile(context, today: today, calendar: calendar)
        insertFood(context, today: today, calendar: calendar)
        insertWeights(context, today: today, calendar: calendar)
        insertPastFood(context, today: today, calendar: calendar)
        insertHealth(context, today: today)
        context.insert(WaterDay(day: today, ml: 1250))
        insertMeasurements(context, today: today, calendar: calendar)
        let days = insertProgram(context)
        insertSessions(context, days: days, today: today, calendar: calendar)
        do {
            try context.save()
        } catch {
            assertionFailure("Fixture save failed: \(error)")
        }
    }

    // MARK: - Profile

    private static func insertProfile(_ context: ModelContext, today: Date, calendar: Calendar) {
        let profile = UserProfile(
            sex: .male,
            birthYear: 1998,
            heightCm: 178,
            activityLevel: .moderate,
            goal: .lose,
            weeklyRateKg: 0.5,
            targetKcal: 2200,
            targetProteinG: 150,
            targetCarbsG: 250,
            targetFatG: 66,
            targetWeightKg: 76,
            unitSystem: .metric,
            onboardingCompletedAt: calendar.date(byAdding: .day, value: -30, to: today)
        )
        context.insert(profile)
    }

    // MARK: - Food

    private struct FoodFixture {
        let minute: Int
        let name: String
        let kcal: Double
        let protein: Double
        let carbs: Double
        let fat: Double
        let fiber: Double?
        let grams: Double
        let serving: String
        let ref: String
    }

    private static func insertFood(_ context: ModelContext, today: Date, calendar: Calendar) {
        let yogurt = CustomFood(
            name: "Ev yoğurdu",
            kcalPer100g: 63,
            proteinPer100g: 3.5,
            carbsPer100g: 4.7,
            fatPer100g: 3.3,
            servingLabel: "kase",
            servingGrams: 200
        )
        context.insert(yogurt)

        let seedFoods: [FoodFixture] = [
            FoodFixture(minute: 8 * 60 + 5, name: "Menemen", kcal: 95, protein: 5.5, carbs: 4.5, fat: 6.5,
                        fiber: 1.2, grams: 250, serving: "porsiyon", ref: ItemRef.seed("fixture-menemen")),
            FoodFixture(minute: 8 * 60 + 10, name: "Simit", kcal: 275, protein: 9, carbs: 52, fat: 3.5,
                        fiber: 2.5, grams: 100, serving: "adet", ref: ItemRef.seed("fixture-simit")),
            FoodFixture(minute: 13 * 60, name: "Mercimek çorbası", kcal: 56, protein: 3.6, carbs: 8.2, fat: 1.2,
                        fiber: 1.6, grams: 250, serving: "kase", ref: ItemRef.seed("fixture-mercimek")),
            FoodFixture(minute: 13 * 60 + 5, name: "Tavuk döner dürüm", kcal: 215, protein: 13, carbs: 22, fat: 8,
                        fiber: 1.5, grams: 280, serving: "adet", ref: ItemRef.seed("fixture-durum")),
            FoodFixture(minute: 16 * 60 + 30, name: "Ayran", kcal: 37, protein: 1.7, carbs: 2.6, fat: 2.0,
                        fiber: nil, grams: 300, serving: "bardak", ref: ItemRef.seed("fixture-ayran")),
        ]
        for food in seedFoods {
            let entry = FoodEntry(
                name: food.name,
                kcalPer100g: food.kcal,
                proteinPer100g: food.protein,
                carbsPer100g: food.carbs,
                fatPer100g: food.fat,
                fiberPer100g: food.fiber,
                grams: food.grams,
                servingLabel: food.serving,
                servingCount: 1,
                source: .seed,
                foodRef: food.ref,
                loggedAt: today.addingTimeInterval(TimeInterval(food.minute * 60))
            )
            context.insert(entry)
        }

        let yogurtEntry = FoodEntry(
            snapshotOf: yogurt,
            grams: 200,
            servingLabel: "kase",
            servingCount: 1,
            loggedAt: today.addingTimeInterval(TimeInterval((10 * 60 + 30) * 60))
        )
        context.insert(yogurtEntry)

        context.insert(FavoriteFood(foodRef: ItemRef.seed("fixture-ayran"), name: "Ayran", defaultGrams: 300, servingLabel: "bardak"))
    }

    // MARK: - Weight

    /// 90 days of weigh-ins ending today: a slow downward trend (about 0.5 kg/week) with daily noise.
    /// Every sixth day in the past is skipped (today never is).
    static let weightDays = 90

    private static func insertWeights(_ context: ModelContext, today: Date, calendar: Calendar) {
        for daysAgo in 0..<weightDays {
            if isSkippedWeightDay(daysAgo) { continue }
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }
            let raw = 82.6 + 0.07 * Double(daysAgo) + 0.35 * sin(Double(daysAgo) * 1.3)
            let kg = (raw * 10).rounded() / 10
            context.insert(WeightEntry(date: day.addingTimeInterval(7 * 3600 + 30 * 60), kg: kg))
        }
    }

    static func isSkippedWeightDay(_ daysAgo: Int) -> Bool {
        daysAgo > 0 && daysAgo % 6 == 4
    }

    // MARK: - Measurements

    /// Every 14 days for 90 days: waist and body fat shrink, arm grows a little.
    private static func insertMeasurements(_ context: ModelContext, today: Date, calendar: Calendar) {
        for daysAgo in stride(from: 0, to: weightDays, by: 14) {
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }
            let t = Double(daysAgo)
            context.insert(BodyMeasurement(date: day, kind: .waist, value: round1(89.5 + t * 0.045 + 0.3 * sin(t))))
            context.insert(BodyMeasurement(date: day, kind: .hip, value: round1(99 + t * 0.02)))
            context.insert(BodyMeasurement(date: day, kind: .chest, value: round1(102 + t * 0.03)))
            context.insert(BodyMeasurement(date: day, kind: .arm, value: round1(35.2 - t * 0.01)))
            context.insert(BodyMeasurement(date: day, kind: .bodyFat, value: round1(17.8 + t * 0.03)))
        }
    }

    private static func round1(_ value: Double) -> Double { (value * 10).rounded() / 10 }

    // MARK: - Past food

    /// Past days with logged food: from 2 days ago (yesterday has its own debug fixture) back to 89 days ago,
    /// every seventh day left out. Two calorie-only entries per day, about 2,200 kcal a day on average with
    /// weekend bumps, which matches the weight trend above.
    static let pastFoodFirstDaysAgo = 2

    static func isSkippedFoodDay(_ daysAgo: Int) -> Bool {
        daysAgo % 7 == 3
    }

    static func pastFoodKcal(daysAgo: Int, weekday: Int) -> Double {
        let weekend = weekday == 1 || weekday == 7
        let raw = 2000 + 40 * Double((daysAgo * 7) % 9) + (weekend ? 200 : 0)
        return (min(2700, max(1900, raw)) / 10).rounded() * 10
    }

    private static func insertPastFood(_ context: ModelContext, today: Date, calendar: Calendar) {
        for daysAgo in pastFoodFirstDaysAgo..<weightDays where !isSkippedFoodDay(daysAgo) {
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }
            let total = pastFoodKcal(daysAgo: daysAgo, weekday: calendar.component(.weekday, from: day))
            let lunch = (total * 0.45 / 10).rounded() * 10
            context.insert(FoodEntry.quickAdd(name: "Öğle", kcal: lunch, loggedAt: day.addingTimeInterval(13 * 3600)))
            context.insert(FoodEntry.quickAdd(name: "Akşam", kcal: total - lunch, loggedAt: day.addingTimeInterval(20 * 3600)))
        }
    }

    // MARK: - Health

    /// Today's steps and active energy as read from Health (local-only model), for the Today row.
    private static func insertHealth(_ context: ModelContext, today: Date) {
        context.insert(HealthDaySummary(day: today, steps: 8432, activeKcal: 312))
    }

    // MARK: - Program

    private struct PlannedFixture {
        let ref: String
        let name: String
        let sets: Int
        let repMin: Int
        let repMax: Int
        let rest: Int
        let weight: Double
    }

    private static let programDays: [(name: String, exercises: [PlannedFixture])] = [
        ("A Günü", [
            PlannedFixture(ref: ItemRef.seed("fixture-squat"), name: "Squat", sets: 3, repMin: 5, repMax: 8, rest: 150, weight: 80),
            PlannedFixture(ref: ItemRef.seed("fixture-bench"), name: "Bench press", sets: 3, repMin: 6, repMax: 10, rest: 120, weight: 60),
            PlannedFixture(ref: ItemRef.seed("fixture-row"), name: "Barbell row", sets: 3, repMin: 8, repMax: 12, rest: 90, weight: 50),
            PlannedFixture(ref: ItemRef.seed("fixture-lateral"), name: "Lateral raise", sets: 3, repMin: 12, repMax: 15, rest: 60, weight: 8),
        ]),
        ("B Günü", [
            PlannedFixture(ref: ItemRef.seed("fixture-deadlift"), name: "Deadlift", sets: 3, repMin: 5, repMax: 5, rest: 180, weight: 100),
            PlannedFixture(ref: ItemRef.seed("fixture-ohp"), name: "Overhead press", sets: 3, repMin: 6, repMax: 10, rest: 120, weight: 40),
            PlannedFixture(ref: ItemRef.seed("fixture-pulldown"), name: "Lat pulldown", sets: 3, repMin: 8, repMax: 12, rest: 90, weight: 55),
            PlannedFixture(ref: ItemRef.seed("fixture-curl"), name: "Biceps curl", sets: 3, repMin: 10, repMax: 12, rest: 60, weight: 12),
        ]),
        ("C Günü", [
            PlannedFixture(ref: ItemRef.seed("fixture-legpress"), name: "Leg press", sets: 3, repMin: 10, repMax: 12, rest: 120, weight: 140),
            PlannedFixture(ref: ItemRef.seed("fixture-incline"), name: "Incline dumbbell press", sets: 3, repMin: 8, repMax: 12, rest: 90, weight: 22),
            PlannedFixture(ref: ItemRef.seed("fixture-cablerow"), name: "Seated cable row", sets: 3, repMin: 10, repMax: 12, rest: 90, weight: 50),
            PlannedFixture(ref: ItemRef.seed("fixture-pushdown"), name: "Triceps pushdown", sets: 3, repMin: 12, repMax: 15, rest: 60, weight: 25),
        ]),
    ]

    /// Returns the program days in order.
    private static func insertProgram(_ context: ModelContext) -> [ProgramDay] {
        let program = Program(name: "Full Body 3 Gün")
        context.insert(program)
        var days: [ProgramDay] = []
        for (dayIndex, dayFixture) in programDays.enumerated() {
            let day = ProgramDay(name: dayFixture.name, order: dayIndex)
            context.insert(day)
            day.program = program
            days.append(day)
            for (exerciseIndex, fixture) in dayFixture.exercises.enumerated() {
                let planned = PlannedExercise(
                    exerciseRef: fixture.ref,
                    exerciseName: fixture.name,
                    order: exerciseIndex,
                    sets: fixture.sets,
                    repMin: fixture.repMin,
                    repMax: fixture.repMax,
                    restSeconds: fixture.rest,
                    targetWeightKg: fixture.weight
                )
                context.insert(planned)
                planned.day = day
            }
        }
        return days
    }

    // MARK: - Sessions

    /// 8 weeks of a C / A / B rotation (6, 4 and 2 days ago in the newest week, then every 7 days back),
    /// every set done. The newest A and B keep the program weights; older weeks are lighter (about 2.5 % per
    /// week, rounded to 0.5 kg), so every lift shows a rising curve.
    static let sessionWeeks = 8

    static func fixtureWeight(_ base: Double, weeksAgo: Int) -> Double {
        let scaled = base * (1 - 0.025 * Double(weeksAgo))
        return max(0.5, (scaled * 2).rounded() / 2)
    }

    private static func insertSessions(_ context: ModelContext, days: [ProgramDay], today: Date, calendar: Calendar) {
        // (program day index, days ago in the newest week, start minute, duration, kcal)
        let rotation: [(dayIndex: Int, daysAgo: Int, startMinute: Int, durationMinutes: Int, kcal: Double)] = [
            (2, 6, 18 * 60, 55, 290),
            (0, 4, 18 * 60 + 15, 62, 320),
            (1, 2, 18 * 60 + 30, 58, 300),
        ]
        for week in 0..<sessionWeeks {
            for plan in rotation {
                insertSession(
                    context, plan: plan, weeksAgo: week, days: days, today: today, calendar: calendar
                )
            }
        }
    }

    private static func insertSession(
        _ context: ModelContext,
        plan: (dayIndex: Int, daysAgo: Int, startMinute: Int, durationMinutes: Int, kcal: Double),
        weeksAgo: Int,
        days: [ProgramDay],
        today: Date,
        calendar: Calendar
    ) {
        let fixtureDay = programDays[plan.dayIndex]
        guard let date = calendar.date(byAdding: .day, value: -(plan.daysAgo + 7 * weeksAgo), to: today) else { return }
        let start = date.addingTimeInterval(TimeInterval(plan.startMinute * 60))
        let session = WorkoutSession(
            name: fixtureDay.name,
            startedAt: start,
            programDayID: days.indices.contains(plan.dayIndex) ? days[plan.dayIndex].uuid : nil
        )
        session.endedAt = start.addingTimeInterval(TimeInterval(plan.durationMinutes * 60))
        session.energyKcal = plan.kcal
        context.insert(session)

        var minute = 5
        for (exerciseIndex, fixture) in fixtureDay.exercises.enumerated() {
            let exercise = SessionExercise(
                exerciseRef: fixture.ref,
                exerciseName: fixture.name,
                order: exerciseIndex,
                restSeconds: fixture.rest
            )
            context.insert(exercise)
            exercise.session = session
            for setIndex in 0..<fixture.sets {
                let reps = max(fixture.repMin, fixture.repMax - setIndex)
                let log = SetLog(
                    order: setIndex,
                    reps: reps,
                    weightKg: fixtureWeight(fixture.weight, weeksAgo: weeksAgo),
                    isDone: true,
                    completedAt: start.addingTimeInterval(TimeInterval(minute * 60))
                )
                context.insert(log)
                log.sessionExercise = exercise
                minute += 4
            }
        }
    }
}
#endif
