import SwiftData
import SwiftUI

/// Builds a recipe from foods and grams; saving creates a custom food whose serving is one portion.
struct RecipeBuilderView: View {
    let onCreated: (CustomFood) -> Void

    @Environment(\.modelContext) private var context
    @Query private var customFoods: [CustomFood]
    @Query private var cachedProducts: [CachedProduct]
    @State private var name = ""
    @State private var servings = 4
    @State private var ingredients: [RecipeIngredient] = []
    @State private var searchText = ""
    @State private var saveFailed = false

    private var results: [LoggableFood] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        return Array(FoodLogService.search(query, customFoods: customFoods, cachedProducts: cachedProducts).prefix(8))
    }

    private var draft: CustomFoodDraft? {
        RecipeBuilder.draft(name: name.trimmingCharacters(in: .whitespacesAndNewlines), servings: servings, ingredients: ingredients)
    }

    private var canSave: Bool { !(draft?.trimmedName.isEmpty ?? true) }

    var body: some View {
        Form {
            Section("Ad") {
                TextField("Tarif adı", text: $name)
                    .textInputAutocapitalization(.sentences)
                Stepper(value: $servings, in: 1...30) {
                    Text("\(servings) porsiyon")
                }
            }

            Section("Malzemeler") {
                ForEach($ingredients) { $item in
                    HStack(spacing: Spacing.xs) {
                        Text(verbatim: item.food.name).lineLimit(1)
                        Spacer(minLength: Spacing.xs)
                        TextField("g", value: $item.grams, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 70)
                        Text(verbatim: "g").foregroundStyle(Palette.secondaryLabel)
                    }
                }
                .onDelete { ingredients.remove(atOffsets: $0) }
                TextField("Malzeme ara", text: $searchText)
                ForEach(results) { food in
                    Button {
                        ingredients.append(RecipeIngredient(food: food, grams: 100))
                        searchText = ""
                    } label: {
                        Label(food.name, systemImage: "plus.circle").foregroundStyle(Palette.label)
                    }
                }
            }

            if !ingredients.isEmpty {
                Section {
                    LabeledContent("Toplam") {
                        Text("\(RecipeBuilder.totalGrams(ingredients).formatted(.number.precision(.fractionLength(0)))) g")
                            .roundedNumbers()
                    }
                    LabeledContent("Porsiyon başına") {
                        Text("\((RecipeBuilder.totalKcal(ingredients) / Double(servings)).formatted(.number.precision(.fractionLength(0)))) kcal")
                            .roundedNumbers()
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Tarif")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Kaydet", action: save).disabled(!canSave)
            }
        }
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Bilgilerin kaydedilirken bir hata oluştu. Tekrar dene.")
        }
    }

    private func save() {
        guard let draft else { return }
        do {
            onCreated(try FoodLogService.createCustomFood(draft, in: context))
        } catch {
            saveFailed = true
        }
    }
}
