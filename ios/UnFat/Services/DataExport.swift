import Foundation
import SwiftUI
import UniformTypeIdentifiers

/// CSV text for the "Veriyi dışa aktar" screen. Headers stay English so the files open the same everywhere;
/// numbers use a dot and no thousands separator, dates are ISO 8601.
enum DataExport {
    static func csvField(_ text: String) -> String {
        guard text.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return text }
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
    }

    private static func row(_ fields: [String]) -> String { fields.map(csvField).joined(separator: ",") }

    private static func iso(_ date: Date) -> String { date.formatted(.iso8601) }

    static func foodCSV(_ entries: [FoodEntry]) -> String {
        let header = "logged_at,meal,name,grams,kcal,protein_g,carbs_g,fat_g,fiber_g,tag"
        let rows = entries.sorted { $0.loggedAt < $1.loggedAt }.map { entry in
            row([
                iso(entry.loggedAt), entry.meal.rawValue, entry.name, number(entry.grams), number(entry.kcal),
                number(entry.protein), number(entry.carbs), number(entry.fat),
                entry.fiber.map(number) ?? "", entry.tag ?? "",
            ])
        }
        return ([header] + rows).joined(separator: "\n") + "\n"
    }

    static func weightCSV(_ weights: [WeightEntry]) -> String {
        let rows = weights.sorted { $0.date < $1.date }.map { row([iso($0.date), number($0.kg)]) }
        return (["date,kg"] + rows).joined(separator: "\n") + "\n"
    }

    /// One row per completed set.
    static func workoutCSV(_ sessions: [WorkoutSession]) -> String {
        var rows: [String] = []
        for session in sessions.sorted(by: { $0.startedAt < $1.startedAt }) {
            for exercise in (session.exercises ?? []).sorted(by: { $0.order < $1.order }) {
                for set in exercise.sortedSetLogs where set.isDone {
                    rows.append(row([
                        iso(session.startedAt), session.name, exercise.exerciseName, String(set.order + 1),
                        String(set.reps), number(set.weightKg), set.rpe.map(number) ?? "", set.type.rawValue,
                    ]))
                }
            }
        }
        return (["date,session,exercise,set,reps,weight_kg,rpe,type"] + rows).joined(separator: "\n") + "\n"
    }
}

/// A CSV written to a temp file when the share sheet asks for it.
struct CSVFile: Transferable {
    let name: String
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let url = FileManager.default.temporaryDirectory.appending(path: file.name)
            try Data(file.text.utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
