import Foundation

/// Meal bucket of a food entry. Stored only when the user overrides it; otherwise derived from the log time.
enum Meal: String, CaseIterable, Sendable {
    case breakfast, lunch, dinner, snack

    var title: String {
        switch self {
        case .breakfast: String(localized: "Kahvaltı")
        case .lunch: String(localized: "Öğle")
        case .dinner: String(localized: "Akşam")
        case .snack: String(localized: "Ara öğün")
        }
    }

    /// 05-10 breakfast, 11-15 lunch, 17-21 dinner; everything else (16:xx, late night) is a snack.
    static func defaultMeal(for date: Date, calendar: Calendar = .current) -> Meal {
        switch calendar.component(.hour, from: date) {
        case 5...10: .breakfast
        case 11...15: .lunch
        case 17...21: .dinner
        default: .snack
        }
    }
}

extension Meal: Identifiable {
    var id: String { rawValue }
}

extension FoodEntry {
    var meal: Meal {
        mealRaw.flatMap(Meal.init(rawValue:)) ?? Meal.defaultMeal(for: loggedAt)
    }
}
