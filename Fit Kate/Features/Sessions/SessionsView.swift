import SwiftUI

struct SessionsListView: View {
    @Environment(AppContainer.self) private var container

    var body: some View {
        ZStack {
            FitKateTheme.background.ignoresSafeArea()
            if container.store.sessions.isEmpty {
                ContentUnavailableView(
                    "No sessions recorded yet.",
                    systemImage: "clock.arrow.circlepath"
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(container.store.sessions) { session in
                            NavigationLink {
                                SessionDetailView(session: session)
                            } label: {
                                SessionHistoryRow(session: session)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(18)
                }
            }
        }
        .navigationTitle("Sessions")
    }
}

struct SessionHistoryRow: View {
    @Environment(AppContainer.self) private var container
    let session: TrainingSession

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: session.status == .completed ? "checkmark" : "stop.fill")
                .font(.headline)
                .foregroundStyle(session.status == .completed ? FitKateTheme.success : FitKateTheme.warning)
                .frame(width: 40, height: 40)
                .background(FitKateTheme.raisedSurface, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(session.planSnapshot.title)
                    .font(.headline)
                    .foregroundStyle(FitKateTheme.textPrimary)
                Text(session.startedAt, format: .dateTime.day().month().year().hour().minute())
                    .font(.caption)
                    .foregroundStyle(FitKateTheme.textSecondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(DurationFormatter.compact(
                    session.elapsedSeconds,
                    locale: container.settings.locale
                ))
                    .font(.caption.monospacedDigit())
                Text(session.status.title(in: container.settings.language))
                    .font(.caption2)
                    .foregroundStyle(FitKateTheme.textSecondary)
            }
        }
        .fitKateCard()
    }
}

struct SessionDetailView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.dismiss) private var dismiss

    let session: TrainingSession

    @State private var showEdit = false
    @State private var showDelete = false

    var body: some View {
        ZStack {
            FitKateTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    summaryCard
                    workoutCard
                    participantsCard
                    notesCard
                }
                .padding(18)
                .padding(.bottom, 28)
            }
        }
        .navigationTitle(session.planSnapshot.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit", systemImage: "pencil") { showEdit = true }
                    Button("Delete session", systemImage: "trash", role: .destructive) {
                        showDelete = true
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            NavigationStack { SessionEditorView(session: session) }
        }
        .confirmationDialog(
            "Delete this session?",
            isPresented: $showDelete,
            titleVisibility: .visible
        ) {
            Button("Delete session", role: .destructive) {
                container.store.delete(session)
                dismiss()
            }
        } message: {
            Text("This session history will be permanently removed.")
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(
                session.status.title(in: container.settings.language),
                systemImage: session.status == .completed ? "checkmark.circle.fill" : "stop.circle.fill"
            )
                .font(.headline)
                .foregroundStyle(session.status == .completed ? FitKateTheme.success : FitKateTheme.warning)
            detailRow("Started", value: session.startedAt.formatted(date: .abbreviated, time: .shortened))
            detailRow("Ended", value: session.endedAt.formatted(date: .abbreviated, time: .shortened))
            detailRow(
                "Elapsed",
                value: DurationFormatter.compact(
                    session.elapsedSeconds,
                    locale: container.settings.locale
                )
            )
            detailRow(
                "Interrupted",
                value: session.wasInterrupted
                    ? container.settings.language.localized("Yes")
                    : container.settings.language.localized("No")
            )
        }
        .fitKateCard()
    }

    private var workoutCard: some View {
        let snapshot = session.planSnapshot
        return VStack(alignment: .leading, spacing: 12) {
            Label("Workout", systemImage: "figure.highintensity.intervaltraining")
                .font(.headline)
            detailRow(
                "Category",
                value: snapshot.category.title(in: container.settings.language)
            )
            detailRow(
                "Estimated time",
                value: DurationFormatter.compact(
                    snapshot.blocks.reduce(0) { $0 + $1.estimatedDuration },
                    locale: container.settings.locale
                )
            )
            ForEach(snapshot.blocks) { block in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(block.title).font(.subheadline.bold())
                        Text(block.kindTitle(in: container.settings.language))
                            .font(.caption)
                            .foregroundStyle(FitKateTheme.textSecondary)
                    }
                    Spacer()
                    Text(DurationFormatter.compact(
                        block.estimatedDuration,
                        locale: container.settings.locale
                    ))
                        .font(.caption.monospacedDigit())
                }
                .padding(.top, 8)
                .overlay(alignment: .top) { Divider().opacity(0.3) }
            }
        }
        .fitKateCard()
    }

    @ViewBuilder
    private var participantsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Participants", systemImage: "person.2.fill").font(.headline)
            if session.participants.isEmpty {
                Text("No participants recorded.")
                    .foregroundStyle(FitKateTheme.textSecondary)
            }
            ForEach(session.participants) { participant in
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text(participant.nameSnapshot).font(.subheadline.bold())
                        Spacer()
                        Text(participant.attendance.title(in: container.settings.language))
                            .font(.caption)
                            .foregroundStyle(FitKateTheme.textSecondary)
                    }
                    ForEach(participant.stationResults) { result in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(result.stationName) • \(result.exerciseName)")
                                .font(.caption)
                            Text(result.completion.title(in: container.settings.language))
                                .font(.caption2)
                                .foregroundStyle(FitKateTheme.textSecondary)
                            if let note = result.note, !note.isEmpty {
                                Text(note)
                                    .font(.caption2)
                                    .foregroundStyle(FitKateTheme.textSecondary)
                            }
                        }
                    }
                }
                .padding(.top, 8)
                .overlay(alignment: .top) { Divider().opacity(0.3) }
            }
        }
        .fitKateCard()
    }

    @ViewBuilder
    private var notesCard: some View {
        if !session.notes.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Label("Session notes", systemImage: "note.text").font(.headline)
                Text(session.notes)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundStyle(FitKateTheme.textSecondary)
            }
            .fitKateCard()
        }
    }

    private func detailRow(_ label: LocalizedStringKey, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(FitKateTheme.textSecondary)
            Spacer()
            Text(value).multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }
}

