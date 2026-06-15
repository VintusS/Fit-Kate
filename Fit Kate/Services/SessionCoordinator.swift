import Foundation
import Observation

@MainActor
@Observable
final class SessionCoordinator {
    private enum Key {
        static let activeSnapshot = "session.activeSnapshot"
    }

    private let store: DataStore
    private let speech: SpeechService
    private let settings: AppSettings
    private let defaults: UserDefaults

    private(set) var engine: SessionEngine?
    private(set) var completionStatus: SessionCompletionStatus?
    var isPresentingSession = false
    var lastError: String?

    init(
        store: DataStore,
        speech: SpeechService,
        settings: AppSettings,
        defaults: UserDefaults = .standard
    ) {
        self.store = store
        self.speech = speech
        self.settings = settings
        self.defaults = defaults
        restoreSessionIfNeeded()
    }

    var isSessionRunning: Bool {
        guard let state = engine?.state else { return false }
        return state == .running || state == .paused || state == .ready
    }

    func begin(plan: WorkoutPlan, participants: [ParticipantSeed]) {
        do {
            let compiled = try WorkoutCompiler(language: settings.language)
                .compile(plan: plan.snapshot, roster: participants)
            completionStatus = nil
            engine = makeEngine(compiled: compiled)
            isPresentingSession = true
        } catch let error as WorkoutValidationError {
            lastError = error.localizedDescription(locale: settings.locale)
        } catch {
            lastError = error.localizedDescription
        }
    }

    func finishReview(notes: String) {
        guard let engine, let status = completionStatus, let startedAt = engine.startedAt else {
            abandonPresentation()
            return
        }
        let endedAt = engine.endedAt ?? Date()
        store.addSession(TrainingSession(
            planSnapshot: engine.compiled.plan,
            startedAt: startedAt,
            endedAt: endedAt,
            status: status,
            participants: engine.makeParticipants(),
            notes: notes,
            elapsedSeconds: max(0, Int(endedAt.timeIntervalSince(startedAt))),
            wasInterrupted: engine.wasInterrupted
        ))
        abandonPresentation()
    }

    func abandonPresentation() {
        defaults.removeObject(forKey: Key.activeSnapshot)
        speech.stop()
        engine = nil
        completionStatus = nil
        isPresentingSession = false
    }

    private func makeEngine(compiled: CompiledWorkout) -> SessionEngine {
        SessionEngine(
            compiled: compiled,
            speech: speech,
            settings: settings,
            snapshotHandler: { [weak self] snapshot in self?.storeSnapshot(snapshot) },
            completionHandler: { [weak self] status in self?.completionStatus = status }
        )
    }

    private func makeEngine(snapshot: SessionEngineSnapshot) -> SessionEngine {
        SessionEngine(
            snapshot: snapshot,
            speech: speech,
            settings: settings,
            snapshotHandler: { [weak self] snapshot in self?.storeSnapshot(snapshot) },
            completionHandler: { [weak self] status in self?.completionStatus = status }
        )
    }

    private func storeSnapshot(_ snapshot: SessionEngineSnapshot?) {
        if let snapshot {
            defaults.set(ModelCoding.encode(snapshot), forKey: Key.activeSnapshot)
        } else {
            defaults.removeObject(forKey: Key.activeSnapshot)
        }
    }

    private func restoreSessionIfNeeded() {
        guard let data = defaults.data(forKey: Key.activeSnapshot),
              let snapshot = try? JSONDecoder.fitKate.decode(SessionEngineSnapshot.self, from: data),
              snapshot.state == .running || snapshot.state == .paused || snapshot.state == .ready else {
            return
        }
        engine = makeEngine(snapshot: snapshot)
        isPresentingSession = true
    }
}
