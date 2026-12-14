import SwiftData
import SwiftUI
import UnFatCore

/// Ends the rest timer when its end date passes (also after the app returns to the foreground).
/// Applied to the active session and to the Workout tab so a minimized session still completes.
private struct RestTimerCompletion: ViewModifier {
    let rest: RestTimerController
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .task(id: rest.endDate) {
                while !Task.isCancelled {
                    guard let end = rest.endDate else { return }
                    let wait = end.timeIntervalSinceNow
                    if wait <= 0 {
                        rest.completeIfElapsed()
                        return
                    }
                    try? await Task.sleep(for: .seconds(wait))
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active { rest.completeIfElapsed() }
            }
    }
}

extension View {
    func restTimerCompletion(_ rest: RestTimerController) -> some View {
        modifier(RestTimerCompletion(rest: rest))
    }
}

/// The workout in progress: sets per exercise, keypad editing, in-app rest timer, finish summary.
/// Presented full screen by `WorkoutScreen`; `onClose` minimizes it or closes it after finishing.
struct ActiveSessionView: View {
    let session: WorkoutSession
    let rest: RestTimerController
    let onClose: () -> Void

    @Environment(\.modelContext) private var context
    @AppStorage(RestAlertSettings.hapticKey) private var restHaptic = true
    @Environment(WorkoutLiveActivityController.self) private var live
    @Environment(HealthSyncService.self) private var health
    @Query(sort: \CustomExercise.createdAt) private var customExercises: [CustomExercise]
    @State private var catalog = ExerciseCatalog(seed: .shared)
    @State private var previousByRef: [String: [SetValue]] = [:]
    @State private var recordSets: Set<UUID> = []
    @State private var recordCount = 0
    @State private var editing: SetEdit?
    @State private var noteLog: SetLog?
    @State private var noteText = ""
    @State private var showsPicker = false
    @State private var detailItem: ExerciseItem?
    @State private var plateTarget: PlateTarget?
    @State private var showsFinishDialog = false
    @State private var finishedSummary: SessionSummary?
    @State private var isClosing = false
    @State private var saveFailed = false
    /// Finished exercises the user opened again.
    @State private var expanded: Set<UUID> = []

    /// One kg or reps field of one set, edited in the keypad sheet.
    private struct PlateTarget: Identifiable {
        let kg: Double
        var id: Double { kg }
    }

    fileprivate struct SetEdit: Identifiable {
        enum Field: String { case weight, reps }
        let log: SetLog
        let field: Field
        var id: String { "\(log.uuid.uuidString)-\(field.rawValue)" }
    }

    var body: some View {
        NavigationStack {
            Group {
                if isClosing {
                    Color.clear
                } else if let finishedSummary {
                    SessionSummaryView(summary: finishedSummary, session: session) {
                        isClosing = true
                        onClose()
                    }
                    .navigationTitle("Özet")
                    .navigationBarTitleDisplayMode(.inline)
                } else {
                    sessionList
                }
            }
        }
        .restTimerCompletion(rest)
        .sensoryFeedback(.success, trigger: recordCount)
        .sensoryFeedback(Haptics.restFinished, trigger: rest.finishedCount) { _, _ in restHaptic }
        .interactiveDismissDisabled()
    }

    // MARK: - Session list

