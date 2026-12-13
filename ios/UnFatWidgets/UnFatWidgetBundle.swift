import SwiftUI
import WidgetKit

@main
struct UnFatWidgetBundle: WidgetBundle {
    var body: some Widget {
        CalorieWidget()
        WaterWidget()
        WorkoutLiveActivity()
    }
}
