import Foundation

/// Weekly training volume per muscle. Muscles are plain ids so the package stays model-free.
public enum MuscleVolume {
    /// Weekly working sets that count as productive (common hypertrophy guidance).
    public static let targetSets: ClosedRange<Double> = 10...20
    public static let secondaryWeight = 0.5

    /// One exercise of a finished session: counted (non-warm-up, done) sets only.
    public struct Entry: Sendable, Hashable {
        public let day: Date
        public let primary: String
        public let secondary: [String]
        public let sets: Int

        public init(day: Date, primary: String, secondary: [String] = [], sets: Int) {
            self.day = day
            self.primary = primary
            self.secondary = secondary
            self.sets = sets
        }
    }

    public enum Status: Sendable, Hashable { case none, low, inRange, high }

    /// Primary muscle gets 1 per set, secondary muscles 0.5.
    public static func weeklySets(_ entries: [Entry]) -> [String: Double] {
        var totals: [String: Double] = [:]
        for entry in entries where entry.sets > 0 {
            totals[entry.primary, default: 0] += Double(entry.sets)
            for muscle in Set(entry.secondary) where muscle != entry.primary {
                totals[muscle, default: 0] += Double(entry.sets) * secondaryWeight
            }
        }
        return totals
    }

    /// Distinct training days per muscle (primary or secondary involvement).
    public static func frequency(_ entries: [Entry], calendar: Calendar = .current) -> [String: Int] {
        var days: [String: Set<Date>] = [:]
        for entry in entries where entry.sets > 0 {
            let day = calendar.startOfDay(for: entry.day)
            for muscle in [entry.primary] + entry.secondary { days[muscle, default: []].insert(day) }
        }
        return days.mapValues(\.count)
    }

    public static func status(forSets sets: Double) -> Status {
        if sets <= 0 { return .none }
        if sets < targetSets.lowerBound { return .low }
        return sets > targetSets.upperBound ? .high : .inRange
    }
}
