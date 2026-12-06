import Foundation

/// Gym helpers: plate loading, warm-up ramps, percentage tables and progression hints.
public enum TrainingTools {
    // MARK: - Plates

    public static let defaultBarKg = 20.0
    public static let defaultPlatesKg: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]

    public struct PlateLoad: Sendable, Hashable {
        /// Plates on one side of the bar, heaviest first.
        public let perSide: [Double]
        /// Weight that cannot be made with the available plates (both sides together).
        public let missingKg: Double
    }

    /// Greedy per-side loading. A target at or below the bar gives an empty load.
    public static func plateLoad(
        targetKg: Double,
        barKg: Double = defaultBarKg,
        plates: [Double] = defaultPlatesKg
    ) -> PlateLoad {
        guard targetKg.isFinite, barKg.isFinite, targetKg > barKg else { return PlateLoad(perSide: [], missingKg: 0) }
        var remaining = (targetKg - barKg) / 2
        var used: [Double] = []
        for plate in plates.filter({ $0 > 0 }).sorted(by: >) {
            while remaining + 1e-9 >= plate {
                used.append(plate)
                remaining -= plate
            }
        }
        return PlateLoad(perSide: used, missingKg: max(0, (remaining * 2 * 100).rounded() / 100))
    }

    // MARK: - Warm-up

    public struct WarmUpSet: Sendable, Hashable {
        public let weightKg: Double
        public let reps: Int
    }

    /// Ramp to a working weight: empty bar x10, then 50 % x5, 70 % x3, 85 % x1, rounded to `stepKg`.
    /// Steps at or below the previous one, below the bar, or at the working weight are skipped.
    public static func warmUp(workingKg: Double, barKg: Double = defaultBarKg, stepKg: Double = 2.5) -> [WarmUpSet] {
        guard workingKg.isFinite, workingKg > barKg, stepKg > 0 else { return [] }
        let ramp: [(Double, Int)] = [(0, 10), (0.5, 5), (0.7, 3), (0.85, 1)]
        var result: [WarmUpSet] = []
        for (fraction, reps) in ramp {
            let raw = fraction == 0 ? barKg : workingKg * fraction
            let weight = (raw / stepKg).rounded() * stepKg
            let previous = result.last?.weightKg ?? 0
            guard weight >= barKg, workingKg > weight, weight > previous else { continue }
            result.append(WarmUpSet(weightKg: weight, reps: reps))
        }
        return result
    }

    // MARK: - Percentage table

    public struct PercentRow: Sendable, Hashable {
        public let percent: Int
        public let weightKg: Double
        /// Epley-inverse rep estimate at this percentage; nil above 10 reps.
        public let reps: Int?
    }

    /// 100 % down to 50 % in 5 % steps. Weights round to 0.5 kg.
    public static func percentTable(oneRepMaxKg: Double) -> [PercentRow] {
        guard oneRepMaxKg.isFinite, oneRepMaxKg > 0 else { return [] }
        return stride(from: 100, through: 50, by: -5).map { percent in
            let fraction = Double(percent) / 100
            let reps = Int((30 * (1 / fraction - 1)).rounded())
            return PercentRow(
                percent: percent,
                weightKg: (oneRepMaxKg * fraction * 2).rounded() / 2,
                reps: reps <= 10 ? max(1, reps) : nil
            )
        }
    }

    // MARK: - Double progression

    public struct Suggestion: Sendable, Hashable {
        public enum Kind: Sendable, Hashable { case addWeight, addReps }
        public let kind: Kind
        public let weightKg: Double
        public let reps: Int
    }

    /// Double progression: when every set reached `repMax`, add `incrementKg` and restart at `repMin`;
    /// otherwise keep the weight and aim one rep above the weakest set. Nil without sets.
    public static func progression(
        lastSets: [(weightKg: Double, reps: Int)],
        repMin: Int,
        repMax: Int,
        incrementKg: Double = 2.5
    ) -> Suggestion? {
        guard let weight = lastSets.map(\.weightKg).max(), weight > 0 else { return nil }
        let top = lastSets.filter { $0.weightKg == weight }
        let weakest = top.map(\.reps).min() ?? 0
        if weakest >= repMax {
            return Suggestion(kind: .addWeight, weightKg: weight + incrementKg, reps: repMin)
        }
        return Suggestion(kind: .addReps, weightKg: weight, reps: max(weakest + 1, repMin))
    }
}
