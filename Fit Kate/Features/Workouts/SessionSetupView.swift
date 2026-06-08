import SwiftUI

struct SessionSetupView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.dismiss) private var dismiss
    let plan: WorkoutPlan

    @State private var selectedClientIDs: Set<UUID> = []
    @State private var anonymousNames = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Workout", value: plan.title)
                    LabeledContent("Duration", value: DurationFormatter.compact(plan.estimatedDuration))
                    LabeledContent("Blocks", value: "\(plan.blocks.count)")
                }

                Section("Client roster") {
                    if container.store.clients.isEmpty {
                        Text("No saved clients yet. You can still add session-only names below.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(container.store.clients) { client in
                        Button {
                            if selectedClientIDs.contains(client.id) {
                                selectedClientIDs.remove(client.id)
                            } else {
                                selectedClientIDs.insert(client.id)
                            }
                        } label: {
                            HStack {
                                Text(client.name).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: selectedClientIDs.contains(client.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selectedClientIDs.contains(client.id) ? FitKateTheme.accent : .secondary)
                            }
                        }
                    }
                }

                Section {
                    TextEditor(text: $anonymousNames)
                        .frame(minHeight: 90)
                } header: {
                    Text("Session-only participants")
                } footer: {
                    Text("Enter one name per line. These names are kept only in this session history.")
                }
            }
            .navigationTitle("Start session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        container.sessionCoordinator.begin(plan: plan, participants: participants)
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
    }

    private var participants: [ParticipantSeed] {
        let clients = container.store.clients
            .filter { selectedClientIDs.contains($0.id) }
            .map { ParticipantSeed(clientID: $0.id, name: $0.name) }
        let anonymous = anonymousNames
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { ParticipantSeed(name: $0) }
        return clients + anonymous
    }
}

struct TrainerAssistantView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.dismiss) private var dismiss

    @State private var title = "Private circuit"
    @State private var stationNames = "Squats\nPush-ups\nDumbbell row"
    @State private var rounds = 3
    @State private var work = 45
    @State private var transition = 15
    @State private var roundRest = 60
    @State private var selectedClientIDs: Set<UUID> = []
    @State private var anonymousNames = ""
    @State private var validationMessage: String?

    var body: some View {
        Form {
            Section("Circuit") {
                TextField("Session name", text: $title)
                Stepper("Rounds: \(rounds)", value: $rounds, in: 1...30)
                Stepper("Work: \(DurationFormatter.compact(work))", value: $work, in: 5...3_600, step: 5)
                Stepper("Transition: \(DurationFormatter.compact(transition))", value: $transition, in: 0...600, step: 5)
                Stepper("Round rest: \(DurationFormatter.compact(roundRest))", value: $roundRest, in: 0...3_600, step: 5)
            }
            Section("Stations, one per line") {
                TextEditor(text: $stationNames).frame(minHeight: 130)
            }
            Section("Clients") {
                ForEach(container.store.clients) { client in
                    Toggle(client.name, isOn: Binding(
                        get: { selectedClientIDs.contains(client.id) },
                        set: { selected in
                            if selected { selectedClientIDs.insert(client.id) }
                            else { selectedClientIDs.remove(client.id) }
                        }
                    ))
                }
            }
            Section("Session-only participants") {
                TextEditor(text: $anonymousNames).frame(minHeight: 90)
            }
        }
        .navigationTitle("Trainer Assistant")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Launch") { launch() }.fontWeight(.bold)
            }
        }
        .alert("Cannot launch", isPresented: Binding(
            get: { validationMessage != nil },
            set: { if !$0 { validationMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(validationMessage ?? "")
        }
    }

    private var stations: [CircuitStation] {
        stationNames
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map {
                CircuitStation(
                    name: $0,
                    exercise: ExerciseReference(id: "assistant.\(UUID().uuidString)", fallbackName: $0)
                )
            }
    }

    private var participants: [ParticipantSeed] {
        let clients = container.store.clients
            .filter { selectedClientIDs.contains($0.id) }
            .map { ParticipantSeed(clientID: $0.id, name: $0.name) }
        let anonymous = anonymousNames
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { ParticipantSeed(name: $0) }
        return clients + anonymous
    }

    private func launch() {
        guard !stations.isEmpty else {
            validationMessage = "Add at least one station."
            return
        }
        let plan = WorkoutPlan(
            title: title,
            category: .circuit,
            blocks: [.circuit(CircuitBlock(
                title: title,
                rounds: rounds,
                workSeconds: work,
                transitionSeconds: transition,
                roundRestSeconds: roundRest,
                stations: stations
            ))]
        )
        container.sessionCoordinator.begin(plan: plan, participants: participants)
        dismiss()
    }
}
