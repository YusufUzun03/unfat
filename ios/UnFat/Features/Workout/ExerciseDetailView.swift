import SwiftUI

/// One exercise: muscles, equipment, how-to steps and a link to the user's own history.
/// Callers provide the `NavigationStack` (sheet) or push it.
struct ExerciseDetailView: View {
    let item: ExerciseItem
    @Environment(\.modelContext) private var context

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                heroCard

                if !item.instructions.isEmpty {
                    CardSectionTitle("Nasıl yapılır")
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        ForEach(Array(item.instructions.enumerated()), id: \.offset) { index, step in
                            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                                Text(verbatim: "\(index + 1)")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Palette.accent)
                                    .frame(width: 22, height: 22)
                                    .background(Palette.accent.opacity(0.14), in: .circle)
                                Text(verbatim: step)
                            }
                            .accessibilityElement(children: .combine)
                        }
                        Text("Adımlar free-exercise-db kaynağından, İngilizce.")
                            .font(.footnote)
                            .foregroundStyle(Palette.secondaryLabel)
                    }
                    .cardSurface()
                }

                if let oneRM = WorkoutSessionService.bestOneRepMax(forRef: item.id, in: context) {
                    PercentTableSection(oneRepMaxKg: oneRM)
                }

                NavigationLink {
                    ExerciseProgressView(ref: item.id)
                } label: {
                    HStack {
                        Label("Gelişim ve rekorlar", systemImage: "chart.line.uptrend.xyaxis")
                            .foregroundStyle(Palette.accent)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Palette.secondaryLabel)
                    }
                    .cardSurface()
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Spacing.sideMargin)
            .padding(.vertical, Spacing.md)
        }
        .background(Palette.groupedBackground)
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text("Ana kas")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.65))
                Text(verbatim: item.muscle.title)
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.xs) {
                    chip(item.equipment.title, systemImage: "dumbbell")
                    ForEach(item.secondaryMuscles, id: \.self) { muscle in
                        chip(muscle.title, systemImage: nil)
                    }
                }
            }
        }
        .heroSurface(padding: Spacing.lg)
    }

    private func chip(_ title: String, systemImage: String?) -> some View {
        HStack(spacing: Spacing.xxs) {
            if let systemImage { Image(systemName: systemImage) }
            Text(verbatim: title)
        }
        .font(.footnote.weight(.medium))
        .lineLimit(1)
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
        .background(.white.opacity(0.14), in: .capsule)
    }
}

#Preview {
    NavigationStack {
        ExerciseDetailView(item: ExerciseCatalog(seed: .shared).items.first!)
    }
}
