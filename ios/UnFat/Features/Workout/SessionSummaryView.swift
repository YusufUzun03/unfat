import SwiftData
import SwiftUI

/// Numbers, personal records and per-exercise sets of a finished session.
/// Used right after "Bitir" (with a "Tamam" button) and read-only from history.
struct SessionSummaryView: View {
    let summary: SessionSummary
    let session: WorkoutSession?
    let onDone: (() -> Void)?
    @State private var celebrate = false
    @State private var shown = false

    init(summary: SessionSummary, session: WorkoutSession? = nil, onDone: (() -> Void)? = nil) {
        self.summary = summary
        self.session = session
        self.onDone = onDone
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                heroCard

                HStack(spacing: Spacing.sm) {
                    StatTile(value: WorkoutFormat.kcal(summary.energyKcal), caption: "Enerji", systemImage: "flame")
                    StatTile(value: summary.doneSetCount.formatted(), caption: "Set", systemImage: "checkmark.circle")
                    StatTile(value: summary.exerciseCount.formatted(), caption: "Egzersiz", systemImage: "dumbbell")
                }

                if !summary.records.isEmpty {
                    CardSectionTitle("Rekorlar")
                    VStack(spacing: Spacing.sm) {
                        ForEach(Array(summary.records.enumerated()), id: \.element.id) { index, record in
                            recordCard(record)
                                .opacity(shown ? 1 : 0)
                                .offset(y: shown ? 0 : 16)
                                .animation(.spring(duration: 0.45, bounce: 0.2).delay(0.5 + 0.2 * Double(index)), value: shown)
                        }
                    }
                }

                if let session {
                    let exercises = session.sortedExercises.filter { exercise in
                        exercise.sortedSetLogs.contains(where: \.isDone)
                    }
                    if !exercises.isEmpty {
                        CardSectionTitle("Egzersizler")
                        VStack(spacing: Spacing.sm) {
                            ForEach(exercises) { exercise in
                                exerciseCard(exercise)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Spacing.sideMargin)
            .padding(.vertical, Spacing.md)
        }
        .background(Palette.groupedBackground)
        // Celebrate new records once, only right after finishing (not when reading history).
        .task {
            shown = true
            if onDone != nil, !summary.records.isEmpty { celebrate = true }
        }
        .sensoryFeedback(.success, trigger: celebrate) { _, new in new }
        .toolbar {
            if let onDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tamam", action: onDone)
                }
            }
        }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Label("Antrenman tamamlandı", systemImage: "checkmark.seal.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.accent)
            HStack(alignment: .firstTextBaseline) {
                heroValue(WorkoutFormat.duration(summary.duration), "Süre")
                Spacer(minLength: Spacing.md)
                heroValue(WorkoutFormat.kg(shown ? summary.volumeKg : 0), "Hacim", value: shown ? summary.volumeKg : 0)
            }
        }
        .heroSurface(padding: Spacing.lg)
    }

    private func heroValue(_ value: String, _ caption: LocalizedStringKey, value number: Double? = nil) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(verbatim: value)
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText(value: number ?? 0))
                .animation(.easeOut(duration: 1.0), value: number)
            Text(caption)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.65))
        }
    }

    private func recordCard(_ record: RecordItem) -> some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: "trophy.fill")
                .font(.title3)
                .foregroundStyle(Palette.accent)
                .symbolEffect(.bounce, value: celebrate)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(verbatim: record.exerciseName)
                    .font(.body.weight(.medium))
                Text(verbatim: record.kind.title)
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryLabel)
            }
            Spacer(minLength: Spacing.sm)
            Text(verbatim: WorkoutFormat.kg(record.valueKg))
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.accent)
        }
        .cardSurface()
    }

    private func exerciseCard(_ exercise: SessionExercise) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(verbatim: exercise.exerciseName)
                .font(.body.weight(.semibold))
            ForEach(Array(exercise.sortedSetLogs.filter(\.isDone).enumerated()), id: \.offset) { index, log in
                HStack {
                    Text(verbatim: "\(index + 1)")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Palette.accent)
                        .frame(width: 22, height: 22)
                        .background(Palette.accent.opacity(0.14), in: .circle)
                    Text(verbatim: "\(WorkoutFormat.kg(log.weightKg)) × \(log.reps)")
                        .roundedNumbers()
                    Spacer(minLength: 0)
                }
            }
        }
        .cardSurface()
    }
}

/// Read-only summary of a past session: computes the summary (including the records it set).
struct SessionDetailView: View {
    let session: WorkoutSession

    @Environment(\.modelContext) private var context
    @Query(sort: \CustomExercise.createdAt) private var customExercises: [CustomExercise]
    @Environment(\.dismiss) private var dismiss
    @State private var summary: SessionSummary?
    @State private var confirmsDelete = false
    @State private var deleteFailed = false

    var body: some View {
        Group {
            if let summary {
                SessionSummaryView(summary: summary, session: session)
            } else {
                Color.clear
            }
        }
        .navigationTitle(session.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Sil", systemImage: "trash", role: .destructive) { confirmsDelete = true }
            }
        }
        .confirmationDialog("Antrenman silinsin mi?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Sil", role: .destructive) {
                do {
                    try WorkoutSessionService.discard(session, in: context)
                    refreshWidgetSnapshot(context)
                    dismiss()
                } catch {
                    deleteFailed = true
                }
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Setler ve rekorlar geçmişten kalkar. Geri alınamaz.")
        }
        .alert("Kaydedilemedi", isPresented: $deleteFailed) {
            Button("Tamam", role: .cancel) {}
        }
        .task {
            let catalog = ExerciseCatalog(seed: .shared, custom: customExercises.map(ExerciseItem.init(custom:)))
            summary = try? WorkoutSessionService.summary(for: session, catalog: catalog, in: context)
        }
    }
}
