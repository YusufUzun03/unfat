#if DEBUG
import SwiftData
import SwiftUI
import UnFatCore

/// Progress screens reachable from `-UNFAT_SCREEN` (the plain `progress` route is the tab itself).
enum ProgressDebugScreen: Hashable, Sendable {
    /// 90 day range selected.
    case range90
    /// No weigh-ins, food entries or workouts.
    case empty
    /// The "Kilo ekle" sheet content.
    case weightEntry
    /// Detail of the most recently trained fixture exercise.
    case exercise
    case measurements, nutrition, workouts, goal, photos, year
    /// The weekly check-in sheet content, built from the fixture data.
    case checkIn
}

/// Each route gets its own in-memory container so the shared fixture container stays untouched.
struct ProgressDebugView: View {
    let kind: ProgressDebugScreen
    @State private var container: ModelContainer?
    @State private var exerciseRef: String?

    var body: some View {
        Group {
            if let container {
                content
                    .modelContainer(container)
            } else {
                Color.clear
            }
        }
        .task {
            if container == nil { make() }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch kind {
        case .range90:
            ProgressScreen(initialRange: .days90)
        case .empty:
            ProgressScreen()
        case .weightEntry:
            WeightEntrySheet(initialText: "81,6")
        case .exercise:
            NavigationStack {
                if let exerciseRef {
                    ExerciseProgressView(ref: exerciseRef)
                }
            }
        case .checkIn:
            WeeklyCheckInView(snapshot: checkInSnapshot, currentTargetKcal: checkInTarget, workouts: checkInWorkouts) { _ in }
        case .measurements: NavigationStack { MeasurementsView() }
        case .nutrition: NavigationStack { NutritionHistoryView() }
        case .workouts: NavigationStack { WorkoutStatsView() }
        case .goal: NavigationStack { GoalProjectionView() }
        case .photos: NavigationStack { ProgressPhotosView() }
        case .year: NavigationStack { YearSummaryScreen() }
        }
    }

    // The made container is applied to `content`, so read its own context, not the environment's.
    private var context: ModelContext { container!.mainContext }
    private var profile: UserProfile? { (try? context.fetch(FetchDescriptor<UserProfile>()))?.first }
    private var checkInWorkouts: [WorkoutRecord] {
        let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>())) ?? []
        return sessions.compactMap { session in
            WorkoutSessionService.duration(of: session).map { WorkoutRecord(start: session.startedAt, durationSeconds: $0, volumeKg: WorkoutSessionService.volumeKg(of: session)) }
        }
    }
    private var checkInTarget: Double { profile?.targetKcal ?? 0 }

    private var checkInSnapshot: ProgressSnapshot {
        let weights = (try? context.fetch(FetchDescriptor<WeightEntry>(sortBy: [SortDescriptor(\.date)]))) ?? []
        let foods = (try? context.fetch(FetchDescriptor<FoodEntry>(sortBy: [SortDescriptor(\.loggedAt)]))) ?? []
        return ProgressData.snapshot(
            weights: ProgressData.coreWeights(weights),
            intakes: ProgressData.intakes(foods),
            profile: profile.map(ProfileInputs.init),
            range: .days30,
            now: .now
        )
    }

    @MainActor
    private func make() {
        guard let made = try? ModelContainerFactory.makeInMemory() else { return }
        let context = made.mainContext
        Fixtures.populate(context, now: .now)
        if kind == .empty {
            try? context.delete(model: WeightEntry.self)
            try? context.delete(model: FoodEntry.self)
            try? context.delete(model: WorkoutSession.self)
            try? context.save()
        }
        if kind == .workouts { try? WorkoutFixture.useCatalogExercises(in: context) }
        if kind == .exercise {
            let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>())) ?? []
            exerciseRef = ProgressData.exerciseRows(sessions: sessions).first?.ref
        }
        container = made
    }
}
#endif
