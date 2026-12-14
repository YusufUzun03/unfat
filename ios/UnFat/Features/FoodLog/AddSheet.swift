import SwiftData
import SwiftUI

/// Screens pushed inside the add sheet.
enum AddRoute: Hashable {
    case food(LoggableFood)
    case quickKcal
    case customFood
    case recipe
    case barcode
    /// Custom food form prefilled from a scan (barcode, and whatever Open Food Facts knew).
    case customFoodDraft(CustomFoodDraft)
}

/// The global add sheet: action rows, recents and favorites, and food search. A food opens the
/// amount editor; saving writes the entry, refreshes the widget snapshot, tells the owner
/// (`onLogged`, which plays the success haptic from a view that outlives the sheet) and dismisses.
struct AddSheet: View {
    let onLogged: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var entries: [FoodEntry]
    @Query private var favorites: [FavoriteFood]
    @Query(sort: \SavedMeal.createdAt, order: .reverse) private var savedMeals: [SavedMeal]
    @Query private var customFoods: [CustomFood]
    @Query private var cachedProducts: [CachedProduct]
    @State private var path: [AddRoute] = []
    @State private var searchText: String
    @State private var detent: PresentationDetent = .large
    @State private var isCopyConfirmationPresented = false
    @State private var actionFailed = false

    init(initialSearch: String = "", onLogged: @escaping () -> Void = {}) {
        self.onLogged = onLogged
        _searchText = State(initialValue: initialSearch)
        var descriptor = FetchDescriptor<FoodEntry>(sortBy: [SortDescriptor(\FoodEntry.loggedAt, order: .reverse)])
        descriptor.fetchLimit = 300
        _entries = Query(descriptor)
    }

    private var trimmedSearch: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSearching: Bool { !trimmedSearch.isEmpty }

    private var searchResults: [LoggableFood] {
        FoodLogService.search(trimmedSearch, customFoods: customFoods, cachedProducts: cachedProducts)
    }

    private var recents: [LoggableFood] {
        FoodLogService.recentFoods(from: entries, customFoods: customFoods)
    }

    private var favoriteFoods: [LoggableFood] {
        FoodLogService.favoriteFoods(favorites, entries: entries, customFoods: customFoods)
    }

    private var yesterdayCount: Int {
        FoodLogService.entries(on: FoodLogService.yesterday(of: .now), from: entries).count
    }

    /// The meal that fits the current time of day; yesterday's entries of it are offered as one tap.
    private var suggestedMeal: Meal { Meal.defaultMeal(for: .now) }

