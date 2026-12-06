import SwiftUI
import UnFatCore

/// Bar weight and plate set for the plate calculator (Settings, `@AppStorage`).
enum GymSettings {
    static let barKey = "barKg"
    static let platesKey = "platesKg"
    static let allPlates: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]
    static let defaultPlatesString = allPlates.map { String($0) }.joined(separator: ",")

    static func plates(from string: String) -> [Double] {
        string.split(separator: ",").compactMap { Double($0) }
    }

    static func string(from plates: [Double]) -> String {
        plates.sorted(by: >).map { String($0) }.joined(separator: ",")
    }
}

/// Which plates to load per side for a target weight; the weight steps in 2.5 kg.
struct PlateCalculatorView: View {
    @State var targetKg: Double
    @AppStorage(GymSettings.barKey) private var barKg = TrainingTools.defaultBarKg
    @AppStorage(GymSettings.platesKey) private var platesString = GymSettings.defaultPlatesString
    @Environment(\.dismiss) private var dismiss

    init(targetKg: Double) {
        _targetKg = State(initialValue: max(targetKg, 0))
    }

    private var load: TrainingTools.PlateLoad {
        TrainingTools.plateLoad(targetKg: targetKg, barKg: barKg, plates: GymSettings.plates(from: platesString))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Stepper(value: $targetKg, in: 0...500, step: 2.5) {
                        LabeledContent("Hedef") {
                            Text("\(targetKg, format: .number.precision(.fractionLength(0...2))) kg")
                                .monospacedDigit()
                        }
                    }
                    LabeledContent("Bar") {
                        Text("\(barKg, format: .number.precision(.fractionLength(0...1))) kg").monospacedDigit()
                    }
                }
                Section {
                    if load.perSide.isEmpty {
                        Text(targetKg > barKg ? "Eldeki plakalarla yüklenemiyor." : "Sadece bar.")
                            .foregroundStyle(Palette.secondaryLabel)
                    } else {
                        ForEach(grouped, id: \.plate) { row in
                            LabeledContent {
                                Text(verbatim: "× \(row.count)").monospacedDigit()
                            } label: {
                                Text("\(row.plate, format: .number.precision(.fractionLength(0...2))) kg")
                                    .monospacedDigit()
                            }
                        }
                    }
                } header: {
                    Text("Her tarafa")
                } footer: {
                    if load.missingKg > 0 {
                        Text("Yüklenemeyen: \(load.missingKg, format: .number.precision(.fractionLength(0...2))) kg")
                    }
                }
            }
            .navigationTitle("Plaka hesabı")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                }
            }
        }
    }

    private var grouped: [(plate: Double, count: Int)] {
        var counts: [(plate: Double, count: Int)] = []
        for plate in load.perSide {
            if let last = counts.last, last.plate == plate {
                counts[counts.count - 1].count += 1
            } else {
                counts.append((plate, 1))
            }
        }
        return counts
    }
}

/// Percentages of a one-rep max with the matching working weights.
struct PercentTableSection: View {
    let oneRepMaxKg: Double

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            CardSectionTitle("1RM yüzdeleri")
            VStack(spacing: Spacing.sm) {
                ForEach(TrainingTools.percentTable(oneRepMaxKg: oneRepMaxKg), id: \.percent) { row in
                    HStack {
                        Text(verbatim: "%\(row.percent)").foregroundStyle(Palette.secondaryLabel)
                        Spacer()
                        Text("\(row.weightKg, format: .number.precision(.fractionLength(0...1))) kg")
                        if let reps = row.reps {
                            Text(verbatim: "× \(reps)")
                                .foregroundStyle(Palette.secondaryLabel)
                                .frame(minWidth: 44, alignment: .trailing)
                        } else {
                            Text(verbatim: "").frame(minWidth: 44)
                        }
                    }
                    .monospacedDigit()
                }
                Text("En iyi tahmini 1RM: \(oneRepMaxKg, format: .number.precision(.fractionLength(0...1))) kg. Tekrar sayıları Epley formülünden.")
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryLabel)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .cardSurface()
        }
    }
}

/// Settings section: bar weight and the plates you own.
struct PlateSettingsSection: View {
    @AppStorage(GymSettings.barKey) private var barKg = TrainingTools.defaultBarKg
    @AppStorage(GymSettings.platesKey) private var platesString = GymSettings.defaultPlatesString

    var body: some View {
        Section("Plakalar") {
            Stepper(value: $barKg, in: 0...30, step: 2.5) {
                LabeledContent("Bar") {
                    Text("\(barKg, format: .number.precision(.fractionLength(0...1))) kg").monospacedDigit()
                }
            }
            ForEach(GymSettings.allPlates, id: \.self) { plate in
                Toggle(isOn: binding(for: plate)) {
                    Text("\(plate, format: .number.precision(.fractionLength(0...2))) kg").monospacedDigit()
                }
            }
        }
    }

    private func binding(for plate: Double) -> Binding<Bool> {
        Binding(
            get: { GymSettings.plates(from: platesString).contains(plate) },
            set: { isOn in
                var plates = GymSettings.plates(from: platesString).filter { $0 != plate }
                if isOn { plates.append(plate) }
                platesString = GymSettings.string(from: plates)
            }
        )
    }
}
