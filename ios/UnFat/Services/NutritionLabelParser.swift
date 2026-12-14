import Foundation

/// Reads per-100 g values out of recognized label text (Turkish or English labels).
/// shortcut: takes the first number after each keyword (the "100 g" column on typical labels);
/// per-serving-only labels need the user's check, which the form asks for.
enum NutritionLabelParser {
    struct Values: Equatable {
        var kcal: Double?
        var protein: Double?
        var carbs: Double?
        var fat: Double?
        /// The label shows a serving column but no 100 g column, so the values are probably per serving.
        var perServingOnly = false
        var isEmpty: Bool { kcal == nil && protein == nil && carbs == nil && fat == nil }
    }

    static func parse(rows: [String]) -> Values {
        let lines = rows.map(normalize)
        var values = Values()
        let per100 = lines.contains { $0.range(of: #"100\s*(g|ml)\b"#, options: .regularExpression) != nil }
        values.perServingOnly = !per100 && lines.contains { $0.contains("porsiyon") || $0.contains("serving") }
        values.kcal = lines.lazy.compactMap { number(in: $0, before: "kcal") }.first
        values.protein = grams(after: ["protein"], lines: lines)
        values.carbs = grams(after: ["karbonhidrat", "carbohydrate"], lines: lines)
        values.fat = grams(after: ["yag", "fat"], excluding: ["doymus", "trans", "saturated"], lines: lines)
        return values
    }

    private static func normalize(_ text: String) -> String {
        text.lowercased()
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "tr"))
            .replacingOccurrences(of: "ı", with: "i")
            .replacingOccurrences(of: ",", with: ".")
    }

    private static func grams(after keywords: [String], excluding: [String] = [], lines: [String]) -> Double? {
        for (index, line) in lines.enumerated() where keywords.contains(where: line.contains) && !excluding.contains(where: line.contains) {
            // The value may sit on the next recognized row when the label and number were split.
            for candidate in [line, index + 1 < lines.count ? lines[index + 1] : ""] {
                let tail = keywords.compactMap { candidate.range(of: $0)?.upperBound }.first.map { String(candidate[$0...]) } ?? candidate
                if let value = number(in: tail, before: "g") { return value }
            }
        }
        return nil
    }

    /// First number directly followed by `unit` (optional space), e.g. "8,5 g" or "250kcal".
    private static func number(in text: String, before unit: String) -> Double? {
        let pattern = #"(\d+(?:\.\d+)?)\s*"# + unit + #"(?![a-z])"#
        guard let range = text.range(of: pattern, options: .regularExpression) else { return nil }
        let digits = text[range].prefix { $0.isNumber || $0 == "." }
        return Double(digits)
    }
}
