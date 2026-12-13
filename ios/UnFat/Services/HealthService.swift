import Foundation
import HealthKit
import os

// HealthKit access behind a small protocol. The live implementation talks to `HKHealthStore`; hosted unit
// tests and `-UNFAT_SCREEN` launches never get it (see `HealthSyncService.makeSource`). HealthKit
// framework objects (collections, samples, the workout builder) are not Sendable, so each one lives
// inside a single async function and only plain values cross to the caller.

/// One calendar day with an optional value. nil means "no data" (which is also what a denied read looks like).
struct DaySample: Equatable, Sendable {
    /// Start of the calendar day.
    var day: Date
    var value: Double?
}

/// A dated value before it is reduced to one value per day.
struct HealthPoint: Equatable, Sendable {
    var date: Date
    var value: Double
}

/// Values for one calendar day, ready to merge into `HealthDaySummary`.
struct HealthDayValues: Equatable, Sendable {
    var day: Date
    var steps: Int?
    var activeKcal: Double?
    var bodyMassKg: Double?
    var sleepHours: Double?
    var restingHeartRate: Double?

    var isEmpty: Bool { steps == nil && activeKcal == nil && bodyMassKg == nil && sleepHours == nil && restingHeartRate == nil }
}

/// What to write to Health for a finished session.
/// One day's logged nutrition, written to Health as a single replaceable sample per type.
struct HealthNutritionDraft: Equatable, Sendable {
    /// Start of the calendar day.
    var day: Date
    var energyKcal: Double
    var waterMl: Double
    var proteinG: Double = 0
    var carbsG: Double = 0
    var fatG: Double = 0
}

struct HealthWorkoutDraft: Equatable, Sendable {
    var start: Date
    var end: Date
    /// Active energy; nil writes the workout without energy.
    var energyKcal: Double?
}

/// One asleep interval from Health (any stage, any source).
struct SleepInterval: Equatable, Sendable {
    var start: Date
    var end: Date
}

enum HealthError: Error {
    case workoutNotSaved
}

/// Reads and writes Health data. Every method degrades quietly: callers treat thrown errors and empty
/// results the same way (nothing to show).
protocol HealthDataSource: Sendable {
    /// `HKHealthStore.isHealthDataAvailable()`; false on iPad and in some restricted setups.
    var isAvailable: Bool { get }
    /// Shows the system sheet when a request is still pending; resolves when the user is done.
    func requestAuthorization() async throws
    /// True while the system still has a question to ask (`.shouldRequest`). False once asked, and on errors.
    func needsAuthorizationRequest() async -> Bool
    /// True when the user allowed writing workouts.
    func isWorkoutSharingAuthorized() -> Bool
    /// Daily step sums for days in `[from, to)`.
    func dailySteps(from: Date, to: Date) async throws -> [DaySample]
    /// Daily active energy sums in kcal.
    func dailyActiveEnergyKcal(from: Date, to: Date) async throws -> [DaySample]
    /// Latest body mass of each day in kg.
    func dailyBodyMassKg(from: Date, to: Date) async throws -> [DaySample]
    /// Asleep intervals ending in `[from, to)`.
    func sleepIntervals(from: Date, to: Date) async throws -> [SleepInterval]
    /// Daily average resting heart rate in bpm.
    func dailyRestingHeartRate(from: Date, to: Date) async throws -> [DaySample]
    /// Saves a traditional strength training workout and returns its `HKWorkout` UUID.
    func saveStrengthWorkout(_ draft: HealthWorkoutDraft) async throws -> UUID
    /// Replaces the day's dietary energy and water samples (removes them when the value is 0).
    func saveDailyNutrition(_ draft: HealthNutritionDraft) async throws
}

// MARK: - Pure mapping

enum HealthMapping {
    /// The last `count` calendar days ending on `now`'s day, oldest first, as start-of-day dates.
    static func days(endingOn now: Date, count: Int, calendar: Calendar) -> [Date] {
        let today = calendar.startOfDay(for: now)
        guard count > 0 else { return [] }
        return (0..<count).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
    }

    /// Reduces dated values to one per day: the one with the latest date (latest weigh-in of the day).
    static func latestPerDay(_ points: [HealthPoint], calendar: Calendar) -> [DaySample] {
        var latest: [Date: HealthPoint] = [:]
        for point in points {
            let day = calendar.startOfDay(for: point.date)
            if let current = latest[day], current.date >= point.date { continue }
            latest[day] = point
        }
        return latest.map { DaySample(day: $0.key, value: $0.value.value) }.sorted { $0.day < $1.day }
    }

