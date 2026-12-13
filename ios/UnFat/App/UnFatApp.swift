import SwiftData
import SwiftUI

@main
struct UnFatApp: App {
    /// Built once at launch (see `ModelContainerFactory.makeForApp()`): the iCloud sync preference is
    /// read here, so toggling sync applies on the next launch. DEBUG + `-UNFAT_SCREEN` uses fixtures.
    private let modelContainer: ModelContainer
    /// Workout Live Activity and the shared rest timer; in the environment of every screen.
    private let liveActivity: WorkoutLiveActivityController
    /// Health reads and workout writes; in the environment of every screen. Never live in tests or screenshots.
    private let health: HealthSyncService

    @Environment(\.scenePhase) private var scenePhase

    init() {
        let container = ModelContainerFactory.makeForApp()
        modelContainer = container
        let controller = WorkoutLiveActivityController(
            container: container,
            rest: RestTimerController(),
            isLive: WorkoutLiveActivityController.shouldRunLive()
        )
        liveActivity = controller
        health = HealthSyncService(source: HealthSyncService.makeSource())
        // Restore first, then accept the Live Activity buttons: an intent that woke the app in the
        // background finds the rest timer and the session already in place.
        controller.launch()
        WorkoutIntentBridge.handler = { [controller] action in
            await controller.handle(action)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(liveActivity)
                .environment(health)
        }
        .modelContainer(modelContainer)
        .onChange(of: scenePhase) { _, newPhase in
            // ActivityKit only starts activities in the foreground: this retries a start that was
            // too early at launch, and refreshes the activity after the app was away.
            if newPhase == .active {
                liveActivity.sync()
                // Reads Health only after the authorization request was shown once.
                Task { await health.refresh(in: modelContainer.mainContext) }
                Task { await replanMealReminder() }
                drainWidgetWater()
            }
        }
    }

    /// Re-plans the daily reminder so it skips a day that is already logged.
    @MainActor
    private func replanMealReminder() async {
        let defaults = UserDefaults.standard
        let start = Calendar.current.startOfDay(for: .now)
        let descriptor = FetchDescriptor<FoodEntry>(predicate: #Predicate { $0.loggedAt >= start })
        let logged = ((try? modelContainer.mainContext.fetchCount(descriptor)) ?? 0) > 0
        await MealReminder.reschedule(
            enabled: defaults.bool(forKey: MealReminder.enabledKey),
            hour: defaults.object(forKey: MealReminder.hourKey) as? Int ?? MealReminder.defaultHour,
            hasLoggedToday: logged
        )
    }

    /// Writes water added from the widget into the database, then refreshes the snapshot.
    @MainActor
    private func drainWidgetWater() {
        let ml = PendingWater.drain()
        guard ml > 0 else { return }
        let context = modelContainer.mainContext
        try? WaterService.add(ml: ml, in: context)
        WidgetSnapshotWriter.update(context: context)
    }
}
