import Charts
import SwiftData
import SwiftUI
import UnFatCore

/// Entry rows of the "Daha fazla" section on the Progress tab.
struct ProgressMoreSection: View {
    var body: some View {
        Section("Daha fazla") {
            NavigationLink { MeasurementsView() } label: { Label("Ölçüler", systemImage: "ruler") }
            NavigationLink { NutritionHistoryView() } label: { Label("Beslenme geçmişi", systemImage: "fork.knife") }
            NavigationLink { WorkoutStatsView() } label: { Label("Antrenman istatistikleri", systemImage: "dumbbell") }
            NavigationLink { GoalProjectionView() } label: { Label("Hedef", systemImage: "scope") }
            NavigationLink { YearSummaryScreen() } label: { Label("Yıl özeti", systemImage: "calendar") }
            NavigationLink { ProgressPhotosView() } label: { Label("Fotoğraflar", systemImage: "photo.on.rectangle") }
        }
    }
}

// MARK: - Measurements

struct MeasurementsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \BodyMeasurement.date) private var rows: [BodyMeasurement]
    @State private var kind: MeasurementKind = .waist
    @State private var showsAdd = false

    private var points: [BodyMeasurement] { rows.filter { $0.kind == kind } }

    var body: some View {
        List {
            Section {
                Picker("Ölçü", selection: $kind) {
                    ForEach(MeasurementKind.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
            }
            if points.count >= 1, let latest = points.last {
                Section(kind.title) {
                    let change = MeasurementStats.change(
                        points.map { MeasurementPoint(date: $0.date, value: $0.value) },
                        since: Calendar.current.date(byAdding: .day, value: -90, to: .now) ?? .distantPast
                    )
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text("\(progressNumber(latest.value, digits: 1)) \(kind.unit)")
                            .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                        if let change {
                            Text("90 günde \(change.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always()))) \(kind.unit)")
                                .font(.subheadline)
                                .foregroundStyle(Palette.secondaryLabel)
                        }
                    }
                    .roundedNumbers()
                    .accessibilityElement(children: .combine)
                    Chart(points, id: \.uuid) { point in
                        LineMark(x: .value("Gün", point.date, unit: .day), y: .value(kind.title, point.value))
                            .foregroundStyle(Palette.accentText)
                            .interpolationMethod(.monotone)
                        PointMark(x: .value("Gün", point.date, unit: .day), y: .value(kind.title, point.value))
                            .foregroundStyle(Palette.accentText)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 180)
                    .accessibilityLabel(Text("\(kind.title) grafiği"))
                }
                Section("Kayıtlar") {
                    ForEach(points.reversed(), id: \.uuid) { point in
                        HStack {
                            Text(progressShortDay(point.date))
                            Spacer()
                            Text("\(progressNumber(point.value, digits: 1)) \(kind.unit)").roundedNumbers()
                        }
                    }
                    .onDelete { offsets in
                        let list = Array(points.reversed())
                        offsets.forEach { context.delete(list[$0]) }
                        try? context.save()
                    }
                }
            } else {
                Section {
                    Text("Henüz ölçü yok. İlk ölçünü ekleyince grafik burada görünür.")
                        .foregroundStyle(Palette.secondaryLabel)
                }
            }
        }
        .navigationTitle("Ölçüler")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showsAdd = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel(Text("Ölçü ekle"))
            }
        }
        .sheet(isPresented: $showsAdd) {
            MeasurementAddSheet(kind: kind)
                .presentationDetents([.medium])
        }
    }
}

private struct MeasurementAddSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State var kind: MeasurementKind
    @State private var text = ""
    @State private var date = Date.now

    private var value: Double? {
        Double(text.replacingOccurrences(of: ",", with: ".")).flatMap { $0 > 0 && $0 < 300 ? $0 : nil }
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Ölçü", selection: $kind) {
                    ForEach(MeasurementKind.allCases) { Text($0.title).tag($0) }
                }
                HStack {
                    TextField("Değer", text: $text).keyboardType(.decimalPad)
                    Text(kind.unit).foregroundStyle(Palette.secondaryLabel)
                }
                DatePicker("Tarih", selection: $date, in: ...Date.now, displayedComponents: .date)
            }
            .navigationTitle("Ölçü ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        if let value {
                            context.insert(BodyMeasurement(date: date, kind: kind, value: value))
                            try? context.save()
                            dismiss()
                        }
                    }
                    .disabled(value == nil)
                }
            }
        }
    }
}

// MARK: - Nutrition history

struct NutritionHistoryView: View {
    @Query(sort: \FoodEntry.loggedAt) private var foods: [FoodEntry]
    @Query(sort: \UserProfile.updatedAt, order: .reverse) private var profiles: [UserProfile]
    @State private var granularity = 1

