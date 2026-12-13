import AppIntents
import Foundation
import WidgetKit

/// Water added from the widget that the app has not written to the database yet. Widgets never touch
/// SwiftData: the app drains this on the next activation and rewrites the snapshot.
enum PendingWater {
    static let key = "pendingWaterMl"
    static let glassMl = 250
    private static var defaults: UserDefaults? { UserDefaults(suiteName: AppGroup.identifier) }

    static func add(_ ml: Int) {
        guard let defaults else { return }
        defaults.set(defaults.integer(forKey: key) + ml, forKey: key)
    }

    /// Returns and clears the pending amount.
    static func drain() -> Int {
        guard let defaults else { return 0 }
        let ml = defaults.integer(forKey: key)
        if ml != 0 { defaults.removeObject(forKey: key) }
        return ml
    }
}

/// "+250 ml" button on the water widget.
struct AddWaterWidgetIntent: AppIntent {
    static let title: LocalizedStringResource = "Su ekle"
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult {
        PendingWater.add(PendingWater.glassMl)
        // Show the new total at once; the app replaces the snapshot with the database value later.
        if var snapshot = WidgetSnapshotStore.read() {
            snapshot = WidgetSnapshotDisplay.snapshot(stored: snapshot, now: .now)
            snapshot.waterMl = (snapshot.waterMl ?? 0) + PendingWater.glassMl
            try? WidgetSnapshotStore.write(snapshot)
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
