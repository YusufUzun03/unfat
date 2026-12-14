import SwiftData
import SwiftUI
import UserNotifications

/// Settings sheet opened from Today: goals, iCloud sync, Health and notification status, about pages.
struct SettingsScreen: View {
    static let privacyPolicyURL = URL(string: "https://yusufuzun03.github.io/unfat/privacy.html")!

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(HealthSyncService.self) private var health
    @Query(sort: \UserProfile.updatedAt, order: .reverse) private var profiles: [UserProfile]
    @Query private var weights: [WeightEntry]
    @State private var syncEnabled = SyncPreference.isEnabled()
    /// Value at launch; the container only reads the preference then, so a change needs a relaunch.
    @State private var syncAtLaunch = SyncPreference.isEnabled()
    @State private var notificationStatus: UNAuthorizationStatus?
    @AppStorage(WaterService.goalKey) private var waterGoalMl = WaterService.defaultGoalMl
    @AppStorage(WaterService.glassKey) private var waterGlassMl = WaterService.defaultGlassMl
    @AppStorage(RestAlertSettings.soundKey) private var restSound = true
    @AppStorage(RestAlertSettings.hapticKey) private var restHaptic = true

    init() {
        var descriptor = FetchDescriptor<WeightEntry>(sortBy: [SortDescriptor(\WeightEntry.date, order: .reverse)])
        descriptor.fetchLimit = 1
        _weights = Query(descriptor)
    }

    /// Graphite summary of the daily targets.
    private func targetHero(_ profile: UserProfile) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Günlük hedef")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.65))
            Text("\(Int(profile.targetKcal.rounded())) kcal")
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                .monospacedDigit()
            HStack(spacing: Spacing.lg) {
                macro("Protein", profile.targetProteinG)
                macro("Karbonhidrat", profile.targetCarbsG)
                macro("Yağ", profile.targetFatG)
            }
        }
        .heroSurface(padding: Spacing.lg)
    }

    private func macro(_ title: LocalizedStringKey, _ grams: Double) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text("\(Int(grams.rounded())) g")
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(Palette.accent)
            Text(title)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.65))
        }
    }

    @AppStorage(MealReminder.enabledKey) private var mealReminderEnabled = false
    @AppStorage(MealReminder.hourKey) private var mealReminderHour = MealReminder.defaultHour
    @Query private var allFood: [FoodEntry]

    var body: some View {
        NavigationStack {
            List {
                if let profile = profiles.first {
                    Section {
                        targetHero(profile)
                            .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.md, bottom: Spacing.xs, trailing: Spacing.md))
                            .listRowBackground(Color.clear)
                        NavigationLink {
                            GoalEditorView(profile: profile, weightKg: weights.first?.kg ?? 70)
                        } label: {
                            LabeledContent {
                                Text("\(Int(profile.targetKcal.rounded())) kcal")
                            } label: {
                                Label("Hedefler", systemImage: "target")
                            }
                        }
                    }
                }

                Section {
                    Toggle("Öğün hatırlatıcısı", isOn: $mealReminderEnabled)
                    if mealReminderEnabled {
                        Picker("Saat", selection: $mealReminderHour) {
                            ForEach(8..<24, id: \.self) { Text(verbatim: String(format: "%02d:00", $0)).tag($0) }
                        }
                    }
                } footer: {
                    Text("Bugün bir şey eklediysen hatırlatma yarına kayar.")
                }

                Section("Su") {
                    Stepper(value: $waterGoalMl, in: 500...6000, step: 250) {
                        LabeledContent("Günlük hedef") {
                            Text("\(Double(waterGoalMl) / 1000, format: .number.precision(.fractionLength(0...2))) L")
                        }
                    }
                    Stepper(value: $waterGlassMl, in: 100...500, step: 50) {
                        LabeledContent("Bardak", value: "\(waterGlassMl) ml")
                    }
                }

                Section {
                    Toggle("Ses", isOn: $restSound)
                    Toggle("Titreşim", isOn: $restHaptic)
                } header: {
                    Text("Dinlenme bitince")
                } footer: {
                    Text("Ses, uygulama kapalıyken gelen bildirimin sesidir.")
                }

                PlateSettingsSection()

                Section {
                    NavigationLink {
                        DataExportView()
                    } label: {
                        Label("Veriyi dışa aktar", systemImage: "square.and.arrow.up")
                    }
                }

                Section {
                    Toggle(isOn: $syncEnabled) {
                        Label("iCloud eşitleme", systemImage: "icloud")
                    }
                    .onChange(of: syncEnabled) { _, value in SyncPreference.setEnabled(value) }
                } footer: {
                    if syncEnabled != syncAtLaunch {
                        Text("Değişiklik uygulamayı kapatıp açınca geçerli olur.")
                    } else {
                        Text("Öğünlerin, antrenmanların ve hedeflerin kendi iCloud hesabında saklanır ve cihazların arasında eşitlenir. Sağlık verileri hiçbir zaman eşitlenmez.")
                    }
                }

                Section {
                    if health.isAvailable {
                        LabeledContent {
                            if health.needsConnection {
                                Button("Bağlan") { Task { await health.connect(in: context) } }
                            } else {
                                Text("Bağlandı")
                            }
                        } label: {
                            Label("Sağlık", systemImage: "heart")
                        }
                    }
                    LabeledContent {
                        notificationControl
                    } label: {
                        Label("Bildirimler", systemImage: "bell")
                    }
                } header: {
                    Text("İzinler")
                } footer: {
                    if health.isAvailable {
                        Text("Sağlık izinlerini Sağlık uygulamasında Profil > Uygulamalar > UnFat bölümünden değiştirebilirsin.")
                    }
                }

                Section("Hakkında") {
                    NavigationLink {
                        MethodologyView()
                    } label: {
                        Label("Yöntem ve uyarı", systemImage: "function")
                    }
                    NavigationLink {
                        AcknowledgementsView()
                    } label: {
                        Label("Kaynaklar ve lisanslar", systemImage: "doc.text")
                    }
                    Link(destination: Self.privacyPolicyURL) {
                        Label("Gizlilik politikası", systemImage: "hand.raised")
                    }
                    LabeledContent("Sürüm", value: Self.versionText)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.groupedBackground)
            .navigationTitle("Ayarlar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                }
            }
        }
        .task(id: mealReminderEnabled) {
            if mealReminderEnabled { await WorkoutRestNotification.requestAuthorization() }
            await replanMealReminder()
        }
        .onChange(of: mealReminderHour) { Task { await replanMealReminder() } }
        // Re-read on return from the system Settings app, where the user may have changed it.
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            notificationStatus = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        }
    }

    private func replanMealReminder() async {
        let logged = allFood.contains { Calendar.current.isDateInToday($0.loggedAt) }
        await MealReminder.reschedule(enabled: mealReminderEnabled, hour: mealReminderHour, hasLoggedToday: logged)
    }

    @ViewBuilder private var notificationControl: some View {
        switch notificationStatus {
        case .notDetermined:
            Button("Aç") {
                Task {
                    await WorkoutRestNotification.requestAuthorization()
                    notificationStatus = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
                }
            }
        case .denied:
            Button("Ayarlar'ı aç") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
            }
        case nil:
            EmptyView()
        default:
            Text("Açık")
        }
    }

    /// "0.1.0 (42)" from the bundle.
    static var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}
