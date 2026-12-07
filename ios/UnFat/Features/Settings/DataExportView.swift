import SwiftData
import SwiftUI

/// Settings > "Veriyi dışa aktar": three CSV files through the share sheet. Nothing leaves the device
/// unless the user picks a destination.
struct DataExportView: View {
    @Query private var foods: [FoodEntry]
    @Query private var weights: [WeightEntry]
    @Query private var sessions: [WorkoutSession]

    var body: some View {
        List {
            Section {
                export("Yemek kayıtları", count: foods.count, file: CSVFile(name: "unfat-food.csv", text: DataExport.foodCSV(foods)))
                export("Kilo", count: weights.count, file: CSVFile(name: "unfat-weight.csv", text: DataExport.weightCSV(weights)))
                export("Antrenman setleri", count: sessions.count, file: CSVFile(name: "unfat-workouts.csv", text: DataExport.workoutCSV(sessions)))
            } footer: {
                Text("CSV dosyası Numbers, Excel ve Google Sheets ile açılır.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.groupedBackground)
        .navigationTitle("Veriyi dışa aktar")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func export(_ title: LocalizedStringKey, count: Int, file: CSVFile) -> some View {
        ShareLink(item: file, preview: SharePreview(file.name)) {
            LabeledContent {
                Text("\(count)").foregroundStyle(Palette.secondaryLabel).roundedNumbers()
            } label: {
                Label(title, systemImage: "square.and.arrow.up")
            }
        }
        .disabled(count == 0)
    }
}
