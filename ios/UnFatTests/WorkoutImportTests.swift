import Foundation
import SwiftData
import Testing
@testable import UnFat

@MainActor
struct WorkoutImportTests {
    private let strong = """
    Date;Workout Name;Duration;Exercise Name;Set Order;Weight;Reps
    2026-01-05 18:30:00;Push;1h 5m;Bench Press;1;60;8
    2026-01-05 18:30:00;Push;1h 5m;Bench Press;2;62,5;6
    2026-01-05 18:30:00;Push;1h 5m;"Fly; cable";1;15;12
    """

    @Test func parsesStrongRowsWithCommaDecimalsAndQuotes() {
        let rows = WorkoutImport.rows(from: strong)
        #expect(rows.count == 3)
        #expect(rows[1].weightKg == 62.5)
        #expect(rows[2].exercise == "Fly; cable")
        #expect(rows[0].durationSeconds == 3900)
    }

    @Test func importsOneSessionAndSkipsDuplicates() throws {
        let container = try ModelContainerFactory.makeInMemory()
        let context = container.mainContext
        let rows = WorkoutImport.rows(from: strong)
        let catalog = ExerciseCatalog(seed: .shared)
        let first = try WorkoutImport.importRows(rows, catalog: catalog, in: context)
        #expect(first == .init(sessions: 1, sets: 3, skipped: 0))
        let second = try WorkoutImport.importRows(rows, catalog: catalog, in: context)
        #expect(second == .init(sessions: 0, sets: 0, skipped: 1))
    }

    @Test func unknownHeaderGivesNoRows() {
        #expect(WorkoutImport.rows(from: "a,b\n1,2").isEmpty)
    }
}
