import Foundation

/// One contextual sentence for the top of Today. Pure, so it is unit-tested; nil when there is no target.
enum TodayStatus {
    static func line(
        hour: Int,
        entryCount: Int,
        kcal: Double,
        kcalTarget: Double,
        protein: Double,
        proteinTarget: Double
    ) -> String? {
        guard kcalTarget > 0 else { return nil }
        if entryCount == 0 {
            return hour < 11
                ? String(localized: "Günaydın. Güne bir kahvaltıyla başla.")
                : String(localized: "Bugün henüz kayıt yok.")
        }
        if kcal > kcalTarget * 1.1 {
            return String(localized: "Hedefin biraz üstündesin, yarın dengelenir.")
        }
        if kcal >= kcalTarget {
            return String(localized: "Hedef tamam. Bugünlük bu kadar.")
        }
        let proteinLeft = Int((proteinTarget - protein).rounded())
        if kcal >= kcalTarget * 0.6, proteinTarget > 0, proteinLeft >= 10 {
            return String(localized: "Protein hedefine \(proteinLeft) g kaldı.")
        }
        let left = Int((kcalTarget - kcal).rounded())
        let prefix = hour < 11 ? String(localized: "Günaydın. ") : ""
        return prefix + String(localized: "\(left) kcal'in kaldı.")
    }
}
