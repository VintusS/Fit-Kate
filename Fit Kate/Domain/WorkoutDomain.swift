import Foundation

enum AppLanguage: String, CaseIterable, Codable, Identifiable {
    case english = "en"
    case romanian = "ro"
    case russian = "ru"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .english: "English"
        case .romanian: "Română"
        case .russian: "Русский"
        }
    }

    var locale: Locale { Locale(identifier: rawValue) }

    func localized(_ key: String.LocalizationValue) -> String {
        String(localized: key, locale: locale)
    }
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

    func title(in language: AppLanguage) -> String {
        switch self {
        case .hiit: language.localized("HIIT")
        case .strength: language.localized("Strength")
        case .circuit: language.localized("Circuit")
        case .boxing: language.localized("Boxing")
        case .mobility: language.localized("Mobility")
        case .recovery: language.localized("Recovery")
        case .custom: language.localized("Custom")
        }
    }
}

enum ExerciseCategory: String, CaseIterable, Codable, Identifiable {
    case bodyweight
    case dumbbell
    case mobility
    case stretching

    var id: String { rawValue }

    func title(in language: AppLanguage) -> String {
        switch self {
        case .bodyweight: language.localized("Bodyweight")
        case .dumbbell: language.localized("Dumbbell")
        case .mobility: language.localized("Mobility")
        case .stretching: language.localized("Stretching")
        }
    }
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

    var normalized: WorkoutBlockDefinition {
        normalized(defaultStretchDuration: 30, language: .english)
    }

    func normalized(
        defaultStretchDuration: Int = 30,
        language: AppLanguage = .english
    ) -> WorkoutBlockDefinition {
        let fallbackTitle = kindTitle(in: language)

        switch self {
        case .interval(var value):
            value.title = value.title.trimmed(or: fallbackTitle)
            let exerciseName = value.exercise?.fallbackName.trimmed(or: value.title) ?? value.title
            value.exercise = ExerciseReference(
                id: value.exercise?.id ?? "inline.\(value.id.uuidString)",
                fallbackName: exerciseName
            )
            return .interval(value)

        case .emom(var value):
            value.title = value.title.trimmed(or: fallbackTitle)
            value.exercises = normalizedReferences(value.exercises, fallbackName: value.title, idPrefix: "emom.\(value.id.uuidString)")
            return .emom(value)

        case .circuit(var value):
            value.title = value.title.trimmed(or: fallbackTitle)
            let stations = value.stations.compactMap { station -> CircuitStation? in
                let name = station.name.trimmingCharacters(in: .whitespacesAndNewlines)
                let exerciseName = station.exercise?.fallbackName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let resolvedName = name.isEmpty ? exerciseName : name
                guard !resolvedName.isEmpty else { return nil }
                return CircuitStation(
                    id: station.id,
                    name: resolvedName,
                    exercise: ExerciseReference(
                        id: station.exercise?.id ?? "circuit.\(station.id.uuidString)",
                        fallbackName: exerciseName.isEmpty ? resolvedName : exerciseName
                    )
                )
            }
            value.stations = stations.isEmpty
                ? [CircuitStation(
                    id: value.id,
                    name: value.title,
                    exercise: ExerciseReference(id: "circuit.\(value.id.uuidString)", fallbackName: value.title)
                )]
                : stations
            return .circuit(value)

        case .boxing(var value):
            value.title = value.title.trimmed(or: fallbackTitle)
            return .boxing(value)

        case .stretch(var value):
            value.title = value.title.trimmed(or: fallbackTitle)
            let items = value.items.compactMap { item -> StretchItem? in
                let name = item.exercise.fallbackName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return nil }
                return StretchItem(
                    id: item.id,
                    exercise: ExerciseReference(id: item.exercise.id, fallbackName: name),
                    durationSeconds: item.durationSeconds
                )
            }
            value.items = items.isEmpty
                ? [StretchItem(
                    id: value.id,
                    exercise: ExerciseReference(id: "stretch.\(value.id.uuidString)", fallbackName: value.title),
                    durationSeconds: max(1, defaultStretchDuration)
                )]
                : items
            return .stretch(value)

        case .breakTime(var value):
            value.title = value.title.trimmed(or: fallbackTitle)
            return .breakTime(value)

        case .announcement(var value):
            value.title = value.title.trimmed(or: fallbackTitle)
            value.message = value.message.trimmed(or: value.title)
            return .announcement(value)
        }
    }

    var kindTitle: String {
        kindTitle(in: .english)
    }

    func kindTitle(in language: AppLanguage) -> String {
        switch self {
        case .interval: language.localized("Intervals")
        case .emom: language.localized("EMOM")
        case .circuit: language.localized("Circuit")
        case .boxing: language.localized("Boxing")
        case .stretch: language.localized("Stretching")
        case .breakTime: language.localized("Break")
        case .announcement: language.localized("Announcement")
        }
    }

    var estimatedDuration: Int {
        normalized.rawEstimatedDuration
    }

    private var rawEstimatedDuration: Int {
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

    private func normalizedReferences(
        _ references: [ExerciseReference],
        fallbackName: String,
        idPrefix: String
    ) -> [ExerciseReference] {
        let normalized = references.compactMap { reference -> ExerciseReference? in
            let name = reference.fallbackName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            return ExerciseReference(id: reference.id, fallbackName: name)
        }
        return normalized.isEmpty
            ? [ExerciseReference(id: "\(idPrefix).0", fallbackName: fallbackName)]
            : normalized
    }

    static func defaultBlock(
        _ type: BlockType,
        language: AppLanguage = .english
    ) -> WorkoutBlockDefinition {
        switch type {
        case .interval:
            .interval(IntervalBlock(title: language.localized("Intervals")))
        case .emom:
            .emom(EMOMBlock(title: language.localized("EMOM")))
        case .circuit:
            .circuit(CircuitBlock(
                title: language.localized("Circuit"),
                stations: [
                    CircuitStation(name: language.localized("Station 1")),
                    CircuitStation(name: language.localized("Station 2")),
                    CircuitStation(name: language.localized("Station 3"))
                ]
            ))
        case .boxing:
            .boxing(BoxingBlock(title: language.localized("Boxing")))
        case .stretch:
            .stretch(StretchBlock(title: language.localized("Stretching"), items: [
                StretchItem(exercise: ExerciseReference(
                    id: "stretch.hamstring",
                    fallbackName: language.localized("Hamstring stretch")
                ))
            ]))
        case .breakTime:
            .breakTime(BreakBlock(title: language.localized("Water break")))
        case .announcement:
            .announcement(AnnouncementBlock(
                title: language.localized("Coach announcement"),
                message: language.localized("Get ready")
            ))
        }
    }
}

