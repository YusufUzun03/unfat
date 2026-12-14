import SwiftData
import SwiftUI

/// Today tab: calorie ring and macro bars, then today's entries oldest first.
/// Tap edits an entry, swipe deletes it, the context menu pins the food as a favorite.
struct TodayScreen: View {
    @Environment(\.modelContext) private var context
    @Environment(HealthSyncService.self) private var health
    @Query private var entries: [FoodEntry]
    @Query private var profiles: [UserProfile]
    @Query private var healthDays: [HealthDaySummary]
    @Query private var waterDays: [WaterDay]
    @Query private var sessions: [WorkoutSession]
    @AppStorage(WaterService.goalKey) private var waterGoalMl = WaterService.defaultGoalMl
    @AppStorage(WaterService.glassKey) private var waterGlassMl = WaterService.defaultGlassMl
    @State private var editingEntry: FoodEntry?
    @State private var savedTick = 0
    @State private var isCopyConfirmationPresented = false
    @State private var actionFailed = false
    @State private var isSettingsPresented = false
    @State private var addingMeal: Meal?
    @State private var savingMeal: MealGroup?
    @State private var clearingMeal: MealGroup?
    @State private var savedMealName = ""
    @State private var addOpenedAt = Date.now

    init() {
        var descriptor = FetchDescriptor<FoodEntry>(sortBy: [SortDescriptor(\FoodEntry.loggedAt, order: .reverse)])
        descriptor.fetchLimit = 300
        _entries = Query(descriptor)

        var healthDescriptor = FetchDescriptor<HealthDaySummary>(sortBy: [SortDescriptor(\HealthDaySummary.day, order: .reverse)])
        healthDescriptor.fetchLimit = 7
        _healthDays = Query(healthDescriptor)

        var waterDescriptor = FetchDescriptor<WaterDay>(sortBy: [SortDescriptor(\WaterDay.day, order: .reverse)])
        waterDescriptor.fetchLimit = 1
        _waterDays = Query(waterDescriptor)

        var sessionDescriptor = FetchDescriptor<WorkoutSession>(sortBy: [SortDescriptor(\WorkoutSession.startedAt, order: .reverse)])
        sessionDescriptor.fetchLimit = 20
        _sessions = Query(sessionDescriptor)
    }

    private var todayEntries: [FoodEntry] {
        FoodLogService.entries(on: .now, from: entries)
    }

    private var yesterdayCount: Int {
        FoodLogService.entries(on: FoodLogService.yesterday(of: .now), from: entries).count
    }

    private var profile: UserProfile? { profiles.first }

    /// Today's Health numbers; nil until a read brought steps or active energy.
    private var todayHealth: HealthDaySummary? {
        healthDays.first { Calendar.current.isDateInToday($0.day) && ($0.steps != nil || $0.activeKcal != nil || $0.sleepHours != nil || $0.restingHeartRate != nil) }
    }

