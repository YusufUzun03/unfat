import Foundation
import SwiftData

/// Imports Strong / Hevy CSV exports as finished sessions. Weights are read as kg (Strong's unit setting
/// is not in the file). shortcut: no duplicate detection beyond start time + name, no lb conversion.
enum WorkoutImport {
    struct Row: Equatable {
        var workout: String
        var start: Date
        var durationSeconds: Int?
        var exercise: String
        var weightKg: Double
        var reps: Int
    }

    struct Result: Equatable {
        var sessions: Int
        var sets: Int
        var skipped: Int
    }

    /// Splits CSV text honouring quotes (and `""` escapes inside them).
    static func parseCSV(_ text: String, delimiter: Character) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var quoted = false
        var chars = text.replacingOccurrences(of: "\r\n", with: "\n").makeIterator()
        var pending: Character?
        while let c = pending ?? chars.next() {
            pending = nil
            if quoted {
                if c == "\"" {
                    if let next = chars.next() {
                        if next == "\"" { field.append("\"") } else { quoted = false; pending = next }
                    } else { quoted = false }
                } else { field.append(c) }
            } else if c == "\"" {
                quoted = true
            } else if c == delimiter {
                row.append(field); field = ""
            } else if c == "\n" {
                row.append(field); field = ""
                if !(row.count == 1 && row[0].isEmpty) { rows.append(row) }
                row = []
            } else { field.append(c) }
        }
        if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
        return rows
    }

    /// Reads Strong or Hevy rows; unknown headers return an empty list.
    static func rows(from text: String) -> [Row] {
        let firstLine = text.prefix { $0 != "\n" }
        let delimiter: Character = firstLine.contains(";") ? ";" : ","
        let table = parseCSV(text, delimiter: delimiter)
        guard let header = table.first else { return [] }
        let names = header.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        func col(_ keys: String...) -> Int? { keys.lazy.compactMap { names.firstIndex(of: $0) }.first }
        guard let dateCol = col("date", "start_time"),
              let nameCol = col("workout name", "title"),
              let exCol = col("exercise name", "exercise_title"),
              let weightCol = col("weight", "weight_kg"),
              let repsCol = col("reps") else { return [] }
        let durationCol = col("duration")
        let typeCol = col("set_type")
        return table.dropFirst().compactMap { cells in
            guard cells.count > max(dateCol, nameCol, exCol, weightCol, repsCol),
                  let start = parseDate(cells[dateCol]),
                  let reps = Double(cells[repsCol].replacingOccurrences(of: ",", with: ".")).map(Int.init),
                  reps > 0, !cells[exCol].isEmpty else { return nil }
            if let typeCol, cells.count > typeCol, cells[typeCol].lowercased() == "warmup" { return nil }
            let weight = Double(cells[weightCol].replacingOccurrences(of: ",", with: ".")) ?? 0
            return Row(
                workout: cells[nameCol],
                start: start,
                durationSeconds: durationCol.flatMap { cells.count > $0 ? parseDuration(cells[$0]) : nil },
                exercise: cells[exCol],
                weightKg: weight,
                reps: reps
            )
        }
    }

    static func parseDate(_ text: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        for format in ["yyyy-MM-dd HH:mm:ss", "d MMM yyyy, HH:mm", "yyyy-MM-dd'T'HH:mm:ssZ"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: text.trimmingCharacters(in: .whitespaces)) { return date }
        }
        return nil
    }

    /// "1h 5m", "45m" or plain seconds.
    static func parseDuration(_ text: String) -> Int? {
        if let seconds = Int(text) { return seconds }
        var total = 0
        var number = ""
        for c in text {
            if c.isNumber { number.append(c) } else if let n = Int(number) {
                if c == "h" { total += n * 3600 } else if c == "m" { total += n * 60 } else if c == "s" { total += n }
                number = ""
            }
        }
        return total > 0 ? total : nil
    }

    /// Writes finished sessions, skipping ones already present (same name and start time).
    @discardableResult
    static func importRows(_ rows: [Row], catalog: ExerciseCatalog, in context: ModelContext) throws -> Result {
        let existing = try context.fetch(FetchDescriptor<WorkoutSession>())
        var known = Set(existing.map { "\($0.name)|\(Int($0.startedAt.timeIntervalSince1970))" })
        let groups = Dictionary(grouping: rows) { "\($0.workout)|\(Int($0.start.timeIntervalSince1970))" }
        var result = Result(sessions: 0, sets: 0, skipped: 0)
        for key in groups.keys.sorted() {
            let group = groups[key] ?? []
            guard let first = group.first else { continue }
            if known.contains(key) { result.skipped += 1; continue }
            known.insert(key)
            let session = WorkoutSession(name: first.workout, startedAt: first.start)
            session.endedAt = first.start.addingTimeInterval(TimeInterval(first.durationSeconds ?? 3600))
            context.insert(session)
            var order: [String] = []
            for row in group where !order.contains(row.exercise) { order.append(row.exercise) }
            for (index, name) in order.enumerated() {
                let match = catalog.search(name).first { SearchFolding.fold($0.name) == SearchFolding.fold(name) }
                let exercise = SessionExercise(exerciseRef: match?.id ?? "import:\(name)", exerciseName: match?.name ?? name, order: index)
                exercise.session = session
                context.insert(exercise)
                for (setIndex, row) in group.filter({ $0.exercise == name }).enumerated() {
                    let log = SetLog(order: setIndex, reps: row.reps, weightKg: row.weightKg, isDone: true, completedAt: first.start)
                    log.sessionExercise = exercise
                    context.insert(log)
                    result.sets += 1
                }
            }
            result.sessions += 1
        }
        try context.save()
        return result
    }
}