    /// One `HealthDayValues` per requested day. Steps are rounded; zero or negative sums count as no
    /// data (a statistics bucket without samples can come back empty or zero).
    static func dayValues(
        days: [Date],
        steps: [DaySample],
        activeEnergy: [DaySample],
        bodyMass: [DaySample],
        sleep: [DaySample] = [],
        restingHeartRate: [DaySample] = [],
        calendar: Calendar
    ) -> [HealthDayValues] {
        let stepsByDay = index(steps, calendar: calendar)
        let energyByDay = index(activeEnergy, calendar: calendar)
        let massByDay = index(bodyMass, calendar: calendar)
        let sleepByDay = index(sleep, calendar: calendar)
        let hrByDay = index(restingHeartRate, calendar: calendar)
        return days.map { rawDay in
            let day = calendar.startOfDay(for: rawDay)
            return HealthDayValues(
                day: day,
                steps: stepsByDay[day].map { Int($0.rounded()) },
                activeKcal: energyByDay[day],
                bodyMassKg: massByDay[day],
                sleepHours: sleepByDay[day],
                restingHeartRate: hrByDay[day]
            )
        }
    }

    /// Hours asleep per wake day (the day the interval ends). Overlapping intervals (Watch + iPhone,
    /// or stages of one night) are merged first so nothing counts twice.
    static func sleepHoursPerDay(_ intervals: [SleepInterval], calendar: Calendar) -> [DaySample] {
        var merged: [SleepInterval] = []
        for interval in intervals.filter({ $0.end > $0.start }).sorted(by: { $0.start < $1.start }) {
            if let last = merged.last, interval.start <= last.end {
                merged[merged.count - 1].end = max(last.end, interval.end)
            } else {
                merged.append(interval)
            }
        }
        var seconds: [Date: Double] = [:]
        for interval in merged {
            seconds[calendar.startOfDay(for: interval.end), default: 0] += interval.end.timeIntervalSince(interval.start)
        }
        return seconds.map { DaySample(day: $0.key, value: $0.value / 3600) }.sorted { $0.day < $1.day }
    }

    private static func index(_ samples: [DaySample], calendar: Calendar) -> [Date: Double] {
        var result: [Date: Double] = [:]
        for sample in samples {
            guard let value = sample.value, value > 0 else { continue }
            result[calendar.startOfDay(for: sample.day)] = value
        }
        return result
    }
}

/// Decides whether and what to write to Health for a finished session.
enum HealthWorkoutPlan {
    /// nil when nothing should be written: already written, workout sharing not allowed, session not
    /// finished, or an end that is not after the start. Missing or zero energy writes without energy.
    static func draft(
        startedAt: Date,
        endedAt: Date?,
        energyKcal: Double?,
        existingWorkoutID: UUID?,
        canShare: Bool
    ) -> HealthWorkoutDraft? {
        guard existingWorkoutID == nil, canShare, let endedAt, endedAt > startedAt else { return nil }
        let energy = energyKcal.flatMap { $0 > 0 ? $0 : nil }
        return HealthWorkoutDraft(start: startedAt, end: endedAt, energyKcal: energy)
    }
}

// MARK: - Live HealthKit

/// The real `HKHealthStore`. Read types: body mass, steps, active energy. Share types: workouts and
/// active energy. No health records, no background delivery.
struct LiveHealthDataSource: HealthDataSource {
    private let store = HKHealthStore()
    private let calendar: Calendar
    private static let logger = Logger(subsystem: "io.github.yusufuzun03.unfat", category: "Health")

    init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    private static func readTypes() -> Set<HKObjectType> {
        [HKQuantityType(.bodyMass), HKQuantityType(.stepCount), HKQuantityType(.activeEnergyBurned), HKQuantityType(.restingHeartRate), HKCategoryType(.sleepAnalysis)]
    }