    var body: some View {
        let today = todayEntries
        let totals = FoodLogService.totals(of: today)
        NavigationStack {
            List {
                Section {
                    header(totals)
                        .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.md, bottom: Spacing.xs, trailing: Spacing.md))
                        .listRowBackground(Color.clear)
                }
                if today.isEmpty {
                    Section("Bugün yediklerin") {
                        emptyState
                    }
                } else {
                    ForEach(DaySummaries.groupByMeal(today)) { group in
                        Section {
                            ForEach(group.entries) { entry in
                                row(entry)
                            }
                        } header: {
                            HStack {
                                Text(verbatim: group.meal.title)
                                Spacer()
                                Text("\(group.totals.kcal.formatted(.number.precision(.fractionLength(0)))) kcal")
                                    .monospacedDigit()
                                mealMenu(for: group)
                                addButton(for: group.meal)
                            }
                        }
                    }
                }
                Section("Su") {
                    waterRow
                }
                Section("Son 7 gün") {
                    weeklyRows
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.groupedBackground)
            .navigationTitle("Bugün")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isSettingsPresented = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Ayarlar")
                }
            }
        }
        .sheet(isPresented: $isSettingsPresented) {
            SettingsScreen()
        }
        .sheet(item: $addingMeal) { meal in
            AddSheet(onLogged: { assignNewEntries(to: meal) })
        }
        .sheet(item: $editingEntry) { entry in
            EntryEditSheet(entry: entry) {
                refreshWidgetSnapshot(context)
                savedTick += 1
            }
        }
        .confirmationDialog("Dünü kopyala", isPresented: $isCopyConfirmationPresented, titleVisibility: .visible) {
            Button("Kopyala", action: copyYesterday)
        } message: {
            Text("Dünkü \(yesterdayCount) kayıt bugüne eklenecek.")
        }
        .confirmationDialog(
            "Öğün temizlensin mi?",
            isPresented: Binding(get: { clearingMeal != nil }, set: { if !$0 { clearingMeal = nil } }),
            titleVisibility: .visible,
            presenting: clearingMeal
        ) { group in
            Button("Temizle", role: .destructive) { clear(group) }
            Button("Vazgeç", role: .cancel) {}
        } message: { group in
            Text("\(group.meal.title) içindeki \(group.entries.count) kayıt silinecek.")
        }
        .alert("Kayıtlı öğün", isPresented: Binding(get: { savingMeal != nil }, set: { if !$0 { savingMeal = nil } })) {
            TextField("Ad (ör. Kahvaltım)", text: $savedMealName)
            Button("Kaydet") {
                if let group = savingMeal { saveMeal(group) }
                savingMeal = nil
            }
            .disabled(savedMealName.trimmingCharacters(in: .whitespaces).isEmpty)
            Button("Vazgeç", role: .cancel) { savingMeal = nil }
        }
        .alert("Kaydedilemedi", isPresented: $actionFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Bilgilerin kaydedilirken bir hata oluştu. Tekrar dene.")
        }
        .sensoryFeedback(Haptics.foodLogged, trigger: savedTick)
        .task { await health.refresh(in: context) }
        .task(id: "\(nutritionDraft.energyKcal)|\(nutritionDraft.waterMl)|\(health.needsConnection)") {
            await health.writeNutrition(nutritionDraft)
        }
    }

    private func statusLine(_ totals: DayTotals) -> String? {
        TodayStatus.line(
            hour: Calendar.current.component(.hour, from: .now),
            entryCount: todayEntries.count,
            kcal: totals.kcal,
            kcalTarget: profile?.kcalTarget(trained: trainedToday) ?? 0,
            protein: totals.protein,
            proteinTarget: profile?.targetProteinG ?? 0
        )
    }

    private var trainedToday: Bool {
        sessions.contains { Calendar.current.isDateInToday($0.startedAt) }
    }

    // MARK: - Pieces

    /// Graphite hero: ring and macros, then the Health line and connect button. Forced dark so the shared
    /// ring and bars read white on graphite.
    private func header(_ totals: DayTotals) -> some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            if let status = statusLine(totals) {
                Text(verbatim: status)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .contentTransition(.opacity)
                    .motion(.standard, value: status)
            }
            HStack(spacing: Spacing.lg) {
                CalorieRing(value: totals.kcal, target: profile?.kcalTarget(trained: trainedToday) ?? 0)
                VStack(spacing: Spacing.sm) {
                    MacroBar(title: "Protein", eaten: totals.protein, target: profile?.targetProteinG ?? 0, tint: Palette.macroProtein)
                    MacroBar(title: "Karbonhidrat", eaten: totals.carbs, target: profile?.carbsTarget(trained: trainedToday) ?? 0)
                    MacroBar(title: "Yağ", eaten: totals.fat, target: profile?.targetFatG ?? 0, tint: Palette.macroFat)
                }
            }
            if let todayHealth {
                HealthDayRow(steps: todayHealth.steps, activeKcal: todayHealth.activeKcal, sleepHours: todayHealth.sleepHours, restingHeartRate: todayHealth.restingHeartRate)
            }
            if health.needsConnection {
                Button {
                    Task { await health.connect(in: context) }
                } label: {
                    Label("Sağlık'a bağlan", systemImage: "heart")
                        .foregroundStyle(Palette.accent)
                }
                .buttonStyle(.borderless)
            }
        }
        .environment(\.colorScheme, .dark)
        .heroSurface(padding: Spacing.lg)
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: Spacing.xs) {
            Image(systemName: "fork.knife")
                .font(.title2.weight(.semibold))
                .foregroundStyle(Palette.accent)
                .frame(width: 56, height: 56)
                .background(Palette.accent.opacity(0.14), in: .circle)
            Text("Henüz bir şey eklemedin.")
                .font(.headline)
            Text("İlk öğününü ekle, günlük hedefin burada dolmaya başlasın.")
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryLabel)
                .multilineTextAlignment(.center)
            Button {
                addingMeal = Meal.defaultMeal(for: .now)
            } label: {
                Text("İlk öğününü ekle")
                    .font(.headline)
                    .padding(.horizontal, Spacing.md)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .tint(Palette.accent)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.sm)
        if yesterdayCount > 0 {
            Button("Dünü kopyala") {
                isCopyConfirmationPresented = true
            }
        }
    }

    private func row(_ entry: FoodEntry) -> some View {
        Button {
            editingEntry = entry
        } label: {
            FoodEntryRow(
                time: entry.loggedAt,
                name: entry.name,
                detail: FoodFormat.entryDetail(entry),
                kcal: entry.kcal
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                duplicate(entry)
            } label: {
                Label("Tekrar ekle", systemImage: "plus.square.on.square")
            }
            .tint(Palette.accent)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                delete(entry)
            } label: {
                Label("Sil", systemImage: "trash")
            }
        }
        .contextMenu {
            Menu {
                ForEach(Meal.allCases, id: \.self) { meal in
                    Button {
                        move(entry, to: meal)
                    } label: {
                        if entry.meal == meal {
                            Label(meal.title, systemImage: "checkmark")
                        } else {
                            Text(verbatim: meal.title)
                        }
                    }
                }
            } label: {
                Label("Öğünü değiştir", systemImage: "fork.knife")
            }
            if FoodLogService.isLoggableRef(entry.foodRef) {
                Button {
                    addFavorite(entry)
                } label: {
                    Label("Favorilere ekle", systemImage: "star")
                }
            }
        }
    }

    private func mealMenu(for group: MealGroup) -> some View {
        Menu {
            Button {
                savingMeal = group
                savedMealName = ""
            } label: {
                Label("Kayıtlı öğün yap", systemImage: "bookmark")
            }
            Button {
                copyYesterdayMeal(group.meal)
            } label: {
                Label("Dünkü \(group.meal.title) öğününü kopyala", systemImage: "doc.on.doc")
            }
            Button(role: .destructive) {
                clearingMeal = group
            } label: {
                Label("Öğünü temizle", systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .frame(minWidth: 44, minHeight: 28)
                .contentShape(.rect)
        }
        .foregroundStyle(Palette.secondaryLabel)
        .accessibilityLabel(Text("\(group.meal.title) işlemleri"))
    }

    private func addButton(for meal: Meal) -> some View {
        Button {
            addOpenedAt = .now
            addingMeal = meal
        } label: {
            Image(systemName: "plus.circle.fill")
                .font(.title3)
                .frame(minWidth: 44, minHeight: 28)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .foregroundStyle(Palette.accent)
        .accessibilityLabel(Text("\(meal.title) için ekle"))
    }

    /// Entries created while the meal's add sheet was open belong to that meal.
    private func assignNewEntries(to meal: Meal) {
        let opened = addOpenedAt
        let created = (try? context.fetch(FetchDescriptor<FoodEntry>(predicate: #Predicate { $0.createdAt >= opened }))) ?? []
        for entry in created where entry.meal != meal {
            entry.mealRaw = meal.rawValue
        }
        try? context.save()
        savedTick += 1
    }

    /// Today's logged kcal and water, mirrored to Health.
    private var nutritionDraft: HealthNutritionDraft {
        HealthNutritionDraft(
            day: Calendar.current.startOfDay(for: .now),
            energyKcal: FoodLogService.totals(of: todayEntries).kcal.rounded(),
            waterMl: Double(waterMl),
            proteinG: FoodLogService.totals(of: todayEntries).protein.rounded(),
            carbsG: FoodLogService.totals(of: todayEntries).carbs.rounded(),
            fatG: FoodLogService.totals(of: todayEntries).fat.rounded()
        )
    }

    private var waterMl: Int {
        waterDays.first { Calendar.current.isDateInToday($0.day) }?.ml ?? 0
    }

    private var waterRow: some View {
        HStack(spacing: Spacing.sm) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text("\(Double(waterMl) / 1000, format: .number.precision(.fractionLength(0...2))) / \(Double(waterGoalMl) / 1000, format: .number.precision(.fractionLength(0...2))) L")
                    .roundedNumbers()
                ProgressView(value: min(Double(waterMl), Double(max(waterGoalMl, 1))), total: Double(max(waterGoalMl, 1)))
                    .tint(Palette.accent)
            }
            Spacer(minLength: Spacing.xs)
            Button {
                addWater(-waterGlassMl)
            } label: {
                Image(systemName: "minus.circle").frame(minWidth: 44, minHeight: 44).contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .disabled(waterMl == 0)
            .accessibilityLabel(Text("Bir bardak azalt"))
            Button {
                addWater(waterGlassMl)
            } label: {
                Image(systemName: "plus.circle.fill").frame(minWidth: 44, minHeight: 44).contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(Palette.accent)
            .accessibilityLabel(Text("Bir bardak ekle"))
        }
    }

    @ViewBuilder private var weeklyRows: some View {
        let week = DaySummaries.weekly(
            entries: entries,
            sessionDates: sessions.filter { !$0.isActive }.map(\.startedAt),
            targetKcal: profile?.targetKcal ?? 0,
            trainingBonusKcal: profile?.trainingDayBonusKcal ?? 0
        )
        LabeledContent("Ortalama alım") {
            if let average = week.averageKcal {
                Text("\(average.formatted(.number.precision(.fractionLength(0)))) kcal").roundedNumbers()
            } else {
                Text(verbatim: "–").foregroundStyle(Palette.secondaryLabel)
            }
        }
        LabeledContent("Hedefe uyum") {
            Text("\(week.onTargetDays) / \(week.loggedDays) gün").roundedNumbers()
        }
        LabeledContent("Antrenman") {
            Text("\(week.sessions) seans").roundedNumbers()
        }
    }

    // MARK: - Actions

    private func addWater(_ ml: Int) {
        do {
            try WaterService.add(ml: ml, in: context)
            refreshWidgetSnapshot(context)
            savedTick += 1
        } catch {
            actionFailed = true
        }
    }

    private func move(_ entry: FoodEntry, to meal: Meal) {
        entry.mealRaw = meal == Meal.defaultMeal(for: entry.loggedAt) ? nil : meal.rawValue
        do {
            try context.save()
        } catch {
            actionFailed = true
        }
    }

    private func delete(_ entry: FoodEntry) {
        do {
            try FoodLogService.delete(entry, in: context)
            refreshWidgetSnapshot(context)
        } catch {
            actionFailed = true
        }
    }

    private func clear(_ group: MealGroup) {
        do {
            for entry in group.entries { try FoodLogService.delete(entry, in: context) }
            refreshWidgetSnapshot(context)
        } catch {
            actionFailed = true
        }
    }

    private func duplicate(_ entry: FoodEntry) {
        do {
            try FoodLogService.duplicate(entry, in: context)
            refreshWidgetSnapshot(context)
            savedTick += 1
        } catch {
            actionFailed = true
        }
    }

    private func addFavorite(_ entry: FoodEntry) {
        do {
            try FoodLogService.addFavorite(from: entry, in: context)
        } catch {
            actionFailed = true
        }
    }

    private func saveMeal(_ group: MealGroup) {
        do {
            try FoodLogService.saveMeal(name: savedMealName, from: group.entries, in: context)
            savedTick += 1
        } catch {
            actionFailed = true
        }
    }

    private func copyYesterdayMeal(_ meal: Meal) {
        do {
            let copied = try FoodLogService.copyYesterday(meal: meal, in: context)
            if copied > 0 {
                refreshWidgetSnapshot(context)
                savedTick += 1
            }
        } catch {
            actionFailed = true
        }
    }

    private func copyYesterday() {
        do {
            let copied = try FoodLogService.copyYesterday(in: context)
            if copied > 0 {
                refreshWidgetSnapshot(context)
                savedTick += 1
            }
        } catch {
            actionFailed = true
        }
    }
}

/// One compact line under the calorie ring: steps and active energy from Health, units in secondary color.
private struct HealthDayRow: View {
    let steps: Int?
    let activeKcal: Double?
    var sleepHours: Double?
    var restingHeartRate: Double?

    var body: some View {
        HStack(spacing: Spacing.md) {
            if let steps {
                metric(symbol: "figure.walk", value: steps.formatted(), unit: "adım")
            }
            if let activeKcal {
                metric(symbol: "flame", value: activeKcal.formatted(.number.precision(.fractionLength(0))), unit: "kcal aktif")
            }
            if let sleepHours {
                metric(symbol: "bed.double", value: sleepHours.formatted(.number.precision(.fractionLength(1))), unit: "sa uyku")
            }
            if let restingHeartRate {
                metric(symbol: "heart", value: restingHeartRate.formatted(.number.precision(.fractionLength(0))), unit: "bpm")
            }
            Spacer(minLength: 0)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }

    private func metric(symbol: String, value: String, unit: LocalizedStringKey) -> some View {
        HStack(spacing: Spacing.xxs) {
            Image(systemName: symbol)
                .foregroundStyle(Palette.secondaryLabel)
                .accessibilityHidden(true)
            Text(value)
                .roundedNumbers()
            Text(unit)
                .foregroundStyle(Palette.secondaryLabel)
        }
    }
}
