import SwiftData
import SwiftUI
import UnFatCore

/// Weekly sets per muscle (last 7 days) on a front/back body map plus a list with frequency.
struct MuscleVolumeView: View {
    @Query(sort: \WorkoutSession.startedAt, order: .reverse) private var sessions: [WorkoutSession]
    @Query private var customExercises: [CustomExercise]
    var now: Date = .now

    private var entries: [MuscleVolume.Entry] {
        Self.entries(sessions: sessions, custom: customExercises, since: now.addingTimeInterval(-7 * 86_400))
    }

    /// Counted strength sets of finished sessions since `since`, with their muscles.
    static func entries(sessions: [WorkoutSession], custom: [CustomExercise], since: Date) -> [MuscleVolume.Entry] {
        let catalog = ExerciseCatalog(seed: .shared, custom: custom.map(ExerciseItem.init(custom:)))
        return sessions.filter { $0.endedAt != nil && $0.startedAt >= since }.flatMap { session in
            session.sortedExercises.compactMap { exercise -> MuscleVolume.Entry? in
                guard let item = catalog.item(ref: exercise.exerciseRef), item.kind == .strength else { return nil }
                let sets = exercise.sortedSetLogs.filter(\.countsTowardStats).count
                return MuscleVolume.Entry(
                    day: session.startedAt,
                    primary: item.muscle.rawValue,
                    secondary: item.secondaryMuscles.map(\.rawValue),
                    sets: sets
                )
            }
        }
    }

    private static let listed: [Muscle] = [
        .chest, .back, .shoulders, .biceps, .triceps, .forearms, .core, .quads, .hamstrings, .glutes, .calves,
    ]

    var body: some View {
        let entries = entries
        let sets = MuscleVolume.weeklySets(entries)
        let frequency = MuscleVolume.frequency(entries)
        ScrollView {
            VStack(spacing: Spacing.md) {
                VStack(spacing: Spacing.sm) {
                    HStack(spacing: Spacing.lg) {
                        BodyMap(back: false, sets: sets)
                        BodyMap(back: true, sets: sets)
                    }
                    .frame(height: 260)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                    Text("Son 7 gün, ısınma setleri hariç. Ana kas 1 set, yardımcı kas yarım set sayılır. Hedef: haftada 10–20 set.")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.65))
                }
                .heroSurface(padding: Spacing.lg)

                CardSectionTitle("Haftalık set")
                VStack(spacing: Spacing.md) {
                    ForEach(Self.listed, id: \.self) { muscle in
                        let value = sets[muscle.rawValue] ?? 0
                        VStack(spacing: Spacing.xs) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(muscle.title)
                                Text("\(frequency[muscle.rawValue] ?? 0) gün")
                                    .font(.caption)
                                    .foregroundStyle(Palette.secondaryLabel)
                                Spacer(minLength: Spacing.sm)
                                Text(value, format: .number.precision(.fractionLength(0...1)))
                                    .roundedNumbers()
                                    .foregroundStyle(MuscleVolume.status(forSets: value) == .inRange ? Palette.accent : Palette.label)
                            }
                            Capsule()
                                .fill(Palette.track)
                                .frame(height: 6)
                                .overlay(alignment: .leading) {
                                    GeometryReader { proxy in
                                        Capsule()
                                            .fill(Palette.accent)
                                            .frame(width: proxy.size.width * min(value / MuscleVolume.targetSets.upperBound, 1))
                                    }
                                }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .cardSurface()
            }
            .padding(.horizontal, Spacing.sideMargin)
            .padding(.vertical, Spacing.md)
        }
        .background(Palette.groupedBackground)
        .navigationTitle("Kas hacmi")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Simple own drawing: rounded blocks per muscle region, shaded by weekly sets against the target.
private struct BodyMap: View {
    let back: Bool
    let sets: [String: Double]

    /// Regions in a 100 x 200 box: muscle, rect.
    private var regions: [(Muscle, CGRect)] {
        if back {
            return [
                (.shoulders, CGRect(x: 14, y: 36, width: 72, height: 16)),
                (.back, CGRect(x: 30, y: 54, width: 40, height: 44)),
                (.triceps, CGRect(x: 8, y: 54, width: 16, height: 36)),
                (.triceps, CGRect(x: 76, y: 54, width: 16, height: 36)),
                (.forearms, CGRect(x: 4, y: 94, width: 15, height: 38)),
                (.forearms, CGRect(x: 81, y: 94, width: 15, height: 38)),
                (.glutes, CGRect(x: 30, y: 102, width: 40, height: 22)),
                (.hamstrings, CGRect(x: 28, y: 126, width: 20, height: 38)),
                (.hamstrings, CGRect(x: 52, y: 126, width: 20, height: 38)),
                (.calves, CGRect(x: 30, y: 168, width: 16, height: 30)),
                (.calves, CGRect(x: 54, y: 168, width: 16, height: 30)),
            ]
        }
        return [
            (.shoulders, CGRect(x: 14, y: 36, width: 72, height: 16)),
            (.chest, CGRect(x: 30, y: 54, width: 40, height: 22)),
            (.core, CGRect(x: 36, y: 78, width: 28, height: 40)),
            (.biceps, CGRect(x: 8, y: 54, width: 16, height: 36)),
            (.biceps, CGRect(x: 76, y: 54, width: 16, height: 36)),
            (.forearms, CGRect(x: 4, y: 94, width: 15, height: 38)),
            (.forearms, CGRect(x: 81, y: 94, width: 15, height: 38)),
            (.quads, CGRect(x: 28, y: 122, width: 20, height: 44)),
            (.quads, CGRect(x: 52, y: 122, width: 20, height: 44)),
            (.calves, CGRect(x: 30, y: 170, width: 16, height: 28)),
            (.calves, CGRect(x: 54, y: 170, width: 16, height: 28)),
        ]
    }

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 100, size.height / 200)
            let originX = (size.width - 100 * scale) / 2
            func rect(_ r: CGRect) -> CGRect {
                CGRect(x: originX + r.minX * scale, y: r.minY * scale, width: r.width * scale, height: r.height * scale)
            }
            let head = rect(CGRect(x: 40, y: 6, width: 20, height: 24))
            context.fill(Path(ellipseIn: head), with: .color(.white.opacity(0.12)))
            for (muscle, frame) in regions {
                let value = sets[muscle.rawValue] ?? 0
                let level = min(value / MuscleVolume.targetSets.upperBound, 1)
                let path = Path(roundedRect: rect(frame), cornerRadius: 6 * scale)
                context.fill(path, with: .color(.white.opacity(0.12)))
                if level > 0 {
                    context.fill(path, with: .color(Palette.accent.opacity(0.25 + 0.75 * level)))
                }
            }
        }
        .padding(.bottom, 20)
        .overlay(alignment: .bottom) {
            Text(back ? "Arka" : "Ön")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.65))
        }
    }
}
