import Foundation

enum AppLanguage: String, CaseIterable, Codable, Identifiable {
    case english = "en"
    case romanian = "ro"
    case russian = "ru"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .english: "English"
        case .romanian: "Romana"
        case .russian: "Русский"
        }
    }

    var locale: Locale { Locale(identifier: rawValue) }
}

enum WorkoutCategory: String, CaseIterable, Codable, Identifiable {
    case hiit
    case strength
    case circuit
    case boxing
    case mobility
    case recovery
    case custom

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum ExerciseCategory: String, CaseIterable, Codable, Identifiable {
    case bodyweight
    case dumbbell
    case mobility
    case stretching

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

struct ExerciseReference: Codable, Hashable, Identifiable {
    var id: String
    var fallbackName: String
}

struct IntervalBlock: Codable, Hashable, Identifiable {
    var id = UUID()
    var title = "Intervals"
    var rounds = 8
    var workSeconds = 40
    var restSeconds = 20
    var exercise: ExerciseReference?
}

struct EMOMBlock: Codable, Hashable, Identifiable {
    var id = UUID()
    var title = "EMOM"
    var minutes = 10
    var exercises: [ExerciseReference] = []
}

struct CircuitStation: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var exercise: ExerciseReference?
}

struct CircuitBlock: Codable, Hashable, Identifiable {
    var id = UUID()
    var title = "Circuit"
    var rounds = 3
    var workSeconds = 45
    var transitionSeconds = 15
    var roundRestSeconds = 60
    var stations: [CircuitStation] = [
        CircuitStation(name: "Station 1"),
        CircuitStation(name: "Station 2"),
        CircuitStation(name: "Station 3")
    ]
}

struct BoxingBlock: Codable, Hashable, Identifiable {
    var id = UUID()
    var title = "Boxing"
    var rounds = 3
    var roundSeconds = 180
    var restSeconds = 60
}

struct StretchItem: Codable, Hashable, Identifiable {
    var id = UUID()
    var exercise: ExerciseReference
    var durationSeconds = 30
}

struct StretchBlock: Codable, Hashable, Identifiable {
    var id = UUID()
    var title = "Stretch"
    var items: [StretchItem] = []
}

struct BreakBlock: Codable, Hashable, Identifiable {
    var id = UUID()
    var title = "Water break"
    var durationSeconds = 60
}

struct AnnouncementBlock: Codable, Hashable, Identifiable {
    var id = UUID()
    var title = "Coach announcement"
    var message = "Get ready"
    var durationSeconds = 5
}

enum WorkoutBlockDefinition: Codable, Hashable, Identifiable {
    case interval(IntervalBlock)
    case emom(EMOMBlock)
    case circuit(CircuitBlock)
    case boxing(BoxingBlock)
    case stretch(StretchBlock)
    case breakTime(BreakBlock)
    case announcement(AnnouncementBlock)

    var id: UUID {
        switch self {
        case .interval(let value): value.id
        case .emom(let value): value.id
        case .circuit(let value): value.id
        case .boxing(let value): value.id
        case .stretch(let value): value.id
        case .breakTime(let value): value.id
        case .announcement(let value): value.id
        }
    }

    var title: String {
        switch self {
        case .interval(let value): value.title
        case .emom(let value): value.title
        case .circuit(let value): value.title
        case .boxing(let value): value.title
        case .stretch(let value): value.title
        case .breakTime(let value): value.title
        case .announcement(let value): value.title
        }
    }

    var kindTitle: String {
        switch self {
        case .interval: "Intervals"
        case .emom: "EMOM"
        case .circuit: "Circuit"
        case .boxing: "Boxing"
        case .stretch: "Stretching"
        case .breakTime: "Break"
        case .announcement: "Announcement"
        }
    }

    var estimatedDuration: Int {
        switch self {
        case .interval(let value):
            return value.rounds * value.workSeconds + max(0, value.rounds - 1) * value.restSeconds
        case .emom(let value):
            return value.minutes * 60
        case .circuit(let value):
            let stationTime = value.stations.count * (value.workSeconds + value.transitionSeconds)
            return value.rounds * stationTime + max(0, value.rounds - 1) * value.roundRestSeconds
        case .boxing(let value):
            return value.rounds * value.roundSeconds + max(0, value.rounds - 1) * value.restSeconds
        case .stretch(let value):
            return value.items.reduce(0) { $0 + $1.durationSeconds }
        case .breakTime(let value):
            return value.durationSeconds
        case .announcement(let value):
            return value.durationSeconds
        }
    }

