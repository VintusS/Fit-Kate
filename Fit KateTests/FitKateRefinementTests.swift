import AVFoundation
import Foundation
import SwiftData
import UIKit
import XCTest
@testable import Fit_Kate

final class WorkoutNormalizationTests: XCTestCase {
    func testEmptyCircuitUsesBlockTitleAndCompiles() throws {
        let block = WorkoutBlockDefinition.circuit(CircuitBlock(
            title: "Strength circuit",
            rounds: 2,
            workSeconds: 30,
            transitionSeconds: 0,
            roundRestSeconds: 0,
            stations: []
        ))

        guard case .circuit(let circuit) = block.normalized else {
            return XCTFail("Expected circuit")
        }
        XCTAssertEqual(circuit.stations.map(\.name), ["Strength circuit"])
        XCTAssertEqual(block.estimatedDuration, 60)

        let compiled = try WorkoutCompiler().compile(
            plan: snapshot(blocks: [block]),
            roster: []
        )
        XCTAssertEqual(compiled.phases.filter { $0.kind == .work }.count, 2)
        XCTAssertEqual(compiled.phases.first(where: { $0.kind == .work })?.title, "Strength circuit")
    }

    func testEmptyStretchUsesLegacyThirtySecondFallback() throws {
        let block = WorkoutBlockDefinition.stretch(StretchBlock(title: "Cooldown", items: []))

        guard case .stretch(let stretch) = block.normalized else {
            return XCTFail("Expected stretch")
        }
        XCTAssertEqual(stretch.items.first?.exercise.fallbackName, "Cooldown")
        XCTAssertEqual(stretch.items.first?.durationSeconds, 30)
        XCTAssertEqual(block.estimatedDuration, 30)
        XCTAssertNoThrow(try WorkoutCompiler().compile(plan: snapshot(blocks: [block]), roster: []))
    }

    func testIntervalAndEMOMPersistTitleFallbacks() {
        let interval = WorkoutBlockDefinition.interval(IntervalBlock(title: "Sprints", exercise: nil))
        let emom = WorkoutBlockDefinition.emom(EMOMBlock(title: "Core", exercises: []))

        guard case .interval(let normalizedInterval) = interval.normalized,
              case .emom(let normalizedEMOM) = emom.normalized else {
            return XCTFail("Unexpected block types")
        }
        XCTAssertEqual(normalizedInterval.exercise?.fallbackName, "Sprints")
        XCTAssertEqual(normalizedEMOM.exercises.map(\.fallbackName), ["Core"])
    }

    func testCompilerRejectsWorkoutLongerThanEightHours() {
        let block = WorkoutBlockDefinition.boxing(BoxingBlock(
            title: "Too long",
            rounds: 30,
            roundSeconds: 3_600,
            restSeconds: 0
        ))
        XCTAssertThrowsError(try WorkoutCompiler().compile(plan: snapshot(blocks: [block]), roster: []))
    }

    private func snapshot(blocks: [WorkoutBlockDefinition]) -> WorkoutPlanSnapshot {
        WorkoutPlanSnapshot(
            id: UUID(),
            title: "Test workout",
            category: .custom,
            blocks: blocks,
            createdAt: Date()
        )
    }
}

final class SpeechVoiceCuratorTests: XCTestCase {
    func testCuratorFiltersRanksAndDeduplicatesVoices() {
        let voices = [
            voice("standard", name: "Samantha", quality: .standard),
            voice("premium", name: "Samantha", quality: .premium),
            voice("enhanced", name: "Alex", quality: .enhanced),
            voice("romanian", name: "Ioana", language: "ro-RO", quality: .premium),
            voice("novelty", name: "Character", quality: .premium, novelty: true),
            voice("personal", name: "Personal", quality: .premium, personal: true)
        ]

        let result = SpeechVoiceCurator.curated(voices, languageCode: "en")

        XCTAssertEqual(result.map(\.id), ["premium", "enhanced"])
    }

    func testCuratorLimitsResultsToSix() {
        let voices = (0..<10).map {
            voice("voice-\($0)", name: "Voice \($0)", quality: .standard)
        }
        XCTAssertEqual(SpeechVoiceCurator.curated(voices, languageCode: "en").count, 6)
    }

