import UniformTypeIdentifiers
import SwiftData
import SwiftUI

/// Settings > "Veriyi dışa aktar": three CSV files through the share sheet. Nothing leaves the device
/// unless the user picks a destination.
struct DataExportView: View {
    @Query private var foods: [FoodEntry]
    @Query private var weights: [WeightEntry]
    @Query private var sessions: [WorkoutSession]
    @Environment(\.modelContext) private var context
    @State private var picking = false
    @State private var importMessage: String?

    var body: some View {
        List {
            Section {
                export("Yemek kayıtları", count: foods.count, file: CSVFile(name: "unfat-food.csv", text: DataExport.foodCSV(foods)))
                export("Kilo", count: weights.count, file: CSVFile(name: "unfat-weight.csv", text: DataExport.weightCSV(weights)))
                export("Antrenman setleri", count: sessions.count, file: CSVFile(name: "unfat-workouts.csv", text: DataExport.workoutCSV(sessions)))
            } footer: {
                Text("CSV dosyası Numbers, Excel ve Google Sheets ile açılır.")
            }
            Section {
                Button {
                    picking = true
                } label: {
                    Label("Strong / Hevy dosyası içe aktar", systemImage: "square.and.arrow.down")
                }
            } footer: {
                Text("Ağırlıklar kg kabul edilir. Aynı ad ve saatteki antrenmanlar atlanır.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.groupedBackground)
        .navigationTitle("Veriyi dışa aktar")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $picking, allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
            importFile(result)
        }
        .alert(importMessage ?? "", isPresented: Binding(get: { importMessage != nil }, set: { if !$0 { importMessage = nil } })) {
            Button("Tamam", role: .cancel) {}
        }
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

    private func importFile(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let rows = WorkoutImport.rows(from: try String(contentsOf: url, encoding: .utf8))
            guard !rows.isEmpty else {
                importMessage = String(localized: "Dosyada tanınan set bulunamadı.")
                return
            }
            let custom = (try? context.fetch(FetchDescriptor<CustomExercise>())) ?? []
            let catalog = ExerciseCatalog(seed: .shared, custom: custom.map(ExerciseItem.init(custom:)))
            let done = try WorkoutImport.importRows(rows, catalog: catalog, in: context)
            importMessage = String(localized: "\(done.sessions) antrenman, \(done.sets) set eklendi.")
        } catch {
            importMessage = String(localized: "Dosya okunamadı.")
        }
    }
}