    private static let windowDays = 90

    private var records: [IntakeRecord] {
        let since = Calendar.current.date(byAdding: .day, value: -Self.windowDays, to: .now) ?? .distantPast
        return foods.filter { $0.loggedAt >= since }.map {
            IntakeRecord(date: $0.loggedAt, name: $0.name, kcal: $0.kcal, proteinG: $0.protein, carbsG: $0.carbs, fatG: $0.fat)
        }
    }

    private var mode: NutritionHistory.Granularity {
        [.day, .week, .month][granularity]
    }

    var body: some View {
        let records = records
        let days = NutritionHistory.dayTotals(records)
        let buckets = NutritionHistory.buckets(days, by: mode)
        let average = NutritionHistory.average(days)
        let target = profiles.first?.targetKcal ?? 0
        let adherence = NutritionHistory.adherence(days, targetKcal: target)
        List {
            Section {
                Picker("Aralık", selection: $granularity) {
                    Text("Gün").tag(0)
                    Text("Hafta").tag(1)
                    Text("Ay").tag(2)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            if days.isEmpty {
                Section { Text("Son 90 günde kayıtlı yemek yok.").foregroundStyle(Palette.secondaryLabel) }
            } else {
                Section("Ortalama kcal") {
                    Chart {
                        ForEach(buckets, id: \.start) { bucket in
                            BarMark(
                                x: .value("Dönem", bucket.start, unit: mode == .month ? .month : mode == .week ? .weekOfYear : .day),
                                y: .value("kcal", bucket.meanKcal)
                            )
                            .foregroundStyle(Palette.accentText)
                        }
                        if target > 0 {
                            RuleMark(y: .value("Hedef", target))
                                .foregroundStyle(Palette.tertiaryLabel)
                                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        }
                    }
                    .frame(height: 180)
                    .accessibilityLabel(Text("Ortalama kalori grafiği"))
                }
                if let average {
                    Section("Günlük ortalama (\(average.loggedDays) kayıtlı gün)") {
                        statRow("Kalori", "\(progressNumber(average.meanKcal)) kcal")
                        statRow("Protein", "\(progressNumber(average.meanProteinG)) g")
                        statRow("Karbonhidrat", "\(progressNumber(average.meanCarbsG)) g")
                        statRow("Yağ", "\(progressNumber(average.meanFatG)) g")
                        if let adherence {
                            statRow("Hedefe uyum", "%\(progressNumber(adherence * 100))")
                        }
                    }
                }
                let top = NutritionHistory.topFoods(records)
                if !top.isEmpty {
                    Section("En çok yenenler") {
                        ForEach(top, id: \.name) { food in
                            HStack {
                                Text(food.name)
                                Spacer()
                                Text("\(food.count) kez").foregroundStyle(Palette.secondaryLabel).roundedNumbers()
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Beslenme geçmişi")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func statRow(_ title: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(Palette.secondaryLabel).roundedNumbers()
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Workout stats

struct WorkoutStatsView: View {
    @Query(sort: \WorkoutSession.startedAt) private var sessions: [WorkoutSession]
    @Query private var customExercises: [CustomExercise]

    private var records: [WorkoutRecord] {
        sessions.compactMap { session in
            guard let seconds = WorkoutSessionService.duration(of: session) else { return nil }
            return WorkoutRecord(start: session.startedAt, durationSeconds: seconds, volumeKg: WorkoutSessionService.volumeKg(of: session))
        }
    }

    var body: some View {
        let records = records
        let weeks = Array(WorkoutStats.weekly(records).suffix(12))
        let since = Calendar.current.date(byAdding: .day, value: -30, to: .now) ?? .distantPast
        let distribution = WorkoutStats.distribution(
            MuscleVolume.weeklySets(MuscleVolumeView.entries(sessions: sessions, custom: customExercises, since: since))
        )
        List {
            if records.isEmpty {
                Section { Text("Henüz biten antrenman yok.").foregroundStyle(Palette.secondaryLabel) }
            } else {
                Section {
                    statRow("Seri", String(localized: "\(WorkoutStats.streakWeeks(records, now: .now)) hafta"))
                    statRow("Haftalık antrenman", progressNumber(WorkoutStats.sessionsPerWeek(records, now: .now), digits: 1))
                    statRow("Toplam süre", Duration.seconds(WorkoutStats.totalSeconds(records)).formatted(.units(allowed: [.hours, .minutes], width: .narrow)))
                    statRow("Antrenman sayısı", "\(records.count)")
                }
                Section("Haftalık hacim (kg)") {
                    Chart(weeks, id: \.weekStart) { week in
                        BarMark(x: .value("Hafta", week.weekStart, unit: .weekOfYear), y: .value("Hacim", week.volumeKg))
                            .foregroundStyle(Palette.accentText)
                    }
                    .frame(height: 180)
                    .accessibilityLabel(Text("Haftalık hacim grafiği"))
                }
                if !distribution.isEmpty {
                    Section("Kas dağılımı (30 gün)") {
                        ForEach(distribution, id: \.muscle) { item in
                            HStack {
                                Text(Muscle(rawValue: item.muscle)?.title ?? item.muscle)
                                Spacer()
                                Text("%\(progressNumber(item.share * 100))").foregroundStyle(Palette.secondaryLabel).roundedNumbers()
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Antrenman istatistikleri")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func statRow(_ title: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(Palette.secondaryLabel).roundedNumbers()
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Goal projection

struct GoalProjectionView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WeightEntry.date) private var weights: [WeightEntry]
    @Query(sort: \UserProfile.updatedAt, order: .reverse) private var profiles: [UserProfile]
    @State private var targetText = ""

    private var profile: UserProfile? { profiles.first }

    var body: some View {
        let snap = ProgressData.snapshot(
            weights: ProgressData.coreWeights(weights), intakes: [], profile: nil, range: .days30, now: .now
        )
        let current = snap.trendNowKg
        let rate = snap.trendChangeKg.flatMap { GoalProjection.weeklyRate(changeKg: $0, days: 30) }
        let target = profile?.targetWeightKg ?? 0
        List {
            Section("Hedef kilo") {
                HStack {
                    TextField("Hedef", text: $targetText)
                        .keyboardType(.decimalPad)
                        .onSubmit(saveTarget)
                    Text("kg").foregroundStyle(Palette.secondaryLabel)
                    Button("Kaydet", action: saveTarget).disabled(parsedTarget == nil)
                }
            }
            if let current {
                Section("Şimdi") {
                    row("Eğilim kilosu", progressKg(current))
                    if let profile, let bmi = GoalProjection.bmi(weightKg: current, heightCm: profile.heightCm) {
                        row("VKİ", "\(progressNumber(bmi, digits: 1)) · \(categoryTitle(GoalProjection.category(bmi: bmi)))")
                    }
                    if let rate {
                        row("Gerçek hız", String(localized: "\(rate.formatted(.number.precision(.fractionLength(2)).sign(strategy: .always()))) kg/hafta"))
                    }
                    if let planned = profile?.weeklyRateKg, planned > 0 {
                        row("Planlanan hız", String(localized: "\(progressNumber(planned, digits: 2)) kg/hafta"))
                    }
                }
                if target > 0 {
                    Section("Hedefe") {
                        row("Kalan", progressKg(abs(target - current)))
                        if let weeks = rate.flatMap({ GoalProjection.weeksToTarget(currentKg: current, targetKg: target, weeklyRateKg: $0) }) {
                            let eta = Calendar.current.date(byAdding: .day, value: Int((weeks * 7).rounded()), to: .now) ?? .now
                            row("Tahmini tarih", eta.formatted(.dateTime.day().month(.wide).year()))
                            row("Süre", String(localized: "\(progressNumber(weeks)) hafta"))
                        } else {
                            Text("Son 30 günün hızıyla hedefe ulaşılamıyor. Hız hedefin yönünde değil ya da çok yavaş.")
                                .font(.subheadline)
                                .foregroundStyle(Palette.secondaryLabel)
                        }
                        if let profile, let bmi = GoalProjection.bmi(weightKg: target, heightCm: profile.heightCm) {
                            row("Hedefte VKİ", "\(progressNumber(bmi, digits: 1)) · \(categoryTitle(GoalProjection.category(bmi: bmi)))")
                        }
                    }
                }
            } else {
                Section { Text("Tahmin için en az bir tartı gerekir.").foregroundStyle(Palette.secondaryLabel) }
            }
        }
        .navigationTitle("Hedef")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if targetText.isEmpty, target > 0 { targetText = progressNumber(target, digits: 1) }
        }
    }

    private var parsedTarget: Double? {
        Double(targetText.replacingOccurrences(of: ",", with: ".")).flatMap { $0 >= 30 && $0 <= 300 ? $0 : nil }
    }

    private func saveTarget() {
        guard let value = parsedTarget, let profile else { return }
        profile.targetWeightKg = value
        profile.updatedAt = .now
        try? context.save()
    }

    private func categoryTitle(_ category: BMICategory) -> String {
        switch category {
        case .underweight: String(localized: "Zayıf")
        case .normal: String(localized: "Normal")
        case .overweight: String(localized: "Fazla kilolu")
        case .obese: String(localized: "Obez")
        }
    }

    private func row(_ title: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(Palette.secondaryLabel).roundedNumbers()
        }
        .accessibilityElement(children: .combine)
    }
}
