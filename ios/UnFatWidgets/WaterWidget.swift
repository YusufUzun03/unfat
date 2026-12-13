import AppIntents
import SwiftUI
import WidgetKit

struct WaterWidgetView: View {
    let snapshot: WidgetSnapshot

    private var goal: Int { max(snapshot.waterGoalMl ?? 2500, 1) }
    private var drunk: Int { snapshot.waterMl ?? 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text("Su", tableName: widgetStringTable)
            } icon: {
                Image(systemName: "drop.fill")
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(WidgetPalette.accent)
            Spacer(minLength: 0)
            Text(verbatim: String(format: "%.2f L", Double(drunk) / 1000))
                .font(.system(.title, design: .rounded, weight: .bold))
                .minimumScaleFactor(0.7)
            ProgressView(value: min(Double(drunk) / Double(goal), 1))
                .tint(WidgetPalette.accent)
            Button(intent: AddWaterWidgetIntent()) {
                Text(verbatim: "+\(PendingWater.glassMl) ml")
                    .font(.footnote.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 28)
            }
            .buttonStyle(.borderedProminent)
            .tint(WidgetPalette.accent)
        }
    }
}

struct WaterWidget: Widget {
    static let kind = "WaterWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: CalorieProvider()) { entry in
            WaterWidgetView(snapshot: entry.snapshot)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName(LocalizedStringResource("Su", table: widgetStringTable))
        .description(LocalizedStringResource("Su içtikçe tek dokunuşla ekle.", table: widgetStringTable))
        .supportedFamilies([.systemSmall])
    }
}
