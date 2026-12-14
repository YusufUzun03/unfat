import Testing
@testable import UnFat

@Suite("Nutrition label parser")
struct NutritionLabelParserTests {
    @Test func readsTurkishLabelRows() {
        let values = NutritionLabelParser.parse(rows: [
            "Besin Değerleri 100 g'da",
            "Enerji 1046 kJ / 250 kcal",
            "Yağ 10,5 g",
            "bunun doymuş yağ 4 g",
            "Karbonhidrat 30 g",
            "bunun şekerler 12 g",
            "Protein 8 g"
        ])
        #expect(values == .init(kcal: 250, protein: 8, carbs: 30, fat: 10.5))
    }

    @Test func joinsValueOnTheNextRow() {
        let values = NutritionLabelParser.parse(rows: ["Protein", "7,2 g", "Karbonhidrat", "41 g"])
        #expect(values.protein == 7.2)
        #expect(values.carbs == 41)
    }

    @Test func unrelatedTextIsEmpty() {
        #expect(NutritionLabelParser.parse(rows: ["İçindekiler: un, su, tuz"]).isEmpty)
    }

    @Test func flagsServingOnlyLabels() {
        #expect(NutritionLabelParser.parse(rows: ["Porsiyon başına", "Protein 5 g"]).perServingOnly)
        #expect(!NutritionLabelParser.parse(rows: ["100 g'da", "Porsiyon 30 g", "Protein 5 g"]).perServingOnly)
    }
}