    private var suggestedMealCount: Int {
        FoodLogService.entries(on: FoodLogService.yesterday(of: .now), from: entries)
            .filter { $0.meal == suggestedMeal }
            .count
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if isSearching {
                    searchSection
                } else {
                    browseSections
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.groupedBackground)
            .overlay {
                if isSearching && searchResults.isEmpty {
                    ContentUnavailableView.search(text: trimmedSearch)
                }
            }
            .navigationTitle("Ekle")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Yemek ara")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(role: .close) {
                        dismiss()
                    }
                }
            }
            .navigationDestination(for: AddRoute.self) { route in
                destination(for: route)
            }
        }
        .presentationDetents([.medium, .large], selection: $detent)
        .confirmationDialog("Dünü kopyala", isPresented: $isCopyConfirmationPresented, titleVisibility: .visible) {
            Button("Kopyala", action: copyYesterday)
        } message: {
            Text("Dünkü \(yesterdayCount) kayıt bugüne eklenecek.")
        }
        .alert("Kaydedilemedi", isPresented: $actionFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Bilgilerin kaydedilirken bir hata oluştu. Tekrar dene.")
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private var browseSections: some View {
        Section {
            HStack(spacing: Spacing.xs) {
                actionTile("Barkod", systemImage: "barcode.viewfinder") { path.append(.barcode) }
                actionTile("Hızlı kcal", systemImage: "bolt") { path.append(.quickKcal) }
                actionTile("Özel", systemImage: "square.and.pencil") { path.append(.customFood) }
                actionTile("Dünü kopyala", systemImage: "doc.on.doc", disabled: yesterdayCount == 0) {
                    isCopyConfirmationPresented = true
                }
            }
            .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.md, bottom: Spacing.xs, trailing: Spacing.md))
            .listRowBackground(Color.clear)
        }

        if suggestedMealCount > 0 {
            Section {
                Button {
                    copyYesterdayMeal()
                } label: {
                    Label("Dünkü \(suggestedMeal.title) öğününü ekle (\(suggestedMealCount))", systemImage: "clock.arrow.circlepath")
                }
            }
        }

        if !savedMeals.isEmpty {
            Section("Kayıtlı öğünler") {
                ForEach(savedMeals) { saved in
                    Button {
                        logSavedMeal(saved)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: Spacing.xxs) {
                                Text(verbatim: saved.name).foregroundStyle(Palette.label)
                                Text(verbatim: saved.items.map(\.name).joined(separator: ", "))
                                    .font(.caption)
                                    .foregroundStyle(Palette.secondaryLabel)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: Spacing.xs)
                            Text("\(saved.totalKcal.formatted(.number.precision(.fractionLength(0)))) kcal")
                                .roundedNumbers()
                                .foregroundStyle(Palette.secondaryLabel)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            deleteSavedMeal(saved)
                        } label: {
                            Label("Sil", systemImage: "trash")
                        }
                    }
                }
            }
        }

        let recentFoods = recents
        if !recentFoods.isEmpty {
            Section("Son eklenenler") {
                ForEach(recentFoods) { food in
                    foodRow(food)
                }
            }
        }

        let pinned = favoriteFoods
        if !pinned.isEmpty {
            Section("Favoriler") {
                ForEach(pinned) { food in
                    foodRow(food)
                }
            }
        }
    }

    @ViewBuilder
    private var searchSection: some View {
        let results = searchResults
        if !results.isEmpty {
            Section {
                ForEach(results) { food in
                    foodRow(food)
                }
            }
        }
    }

    private func actionTile(
        _ title: LocalizedStringKey,
        systemImage: String,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: Spacing.xxs) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Palette.accentText)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .cardSurface(padding: Spacing.sm)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
    }

    /// Opens the amount editor on tap; the trailing plus logs the last portion at once.
    private func foodRow(_ food: LoggableFood) -> some View {
        HStack {
            NavigationLink(value: AddRoute.food(food)) {
                FoodChoiceRow(food: food)
            }
            Button {
                logAgain(food)
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Palette.accentText)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Son porsiyonla ekle")
        }
    }

    // MARK: - Navigation

    @ViewBuilder
    private func destination(for route: AddRoute) -> some View {
        switch route {
        case .food(let food):
            EntryEditorView(food: food, onSaved: finish)
        case .quickKcal:
            QuickKcalView(onSaved: finish)
        case .customFood:
            CustomFoodForm { food in
                // Replace the form with the amount editor, so back returns to the add list.
                path = [.food(LoggableFood(custom: food))]
            }
        case .recipe:
            RecipeBuilderView { food in path = [.food(LoggableFood(custom: food))] }
        case .barcode:
            BarcodeFlowView(
                onFood: { food in path = [.food(food)] },
                onCustom: { draft in path = [.customFoodDraft(draft)] }
            )
        case .customFoodDraft(let draft):
            CustomFoodForm(prefill: draft) { food in
                path = [.food(LoggableFood(custom: food))]
            }
        }
    }

    // MARK: - Actions

    private func finish() {
        refreshWidgetSnapshot(context)
        onLogged()
        dismiss()
    }

    private func logAgain(_ food: LoggableFood) {
        do {
            try FoodLogService.logAgain(food: food, entries: entries, in: context)
            finish()
        } catch {
            actionFailed = true
        }
    }

    private func logSavedMeal(_ saved: SavedMeal) {
        do {
            if try FoodLogService.logSavedMeal(saved, in: context) > 0 { finish() }
        } catch {
            actionFailed = true
        }
    }

    private func deleteSavedMeal(_ saved: SavedMeal) {
        do {
            try FoodLogService.deleteSavedMeal(saved, in: context)
        } catch {
            actionFailed = true
        }
    }

    private func copyYesterdayMeal() {
        do {
            if try FoodLogService.copyYesterday(meal: suggestedMeal, in: context) > 0 { finish() }
        } catch {
            actionFailed = true
        }
    }

    private func copyYesterday() {
        do {
            let copied = try FoodLogService.copyYesterday(in: context)
            if copied > 0 { finish() }
        } catch {
            actionFailed = true
        }
    }
}
