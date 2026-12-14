import SwiftData
import SwiftUI

/// "Antrenman" tab: the running session, programs and their days, empty workout, history.
struct WorkoutScreen: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Program.order) private var programs: [Program]
    @Query(sort: \WorkoutSession.startedAt, order: .reverse) private var sessions: [WorkoutSession]
    /// Owns the rest timer (so it keeps running while the session is minimized) and the Live Activity.
    @Environment(WorkoutLiveActivityController.self) private var live
    @State private var presentedSession: WorkoutSession?
    @State private var editingProgram: Program?
    @State private var pendingStart: PendingStart?
    @State private var showsTemplates = false
    @State private var programToDelete: Program?
    @State private var sessionToDelete: WorkoutSession?
    @State private var errorShown = false

    /// What the user asked to start while another session is still active.
    private struct PendingStart {
        let day: ProgramDay?
    }

    private static let historyLimit = 20

    private var rest: RestTimerController { live.rest }

    private var activeSession: WorkoutSession? {
        sessions.first { $0.isActive }
    }

    private var history: [WorkoutSession] {
        Array(sessions.filter { !$0.isActive }.prefix(Self.historyLimit))
    }

    private var visiblePrograms: [Program] {
        programs.filter { !$0.isArchived }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.md) {
                    if let activeSession {
                        activeBanner(activeSession)
                    } else if let next = nextDay {
                        heroCard(next)
                    } else {
                        emptyHero
                    }

                    if !history.isEmpty {
                        weekStrip
                        HStack(spacing: Spacing.sm) {
                            StatTile(value: "\(weekSessions)", caption: "Bu hafta antrenman", systemImage: "flame.fill")
                            StatTile(value: WorkoutFormat.kg(weekVolume), caption: "Haftalık hacim", systemImage: "scalemass.fill")
                        }
                    }

                    programsSection

                    HStack(spacing: Spacing.sm) {
                        Button {
                            requestStart(day: nil)
                        } label: {
                            quickAction("Boş antrenman", systemImage: "plus")
                        }
                        .buttonStyle(.plain)
                        if !history.isEmpty {
                            NavigationLink {
                                MuscleVolumeView()
                            } label: {
                                quickAction("Kas hacmi", systemImage: "figure.strengthtraining.traditional")
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if !history.isEmpty {
                        CardSectionTitle("Geçmiş")
                        VStack(spacing: Spacing.xs) {
                            ForEach(history) { session in
                                NavigationLink {
                                    SessionDetailView(session: session)
                                } label: {
                                    HistoryRow(session: session)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("Antrenmanı sil", systemImage: "trash", role: .destructive) {
                                        sessionToDelete = session
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, Spacing.sideMargin)
                .padding(.bottom, Spacing.lg)
            }
            .background(Palette.groupedBackground)
            .navigationTitle("Antrenman")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: addProgram) {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(Text("Yeni program"))
                }
            }
        }
        .restTimerCompletion(rest)
        .fullScreenCover(item: $presentedSession) { session in
            ActiveSessionView(session: session, rest: rest) {
                presentedSession = nil
            }
        }
        .sheet(item: $editingProgram, onDismiss: removeEmptyPrograms) { program in
            NavigationStack {
                ProgramEditorView(program: program)
            }
        }
        .sheet(isPresented: $showsTemplates) {
            TemplateListView { template in
                createProgram(from: template)
            }
        }
        .confirmationDialog(
            "Devam eden bir antrenman var",
            isPresented: Binding(get: { pendingStart != nil }, set: { if !$0 { pendingStart = nil } }),
            titleVisibility: .visible,
            presenting: pendingStart
        ) { pending in
            Button("Devam eden antrenmana dön") {
                presentedSession = activeSession
            }
            Button("Mevcut antrenmanı bitir ve başlat") {
                closeActiveSession()
                start(day: pending.day)
            }
            Button("Vazgeç", role: .cancel) {}
        }
        .confirmationDialog(
            "Program silinsin mi?",
            isPresented: Binding(get: { programToDelete != nil }, set: { if !$0 { programToDelete = nil } }),
            titleVisibility: .visible,
            presenting: programToDelete
        ) { program in
            Button("Sil", role: .destructive) {
                context.delete(program)
                try? context.save()
            }
            Button("Vazgeç", role: .cancel) {}
        } message: { _ in
            Text("Geçmiş antrenmanlar silinmez.")
        }
        .confirmationDialog(
            "Antrenman silinsin mi?",
            isPresented: Binding(get: { sessionToDelete != nil }, set: { if !$0 { sessionToDelete = nil } }),
            titleVisibility: .visible,
            presenting: sessionToDelete
        ) { session in
            Button("Sil", role: .destructive) {
                do {
                    try WorkoutSessionService.discard(session, in: context)
                    refreshWidgetSnapshot(context)
                } catch {
                    errorShown = true
                }
            }
            Button("Vazgeç", role: .cancel) {}
        } message: { _ in
            Text("Setler ve rekorlar geçmişten kalkar. Geri alınamaz.")
        }
        .alert("Kaydedilemedi", isPresented: $errorShown) {
            Button("Tamam", role: .cancel) {}
        }
    }

    // MARK: - Hero and stats

    /// The day after the one trained last (wrapping), else the first day of the first program.
    private var nextDay: ProgramDay? {
        let days = visiblePrograms.flatMap(\.sortedDays)
        guard !days.isEmpty else { return nil }
        if let last = sessions.first(where: { !$0.isActive && $0.programDayID != nil }),
           let program = visiblePrograms.first(where: { $0.sortedDays.contains { $0.uuid == last.programDayID } }) {
            let ordered = program.sortedDays
            if let index = ordered.firstIndex(where: { $0.uuid == last.programDayID }) {
                return ordered[(index + 1) % ordered.count]
            }
        }
        return days.first
    }

    private var weekStart: Date {
        Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: .now)) ?? .now
    }

    private var weekSessionList: [WorkoutSession] {
        sessions.filter { !$0.isActive && $0.startedAt >= weekStart }
    }

    private var weekSessions: Int { weekSessionList.count }

    private var weekVolume: Double {
        weekSessionList.reduce(0) { $0 + WorkoutSessionService.volumeKg(of: $1) }
    }

    private func activeBanner(_ session: WorkoutSession) -> some View {
        Button {
            presentedSession = session
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text("Devam eden antrenman")
                        .font(.footnote.weight(.semibold))
                        .opacity(0.85)
                    Text(verbatim: session.name)
                        .font(.title2.weight(.semibold))
                }
                Spacer(minLength: Spacing.sm)
                Text(session.startedAt, style: .timer)
                    .font(.system(.title, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 110, alignment: .trailing)
            }
            .heroSurface()
        }
        .buttonStyle(.plain)
    }

    private func heroCard(_ day: ProgramDay) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Sıradaki antrenman")
                .font(.footnote.weight(.semibold))
                .opacity(0.85)
            Text(verbatim: day.name)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
            Text(verbatim: heroSummary(day))
                .font(.subheadline)
                .opacity(0.9)
            Button {
                requestStart(day: day)
            } label: {
                Label("Başlat", systemImage: "play.fill")
                    .font(.headline)
                    .foregroundStyle(Palette.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Palette.accent, in: .capsule)
            }
            .buttonStyle(.plain)
            .padding(.top, Spacing.xs)
        }
        .heroSurface(padding: Spacing.lg)
    }

    private func heroSummary(_ day: ProgramDay) -> String {
        let exercises = day.sortedExercises
        let sets = exercises.reduce(0) { $0 + $1.sets }
        let names = exercises.prefix(3).map(\.exerciseName).joined(separator: ", ")
        return "\(exercises.count) egzersiz · \(sets) set\(names.isEmpty ? "" : " · " + names)"
    }

    private var emptyHero: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Antrenmana başla")
                .font(.system(.title, design: .rounded, weight: .bold))
            VStack(alignment: .leading, spacing: Spacing.xs) {
                guideStep("1", "Bir program seç; günler ve egzersizler hazır gelir.")
                guideStep("2", "Antrenmanı başlat, her sete kilo ve tekrarı gir.")
                guideStep("3", "Dinlenme sayacı kendiliğinden çalışır; geçmiş ve ilerleme kaydedilir.")
            }
            .font(.subheadline)
            Button {
                createProgram(from: .fullBody)
            } label: {
                Label("Önerilen programı kur (Full body, 3 gün)", systemImage: "checkmark.circle")
                    .font(.headline)
                    .foregroundStyle(Palette.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Palette.accent, in: .capsule)
            }
            .buttonStyle(.plain)
            .padding(.top, Spacing.xs)
            Button {
                showsTemplates = true
            } label: {
                Text("Diğer şablonlar")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.plain)
        }
        .heroSurface(padding: Spacing.lg)
    }

    private func guideStep(_ number: String, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(verbatim: number).font(.footnote.weight(.bold)).opacity(0.7)
            Text(text).opacity(0.9)
        }
        .accessibilityElement(children: .combine)
    }

    /// Last seven days, today on the right; a filled coral dot marks a trained day.
    private var weekStrip: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let days = (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        return HStack {
            ForEach(days, id: \.self) { day in
                let trained = weekSessionList.contains { calendar.isDate($0.startedAt, inSameDayAs: day) }
                VStack(spacing: Spacing.xs) {
                    Text(day, format: .dateTime.weekday(.narrow))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Palette.secondaryLabel)
                    ZStack {
                        Circle().fill(trained ? Palette.accent : Palette.track)
                        if trained {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Palette.onAccent)
                        }
                    }
                    .frame(width: 32, height: 32)
                    .overlay {
                        if calendar.isDateInToday(day) {
                            Circle().strokeBorder(Palette.accent, lineWidth: 2).padding(-4)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .cardSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Son 7 günde \(weekSessions) antrenman"))
    }

    private func quickAction(_ title: LocalizedStringKey, systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Palette.accent)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.label)
        }
        .cardSurface()
    }

    // MARK: - Programs

    @ViewBuilder
    private var programsSection: some View {
        if !visiblePrograms.isEmpty {
            CardSectionTitle("Programların")
            ForEach(visiblePrograms) { program in
                VStack(spacing: 0) {
                    programHeader(program)
                    ForEach(Array(program.sortedDays.enumerated()), id: \.element.uuid) { index, day in
                        Divider().padding(.leading, 56)
                        Button {
                            requestStart(day: day)
                        } label: {
                            dayRow(day, index: index + 1)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(Palette.secondaryGroupedBackground, in: .rect(cornerRadius: Radius.card, style: .continuous))
                .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
            }
        }
    }

    private func programHeader(_ program: Program) -> some View {
        HStack {
            Text(verbatim: program.name.isEmpty ? String(localized: "Yeni program") : program.name)
                .font(.headline)
            Spacer(minLength: Spacing.sm)
            Menu {
                Button {
                    editingProgram = program
                } label: {
                    Label("Düzenle", systemImage: "pencil")
                }
                Button(role: .destructive) {
                    programToDelete = program
                } label: {
                    Label("Sil", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundStyle(Palette.accent)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel(Text("Program seçenekleri"))
        }
        .padding(.leading, Spacing.md)
        .padding(.trailing, Spacing.xxs)
    }

    private func dayRow(_ day: ProgramDay, index: Int) -> some View {
        HStack(spacing: Spacing.sm) {
            Text(verbatim: "\(index)")
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(Palette.accent)
                .frame(width: 32, height: 32)
                .background(Palette.accent.opacity(0.14), in: .circle)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(verbatim: day.name)
                Text("\((day.exercises ?? []).count) egzersiz")
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryLabel)
            }
            Spacer(minLength: Spacing.sm)
            Image(systemName: "play.fill")
                .font(.footnote)
                .foregroundStyle(Palette.accent)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .contentShape(.rect)
    }


    // MARK: - Actions

    private func addProgram() {
        let order = (programs.map(\.order).max() ?? -1) + 1
        let program = Program(name: "", order: order)
        context.insert(program)
        editingProgram = program
    }

    /// Drops a program that was created with "+" but never named or given a day.
    private func removeEmptyPrograms() {
        for program in programs where program.name.isEmpty && (program.days ?? []).isEmpty {
            context.delete(program)
        }
        try? context.save()
    }

    private func createProgram(from template: ProgramTemplate) {
        do {
            try WorkoutSessionService.createProgram(from: template, catalog: .shared, in: context)
        } catch {
            errorShown = true
        }
    }

    private func requestStart(day: ProgramDay?) {
        if activeSession != nil {
            pendingStart = PendingStart(day: day)
        } else {
            start(day: day)
        }
    }

    private func start(day: ProgramDay?) {
        do {
            let session = try WorkoutSessionService.startSession(
                day: day,
                emptyName: String(localized: "Antrenman"),
                in: context
            )
            rest.skip()
            live.requestNotificationAuthorization()
            live.sync()
            presentedSession = session
        } catch {
            errorShown = true
        }
    }

    /// Finishes the running session (keeping its done sets), or deletes it when nothing was done.
    private func closeActiveSession() {
        guard let session = activeSession else { return }
        do {
            if WorkoutSessionService.hasNoDoneSets(session) {
                try WorkoutSessionService.discard(session, in: context)
            } else {
                let custom = (try? context.fetch(FetchDescriptor<CustomExercise>())) ?? []
                let catalog = ExerciseCatalog(seed: .shared, custom: custom.map(ExerciseItem.init(custom:)))
                _ = try WorkoutSessionService.finish(session, catalog: catalog, in: context)
            }
            live.sync()
        } catch {
            errorShown = true
        }
    }
}

/// One history card: day name and date, then duration and volume.
private struct HistoryRow: View {
    let session: WorkoutSession

    var body: some View {
        HStack(spacing: Spacing.sm) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(verbatim: session.name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.label)
                Text(verbatim: detail)
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryLabel)
                    .monospacedDigit()
            }
            Spacer(minLength: Spacing.sm)
            Text(session.startedAt, format: .dateTime.day().month(.abbreviated))
                .font(.footnote)
                .foregroundStyle(Palette.secondaryLabel)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.tertiaryLabel)
        }
        .cardSurface(padding: Spacing.sm)
    }

    private var detail: String {
        let duration = WorkoutFormat.duration(WorkoutSessionService.duration(of: session) ?? 0)
        let volume = WorkoutFormat.kg(WorkoutSessionService.volumeKg(of: session))
        return "\(duration) · \(volume)"
    }
}

/// Built-in program templates; picking one creates a copy as the user's program.
struct TemplateListView: View {
    let onPick: (ProgramTemplate) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.xs) {
                    ForEach(ProgramTemplate.all) { template in
                        Button {
                            onPick(template)
                            dismiss()
                        } label: {
                            HStack(spacing: Spacing.sm) {
                                Image(systemName: "square.stack.fill")
                                    .foregroundStyle(Palette.accent)
                                    .frame(width: 40, height: 40)
                                    .background(Palette.accent.opacity(0.14), in: .circle)
                                VStack(alignment: .leading, spacing: Spacing.xxs) {
                                    Text(verbatim: template.name)
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(Palette.label)
                                    Text("\(template.dayCount) gün")
                                        .font(.footnote)
                                        .foregroundStyle(Palette.secondaryLabel)
                                }
                                Spacer(minLength: Spacing.sm)
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Palette.tertiaryLabel)
                            }
                            .cardSurface(padding: Spacing.sm)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Spacing.sideMargin)
                .padding(.vertical, Spacing.md)
            }
            .background(Palette.groupedBackground)
            .navigationTitle("Şablonlar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
            }
        }
    }
}
