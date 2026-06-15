import Foundation
import SwiftData

enum ModelCoding {
    static func encode<T: Encodable>(_ value: T) -> Data {
        (try? JSONEncoder.fitKate.encode(value)) ?? Data()
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data, fallback: T) -> T {
        (try? JSONDecoder.fitKate.decode(type, from: data)) ?? fallback
    }
}

extension JSONEncoder {
    static var fitKate: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }
}

extension JSONDecoder {
    static var fitKate: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

@Model
final class WorkoutPlan {
    @Attribute(.unique) var id: UUID
    var title: String
    var categoryRaw: String
    var isFavorite: Bool
    var isStarter: Bool
    var createdAt: Date
    var updatedAt: Date
    var blocksData: Data

    init(
        id: UUID = UUID(),
        title: String,
        category: WorkoutCategory,
        isFavorite: Bool = false,
        isStarter: Bool = false,
        blocks: [WorkoutBlockDefinition],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.categoryRaw = category.rawValue
        self.isFavorite = isFavorite
        self.isStarter = isStarter
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.blocksData = ModelCoding.encode(blocks)
    }

    var category: WorkoutCategory {
        get { WorkoutCategory(rawValue: categoryRaw) ?? .custom }
        set { categoryRaw = newValue.rawValue }
    }

    var blocks: [WorkoutBlockDefinition] {
        get { ModelCoding.decode([WorkoutBlockDefinition].self, from: blocksData, fallback: []) }
        set {
            blocksData = ModelCoding.encode(newValue)
            updatedAt = Date()
        }
    }

    var estimatedDuration: Int { blocks.reduce(0) { $0 + $1.estimatedDuration } }

    var snapshot: WorkoutPlanSnapshot {
        WorkoutPlanSnapshot(
            id: id,
            title: title,
            category: category,
            blocks: blocks,
            createdAt: createdAt
        )
    }
}

@Model
final class TrainerClient {
    @Attribute(.unique) var id: UUID
    var name: String
    var contact: String
    var tagsText: String
    var goals: String
    var coachingSummary: String
    var notesData: Data
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        contact: String = "",
        tags: [String] = [],
        goals: String = "",
        coachingSummary: String = "",
        notes: [ClientNote] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.contact = contact
        self.tagsText = tags.joined(separator: ", ")
        self.goals = goals
        self.coachingSummary = coachingSummary
        self.notesData = ModelCoding.encode(notes)
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var tags: [String] {
        get {
            tagsText
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        set {
            tagsText = newValue.joined(separator: ", ")
            updatedAt = Date()
        }
    }

    var notes: [ClientNote] {
        get { ModelCoding.decode([ClientNote].self, from: notesData, fallback: []) }
        set {
            notesData = ModelCoding.encode(newValue)
            updatedAt = Date()
        }
    }
}

enum ExerciseMediaType: String, Codable, CaseIterable {
    case image
    case gif
    case video
}

@Model
final class CustomExercise {
    @Attribute(.unique) var id: UUID
    var name: String
    var instructionsText: String
    var muscleGroupsText: String
    var equipmentText: String
    var categoryRaw: String
    var mediaPath: String?
    var mediaTypeRaw: String?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        instructions: String = "",
        muscleGroups: String = "",
        equipment: String = "",
        category: ExerciseCategory = .bodyweight,
        mediaPath: String? = nil,
        mediaType: ExerciseMediaType? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.instructionsText = instructions
        self.muscleGroupsText = muscleGroups
        self.equipmentText = equipment
        self.categoryRaw = category.rawValue
        self.mediaPath = mediaPath
        self.mediaTypeRaw = mediaType?.rawValue
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var category: ExerciseCategory {
        get { ExerciseCategory(rawValue: categoryRaw) ?? .bodyweight }
        set { categoryRaw = newValue.rawValue }
    }

    var mediaType: ExerciseMediaType? {
        get { mediaTypeRaw.flatMap(ExerciseMediaType.init(rawValue:)) }
        set { mediaTypeRaw = newValue?.rawValue }
    }

    var reference: ExerciseReference {
        ExerciseReference(id: "custom.\(id.uuidString)", fallbackName: name)
    }
}

@Model
final class TrainingSession {
    @Attribute(.unique) var id: UUID
    var planSnapshotData: Data
    var startedAt: Date
    var endedAt: Date
    var statusRaw: String
    var participantsData: Data
    var notes: String
    var elapsedSeconds: Int
    var wasInterrupted: Bool

    init(
        id: UUID = UUID(),
        planSnapshot: WorkoutPlanSnapshot,
        startedAt: Date,
        endedAt: Date,
        status: SessionCompletionStatus,
        participants: [SessionParticipant],
        notes: String = "",
        elapsedSeconds: Int,
        wasInterrupted: Bool = false
    ) {
        self.id = id
        self.planSnapshotData = ModelCoding.encode(planSnapshot)
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.statusRaw = status.rawValue
        self.participantsData = ModelCoding.encode(participants)
        self.notes = notes
        self.elapsedSeconds = elapsedSeconds
        self.wasInterrupted = wasInterrupted
    }

    var planSnapshot: WorkoutPlanSnapshot {
        get {
            ModelCoding.decode(
                WorkoutPlanSnapshot.self,
                from: planSnapshotData,
                fallback: WorkoutPlanSnapshot(
                    id: UUID(),
                    title: "Workout",
                    category: .custom,
                    blocks: [],
                    createdAt: startedAt
                )
            )
        }
        set { planSnapshotData = ModelCoding.encode(newValue) }
    }

    var status: SessionCompletionStatus {
        get { SessionCompletionStatus(rawValue: statusRaw) ?? .stopped }
        set { statusRaw = newValue.rawValue }
    }

    var participants: [SessionParticipant] {
        get { ModelCoding.decode([SessionParticipant].self, from: participantsData, fallback: []) }
        set { participantsData = ModelCoding.encode(newValue) }
    }
}

enum FitKateSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] {
        [WorkoutPlan.self, TrainerClient.self, CustomExercise.self, TrainingSession.self]
    }
}

enum FitKateMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [FitKateSchemaV1.self]
    }

    static var stages: [MigrationStage] { [] }
}
