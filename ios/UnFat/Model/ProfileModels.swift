import Foundation
import SwiftData

// Synced models (CloudKit rules: every property optional or defaulted, no unique constraints).

/// The user's body data, goal and daily targets. One per user; with sync on, duplicates from
/// several devices are possible, so readers use `UserProfile.current(in:)` (latest `updatedAt`).
@Model
final class UserProfile {
    var uuid: UUID = UUID()
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    var sexRaw: String = Sex.female.rawValue
    var birthYear: Int = 2000
    var heightCm: Double = 170
    var activityLevelRaw: String = ActivityLevel.moderate.rawValue
    var goalRaw: String = WeightGoal.maintain.rawValue
    /// Planned weight change in kg per week, always >= 0; direction comes from `goal`.
    var weeklyRateKg: Double = 0
    /// Daily targets; 0 means "not set yet".
    var targetKcal: Double = 0
    var targetProteinG: Double = 0
    var targetCarbsG: Double = 0
    var targetFatG: Double = 0
    /// Extra kcal added to the target on days with a workout; 0 = same target every day.
    var trainingDayBonusKcal: Double = 0
    /// Goal weight in kg; 0 = not set (goal projection asks for it).
    var targetWeightKg: Double = 0
    var unitSystemRaw: String = UnitSystem.metric.rawValue
    var onboardingCompletedAt: Date?

    init(
        sex: Sex = .female,
        birthYear: Int = 2000,
        heightCm: Double = 170,
        activityLevel: ActivityLevel = .moderate,
        goal: WeightGoal = .maintain,
        weeklyRateKg: Double = 0,
        targetKcal: Double = 0,
        targetProteinG: Double = 0,
        targetCarbsG: Double = 0,
        targetFatG: Double = 0,
        targetWeightKg: Double = 0,
        unitSystem: UnitSystem = .metric,
        onboardingCompletedAt: Date? = nil
    ) {
        self.sexRaw = sex.rawValue
        self.birthYear = birthYear
        self.heightCm = heightCm
        self.activityLevelRaw = activityLevel.rawValue
        self.goalRaw = goal.rawValue
        self.weeklyRateKg = weeklyRateKg
        self.targetKcal = targetKcal
        self.targetProteinG = targetProteinG
        self.targetCarbsG = targetCarbsG
        self.targetFatG = targetFatG
        self.targetWeightKg = targetWeightKg
        self.unitSystemRaw = unitSystem.rawValue
        self.onboardingCompletedAt = onboardingCompletedAt
    }

    var sex: Sex {
        get { Sex(rawValue: sexRaw) ?? .female }
        set { sexRaw = newValue.rawValue }
    }

    var activityLevel: ActivityLevel {
        get { ActivityLevel(rawValue: activityLevelRaw) ?? .moderate }
        set { activityLevelRaw = newValue.rawValue }
    }

    var goal: WeightGoal {
        get { WeightGoal(rawValue: goalRaw) ?? .maintain }
        set { goalRaw = newValue.rawValue }
    }

    /// Calorie target for a day: the base target, plus the training bonus when a workout was logged.
    func kcalTarget(trained: Bool) -> Double {
        targetKcal > 0 && trained ? targetKcal + max(0, trainingDayBonusKcal) : targetKcal
    }

    /// Carbs target for a day: the training bonus is added as carbohydrate (4 kcal per gram).
    func carbsTarget(trained: Bool) -> Double {
        targetCarbsG > 0 && trained ? targetCarbsG + max(0, trainingDayBonusKcal) / 4 : targetCarbsG
    }

    var unitSystem: UnitSystem {
        get { UnitSystem(rawValue: unitSystemRaw) ?? .metric }
        set { unitSystemRaw = newValue.rawValue }
    }

    /// The profile to use: the most recently updated one (sync can produce duplicates).
    static func current(in context: ModelContext) throws -> UserProfile? {
        var descriptor = FetchDescriptor<UserProfile>(
            sortBy: [SortDescriptor(\UserProfile.updatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}

/// A user-entered weigh-in. Health weights live in the local-only `HealthDaySummary`.
@Model
final class WeightEntry {
    var uuid: UUID = UUID()
    var date: Date = Date.now
    var kg: Double = 0
    var createdAt: Date = Date.now

    init(date: Date = .now, kg: Double) {
        self.date = date
        self.kg = kg
    }
}

enum MeasurementKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case waist, hip, chest, arm, bodyFat

    var id: String { rawValue }

    var title: String {
        switch self {
        case .waist: String(localized: "Bel")
        case .hip: String(localized: "Kalça")
        case .chest: String(localized: "Göğüs")
        case .arm: String(localized: "Kol")
        case .bodyFat: String(localized: "Yağ oranı")
        }
    }

    var unit: String { self == .bodyFat ? "%" : "cm" }
}

/// A body measurement (circumference in cm, or body fat in percent). Synced; additive model.
@Model
final class BodyMeasurement {
    var uuid: UUID = UUID()
    var date: Date = Date.now
    var kindRaw: String = MeasurementKind.waist.rawValue
    var value: Double = 0

    init(date: Date = .now, kind: MeasurementKind, value: Double) {
        self.date = date
        self.kindRaw = kind.rawValue
        self.value = value
    }

    var kind: MeasurementKind {
        get { MeasurementKind(rawValue: kindRaw) ?? .waist }
        set { kindRaw = newValue.rawValue }
    }
}
