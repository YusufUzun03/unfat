import Testing
@testable import UnFat

@Suite("Today status line")
struct TodayStatusTests {
    private func line(hour: Int = 14, entries: Int = 3, kcal: Double, protein: Double = 100) -> String? {
        TodayStatus.line(hour: hour, entryCount: entries, kcal: kcal, kcalTarget: 2000, protein: protein, proteinTarget: 120)
    }

    @Test func noTargetNoLine() {
        #expect(TodayStatus.line(hour: 9, entryCount: 0, kcal: 0, kcalTarget: 0, protein: 0, proteinTarget: 0) == nil)
    }

    @Test func emptyDayDependsOnHour() {
        #expect(line(hour: 8, entries: 0, kcal: 0)?.contains("kahvaltı") == true)
        #expect(line(hour: 15, entries: 0, kcal: 0)?.contains("kayıt yok") == true)
    }

    @Test func proteinHintAfterMostOfTheDay() {
        #expect(line(kcal: 1500, protein: 80)?.contains("40") == true)
    }

    @Test func goalHitAndOverAreCalm() {
        #expect(line(kcal: 2000)?.contains("Hedef tamam") == true)
        #expect(line(kcal: 2300)?.contains("dengelenir") == true)
    }

    @Test func remainingKcalEarly() {
        #expect(line(kcal: 500)?.contains("1500") == true || line(kcal: 500)?.contains("1.500") == true)
    }
}
