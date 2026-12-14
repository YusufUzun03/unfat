import Foundation
import Vision

/// On-device text recognition for a nutrition label photo. No network, nothing leaves the phone.
enum NutritionLabelScanner {
    /// Recognized text grouped into visual rows (label and value on the same line), top to bottom.
    static func rows(in imageData: Data) async throws -> [String] {
        try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["tr-TR", "en-US"]
            request.usesLanguageCorrection = false
            try VNImageRequestHandler(data: imageData).perform([request])
            let items = (request.results ?? []).compactMap { observation -> (y: Double, x: Double, text: String)? in
                guard let text = observation.topCandidates(1).first?.string else { return nil }
                return (Double(observation.boundingBox.midY), Double(observation.boundingBox.minX), text)
            }
            var rows: [[(y: Double, x: Double, text: String)]] = []
            for item in items.sorted(by: { $0.y > $1.y }) {
                if let last = rows.last, abs(last[0].y - item.y) < 0.015 { rows[rows.count - 1].append(item) } else { rows.append([item]) }
            }
            return rows.map { $0.sorted { $0.x < $1.x }.map(\.text).joined(separator: " ") }
        }.value
    }
}