private extension String {
    func trimmed(or fallback: String) -> String {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback : trimmed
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
        title(in: .english)
    }

    func title(in language: AppLanguage) -> String {
        switch self {
        case .interval: language.localized("Intervals")
        case .emom: language.localized("EMOM")
        case .circuit: language.localized("Circuit")
        case .boxing: language.localized("Boxing")
        case .stretch: language.localized("Stretching")
        case .breakTime: language.localized("Break")
        case .announcement: language.localized("Announcement")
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

enum SessionCompletionStatus: String, Codable, CaseIterable {
    case completed
    case stopped

    func title(in language: AppLanguage) -> String {
        switch self {
        case .completed: language.localized("Completed")
        case .stopped: language.localized("Stopped")
        }
    }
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

    func title(in language: AppLanguage) -> String {
        switch self {
        case .prepare: language.localized("Prepare")
        case .work: language.localized("Work")
        case .rest: language.localized("Rest")
        case .transition: language.localized("Transition")
        case .announcement: language.localized("Announcement")
        case .complete: language.localized("Complete")
        }
    }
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
        localizedDescription(locale: .current)
    }

    func localizedDescription(locale: Locale) -> String {
        switch self {
        case .emptyTitle:
            String(localized: "Give the workout a name.", locale: locale)
        case .emptyWorkout:
            String(localized: "Add at least one workout block.", locale: locale)
        case .invalidDuration(let title):
            String(localized: "\(title) has an invalid duration.", locale: locale)
        case .noStations:
            String(localized: "A circuit needs at least one station.", locale: locale)
        case .tooLong:
            String(localized: "Workouts cannot be longer than eight hours.", locale: locale)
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

    static func clockWithHours(_ totalSeconds: Int) -> String {
        let seconds = max(0, totalSeconds)
        return String(
            format: "%02d:%02d:%02d",
            seconds / 3_600,
            (seconds % 3_600) / 60,
            seconds % 60
        )
    }

    static func compact(_ totalSeconds: Int, locale: Locale = .current) -> String {
        let seconds = max(0, totalSeconds)
        let minutes = seconds / 60
        let remainder = seconds % 60
        if minutes > 0 && remainder > 0 {
            return String(localized: "\(minutes) min \(remainder) sec", locale: locale)
        }
        if minutes > 0 {
            return String(localized: "\(minutes) min", locale: locale)
        }
        return String(localized: "\(remainder) sec", locale: locale)
    }
}

extension AttendanceStatus {
    func title(in language: AppLanguage) -> String {
        switch self {
        case .attended: language.localized("Attended")
        case .missed: language.localized("Missed")
        }
    }
}

extension StationCompletion {
    func title(in language: AppLanguage) -> String {
        switch self {
        case .completed: language.localized("Completed")
        case .skipped: language.localized("Skipped")
        case .modified: language.localized("Modified")
        }
    }
}
