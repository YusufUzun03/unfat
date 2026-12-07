import Foundation
import Testing
@testable import UnFat

struct DataExportTests {
    @Test func csvFieldQuotesCommasQuotesAndNewlines() {
        #expect(DataExport.csvField("plain") == "plain")
        #expect(DataExport.csvField("a,b") == "\"a,b\"")
        #expect(DataExport.csvField("say \"hi\"") == "\"say \"\"hi\"\"\"")
    }

    @Test func foodCSVHasHeaderAndOneRowPerEntry() {
        let entry = FoodEntry(
            name: "Yulaf, kuru", kcalPer100g: 380, proteinPer100g: 13, carbsPer100g: 66, fatPer100g: 7,
            grams: 50, source: .custom, foodRef: "custom:x", loggedAt: Date(timeIntervalSince1970: 0)
        )
        let lines = DataExport.foodCSV([entry]).split(separator: "\n").map(String.init)
        #expect(lines.count == 2)
        #expect(lines[0].hasPrefix("logged_at,meal,name"))
        #expect(lines[1].contains("\"Yulaf, kuru\",50,190,6.5,33,3.5"))
    }

    @Test func weightCSVIsSortedByDate() {
        let late = WeightEntry(date: Date(timeIntervalSince1970: 200), kg: 80.5)
        let early = WeightEntry(date: Date(timeIntervalSince1970: 100), kg: 81)
        let lines = DataExport.weightCSV([late, early]).split(separator: "\n").map(String.init)
        #expect(lines.count == 3)
        #expect(lines[1].hasSuffix(",81"))
        #expect(lines[2].hasSuffix(",80.5"))
    }
}
