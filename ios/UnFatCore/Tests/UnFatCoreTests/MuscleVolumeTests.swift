import Foundation
import Testing
@testable import UnFatCore

@Suite("Muscle volume")
struct MuscleVolumeTests {
    private let calendar = Calendar(identifier: .gregorian)
    private func day(_ d: Int) -> Date { calendar.date(from: DateComponents(year: 2026, month: 3, day: d, hour: 18))! }

    @Test func primaryCountsOneSecondaryHalf() {
        let entries = [
            MuscleVolume.Entry(day: day(2), primary: "chest", secondary: ["triceps", "shoulders"], sets: 4),
            MuscleVolume.Entry(day: day(4), primary: "triceps", secondary: [], sets: 3),
        ]
        let sets = MuscleVolume.weeklySets(entries)
        #expect(sets["chest"] == 4)
        #expect(sets["shoulders"] == 2)
        #expect(sets["triceps"] == 5) // 4 * 0.5 + 3
    }

    @Test func zeroSetsAndDuplicateSecondaryAreIgnored() {
        let entries = [
            MuscleVolume.Entry(day: day(2), primary: "back", secondary: ["back", "biceps", "biceps"], sets: 2),
            MuscleVolume.Entry(day: day(3), primary: "quads", sets: 0),
        ]
        let sets = MuscleVolume.weeklySets(entries)
        #expect(sets["back"] == 2)
        #expect(sets["biceps"] == 1)
        #expect(sets["quads"] == nil)
    }

    @Test func frequencyCountsDistinctDays() {
        let entries = [
            MuscleVolume.Entry(day: day(2), primary: "chest", secondary: ["triceps"], sets: 3),
            MuscleVolume.Entry(day: day(2), primary: "chest", sets: 3),
            MuscleVolume.Entry(day: day(5), primary: "triceps", sets: 3),
        ]
        let freq = MuscleVolume.frequency(entries, calendar: calendar)
        #expect(freq["chest"] == 1)
        #expect(freq["triceps"] == 2)
    }

    @Test func statusBands() {
        #expect(MuscleVolume.status(forSets: 0) == .none)
        #expect(MuscleVolume.status(forSets: 6) == .low)
        #expect(MuscleVolume.status(forSets: 10) == .inRange)
        #expect(MuscleVolume.status(forSets: 20) == .inRange)
        #expect(MuscleVolume.status(forSets: 21) == .high)
    }
}