    static func defaultBlock(_ type: BlockType) -> WorkoutBlockDefinition {
        switch type {
        case .interval: .interval(IntervalBlock())
        case .emom: .emom(EMOMBlock())
        case .circuit: .circuit(CircuitBlock())
        case .boxing: .boxing(BoxingBlock())
        case .stretch:
            .stretch(StretchBlock(items: [
                StretchItem(exercise: ExerciseReference(id: "stretch.hamstring", fallbackName: "Hamstring stretch"))
            ]))
        case .breakTime: .breakTime(BreakBlock())
        case .announcement: .announcement(AnnouncementBlock())
        }
    }
}

enum BlockType: String, CaseIterable, Identifiable {
    case interval
    case emom
    case circuit
    case boxing
    case stretch
    case breakTime
    case announcement

    var id: String { rawValue }

    var title: String {
        switch self {
        case .interval: "Intervals"
        case .emom: "EMOM"
        case .circuit: "Circuit"
        case .boxing: "Boxing"
        case .stretch: "Stretching"
        case .breakTime: "Break"
        case .announcement: "Announcement"
        }
    }

    var icon: String {
        switch self {
        case .interval: "timer"
        case .emom: "clock.arrow.circlepath"
        case .circuit: "arrow.triangle.2.circlepath"
        case .boxing: "figure.boxing"
        case .stretch: "figure.flexibility"
        case .breakTime: "drop.fill"
        case .announcement: "speaker.wave.2.fill"
        }
    }
}

struct WorkoutPlanSnapshot: Codable, Hashable {
    var id: UUID
    var title: String
    var category: WorkoutCategory
    var blocks: [WorkoutBlockDefinition]
    var createdAt: Date
}

struct ClientNote: Codable, Hashable, Identifiable {
    var id = UUID()
    var date = Date()
    var text: String
}

enum AttendanceStatus: String, Codable, CaseIterable {
    case attended
    case missed
}

enum StationCompletion: String, Codable, CaseIterable {
    case completed
    case skipped
    case modified
}

struct StationResult: Codable, Hashable, Identifiable {
    var id = UUID()
    var round: Int
    var stationName: String
    var exerciseName: String
    var completion: StationCompletion
    var note: String?
}

struct SessionParticipant: Codable, Hashable, Identifiable {
    var id = UUID()
    var clientID: UUID?
    var nameSnapshot: String
    var attendance: AttendanceStatus
    var stationResults: [StationResult]
}

enum SessionCompletionStatus: String, Codable {
    case completed
    case stopped
}

struct ParticipantSeed: Codable, Hashable, Identifiable {
    var id = UUID()
    var clientID: UUID?
    var name: String
}

enum RuntimePhaseKind: String, Codable {
    case prepare
    case work
    case rest
    case transition
    case announcement
    case complete
}

struct ParticipantAssignment: Codable, Hashable, Identifiable {
    var id = UUID()
    var participantID: UUID
    var participantName: String
    var stationID: UUID
    var stationName: String
    var exerciseName: String
}

struct RuntimePhase: Codable, Hashable, Identifiable {
    var id = UUID()
    var kind: RuntimePhaseKind
    var title: String
    var subtitle: String?
    var durationSeconds: Int
    var round: Int?
    var totalRounds: Int?
    var stationIndex: Int?
    var totalStations: Int?
    var assignments: [ParticipantAssignment] = []
    var announcement: String?
}

struct CompiledWorkout: Codable, Hashable {
    var plan: WorkoutPlanSnapshot
    var participants: [ParticipantSeed]
    var phases: [RuntimePhase]
}

enum WorkoutValidationError: LocalizedError, Identifiable {
    case emptyTitle
    case emptyWorkout
    case invalidDuration(String)
    case noStations
    case tooLong

    var id: String { errorDescription ?? "validation" }

    var errorDescription: String? {
        switch self {
        case .emptyTitle: "Give the workout a name."
        case .emptyWorkout: "Add at least one workout block."
        case .invalidDuration(let title): "\(title) has an invalid duration."
        case .noStations: "A circuit needs at least one station."
        case .tooLong: "Workouts cannot be longer than eight hours."
        }
    }
}

enum DurationFormatter {
    static func clock(_ totalSeconds: Int) -> String {
        let seconds = max(0, totalSeconds)
        let hours = seconds / 3_600
        let minutes = (seconds % 3_600) / 60
        let remainder = seconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, remainder)
        }
        return String(format: "%02d:%02d", minutes, remainder)
    }

    static func compact(_ totalSeconds: Int) -> String {
        let seconds = max(0, totalSeconds)
        let minutes = seconds / 60
        let remainder = seconds % 60
        if minutes > 0 && remainder > 0 { return "\(minutes)m \(remainder)s" }
        if minutes > 0 { return "\(minutes)m" }
        return "\(remainder)s"
    }
}