    private static func shareTypes() -> Set<HKSampleType> {
        [HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.dietaryEnergyConsumed), HKQuantityType(.dietaryWater), HKQuantityType(.dietaryProtein), HKQuantityType(.dietaryCarbohydrates), HKQuantityType(.dietaryFatTotal)]
    }

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestAuthorization() async throws {
        try await store.requestAuthorization(toShare: Self.shareTypes(), read: Self.readTypes())
    }

    func needsAuthorizationRequest() async -> Bool {
        guard isAvailable else { return false }
        do {
            let status = try await store.statusForAuthorizationRequest(toShare: Self.shareTypes(), read: Self.readTypes())
            return status == .shouldRequest
        } catch {
            Self.logger.error("Authorization status failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    func isWorkoutSharingAuthorized() -> Bool {
        store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized
    }

    func dailySteps(from: Date, to: Date) async throws -> [DaySample] {
        try await dailySums(.stepCount, unit: .count(), from: from, to: to)
    }

    func dailyActiveEnergyKcal(from: Date, to: Date) async throws -> [DaySample] {
        try await dailySums(.activeEnergyBurned, unit: .kilocalorie(), from: from, to: to)
    }

    func dailyBodyMassKg(from: Date, to: Date) async throws -> [DaySample] {
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to, options: [])
        let massPredicate = HKSamplePredicate.quantitySample(type: HKQuantityType(.bodyMass), predicate: predicate)
        let descriptor = HKSampleQueryDescriptor<HKQuantitySample>(
            predicates: [massPredicate],
            sortDescriptors: [SortDescriptor<HKQuantitySample>(\.endDate, order: .reverse)]
        )
        let samples = try await descriptor.result(for: store)
        let kilogram = HKUnit.gramUnit(with: .kilo)
        let points = samples.map { HealthPoint(date: $0.endDate, value: $0.quantity.doubleValue(for: kilogram)) }
        return HealthMapping.latestPerDay(points, calendar: calendar)
    }

    func sleepIntervals(from: Date, to: Date) async throws -> [SleepInterval] {
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to, options: [])
        let descriptor = HKSampleQueryDescriptor<HKCategorySample>(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: predicate)],
            sortDescriptors: [SortDescriptor<HKCategorySample>(\.startDate)]
        )
        let asleep: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue
        ]
        return try await descriptor.result(for: store)
            .filter { asleep.contains($0.value) }
            .map { SleepInterval(start: $0.startDate, end: $0.endDate) }
    }

    func dailyRestingHeartRate(from: Date, to: Date) async throws -> [DaySample] {
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to, options: [])
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.restingHeartRate), predicate: predicate),
            options: .discreteAverage,
            anchorDate: calendar.startOfDay(for: from),
            intervalComponents: DateComponents(day: 1)
        )
        let unit = HKUnit.count().unitDivided(by: .minute())
        let collection = try await descriptor.result(for: store)
        return collection.statistics().map {
            DaySample(day: calendar.startOfDay(for: $0.startDate), value: $0.averageQuantity()?.doubleValue(for: unit))
        }
    }

    /// Daily cumulative sums. The statistics query merges overlapping sources (iPhone and Watch) itself.
    private func dailySums(
        _ identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        from: Date,
        to: Date
    ) async throws -> [DaySample] {
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to, options: [])
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(identifier), predicate: predicate),
            options: .cumulativeSum,
            anchorDate: calendar.startOfDay(for: from),
            intervalComponents: DateComponents(day: 1)
        )
        let collection = try await descriptor.result(for: store)
        return collection.statistics().map { statistics in
            DaySample(
                day: calendar.startOfDay(for: statistics.startDate),
                value: statistics.sumQuantity()?.doubleValue(for: unit)
            )
        }
    }

    /// One sample per day and type, tagged with a sync identifier: HealthKit replaces an older sample that
    /// has the same identifier and a lower version, so edits never pile up duplicates.
    func saveDailyNutrition(_ draft: HealthNutritionDraft) async throws {
        let day = calendar.startOfDay(for: draft.day)
        let stamp = Int(day.timeIntervalSince1970 / 86_400)
        let version = Int(Date.now.timeIntervalSince1970 * 1000)
        let items: [(HKQuantityTypeIdentifier, String, HKUnit, Double)] = [
            (.dietaryEnergyConsumed, "unfat.energy.\(stamp)", .kilocalorie(), draft.energyKcal),
            (.dietaryWater, "unfat.water.\(stamp)", .literUnit(with: .milli), draft.waterMl),
            (.dietaryProtein, "unfat.protein.\(stamp)", .gram(), draft.proteinG),
            (.dietaryCarbohydrates, "unfat.carbs.\(stamp)", .gram(), draft.carbsG),
            (.dietaryFatTotal, "unfat.fat.\(stamp)", .gram(), draft.fatG)
        ]
        for (identifier, syncID, unit, value) in items {
            let type = HKQuantityType(identifier)
            if value <= 0 {
                let predicate = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [syncID])
                _ = try await store.deleteObjects(of: type, predicate: predicate)
                continue
            }
            let sample = HKQuantitySample(
                type: type,
                quantity: HKQuantity(unit: unit, doubleValue: value),
                start: day,
                end: day,
                metadata: [HKMetadataKeySyncIdentifier: syncID, HKMetadataKeySyncVersion: version]
            )
            try await store.save(sample)
        }
    }

    func saveStrengthWorkout(_ draft: HealthWorkoutDraft) async throws -> UUID {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        try await builder.beginCollection(at: draft.start)
        if let kcal = draft.energyKcal {
            let energy = HKQuantitySample(
                type: HKQuantityType(.activeEnergyBurned),
                quantity: HKQuantity(unit: .kilocalorie(), doubleValue: kcal),
                start: draft.start,
                end: draft.end
            )
            try await builder.addSamples([energy])
        }
        try await builder.endCollection(at: draft.end)
        guard let workout = try await builder.finishWorkout() else { throw HealthError.workoutNotSaved }
        return workout.uuid
    }
}