    private var sessionList: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                progressCard
                ForEach(session.sortedExercises) { exercise in
                    exerciseCard(exercise)
                }
                Button {
                    showsPicker = true
                } label: {
                    Label("Egzersiz ekle", systemImage: "plus")
                        .font(.headline)
                        .foregroundStyle(Palette.accent)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Palette.accent.opacity(0.12), in: .capsule)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Spacing.sideMargin)
            .padding(.vertical, Spacing.xs)
        }
        .background(Palette.groupedBackground)
        .navigationTitle(session.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: onClose) {
                    Image(systemName: "chevron.down")
                }
                .accessibilityLabel(Text("Küçült"))
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Bitir") { showsFinishDialog = true }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let interval = rest.interval {
                RestTimerView(
                    interval: interval,
                    onSubtract15: { rest.adjust(by: -RestTimerMath.adjustStep) },
                    onAdd15: { rest.adjust(by: RestTimerMath.adjustStep) },
                    onSkip: { rest.skip() }
                )
                .heroSurface(padding: Spacing.sm)
                .tint(.white)
                .padding(.horizontal, Spacing.sideMargin)
                .padding(.bottom, Spacing.xs)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .motion(.standard, value: rest.isRunning)
        .sheet(item: $editing) { edit in
            SetValueSheet(edit: edit) { value in
                apply(value, to: edit)
            }
        }
        .sheet(item: $detailItem) { item in
            NavigationStack { ExerciseDetailView(item: item) }
        }
        .sheet(item: $plateTarget) { target in
            PlateCalculatorView(targetKg: target.kg)
                .presentationDetents([.medium, .large])
        }
        .alert("Set notu", isPresented: Binding(get: { noteLog != nil }, set: { if !$0 { noteLog = nil } })) {
            TextField("Not", text: $noteText)
            Button("Kaydet") {
                noteLog?.note = noteText.isEmpty ? nil : noteText
                save()
                noteLog = nil
            }
            Button("Vazgeç", role: .cancel) { noteLog = nil }
        }
        .sheet(isPresented: $showsPicker) {
            ExercisePickerView { item in
                addExercise(item)
            }
        }
        .confirmationDialog(
            WorkoutSessionService.hasNoDoneSets(session)
                ? Text("Hiç set tamamlanmadı")
                : Text("Antrenman bitirilsin mi?"),
            isPresented: $showsFinishDialog,
            titleVisibility: .visible
        ) {
            if WorkoutSessionService.hasNoDoneSets(session) {
                Button("Antrenmanı sil", role: .destructive, action: discard)
            } else {
                Button("Bitir", action: finish)
            }
            Button("Devam et", role: .cancel) {}
        } message: {
            if !WorkoutSessionService.hasNoDoneSets(session) {
                Text("Tamamlanmayan setler silinir.")
            }
        }
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        }
        .task(id: session.sortedExercises.map(\.exerciseRef)) {
            loadPrevious()
        }
        .task {
            live.requestNotificationAuthorization()
        }
        .onChange(of: customExercises.map(\.uuid), initial: true) {
            catalog = ExerciseCatalog(seed: .shared, custom: customExercises.map(ExerciseItem.init(custom:)))
        }
    }

    private var allLogs: [SetLog] {
        session.sortedExercises.flatMap { $0.sortedSetLogs }
    }

    /// Done sets over all sets, with a capsule bar and the elapsed time.
    private var progressCard: some View {
        let total = allLogs.count
        let done = allLogs.filter(\.isDone).count
        let fraction = total > 0 ? Double(done) / Double(total) : 0
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: "\(done)")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                Text(verbatim: "/ \(total) set")
                    .font(.title3.weight(.medium))
                    .opacity(0.7)
                Spacer(minLength: Spacing.sm)
                Text(session.startedAt, style: .timer)
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 90, alignment: .trailing)
            }
            Capsule()
                .fill(.white.opacity(0.18))
                .frame(height: 8)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(Palette.accent)
                            .frame(width: proxy.size.width * fraction)
                    }
                }
        }
        .heroSurface()
        .motion(.standard, value: done)
        .accessibilityElement(children: .combine)
    }

    /// The first set not done yet in the whole session: the one the steppers act on.
    private var activeLogID: UUID? {
        allLogs.first { !$0.isDone }?.uuid
    }

    private func isFinished(_ exercise: SessionExercise) -> Bool {
        let logs = exercise.sortedSetLogs
        return !logs.isEmpty && logs.allSatisfy(\.isDone)
    }

    /// Finished exercises fold into one line so the active one stays on screen.
    @ViewBuilder
    private func exerciseCard(_ exercise: SessionExercise) -> some View {
        if isFinished(exercise) && !expanded.contains(exercise.uuid) {
            Button {
                expanded.insert(exercise.uuid)
            } label: {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Palette.accent)
                    Text(verbatim: exercise.exerciseName)
                        .font(.headline)
                        .foregroundStyle(Palette.label)
                    Spacer(minLength: Spacing.sm)
                    Text(verbatim: "\(exercise.sortedSetLogs.count) set")
                        .font(.subheadline)
                        .foregroundStyle(Palette.secondaryLabel)
                    Image(systemName: "chevron.down")
                        .font(.footnote)
                        .foregroundStyle(Palette.tertiaryLabel)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .cardSurface()
            .accessibilityLabel(Text("\(exercise.exerciseName), tamamlandı"))
        } else {
            exerciseDetail(exercise)
        }
    }

    private func stepper(_ title: String, minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack(spacing: Spacing.xs) {
            Button(action: minus) { Image(systemName: "minus") }
                .accessibilityLabel(Text("\(title) azalt"))
            Text(verbatim: title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.secondaryLabel)
                .frame(maxWidth: .infinity)
            Button(action: plus) { Image(systemName: "plus") }
                .accessibilityLabel(Text("\(title) artır"))
        }
        .font(.headline)
        .buttonStyle(.borderless)
        .foregroundStyle(Palette.accent)
        .labelStyle(.iconOnly)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 44)
        .background(Palette.accent.opacity(0.12), in: .capsule)
    }

    private func exerciseDetail(_ exercise: SessionExercise) -> some View {
        let logs = exercise.sortedSetLogs
        let previous = previousByRef[exercise.exerciseRef] ?? []
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            exerciseHeader(exercise)
            SetRowHeader()
                .padding(.horizontal, Spacing.sm)
            ForEach(Array(logs.enumerated()), id: \.element.uuid) { index, log in
                let isActive = log.uuid == activeLogID
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    SetRow(
                        number: index + 1,
                        badge: log.type.badge,
                        weightKg: log.weightKg,
                        reps: log.reps,
                        isDone: log.isDone,
                        onEditWeight: { editing = SetEdit(log: log, field: .weight) },
                        onEditReps: { editing = SetEdit(log: log, field: .reps) },
                        onToggle: { toggle(log, in: exercise) }
                    )
                    // One caption line (previous set + type/note); tertiary text was unreadable on the done tint.
                    let note = [previousHint(previous, index: index), setDetail(log)].compactMap { $0 }.joined(separator: " · ")
                    if log.isDone, recordSets.contains(log.uuid) {
                        Label("Yeni rekor", systemImage: "trophy.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Palette.accent)
                            .symbolEffect(.bounce, value: recordCount)
                    }
                    if !note.isEmpty {
                        Text(verbatim: note)
                            .font(.caption)
                            .foregroundStyle(Palette.secondaryLabel)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                    if isActive {
                        HStack(spacing: Spacing.sm) {
                            stepper(
                                "kg",
                                minus: { step(log, weight: -2.5) },
                                plus: { step(log, weight: 2.5) }
                            )
                            stepper(
                                "Tekrar",
                                minus: { step(log, reps: -1) },
                                plus: { step(log, reps: 1) }
                            )
                        }
                        .padding(.top, Spacing.xxs)
                    }
                }
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xs)
                .opacity(log.isDone ? 0.6 : 1)
                .background(
                    isActive ? Palette.accent.opacity(0.12) : Palette.groupedBackground,
                    in: .rect(cornerRadius: Radius.container, style: .continuous)
                )
                .overlay {
                    if isActive {
                        RoundedRectangle(cornerRadius: Radius.container, style: .continuous)
                            .strokeBorder(Palette.accent, lineWidth: 1.5)
                    }
                }
                .shadow(color: Palette.accent.opacity(log.isDone && recordSets.contains(log.uuid) ? 0.45 : 0), radius: 10)
                .motion(.standard, value: recordSets)
                .contextMenu { setMenu(log, in: exercise) }
            }
            Button {
                WorkoutSessionService.addSet(to: exercise, in: context)
                save()
            } label: {
                Label("Set ekle", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.plain)
        }
        .cardSurface()
    }

    private func exerciseHeader(_ exercise: SessionExercise) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                if let group = exercise.supersetGroup {
                    Text("Süperset \(String(UnicodeScalar(UInt8(64 + min(group, 26)))))")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.accent)
                }
                Text(verbatim: exercise.exerciseName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Palette.label)
                if let muscle = muscle(of: exercise) {
                    Text(verbatim: muscle.title)
                        .font(.footnote)
                        .foregroundStyle(Palette.secondaryLabel)
                }
                if let hint = progressionHint(for: exercise) {
                    Text(verbatim: hint)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Palette.accent)
                        .monospacedDigit()
                }
            }
            Spacer(minLength: Spacing.sm)
            Menu {
                if let item = catalog.item(ref: exercise.exerciseRef) {
                    Button {
                        detailItem = item
                    } label: {
                        Label("Egzersiz detayı", systemImage: "info.circle")
                    }
                }
                Button {
                    WorkoutSessionService.addWarmUp(
                        to: exercise,
                        barKg: UserDefaults.standard.object(forKey: GymSettings.barKey) as? Double ?? TrainingTools.defaultBarKg,
                        in: context
                    )
                    save()
                } label: {
                    Label("Isınma setleri ekle", systemImage: "flame")
                }
                Button {
                    plateTarget = PlateTarget(kg: workingWeight(of: exercise))
                } label: {
                    Label("Plaka hesabı", systemImage: "circle.grid.2x1")
                }
                if exercise.order > 0 || exercise.supersetGroup != nil {
                    Button {
                        WorkoutSessionService.toggleSuperset(exercise, in: session)
                        save()
                    } label: {
                        Label(
                            exercise.supersetGroup == nil ? "Öncekiyle süperset yap" : "Süpersetten çıkar",
                            systemImage: "link"
                        )
                    }
                }
                Button(role: .destructive) {
                    WorkoutSessionService.deleteExercise(exercise, in: context)
                    save()
                } label: {
                    Label("Egzersizi sil", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundStyle(Palette.accent)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel(Text("Egzersiz seçenekleri"))
        }
    }

    // MARK: - Set details

    private func workingWeight(of exercise: SessionExercise) -> Double {
        exercise.sortedSetLogs.first { $0.type != .warmup && $0.weightKg > 0 }?.weightKg ?? 0
    }

    /// "Sonraki seans" hint from the last finished session, 8-12 reps unless the plan says otherwise.
    private func progressionHint(for exercise: SessionExercise) -> String? {
        guard let previous = previousByRef[exercise.exerciseRef], !previous.isEmpty,
              let suggestion = TrainingTools.progression(
                  lastSets: previous.map { ($0.weightKg, $0.reps) }, repMin: 8, repMax: 12
              ) else { return nil }
        let kg = suggestion.weightKg.formatted(.number.precision(.fractionLength(0...1)))
        return "Önerilen: \(kg) kg × \(suggestion.reps)"
    }

    private func setDetail(_ log: SetLog) -> String? {
        var parts: [String] = []
        if log.type != .normal { parts.append(log.type.title) }
        if let rpe = log.rpe { parts.append("RPE \(rpe.formatted(.number.precision(.fractionLength(0...1))))") }
        if let note = log.note, !note.isEmpty { parts.append(note) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    @ViewBuilder
    private func setMenu(_ log: SetLog, in exercise: SessionExercise) -> some View {
        Picker("Set türü", selection: Binding(get: { log.type }, set: { log.type = $0; save() })) {
            ForEach(SetType.allCases, id: \.self) { Text(verbatim: $0.title).tag($0) }
        }
        Menu("RPE") {
            ForEach([6.0, 7.0, 8.0, 9.0, 10.0], id: \.self) { value in
                Button(value.formatted(.number.precision(.fractionLength(0)))) {
                    log.rpe = value
                    save()
                }
            }
            if log.rpe != nil {
                Button("Temizle", role: .destructive) {
                    log.rpe = nil
                    save()
                }
            }
        }
        Button {
            noteText = log.note ?? ""
            noteLog = log
        } label: {
            Label("Not", systemImage: "note.text")
        }
        Button(role: .destructive) {
            WorkoutSessionService.deleteSet(log, from: exercise, in: context)
            save()
        } label: {
            Label("Sil", systemImage: "trash")
        }
    }

    // MARK: - Actions

    private func toggle(_ log: SetLog, in exercise: SessionExercise) {
        let done = WorkoutSessionService.toggleSet(log)
        // Start the rest before saving, so the Live Activity updates once instead of twice.
        if done {
            rest.start(seconds: exercise.restSeconds)
        }
        save()
        recordSets = WorkoutSessionService.recordSetIDs(of: session, in: context)
        if done, recordSets.contains(log.uuid) { recordCount += 1 }
    }

    private func step(_ log: SetLog, weight: Double = 0, reps: Int = 0) {
        log.weightKg = max(0, log.weightKg + weight)
        log.reps = max(1, log.reps + reps)
        save()
    }

    private func apply(_ value: Double, to edit: SetEdit) {
        switch edit.field {
        case .weight: edit.log.weightKg = value
        case .reps: edit.log.reps = Int(value.rounded())
        }
        save()
    }

    private func addExercise(_ item: ExerciseItem) {
        do {
            try WorkoutSessionService.addExercise(item, to: session, in: context)
            live.sync()
        } catch {
            saveFailed = true
        }
    }

    private func finish() {
        do {
            let summary = try WorkoutSessionService.finish(session, catalog: catalog, in: context)
            rest.skip()
            live.sync()
            health.writeWorkoutInBackground(for: session, in: context)
            finishedSummary = summary
        } catch {
            saveFailed = true
        }
    }

    private func discard() {
        // Stop rendering the session before its model is deleted.
        isClosing = true
        rest.skip()
        do {
            try WorkoutSessionService.discard(session, in: context)
        } catch {
            isClosing = false
            saveFailed = true
            return
        }
        live.sync()
        onClose()
    }

    private func save() {
        do {
            try context.save()
            live.sync()
        } catch {
            saveFailed = true
        }
    }

    // MARK: - Helpers

    private func muscle(of exercise: SessionExercise) -> Muscle? {
        catalog.item(ref: exercise.exerciseRef)?.muscle
    }

    private func loadPrevious() {
        var result: [String: [SetValue]] = [:]
        for ref in Set(session.sortedExercises.map(\.exerciseRef)) {
            result[ref] = (try? WorkoutSessionService.previousSets(forRef: ref, before: session.startedAt, in: context)) ?? []
        }
        previousByRef = result
    }

    /// "Önceki: 60 kg × 8" for the same set index of the last session (the last set when the
    /// index is beyond it); nil without history.
    private func previousHint(_ previous: [SetValue], index: Int) -> String? {
        guard let value = previous.indices.contains(index) ? previous[index] : previous.last else { return nil }
        return String(localized: "Önceki: \(WorkoutFormat.kg(value.weightKg)) × \(value.reps)")
    }
}

/// Keypad sheet for the kg or reps of one set.
private struct SetValueSheet: View {
    let edit: ActiveSessionView.SetEdit
    let onSave: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String

    init(edit: ActiveSessionView.SetEdit, onSave: @escaping (Double) -> Void) {
        self.edit = edit
        self.onSave = onSave
        let current: String
        switch edit.field {
        case .weight:
            let weight = edit.log.weightKg
            if weight <= 0 {
                current = ""
            } else if weight.truncatingRemainder(dividingBy: 1) == 0 {
                current = String(Int(weight))
            } else {
                current = String(format: "%.1f", weight)
            }
        case .reps:
            current = edit.log.reps > 0 ? String(edit.log.reps) : ""
        }
        _text = State(initialValue: current)
    }

    private var value: Double? {
        guard let decimal = KeypadInput.decimal(text) else { return nil }
        return NSDecimalNumber(decimal: decimal).doubleValue
    }

    private var isValid: Bool {
        switch edit.field {
        case .weight: true
        case .reps: (value ?? 0) >= 1
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: Spacing.md) {
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                    Text(verbatim: KeypadInput.displayText(text.isEmpty ? "0" : text))
                        .font(.heroNumber)
                        .roundedNumbers()
                    if edit.field == .weight {
                        Text("kg")
                            .font(.title3)
                            .foregroundStyle(Palette.secondaryLabel)
                    }
                }
                Spacer(minLength: 0)
                Keypad(
                    text: $text,
                    maxIntegerDigits: edit.field == .weight ? 4 : 3,
                    maxFractionDigits: edit.field == .weight ? 1 : 0
                )
                PrimaryActionButton(title: "Tamam") {
                    onSave(value ?? 0)
                    dismiss()
                }
                .disabled(!isValid)
            }
            .padding(Spacing.sideMargin)
            .background(Palette.groupedBackground)
            .navigationTitle(edit.field == .weight ? Text("kg") : Text("Tekrar"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
            }
        }
    }
}
