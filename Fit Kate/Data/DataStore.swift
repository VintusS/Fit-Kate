import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class DataStore {
    private let context: ModelContext

    private(set) var plans: [WorkoutPlan] = []
    private(set) var clients: [TrainerClient] = []
    private(set) var customExercises: [CustomExercise] = []
    private(set) var sessions: [TrainingSession] = []
    var lastError: String?

    init(context: ModelContext) {
        self.context = context
        refresh()
        seedIfNeeded()
    }

    func refresh() {
        do {
            plans = try context.fetch(FetchDescriptor<WorkoutPlan>(
                sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
            ))
            clients = try context.fetch(FetchDescriptor<TrainerClient>(
                sortBy: [SortDescriptor(\.name)]
            ))
            customExercises = try context.fetch(FetchDescriptor<CustomExercise>(
                sortBy: [SortDescriptor(\.name)]
            ))
            sessions = try context.fetch(FetchDescriptor<TrainingSession>(
                sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
            ))
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func seedIfNeeded() {
        guard plans.isEmpty else { return }
        StarterContent.plans().forEach(context.insert)
        save()
    }

    func save() {
        do {
            try context.save()
            refresh()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func upsertPlan(
        existing: WorkoutPlan?,
        title: String,
        category: WorkoutCategory,
        blocks: [WorkoutBlockDefinition]
    ) throws {
        try validatePlan(title: title, blocks: blocks)
        if let existing {
            existing.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.category = category
            existing.blocks = blocks
            existing.updatedAt = Date()
        } else {
            context.insert(WorkoutPlan(title: title, category: category, blocks: blocks))
        }
        save()
    }

    func duplicate(_ plan: WorkoutPlan) {
        context.insert(WorkoutPlan(
            title: "\(plan.title) Copy",
            category: plan.category,
            blocks: plan.blocks
        ))
        save()
    }

    func toggleFavorite(_ plan: WorkoutPlan) {
        plan.isFavorite.toggle()
        plan.updatedAt = Date()
        save()
    }

    func delete(_ plan: WorkoutPlan) {
        context.delete(plan)
        save()
    }

    func upsertClient(
        existing: TrainerClient?,
        name: String,
        contact: String,
        tags: String,
        goals: String,
        summary: String
    ) {
        if let existing {
            existing.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.contact = contact
            existing.tagsText = tags
            existing.goals = goals
            existing.coachingSummary = summary
            existing.updatedAt = Date()
        } else {
            context.insert(TrainerClient(
                name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                contact: contact,
                tags: tags.split(separator: ",").map(String.init),
                goals: goals,
                coachingSummary: summary
            ))
        }
        save()
    }

    func addNote(_ text: String, to client: TrainerClient) {
        var notes = client.notes
        notes.insert(ClientNote(text: text), at: 0)
        client.notes = notes
        save()
    }

    func delete(_ client: TrainerClient) {
        for session in sessions {
            var participants = session.participants
            var changed = false
            for index in participants.indices where participants[index].clientID == client.id {
                participants[index].clientID = nil
                participants[index].nameSnapshot = "Former client"
                changed = true
            }
            if changed { session.participants = participants }
        }
        context.delete(client)
        save()
    }

    func upsertExercise(
        existing: CustomExercise?,
        name: String,
        instructions: String,
        muscles: String,
        equipment: String,
        category: ExerciseCategory,
        mediaPath: String?,
        mediaType: ExerciseMediaType?
    ) {
        if let existing {
            existing.name = name
            existing.instructionsText = instructions
            existing.muscleGroupsText = muscles
            existing.equipmentText = equipment
            existing.category = category
            existing.mediaPath = mediaPath
            existing.mediaType = mediaType
            existing.updatedAt = Date()
        } else {
            context.insert(CustomExercise(
                name: name,
                instructions: instructions,
                muscleGroups: muscles,
                equipment: equipment,
                category: category,
                mediaPath: mediaPath,
                mediaType: mediaType
            ))
        }
        save()
    }

    func delete(_ exercise: CustomExercise) {
        context.delete(exercise)
        save()
    }

    func addSession(_ session: TrainingSession) {
        context.insert(session)
        save()
    }

    func sessions(for clientID: UUID) -> [TrainingSession] {
        sessions.filter { session in
            session.participants.contains { $0.clientID == clientID }
        }
    }

    func validatePlan(title: String, blocks: [WorkoutBlockDefinition]) throws {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw WorkoutValidationError.emptyTitle
        }
        guard !blocks.isEmpty else { throw WorkoutValidationError.emptyWorkout }
        for block in blocks {
            guard block.estimatedDuration > 0 else {
                throw WorkoutValidationError.invalidDuration(block.title)
            }
            if case .circuit(let circuit) = block, circuit.stations.isEmpty {
                throw WorkoutValidationError.noStations
            }
        }
        guard blocks.reduce(0, { $0 + $1.estimatedDuration }) <= 28_800 else {
            throw WorkoutValidationError.tooLong
        }
    }

    func deleteAllUserData() {
        do {
            try context.delete(model: TrainingSession.self)
            try context.delete(model: TrainerClient.self)
            try context.delete(model: CustomExercise.self)
            try context.delete(model: WorkoutPlan.self)
            try context.save()
            refresh()
            seedIfNeeded()
        } catch {
            lastError = error.localizedDescription
        }
    }

    var contextForBackup: ModelContext { context }
}
