import SwiftData
import SwiftUI
import UnFatCore

/// "Yıl özeti": the year's headline numbers on one graphite card, shareable as an image.
struct YearSummaryScreen: View {
    @State private var year = Calendar.current.component(.year, from: .now)

    var body: some View {
        let current = Calendar.current.component(.year, from: .now)
        YearSummaryContent(year: year)
            .id(year)
            .navigationTitle("Yıl özeti")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Yıl", selection: $year) {
                        Text(verbatim: "\(current - 1)").tag(current - 1)
                        Text(verbatim: "\(current)").tag(current)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 160)
                }
            }
    }
}

private struct YearSummaryContent: View {
    let year: Int
    @Query private var sessions: [WorkoutSession]
    @Query private var weights: [WeightEntry]
    @Query private var foods: [FoodEntry]
    @State private var shareImage: Image?

    init(year: Int) {
        self.year = year
        let calendar = Calendar.current
        let start = calendar.date(from: DateComponents(year: year)) ?? .distantPast
        let end = calendar.date(from: DateComponents(year: year + 1)) ?? .distantFuture
        _sessions = Query(filter: #Predicate<WorkoutSession> { $0.startedAt >= start && $0.startedAt < end })
        _weights = Query(filter: #Predicate<WeightEntry> { $0.date >= start && $0.date < end })
        _foods = Query(filter: #Predicate<FoodEntry> { $0.loggedAt >= start && $0.loggedAt < end })
    }

    private var summary: YearSummary {
        let calendar = Calendar.current
        var kcalByDay: [Date: Double] = [:]
        for entry in foods { kcalByDay[calendar.startOfDay(for: entry.loggedAt), default: 0] += entry.kcal }
        let records = sessions.compactMap { session -> WorkoutRecord? in
            guard let seconds = WorkoutSessionService.duration(of: session) else { return nil }
            return WorkoutRecord(start: session.startedAt, durationSeconds: seconds, volumeKg: WorkoutSessionService.volumeKg(of: session))
        }
        return YearSummary.make(
            year: year,
            workouts: records,
            weights: weights.map { ($0.date, $0.kg) },
            kcalByDay: kcalByDay,
            calendar: calendar
        )
    }

    var body: some View {
        let summary = summary
        ScrollView {
            VStack(spacing: Spacing.md) {
                if summary.isEmpty {
                    Text("Bu yıl için henüz veri yok.")
                        .foregroundStyle(Palette.secondaryLabel)
                        .padding(.top, Spacing.xl)
                } else {
                    YearSummaryCard(summary: summary)
                    if let shareImage {
                        ShareLink(item: shareImage, preview: SharePreview(String(localized: "Yıl özeti") + " " + String(year), image: shareImage)) {
                            Label("Paylaş", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Palette.accent)
                    }
                }
            }
            .padding(Spacing.md)
        }
        .background(Palette.groupedBackground)
        .task(id: summary) { shareImage = render(summary) }
    }

    @MainActor
    private func render(_ summary: YearSummary) -> Image? {
        guard !summary.isEmpty else { return nil }
        let renderer = ImageRenderer(content: YearSummaryCard(summary: summary).frame(width: 360).environment(\.colorScheme, .light))
        renderer.scale = 3
        return renderer.uiImage.map(Image.init(uiImage:))
    }
}

private struct YearSummaryCard: View {
    let summary: YearSummary

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(verbatim: "UnFat \(String(summary.year))")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white.opacity(0.65))
            if let change = summary.weightChangeKg {
                stat(change.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always())), "kg değişim")
            }
            Grid(alignment: .leading, horizontalSpacing: Spacing.lg, verticalSpacing: Spacing.md) {
                GridRow {
                    stat("\(summary.workouts)", "antrenman")
                    stat(Duration.seconds(summary.trainingSeconds).formatted(.units(allowed: [.hours], width: .narrow, maximumUnitCount: 1)), "toplam süre")
                }
                GridRow {
                    stat((summary.volumeKg / 1000).formatted(.number.precision(.fractionLength(0...1))) + " t", "kaldırılan hacim")
                    stat("\(summary.loggedDays)", "kayıtlı gün")
                }
                GridRow {
                    stat("\(summary.longestLoggingStreak)", "gün en uzun seri")
                    if let mean = summary.meanKcal {
                        stat(WorkoutFormat.kcal(mean), "günlük ortalama")
                    }
                }
            }
        }
        .heroSurface(padding: Spacing.lg)
    }

    private func stat(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Text(label)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.65))
        }
    }
}
