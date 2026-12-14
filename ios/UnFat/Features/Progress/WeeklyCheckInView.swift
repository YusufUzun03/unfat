import SwiftUI
import UnFatCore

extension ProgressData {
    /// Trend weight change over the last 7 days (kg), nil with fewer than two points.
    static func weeklyTrendChangeKg(_ points: [TrendPoint]) -> Double? {
        let recent = points.suffix(8)
        guard recent.count >= 2, let first = recent.first, let last = recent.last else { return nil }
        return last.trendKg - first.trendKg
    }
}

/// Short weekly review opened from the energy card: this week's intake, the weight trend and the
/// target the adaptive estimate suggests. "Kabul et" applies it, "Aynı kalsın" closes without a change.
struct WeeklyCheckInView: View {
    let snapshot: ProgressSnapshot
    let currentTargetKcal: Double
    var workouts: [WorkoutRecord] = []
    let onAccept: (Double) -> Void

    @Environment(\.dismiss) private var dismiss

    private var weekMean: Double? { snapshot.weeks.last?.meanKcal }
    private var trendChange: Double? { ProgressData.weeklyTrendChangeKg(snapshot.points) }
    private var load: TrainingLoad { TrainingLoad.make(workouts: workouts, trendChangeKg: trendChange, now: .now) }
    private var offered: Double? { snapshot.energy.offeredTargetKcal }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Bu hafta ortalama alım") {
                        if let weekMean {
                            Text(WorkoutFormat.kcal(weekMean)).roundedNumbers()
                        } else {
                            Text(verbatim: "–").foregroundStyle(Palette.secondaryLabel)
                        }
                    }
                    LabeledContent("Kilo trendi (7 gün)") {
                        if let trendChange {
                            Text("\(trendChange.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always()))) kg")
                                .roundedNumbers()
                        } else {
                            Text(verbatim: "–").foregroundStyle(Palette.secondaryLabel)
                        }
                    }
                    LabeledContent("Mevcut hedef") {
                        Text(WorkoutFormat.kcal(currentTargetKcal)).roundedNumbers()
                    }
                }
                if !workouts.isEmpty {
                    Section("Antrenman (7 gün)") {
                        LabeledContent("Antrenman sayısı") { Text("\(load.sessions)").roundedNumbers() }
                        if let change = load.volumeChange {
                            LabeledContent("Hacim, önceki haftalara göre") {
                                Text(change.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always())))
                                    .roundedNumbers()
                            }
                        }
                        if load.deficitMayBeTooDeep {
                            Text("Kilo düşerken antrenman hacmin de düştü. Açık biraz büyük olabilir; hedefi hafifçe yükseltmeyi düşünebilirsin. Bu bir öneridir, tıbbi tavsiye değildir.")
                                .font(.footnote)
                                .foregroundStyle(Palette.secondaryLabel)
                        }
                    }
                }
                Section {
                    if let offered {
                        LabeledContent("Önerilen hedef") {
                            Text(WorkoutFormat.kcal(offered))
                                .foregroundStyle(Palette.accentText)
                                .roundedNumbers()
                        }
                        Button("Kabul et") {
                            onAccept(offered)
                            dismiss()
                        }
                        .foregroundStyle(Palette.accentText)
                        Button("Aynı kalsın") { dismiss() }
                    } else {
                        Text("Hedefin güncel, değişiklik gerekmiyor.")
                            .foregroundStyle(Palette.secondaryLabel)
                        Button("Tamam") { dismiss() }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.groupedBackground)
            .navigationTitle("Haftalık değerlendirme")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