    func testCuratorDeduplicatesDisplayedNameAcrossRegionsAndGenders() {
        let voices = [
            voice("flo-standard", name: "Flo", language: "en-US", quality: .standard),
            voice("flo-premium", name: "  FLO  ", language: "en-GB", quality: .premium),
            SpeechVoiceOption(
                id: "flo-enhanced",
                name: "Flo",
                language: "en-AU",
                quality: .enhanced,
                gender: .male,
                isNovelty: false,
                isPersonal: false
            )
        ]

        let result = SpeechVoiceCurator.curated(voices, languageCode: "en")

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.id, "flo-premium")
    }

    private func voice(
        _ id: String,
        name: String,
        language: String = "en-US",
        quality: SpeechVoiceOption.Quality,
        novelty: Bool = false,
        personal: Bool = false
    ) -> SpeechVoiceOption {
        SpeechVoiceOption(
            id: id,
            name: name,
            language: language,
            quality: quality,
            gender: .female,
            isNovelty: novelty,
            isPersonal: personal
        )
    }
}

@MainActor
final class AppSettingsTests: XCTestCase {
    func testExerciseChangeSoundPersists() throws {
        let suiteName = "AppSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(defaults: defaults)
        settings.exerciseChangeSound = .cowbell

        XCTAssertEqual(AppSettings(defaults: defaults).exerciseChangeSound, .cowbell)
    }

    func testLegacySettingsSnapshotDefaultsToBell() throws {
        let suiteName = "AppSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)
        let data = try JSONEncoder().encode(settings.exportSnapshot())
        var json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        json.removeValue(forKey: "exerciseChangeSound")
        let legacyData = try JSONSerialization.data(withJSONObject: json)
        let legacySnapshot = try JSONDecoder().decode(SettingsSnapshot.self, from: legacyData)

        settings.exerciseChangeSound = .alertBell
        settings.apply(legacySnapshot)

        XCTAssertEqual(settings.exerciseChangeSound, .boxingBell)
    }
}

final class AppSoundTests: XCTestCase {
    func testEveryExerciseSoundHasAReadableBundledAudioFile() throws {
        for sound in ExerciseChangeSound.allCases {
            let appSound = sound.appSound
            let url = try XCTUnwrap(
                appSound.url(),
                "Missing \(appSound.rawValue).\(appSound.fileExtension)"
            )
            XCTAssertNoThrow(
                try AVAudioPlayer(contentsOf: url),
                "Unreadable \(url.lastPathComponent)"
            )
        }
    }
}

@MainActor
final class SessionCountdownTests: XCTestCase {
    func testCountdownStillSpeaksWhenVoiceCuesAreDisabled() async throws {
        let suiteName = "SessionCountdownTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)
        settings.speechEnabled = false
        settings.countdownEnabled = true
        let speech = CountdownSpeechSpy(voiceCuesEnabled: settings.speechEnabled)
        let plan = WorkoutPlanSnapshot(
            id: UUID(),
            title: "Countdown",
            category: .custom,
            blocks: [],
            createdAt: Date()
        )
        let engine = SessionEngine(
            compiled: CompiledWorkout(
                plan: plan,
                participants: [],
                phases: [RuntimePhase(kind: .work, title: "Work", durationSeconds: 3)]
            ),
            speech: speech,
            settings: settings,
            snapshotHandler: { _ in },
            completionHandler: { _ in }
        )

        engine.start()
        try await Task.sleep(for: .milliseconds(250))
        engine.pause()

        XCTAssertTrue(speech.spokenCues.isEmpty)
        XCTAssertEqual(speech.spokenCountdowns, [3])
    }
}

@MainActor
private final class CountdownSpeechSpy: SpeechProviding {
    let voiceCuesEnabled: Bool
    private(set) var spokenCues: [String] = []
    private(set) var spokenCountdowns: [Int] = []

    init(voiceCuesEnabled: Bool) {
        self.voiceCuesEnabled = voiceCuesEnabled
    }

    func speak(_ text: String) {
        guard voiceCuesEnabled else { return }
        spokenCues.append(text)
    }

    func speakCountdown(_ value: Int) {
        spokenCountdowns.append(value)
    }

    func stop() {}
    func playExerciseChangeSound() {}
    func playHaptic(_ type: UINotificationFeedbackGenerator.FeedbackType) {}
}

