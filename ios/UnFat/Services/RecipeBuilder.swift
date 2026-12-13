import Foundation

/// One ingredient of a recipe: a food snapshot and how many grams go into the pot.
struct RecipeIngredient: Identifiable, Equatable {
    let id = UUID()
    var food: LoggableFood
    var grams: Double

    static func == (lhs: RecipeIngredient, rhs: RecipeIngredient) -> Bool { lhs.id == rhs.id && lhs.grams == rhs.grams }
}

/// Turns a recipe (ingredients + number of portions) into a custom food: per-100 g values of the
/// finished dish and one serving of `total / servings` grams. Pure math, no SwiftData.
enum RecipeBuilder {
    static func totalGrams(_ ingredients: [RecipeIngredient]) -> Double {
        ingredients.reduce(0) { $0 + max($1.grams, 0) }
    }

    static func totalKcal(_ ingredients: [RecipeIngredient]) -> Double {
        ingredients.reduce(0) { $0 + $1.food.kcalPer100g * max($1.grams, 0) / 100 }
    }

    /// nil when there are no ingredients with grams, or fewer than one portion.
    static func draft(name: String, servings: Int, ingredients: [RecipeIngredient]) -> CustomFoodDraft? {
        let total = totalGrams(ingredients)
        guard total > 0, servings >= 1 else { return nil }
        func per100(_ value: KeyPath<LoggableFood, Double>) -> Double {
            ingredients.reduce(0) { $0 + $1.food[keyPath: value] * max($1.grams, 0) / 100 } / total * 100
        }
        func text(_ value: Double) -> String { String(format: "%.1f", value) }
        var draft = CustomFoodDraft()
        draft.name = name
        draft.kcalText = text(per100(\.kcalPer100g))
        draft.proteinText = text(per100(\.proteinPer100g))
        draft.carbsText = text(per100(\.carbsPer100g))
        draft.fatText = text(per100(\.fatPer100g))
        draft.servingLabel = "porsiyon"
        draft.servingGramsText = text(total / Double(servings))
        return draft
    }
}