struct SessionEditorView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.dismiss) private var dismiss

    let session: TrainingSession

    @State private var snapshot: WorkoutPlanSnapshot
    @State private var startedAt: Date
    @State private var elapsedSeconds: Int
    @State private var status: SessionCompletionStatus
    @State private var participants: [SessionParticipant]
    @State private var notes: String
    @State private var editingBlock: WorkoutBlockDefinition?
    @State private var validationMessage: String?

    init(session: TrainingSession) {
        self.session = session
        _snapshot = State(initialValue: session.planSnapshot)
        _startedAt = State(initialValue: session.startedAt)
        _elapsedSeconds = State(initialValue: session.elapsedSeconds)
        _status = State(initialValue: session.status)
        _participants = State(initialValue: session.participants)
        _notes = State(initialValue: session.notes)
    }

    var body: some View {
        Form {
            Section("Session") {
                DatePicker("Started", selection: $startedAt)
                DurationPickerRow(
                    label: "Elapsed",
                    seconds: $elapsedSeconds,
                    range: 0...28_800,
                    components: .hoursMinutesSeconds
                )
                LabeledContent("Ended", value: startedAt.addingTimeInterval(TimeInterval(elapsedSeconds)).formatted(date: .abbreviated, time: .shortened))
                Picker("Status", selection: $status) {
                    ForEach(SessionCompletionStatus.allCases, id: \.self) {
                        Text($0.title(in: container.settings.language)).tag($0)
                    }
                }
                LabeledContent(
                    "Interrupted",
                    value: session.wasInterrupted
                        ? container.settings.language.localized("Yes")
                        : container.settings.language.localized("No")
                )
                TextField("Session notes", text: $notes, axis: .vertical)
            }

            Section("Workout") {
                TextField("Name", text: $snapshot.title)
                Picker("Category", selection: $snapshot.category) {
                    ForEach(WorkoutCategory.allCases) {
                        Text($0.title(in: container.settings.language)).tag($0)
                    }
                }
                LabeledContent(
                    "Estimated time",
                    value: DurationFormatter.compact(
                        snapshot.blocks.reduce(0) { $0 + $1.estimatedDuration },
                        locale: container.settings.locale
                    )
                )
            }

            Section {
                ForEach(snapshot.blocks) { block in
                    Button {
                        editingBlock = block
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(block.title).foregroundStyle(.primary)
                                Text(
                                    "\(block.kindTitle(in: container.settings.language)) • \(DurationFormatter.compact(block.estimatedDuration, locale: container.settings.locale))"
                                )
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
                .onDelete { snapshot.blocks.remove(atOffsets: $0) }
                .onMove { snapshot.blocks.move(fromOffsets: $0, toOffset: $1) }

                Menu {
                    ForEach(BlockType.allCases) { type in
                        Button(type.title(in: container.settings.language), systemImage: type.icon) {
                            let block = WorkoutBlockDefinition.defaultBlock(
                                type,
                                language: container.settings.language
                            )
                            snapshot.blocks.append(block)
                            editingBlock = block
                        }
                    }
                } label: {
                    Label("Add block", systemImage: "plus.circle.fill")
                }
            } header: {
                HStack {
                    Text("Class sequence")
                    Spacer()
                    EditButton()
                }
            }

            Section("Participants") {
                ForEach($participants) { $participant in
                    VStack(alignment: .leading, spacing: 10) {
                        TextField("Participant name", text: $participant.nameSnapshot)
                        Picker("Attendance", selection: $participant.attendance) {
                            ForEach(AttendanceStatus.allCases, id: \.self) {
                                Text($0.title(in: container.settings.language)).tag($0)
                            }
                        }
                        ForEach($participant.stationResults) { $result in
                            DisclosureGroup("\(result.stationName) • \(result.exerciseName)") {
                                Picker("Result", selection: $result.completion) {
                                    ForEach(StationCompletion.allCases, id: \.self) {
                                        Text($0.title(in: container.settings.language)).tag($0)
                                    }
                                }
                                TextField(
                                    "Result note",
                                    text: Binding(
                                        get: { result.note ?? "" },
                                        set: { result.note = $0.isEmpty ? nil : $0 }
                                    ),
                                    axis: .vertical
                                )
                            }
                            .font(.subheadline)
                        }
                    }
                }
                .onDelete { participants.remove(atOffsets: $0) }
                Button {
                    participants.append(SessionParticipant(
                        nameSnapshot: container.settings.language.localized("Participant"),
                        attendance: .attended,
                        stationResults: []
                    ))
                } label: {
                    Label("Add participant", systemImage: "person.badge.plus")
                }
            }
        }
        .navigationTitle("Edit session")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .fontWeight(.bold)
            }
        }
        .sheet(item: $editingBlock) { block in
            NavigationStack {
                WorkoutBlockEditorView(block: block) { updated in
                    if let index = snapshot.blocks.firstIndex(where: { $0.id == updated.id }) {
                        snapshot.blocks[index] = updated
                    }
                }
            }
        }
        .alert(
            "Cannot save session",
            isPresented: Binding(
                get: { validationMessage != nil },
                set: { if !$0 { validationMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(validationMessage ?? "")
        }
    }

    private func save() {
        do {
            let cleanedParticipants = participants.map { participant in
                var updated = participant
                let trimmed = updated.nameSnapshot.trimmingCharacters(in: .whitespacesAndNewlines)
                updated.nameSnapshot = trimmed.isEmpty
                    ? container.settings.language.localized("Participant")
                    : trimmed
                return updated
            }
            try container.store.updateSession(
                session,
                planSnapshot: snapshot,
                startedAt: startedAt,
                elapsedSeconds: elapsedSeconds,
                status: status,
                participants: cleanedParticipants,
                notes: notes
            )
            dismiss()
        } catch let error as WorkoutValidationError {
            validationMessage = error.localizedDescription(locale: container.settings.locale)
        } catch {
            validationMessage = error.localizedDescription
        }
    }
}
