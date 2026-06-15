import SwiftUI

struct WorkoutsView: View {
    @Environment(AppContainer.self) private var container
    @State private var searchText = ""
    @State private var category: WorkoutCategory?
    @State private var editingPlan: WorkoutPlan?
    @State private var showNewPlan = false
    @State private var launchPlan: WorkoutPlan?

    private var filteredPlans: [WorkoutPlan] {
        container.store.plans.filter { plan in
            (searchText.isEmpty || plan.title.localizedCaseInsensitiveContains(searchText)) &&
            (category == nil || plan.category == category)
        }
    }

    var body: some View {
        ZStack {
            FitKateTheme.background.ignoresSafeArea()
            ScrollView {
                LazyVStack(spacing: 12) {
                    categoryPicker
                    ForEach(filteredPlans) { plan in
                        workoutCard(plan)
                    }
                    if filteredPlans.isEmpty {
                        ContentUnavailableView("No workouts", systemImage: "timer", description: Text("Try another search or create a template."))
                            .foregroundStyle(.white)
                            .padding(.top, 50)
                    }
                }
                .padding(18)
            }
        }
        .navigationTitle("Workouts")
        .searchable(text: $searchText, prompt: "Search templates")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showNewPlan = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(item: $editingPlan) { plan in
            NavigationStack { WorkoutEditorView(plan: plan) }
        }
        .sheet(isPresented: $showNewPlan) {
            NavigationStack { WorkoutEditorView(plan: nil) }
        }
        .sheet(item: $launchPlan) { plan in
            SessionSetupView(plan: plan)
        }
    }

    private var categoryPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(
                    container.settings.language.localized("All"),
                    selected: category == nil
                ) { category = nil }
                ForEach(WorkoutCategory.allCases) { item in
                    filterChip(
                        item.title(in: container.settings.language),
                        selected: category == item
                    ) { category = item }
                }
            }
        }
    }

    private func filterChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(selected ? FitKateTheme.accent : FitKateTheme.surface, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func workoutCard(_ plan: WorkoutPlan) -> some View {
        VStack(spacing: 12) {
            Button { launchPlan = plan } label: {
                WorkoutRow(plan: plan)
            }
            .buttonStyle(.plain)
            HStack {
                Button {
                    container.store.toggleFavorite(plan)
                } label: {
                    Label("Favorite", systemImage: plan.isFavorite ? "star.fill" : "star")
                }
                Spacer()
                Menu {
                    Button("Edit", systemImage: "pencil") { editingPlan = plan }
                    Button("Duplicate", systemImage: "plus.square.on.square") { container.store.duplicate(plan) }
                    Button("Delete", systemImage: "trash", role: .destructive) { container.store.delete(plan) }
                } label: {
                    Label("More", systemImage: "ellipsis")
                }
            }
            .font(.subheadline)
            .foregroundStyle(FitKateTheme.textSecondary)
            .padding(.horizontal, 8)
        }
    }
}