// MARK: - Unavailable and fake

/// Used where HealthKit must not be touched (hosted unit tests): reports "not available".
struct UnavailableHealthDataSource: HealthDataSource {
    var isAvailable: Bool { false }
    func requestAuthorization() async throws {}
    func needsAuthorizationRequest() async -> Bool { false }
    func isWorkoutSharingAuthorized() -> Bool { false }
    func dailySteps(from: Date, to: Date) async throws -> [DaySample] { [] }
    func dailyActiveEnergyKcal(from: Date, to: Date) async throws -> [DaySample] { [] }
    func dailyBodyMassKg(from: Date, to: Date) async throws -> [DaySample] { [] }
    func sleepIntervals(from: Date, to: Date) async throws -> [SleepInterval] { [] }
    func dailyRestingHeartRate(from: Date, to: Date) async throws -> [DaySample] { [] }
    func saveStrengthWorkout(_ draft: HealthWorkoutDraft) async throws -> UUID { throw HealthError.workoutNotSaved }
    func saveDailyNutrition(_ draft: HealthNutritionDraft) async throws {}
}

#if DEBUG
/// In-memory data source for unit tests and `-UNFAT_SCREEN` launches. State is changed with `update`.
final class FakeHealthDataSource: HealthDataSource {
    struct State: Sendable {
        var isAvailable = true
        /// True until `requestAuthorization()` runs.
        var needsRequest = true
        /// What `isWorkoutSharingAuthorized()` returns after the request (and before, when `needsRequest` is false).
        var workoutSharingAuthorized = true
        var steps: [DaySample] = []
        var activeEnergy: [DaySample] = []
        var bodyMass: [DaySample] = []
        var sleep: [SleepInterval] = []
        var restingHeartRate: [DaySample] = []
        var savedWorkouts: [HealthWorkoutDraft] = []
        var savedNutrition: [HealthNutritionDraft] = []
        var authorizationRequests = 0
        var failsToSave = false
    }

    private let lock: OSAllocatedUnfairLock<State>

    init(_ state: State = State()) {
        lock = OSAllocatedUnfairLock(initialState: state)
    }

    func update(_ change: @Sendable (inout State) -> Void) {
        lock.withLock { change(&$0) }
    }

    var state: State { lock.withLock { $0 } }

    var isAvailable: Bool { lock.withLock { $0.isAvailable } }

    func requestAuthorization() async throws {
        lock.withLock {
            $0.needsRequest = false
            $0.authorizationRequests += 1
        }
    }

    func needsAuthorizationRequest() async -> Bool {
        lock.withLock { $0.isAvailable && $0.needsRequest }
    }

    func isWorkoutSharingAuthorized() -> Bool {
        lock.withLock { !$0.needsRequest && $0.workoutSharingAuthorized }
    }

    func dailySteps(from: Date, to: Date) async throws -> [DaySample] {
        lock.withLock { Self.slice($0.steps, from: from, to: to) }
    }

    func dailyActiveEnergyKcal(from: Date, to: Date) async throws -> [DaySample] {
        lock.withLock { Self.slice($0.activeEnergy, from: from, to: to) }
    }

    func dailyBodyMassKg(from: Date, to: Date) async throws -> [DaySample] {
        lock.withLock { Self.slice($0.bodyMass, from: from, to: to) }
    }

    func sleepIntervals(from: Date, to: Date) async throws -> [SleepInterval] {
        lock.withLock { $0.sleep.filter { $0.end >= from && $0.end < to } }
    }

    func dailyRestingHeartRate(from: Date, to: Date) async throws -> [DaySample] {
        lock.withLock { Self.slice($0.restingHeartRate, from: from, to: to) }
    }

    func saveStrengthWorkout(_ draft: HealthWorkoutDraft) async throws -> UUID {
        try lock.withLock { state in
            if state.failsToSave { throw HealthError.workoutNotSaved }
            state.savedWorkouts.append(draft)
        }
        return UUID()
    }

    func saveDailyNutrition(_ draft: HealthNutritionDraft) async throws {
        lock.withLock { $0.savedNutrition.append(draft) }
    }

    private static func slice(_ samples: [DaySample], from: Date, to: Date) -> [DaySample] {
        samples.filter { $0.day >= from && $0.day < to }
    }
}
#endif
