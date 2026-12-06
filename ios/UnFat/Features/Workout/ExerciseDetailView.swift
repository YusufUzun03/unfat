import SwiftUI

/// One exercise: muscles, equipment, how-to steps and a link to the user's own history.
/// Callers provide the `NavigationStack` (sheet) or push it.
struct ExerciseDetailView: View {
    let item: ExerciseItem
    @Environment(\.modelContext) private var context

    var body: some View {
        List {
            Section {
                LabeledContent("Ana kas") { Text(verbatim: item.muscle.title) }
                if !item.secondaryMuscles.isEmpty {
                    LabeledContent("Yardımcı kaslar") {
                        Text(verbatim: item.secondaryMuscles.map(\.title).formatted(.list(type: .and, width: .narrow)))
                            .multilineTextAlignment(.trailing)
                    }
                }
                LabeledContent("Ekipman") { Text(verbatim: item.equipment.title) }
            }
            if !item.instructions.isEmpty {
                Section {
                    ForEach(Array(item.instructions.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                            Text(verbatim: "\(index + 1)")
                                .font(.footnote.monospacedDigit())
                                .foregroundStyle(Palette.secondaryLabel)
                                .frame(minWidth: 16, alignment: .trailing)
                            Text(verbatim: step)
                        }
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("Nasıl yapılır")
                } footer: {
                    Text("Adımlar free-exercise-db kaynağından, İngilizce.")
                }
            }
            if let oneRM = WorkoutSessionService.bestOneRepMax(forRef: item.id, in: context) {
                PercentTableSection(oneRepMaxKg: oneRM)
            }
            Section {
                NavigationLink {
                    ExerciseProgressView(ref: item.id)
                } label: {
                    Label("Gelişim ve rekorlar", systemImage: "chart.line.uptrend.xyaxis")
                }
            }
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        ExerciseDetailView(item: ExerciseCatalog(seed: .shared).items.first!)
    }
}