@MainActor
final class SessionPersistenceTests: XCTestCase {
    func testSessionEditIsAtomicAndDoesNotChangeTemplate() throws {
        let store = try makeStore()
        let template = try XCTUnwrap(store.plans.first)
        let originalTemplateTitle = template.title
        let result = StationResult(
            round: 1,
            stationName: "Station",
            exerciseName: "Squat",
            completion: .completed,
            note: "Good form"
        )
        let session = TrainingSession(
            planSnapshot: template.snapshot,
            startedAt: Date(timeIntervalSince1970: 1_000),
            endedAt: Date(timeIntervalSince1970: 1_600),
            status: .completed,
            participants: [SessionParticipant(
                nameSnapshot: "Kate",
                attendance: .attended,
                stationResults: [result]
            )],
            elapsedSeconds: 600
        )
        store.addSession(session)

        var editedSnapshot = session.planSnapshot
        editedSnapshot.title = "Edited history"
        editedSnapshot.blocks = [.stretch(StretchBlock(title: "Cooldown", items: []))]
        try store.updateSession(
            session,
            planSnapshot: editedSnapshot,
            startedAt: Date(timeIntervalSince1970: 2_000),
            elapsedSeconds: 900,
            status: .stopped,
            participants: session.participants,
            notes: "Updated"
        )

        XCTAssertEqual(session.planSnapshot.title, "Edited history")
        XCTAssertEqual(session.endedAt, Date(timeIntervalSince1970: 2_900))
        XCTAssertEqual(session.participants.first?.stationResults, [result])
        XCTAssertEqual(template.title, originalTemplateTitle)

        store.delete(session)
        XCTAssertFalse(store.sessions.contains { $0.id == session.id })
    }

    func testBackupRoundTripPreservesEditedSession() async throws {
        let store = try makeStore()
        let suiteName = "FitKateRefinementTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)
        settings.exerciseChangeSound = .alertBell
        let mediaStorage = MediaStorage()
        let backupService = BackupService()
        let session = TrainingSession(
            planSnapshot: try XCTUnwrap(store.plans.first).snapshot,
            startedAt: Date(timeIntervalSince1970: 4_000),
            endedAt: Date(timeIntervalSince1970: 4_300),
            status: .stopped,
            participants: [],
            notes: "Backup note",
            elapsedSeconds: 300
        )
        store.addSession(session)

        let data = try await backupService.export(
            store: store,
            settings: settings,
            mediaStorage: mediaStorage,
            password: "test-password"
        )
        store.delete(session)
        settings.exerciseChangeSound = .bikeBell
        try await backupService.restore(
            data: data,
            password: "test-password",
            store: store,
            settings: settings,
            mediaStorage: mediaStorage
        )

        let restored = try XCTUnwrap(store.sessions.first { $0.id == session.id })
        XCTAssertEqual(restored.notes, "Backup note")
        XCTAssertEqual(restored.elapsedSeconds, 300)
        XCTAssertEqual(settings.exerciseChangeSound, .alertBell)
    }

    private func makeStore() throws -> Fit_Kate.DataStore {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: Schema(versionedSchema: FitKateSchemaV1.self),
            migrationPlan: FitKateMigrationPlan.self,
            configurations: configuration
        )
        return Fit_Kate.DataStore(context: container.mainContext)
    }

}

final class LocalizationCoverageTests: XCTestCase {
    func testRefinementKeysHaveRomanianAndRussianTranslations() throws {
        let testFile = URL(fileURLWithPath: #filePath)
        let projectRoot = testFile.deletingLastPathComponent().deletingLastPathComponent()
        let catalogURL = projectRoot.appending(path: "Fit Kate/Localizable.xcstrings")
        let data = try Data(contentsOf: catalogURL)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try XCTUnwrap(json["strings"] as? [String: Any])
        let keys = [
            "All records stay on this iPhone",
            "Backup exported successfully.",
            "Backup restored successfully.",
            "Achievement",
            "Alert bell",
            "Bike bell",
            "Boxing bell",
            "Boxing intro",
            "Cowbell",
            "Fight intro",
            "Round start",
            "Delete all Fit Kate data?",
            "Exercise change sound",
            "Participants",
            "Preview sound",
            "Rate",
            "See All",
            "Storage",
            "Version",
            "Workout sounds",
            "Working securely"
        ]

        for key in keys {
            let entry = try XCTUnwrap(strings[key] as? [String: Any], "Missing \(key)")
            let localizations = try XCTUnwrap(entry["localizations"] as? [String: Any])
            XCTAssertNotNil(localizations["ro"], "Missing Romanian translation for \(key)")
            XCTAssertNotNil(localizations["ru"], "Missing Russian translation for \(key)")
        }
    }
}