struct WorkoutEditorView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.dismiss) private var dismiss
    let plan: WorkoutPlan?

    @State private var title: String
    @State private var category: WorkoutCategory
    @State private var blocks: [WorkoutBlockDefinition]
    @State private var editingBlock: WorkoutBlockDefinition?
    @State private var validationMessage: String?

    init(plan: WorkoutPlan?) {
        self.plan = plan
        _title = State(initialValue: plan?.title ?? "")
        _category = State(initialValue: plan?.category ?? .custom)
        _blocks = State(initialValue: plan?.blocks ?? [])
    }

    var body: some View {
        Form {
            Section("Workout") {
                TextField("Name", text: $title)
                Picker("Category", selection: $category) {
                    ForEach(WorkoutCategory.allCases) {
                        Text($0.title(in: container.settings.language)).tag($0)
                    }
                }
                LabeledContent(
                    "Estimated time",
                    value: DurationFormatter.compact(
                        blocks.reduce(0) { $0 + $1.estimatedDuration },
                        locale: container.settings.locale
                    )
                )
            }

            Section {
                ForEach(blocks) { block in
                    Button {
                        editingBlock = block
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: icon(for: block))
                                .foregroundStyle(FitKateTheme.accent)
                                .frame(width: 30)
                            VStack(alignment: .leading) {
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
                .onDelete { blocks.remove(atOffsets: $0) }
                .onMove { blocks.move(fromOffsets: $0, toOffset: $1) }

                Menu {
                    ForEach(BlockType.allCases) { type in
                        Button(type.title(in: container.settings.language), systemImage: type.icon) {
                            let block = WorkoutBlockDefinition.defaultBlock(
                                type,
                                language: container.settings.language
                            )
                            blocks.append(block)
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
            } footer: {
                Text("Drag blocks to arrange warmup, circuits, breaks, and cooldowns.")
            }
        }
        .navigationTitle(
            plan == nil
                ? container.settings.language.localized("New workout")
                : container.settings.language.localized("Edit workout")
        )
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }.fontWeight(.bold)
            }
        }
        .sheet(item: $editingBlock) { block in
            NavigationStack {
                WorkoutBlockEditorView(block: block) { updated in
                    if let index = blocks.firstIndex(where: { $0.id == updated.id }) {
                        blocks[index] = updated
                    }
                }
            }
        }
        .alert("Cannot save workout", isPresented: Binding(
            get: { validationMessage != nil },
            set: { if !$0 { validationMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(validationMessage ?? "")
        }
    }

    private func save() {
        do {
            try container.store.upsertPlan(
                existing: plan,
                title: title,
                category: category,
                blocks: blocks
            )
            dismiss()
        } catch let error as WorkoutValidationError {
            validationMessage = error.localizedDescription(locale: container.settings.locale)
        } catch {
            validationMessage = error.localizedDescription
        }
    }

    private func icon(for block: WorkoutBlockDefinition) -> String {
        switch block {
        case .interval: BlockType.interval.icon
        case .emom: BlockType.emom.icon
        case .circuit: BlockType.circuit.icon
        case .boxing: BlockType.boxing.icon
        case .stretch: BlockType.stretch.icon
        case .breakTime: BlockType.breakTime.icon
        case .announcement: BlockType.announcement.icon
        }
    }
}

struct WorkoutBlockEditorView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.dismiss) private var dismiss
    let original: WorkoutBlockDefinition
    let onSave: (WorkoutBlockDefinition) -> Void

    @State private var title = ""
    @State private var rounds = 1
    @State private var workSeconds = 40
    @State private var restSeconds = 20
    @State private var transitionSeconds = 10
    @State private var roundRestSeconds = 60
    @State private var minutes = 10
    @State private var namesText = ""
    @State private var message = ""

    init(block: WorkoutBlockDefinition, onSave: @escaping (WorkoutBlockDefinition) -> Void) {
        original = block
        self.onSave = onSave
        switch block {
        case .interval(let value):
            _title = State(initialValue: value.title)
            _rounds = State(initialValue: value.rounds)
            _workSeconds = State(initialValue: value.workSeconds)
            _restSeconds = State(initialValue: value.restSeconds)
            _namesText = State(initialValue: value.exercise?.fallbackName ?? "")
        case .emom(let value):
            _title = State(initialValue: value.title)
            _minutes = State(initialValue: value.minutes)
            _namesText = State(initialValue: value.exercises.map(\.fallbackName).joined(separator: "\n"))
        case .circuit(let value):
            _title = State(initialValue: value.title)
            _rounds = State(initialValue: value.rounds)
            _workSeconds = State(initialValue: value.workSeconds)
            _transitionSeconds = State(initialValue: value.transitionSeconds)
            _roundRestSeconds = State(initialValue: value.roundRestSeconds)
            _namesText = State(initialValue: value.stations.map(\.name).joined(separator: "\n"))
        case .boxing(let value):
            _title = State(initialValue: value.title)
            _rounds = State(initialValue: value.rounds)
            _workSeconds = State(initialValue: value.roundSeconds)
            _restSeconds = State(initialValue: value.restSeconds)
        case .stretch(let value):
            _title = State(initialValue: value.title)
            _workSeconds = State(initialValue: value.items.first?.durationSeconds ?? 30)
            _namesText = State(initialValue: value.items.map(\.exercise.fallbackName).joined(separator: "\n"))
        case .breakTime(let value):
            _title = State(initialValue: value.title)
            _workSeconds = State(initialValue: value.durationSeconds)
        case .announcement(let value):
            _title = State(initialValue: value.title)
            _message = State(initialValue: value.message)
            _workSeconds = State(initialValue: value.durationSeconds)
        }
    }

    var body: some View {
        Form {
            Section("Block") {
                TextField("Title", text: $title)
            }
            fields
        }
        .navigationTitle(original.kindTitle(in: container.settings.language))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    onSave(makeBlock())
                    dismiss()
                }
                .fontWeight(.bold)
            }
        }
    }

    @ViewBuilder
    private var fields: some View {
        switch original {
        case .interval:
            Section("Timing") {
                Stepper("Rounds: \(rounds)", value: $rounds, in: 1...100)
                durationField("Work", value: $workSeconds, range: 1...3_600)
                durationField("Rest", value: $restSeconds, range: 0...3_600)
            }
            Section("Exercise (optional)") {
                TextField("Exercise name", text: $namesText)
            }
        case .emom:
            Section("Timing") {
                MinutePickerRow(label: "Duration", minutes: $minutes, range: 1...240)
            }
            namesSection("Exercises, one per line")
        case .circuit:
            Section("Timing") {
                Stepper("Rounds: \(rounds)", value: $rounds, in: 1...50)
                durationField("Work", value: $workSeconds, range: 1...3_600)
                durationField("Transition", value: $transitionSeconds, range: 0...600)
                durationField("Round rest", value: $roundRestSeconds, range: 0...3_600)
            }
            namesSection("Stations, one per line")
        case .boxing:
            Section("Timing") {
                Stepper("Rounds: \(rounds)", value: $rounds, in: 1...30)
                durationField("Round", value: $workSeconds, range: 1...3_600)
                durationField("Rest", value: $restSeconds, range: 0...3_600)
            }
        case .stretch:
            Section("Timing") {
                durationField("Each stretch", value: $workSeconds, range: 5...600)
            }
            namesSection("Stretches, one per line")
        case .breakTime:
            Section("Timing") {
                durationField("Break", value: $workSeconds, range: 1...3_600)
            }
        case .announcement:
            Section("Announcement") {
                TextField("Spoken message", text: $message, axis: .vertical)
                durationField("Display time", value: $workSeconds, range: 1...300)
            }
        }
    }

    private func durationField(
        _ label: LocalizedStringKey,
        value: Binding<Int>,
        range: ClosedRange<Int>
    ) -> some View {
        DurationPickerRow(label: label, seconds: value, range: range)
    }

    private func namesSection(_ prompt: LocalizedStringKey) -> some View {
        Section {
            TextEditor(text: $namesText).frame(minHeight: 120)
        } header: {
            Text(prompt)
        }
    }

    private var names: [String] {
        namesText
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private func reference(_ name: String) -> ExerciseReference {
        ExerciseReference(id: "inline.\(UUID().uuidString)", fallbackName: name)
    }

    private func makeBlock() -> WorkoutBlockDefinition {
        let block: WorkoutBlockDefinition
        switch original {
        case .interval(let old):
            block = .interval(IntervalBlock(
                id: old.id,
                title: title,
                rounds: rounds,
                workSeconds: workSeconds,
                restSeconds: restSeconds,
                exercise: names.first.map(reference)
            ))
        case .emom(let old):
            block = .emom(EMOMBlock(id: old.id, title: title, minutes: minutes, exercises: names.map(reference)))
        case .circuit(let old):
            let oldStations = old.stations
            let stations = names.enumerated().map { index, name in
                CircuitStation(
                    id: oldStations.indices.contains(index) ? oldStations[index].id : UUID(),
                    name: name,
                    exercise: reference(name)
                )
            }
            block = .circuit(CircuitBlock(
                id: old.id,
                title: title,
                rounds: rounds,
                workSeconds: workSeconds,
                transitionSeconds: transitionSeconds,
                roundRestSeconds: roundRestSeconds,
                stations: stations
            ))
        case .boxing(let old):
            block = .boxing(BoxingBlock(id: old.id, title: title, rounds: rounds, roundSeconds: workSeconds, restSeconds: restSeconds))
        case .stretch(let old):
            block = .stretch(StretchBlock(
                id: old.id,
                title: title,
                items: names.map { StretchItem(exercise: reference($0), durationSeconds: workSeconds) }
            ))
        case .breakTime(let old):
            block = .breakTime(BreakBlock(id: old.id, title: title, durationSeconds: workSeconds))
        case .announcement(let old):
            block = .announcement(AnnouncementBlock(id: old.id, title: title, message: message, durationSeconds: workSeconds))
        }
        return block.normalized(
            defaultStretchDuration: workSeconds,
            language: container.settings.language
        )
    }
}
