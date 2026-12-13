import AppIntents
import SwiftData

/// Opens the on-disk store for an intent run. shortcut: a second container beside the app's own, fine for
/// small writes; switch to a shared container if the system starts running intents out of process.
@MainActor
private func intentContext() throws -> ModelContext {
    let container = try ModelContainerFactory.makePersistent(syncEnabled: SyncPreference.isEnabled())
    return container.mainContext
}

struct AddWaterIntent: AppIntent {
    static let title: LocalizedStringResource = "Su ekle"
    static let description = IntentDescription("Bugünün su toplamına bir bardak ekler.")

    @Parameter(title: "Miktar (ml)", default: 250)
    var ml: Int

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = try intentContext()
        try WaterService.add(ml: max(1, ml), in: context)
        WidgetSnapshotWriter.update(context: context)
        return .result(dialog: "\(ml) ml su eklendi.")
    }
}

struct LogCaloriesIntent: AppIntent {
    static let title: LocalizedStringResource = "Kalori ekle"
    static let description = IntentDescription("Hızlı kalori girişi yapar.")

    @Parameter(title: "Kalori (kcal)")
    var kcal: Int

    @Parameter(title: "Ad", default: "Hızlı giriş")
    var name: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = try intentContext()
        try FoodLogService.logQuick(name: name, kcal: Double(kcal), in: context)
        WidgetSnapshotWriter.update(context: context)
        return .result(dialog: "\(kcal) kcal eklendi.")
    }
}

struct LogWeightIntent: AppIntent {
    static let title: LocalizedStringResource = "Kilo kaydet"
    static let description = IntentDescription("Bugünkü tartıyı kaydeder.")

    @Parameter(title: "Kilo (kg)")
    var kg: Double

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard kg > 20, kg < 400 else { throw $kg.needsValueError("Geçerli bir kilo gir.") }
        let context = try intentContext()
        try ProgressData.addWeight(kg: kg, date: .now, in: context)
        return .result(dialog: "Kilo kaydedildi.")
    }
}

struct UnFatShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AddWaterIntent(), phrases: ["\(.applicationName) su ekle"], shortTitle: "Su ekle", systemImageName: "drop")
        AppShortcut(intent: LogCaloriesIntent(), phrases: ["\(.applicationName) kalori ekle"], shortTitle: "Kalori ekle", systemImageName: "flame")
        AppShortcut(intent: LogWeightIntent(), phrases: ["\(.applicationName) kilo kaydet"], shortTitle: "Kilo kaydet", systemImageName: "scalemass")
    }
}
