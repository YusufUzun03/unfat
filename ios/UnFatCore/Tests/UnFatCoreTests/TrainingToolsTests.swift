import Testing
@testable import UnFatCore

@Suite("Training tools")
struct TrainingToolsTests {
    @Test func plateLoadFor100kg() {
        // (100 - 20) / 2 = 40 per side: 25 + 15.
        let load = TrainingTools.plateLoad(targetKg: 100)
        #expect(load.perSide == [25, 15])
        #expect(load.missingKg == 0)
    }

    @Test func plateLoadReportsWhatIsMissing() {
        // 21 kg: 0.5 per side, smallest plate is 1.25.
        let load = TrainingTools.plateLoad(targetKg: 21)
        #expect(load.perSide.isEmpty)
        #expect(load.missingKg == 1)
        #expect(TrainingTools.plateLoad(targetKg: 20).perSide.isEmpty)
        #expect(TrainingTools.plateLoad(targetKg: 10).missingKg == 0)
    }

    @Test func plateLoadUsesOnlyAvailablePlates() {
        let load = TrainingTools.plateLoad(targetKg: 60, barKg: 20, plates: [10, 5])
        #expect(load.perSide == [10, 10])
    }

    @Test func warmUpRampFor100kg() {
        let sets = TrainingTools.warmUp(workingKg: 100)
        #expect(sets.map(\.weightKg) == [20, 50, 70, 85])
        #expect(sets.map(\.reps) == [10, 5, 3, 1])
    }

    @Test func warmUpSkipsStepsThatCollide() {
        // 40 kg: 20 bar, 50 % = 20 (not above the bar set), 70 % = 28 -> 27.5, 85 % = 34 -> 35.
        let sets = TrainingTools.warmUp(workingKg: 40)
        #expect(sets.map(\.weightKg) == [20, 27.5, 35])
        #expect(TrainingTools.warmUp(workingKg: 20).isEmpty)
        #expect(TrainingTools.warmUp(workingKg: 0).isEmpty)
    }

    @Test func percentTableFor100kg() {
        let rows = TrainingTools.percentTable(oneRepMaxKg: 100)
        #expect(rows.count == 11)
        #expect(rows[0] == TrainingTools.PercentRow(percent: 100, weightKg: 100, reps: 1))
        // 80 %: 30 * (1.25 - 1) = 7.5 -> 8 reps.
        #expect(rows.first { $0.percent == 80 } == TrainingTools.PercentRow(percent: 80, weightKg: 80, reps: 8))
        // 50 %: 30 reps, above the e1RM range.
        #expect(rows.last == TrainingTools.PercentRow(percent: 50, weightKg: 50, reps: nil))
        #expect(TrainingTools.percentTable(oneRepMaxKg: 0).isEmpty)
    }

    @Test func progressionAddsWeightWhenAllSetsHitTheTop() {
        let s = TrainingTools.progression(lastSets: [(60, 12), (60, 12), (60, 12)], repMin: 8, repMax: 12)
        #expect(s == TrainingTools.Suggestion(kind: .addWeight, weightKg: 62.5, reps: 8))
    }

    @Test func progressionAddsRepsOtherwise() {
        let s = TrainingTools.progression(lastSets: [(60, 12), (60, 10), (50, 12)], repMin: 8, repMax: 12)
        #expect(s == TrainingTools.Suggestion(kind: .addReps, weightKg: 60, reps: 11))
        #expect(TrainingTools.progression(lastSets: [], repMin: 8, repMax: 12) == nil)
    }
}
