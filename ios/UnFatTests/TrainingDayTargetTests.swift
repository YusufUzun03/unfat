import Testing
@testable import UnFat

@Suite("Training day target")
struct TrainingDayTargetTests {
    @Test func bonusAppliesOnlyOnTrainingDays() {
        let profile = UserProfile(targetKcal: 2000)
        profile.trainingDayBonusKcal = 250
        #expect(profile.kcalTarget(trained: true) == 2250)
        #expect(profile.kcalTarget(trained: false) == 2000)
    }

    @Test func noTargetStaysZero() {
        let profile = UserProfile(targetKcal: 0)
        profile.trainingDayBonusKcal = 250
        #expect(profile.kcalTarget(trained: true) == 0)
    }
}
