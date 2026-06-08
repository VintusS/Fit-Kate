import Foundation
import Observation
import UIKit

enum SessionEngineState: String, Codable {
    case ready
    case running
    case paused
    case completed
    case stopped
}

struct SessionEngineSnapshot: Codable {
    var compiled: CompiledWorkout
    var phases: [RuntimePhase]
    var currentIndex: Int
    var remainingSeconds: Double
    var state: SessionEngineState
    var startedAt: Date?
    var endedAt: Date?
    var phaseDeadline: Date?
    var completionByAssignment: [UUID: StationCompletion]
    var wasInterrupted: Bool
}

@MainActor
@Observable
final class SessionEngine {
    private(set) var compiled: CompiledWorkout
    private(set) var phases: [RuntimePhase]
    private(set) var currentIndex: Int
    private(set) var remainingSeconds: Double
    private(set) var state: SessionEngineState
    private(set) var startedAt: Date?
    private(set) var endedAt: Date?
    private(set) var completionByAssignment: [UUID: StationCompletion]
    private(set) var wasInterrupted: Bool

    private var phaseDeadline: Date?
    private var ticker: Task<Void, Never>?
    private var announcedTenSeconds = false
    private var announcedHalfway = false
    private var announcedCountdown: Set<Int> = []
    private let speech: SpeechProviding
    private let settings: AppSettings
    private let snapshotHandler: (SessionEngineSnapshot?) -> Void
    private let completionHandler: (SessionCompletionStatus) -> Void

    init(
        compiled: CompiledWorkout,
        speech: SpeechProviding,
        settings: AppSettings,
        snapshotHandler: @escaping (SessionEngineSnapshot?) -> Void,
        completionHandler: @escaping (SessionCompletionStatus) -> Void
    ) {
        self.compiled = compiled
        self.phases = compiled.phases
        self.currentIndex = 0
        self.remainingSeconds = Double(compiled.phases.first?.durationSeconds ?? 0)
        self.state = .ready
        self.startedAt = nil
        self.endedAt = nil
        self.completionByAssignment = [:]
        self.wasInterrupted = false
        self.speech = speech
        self.settings = settings
        self.snapshotHandler = snapshotHandler
        self.completionHandler = completionHandler
    }

    init(
        snapshot: SessionEngineSnapshot,
        speech: SpeechProviding,
        settings: AppSettings,
        snapshotHandler: @escaping (SessionEngineSnapshot?) -> Void,
        completionHandler: @escaping (SessionCompletionStatus) -> Void
    ) {
        compiled = snapshot.compiled
        phases = snapshot.phases
        currentIndex = min(snapshot.currentIndex, max(0, snapshot.phases.count - 1))
        remainingSeconds = snapshot.remainingSeconds
        state = snapshot.state
        startedAt = snapshot.startedAt
        endedAt = snapshot.endedAt
        phaseDeadline = snapshot.phaseDeadline
        completionByAssignment = snapshot.completionByAssignment
        wasInterrupted = true
        self.speech = speech
        self.settings = settings
        self.snapshotHandler = snapshotHandler
        self.completionHandler = completionHandler
        reconcileAfterRestore()
        if state == .running { startTicker() }
    }

    var currentPhase: RuntimePhase? {
        phases.indices.contains(currentIndex) ? phases[currentIndex] : nil
    }

    var nextPhase: RuntimePhase? {
        let next = currentIndex + 1
        return phases.indices.contains(next) ? phases[next] : nil
    }

    var progress: Double {
        guard !phases.isEmpty else { return 0 }
        let completed = Double(currentIndex)
        let phaseProgress: Double
        if let phase = currentPhase, phase.durationSeconds > 0 {
            phaseProgress = 1 - remainingSeconds / Double(phase.durationSeconds)
        } else {
            phaseProgress = 0
        }
        return min(1, max(0, (completed + phaseProgress) / Double(phases.count)))
    }

    var displaySeconds: Int { Int(ceil(max(0, remainingSeconds))) }

    func start() {
        guard state == .ready || state == .paused else { return }
        if startedAt == nil { startedAt = Date() }
        state = .running
        phaseDeadline = Date().addingTimeInterval(remainingSeconds)
        announceCurrentPhase()
        startTicker()
        persist()
    }

    func pause() {
        guard state == .running else { return }
        updateRemaining()
        state = .paused
        phaseDeadline = nil
        ticker?.cancel()
        speech.speak(settings.cuePhrases.paused)
        persist()
    }

    func resume() {
        guard state == .paused else { return }
        state = .running
        phaseDeadline = Date().addingTimeInterval(remainingSeconds)
        speech.speak(settings.cuePhrases.resumed)
        startTicker()
        persist()
    }

    func togglePause() {
        state == .running ? pause() : resume()
    }

    func skip() {
        guard state == .ready || state == .running || state == .paused else { return }
        currentPhase?.assignments.forEach { completionByAssignment[$0.id] = .skipped }
        advance(playEndCue: false)
    }

    func previous() {
        guard state == .ready || state == .running || state == .paused else { return }
        guard currentIndex > 0 else {
            restartPhase()
            return
        }
        currentIndex -= 1
        resetCurrentPhase()
    }

    func restartPhase() {
        guard state == .ready || state == .running || state == .paused else { return }
        resetCurrentPhase()
    }

    func adjustTime(by seconds: Int) {
        guard state == .ready || state == .running || state == .paused else { return }
        remainingSeconds = max(1, remainingSeconds + Double(seconds))
        if state == .running {
            phaseDeadline = Date().addingTimeInterval(remainingSeconds)
        }
        persist()
    }

    func markAssignment(_ assignmentID: UUID, as completion: StationCompletion) {
        completionByAssignment[assignmentID] = completion
        persist()
    }

    func disableStation(_ stationID: UUID) {
        let futureRange = phases.indices.filter { $0 > currentIndex }
        var stationLookup: [(UUID, String, String)] = []
        var participantLookup: [(UUID, String)] = []

        for index in futureRange {
            for assignment in phases[index].assignments {
                if assignment.stationID != stationID,
                   !stationLookup.contains(where: { $0.0 == assignment.stationID }) {
                    stationLookup.append((assignment.stationID, assignment.stationName, assignment.exerciseName))
                }
                if !participantLookup.contains(where: { $0.0 == assignment.participantID }) {
                    participantLookup.append((assignment.participantID, assignment.participantName))
                }
            }
        }
        guard !stationLookup.isEmpty else { return }

        var rotation = 0
        for index in futureRange where phases[index].kind == .work && !phases[index].assignments.isEmpty {
            phases[index].assignments = participantLookup.enumerated().map { participantIndex, participant in
                let station = stationLookup[(participantIndex + rotation) % stationLookup.count]
                return ParticipantAssignment(
                    participantID: participant.0,
                    participantName: participant.1,
                    stationID: station.0,
                    stationName: station.1,
                    exerciseName: station.2
                )
            }
            phases[index].totalStations = stationLookup.count
            rotation += 1
        }
        persist()
    }

    func stop() {
        guard state != .completed && state != .stopped else { return }
        updateRemaining()
        currentPhase?.assignments.forEach {
            if completionByAssignment[$0.id] == nil {
                completionByAssignment[$0.id] = .modified
            }
        }
        endedAt = Date()
        state = .stopped
        ticker?.cancel()
        speech.stop()
        snapshotHandler(nil)
        completionHandler(.stopped)
    }

    func sceneDidEnterBackground() {
        wasInterrupted = true
        persist()
    }

    func sceneDidBecomeActive() {
        guard state == .running else { return }
        reconcileDeadline()
        if state == .running {
            announceCurrentPhase()
            startTicker()
        }
    }

    func makeParticipants() -> [SessionParticipant] {
        compiled.participants.map { seed in
            var results: [StationResult] = []
            for (phaseIndex, phase) in phases.enumerated() {
                guard state == .completed || phaseIndex <= currentIndex else { continue }
                for assignment in phase.assignments where assignment.participantID == seed.id {
                    guard phaseIndex < currentIndex || completionByAssignment[assignment.id] != nil || state == .completed else {
                        continue
                    }
                    results.append(StationResult(
                        round: phase.round ?? 1,
                        stationName: assignment.stationName,
                        exerciseName: assignment.exerciseName,
                        completion: completionByAssignment[assignment.id] ?? .completed
                    ))
                }
            }
            return SessionParticipant(
                clientID: seed.clientID,
                nameSnapshot: seed.name,
                attendance: .attended,
                stationResults: results
            )
        }
    }

    func makeSnapshot() -> SessionEngineSnapshot {
        SessionEngineSnapshot(
            compiled: compiled,
            phases: phases,
            currentIndex: currentIndex,
            remainingSeconds: remainingSeconds,
            state: state,
            startedAt: startedAt,
            endedAt: endedAt,
            phaseDeadline: phaseDeadline,
            completionByAssignment: completionByAssignment,
            wasInterrupted: wasInterrupted
        )
    }

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, self.state == .running else { return }
                self.tick()
            }
        }
    }

    private func tick() {
        updateRemaining()
        guard let phase = currentPhase else { return }
        if !announcedHalfway,
           phase.durationSeconds >= 30,
           remainingSeconds <= Double(phase.durationSeconds) / 2 {
            announcedHalfway = true
            speech.speak(settings.cuePhrases.halfway)
        }
        if !announcedTenSeconds, phase.durationSeconds > 10, remainingSeconds <= 10 {
            announcedTenSeconds = true
            speech.speak(settings.cuePhrases.tenSeconds)
        }
        if settings.countdownEnabled,
           (1...3).contains(displaySeconds),
           !announcedCountdown.contains(displaySeconds) {
            announcedCountdown.insert(displaySeconds)
            speech.speak("\(displaySeconds)")
        }
        if remainingSeconds <= 0 { advance(playEndCue: true) }
    }

    private func advance(playEndCue: Bool) {
        if playEndCue, let kind = currentPhase?.kind, kind == .work || kind == .rest {
            speech.playPhaseEndDing()
        }
        currentPhase?.assignments.forEach {
            if completionByAssignment[$0.id] == nil {
                completionByAssignment[$0.id] = .completed
            }
        }
        if currentIndex + 1 >= phases.count {
            state = .completed
            remainingSeconds = 0
            endedAt = Date()
            ticker?.cancel()
            speech.speak(settings.cuePhrases.complete)
            speech.playHaptic(.success)
            snapshotHandler(nil)
            completionHandler(.completed)
            return
        }
        currentIndex += 1
        resetCurrentPhase()
    }

    private func resetCurrentPhase() {
        remainingSeconds = Double(currentPhase?.durationSeconds ?? 0)
        announcedHalfway = false
        announcedTenSeconds = false
        announcedCountdown = []
        if state == .running {
            phaseDeadline = Date().addingTimeInterval(remainingSeconds)
            announceCurrentPhase()
            startTicker()
        }
        persist()
    }

    private func updateRemaining() {
        guard state == .running, let phaseDeadline else { return }
        remainingSeconds = max(0, phaseDeadline.timeIntervalSinceNow)
    }

    private func announceCurrentPhase() {
        guard let phase = currentPhase else { return }
        switch phase.kind {
        case .prepare:
            speech.speak(settings.cuePhrases.prepare)
        case .work:
            let detail = phase.title.isEmpty ? settings.cuePhrases.work : "\(settings.cuePhrases.work). \(phase.title)"
            speech.speak(detail)
            speech.playHaptic(.success)
        case .rest:
            speech.speak(settings.cuePhrases.rest)
        case .transition:
            speech.speak("Change stations")
            speech.playHaptic(.warning)
        case .announcement:
            speech.speak(phase.announcement ?? phase.title)
        case .complete:
            break
        }
    }

    private func reconcileAfterRestore() {
        guard state == .running else { return }
        reconcileDeadline()
    }

    private func reconcileDeadline() {
        guard var deadline = phaseDeadline else { return }
        var now = Date()
        while now >= deadline, currentIndex + 1 < phases.count {
            currentIndex += 1
            deadline = deadline.addingTimeInterval(Double(phases[currentIndex].durationSeconds))
            now = Date()
        }
        if now >= deadline, currentIndex + 1 >= phases.count {
            state = .completed
            remainingSeconds = 0
            endedAt = deadline
            snapshotHandler(nil)
            completionHandler(.completed)
        } else {
            phaseDeadline = deadline
            remainingSeconds = max(0, deadline.timeIntervalSince(now))
            persist()
        }
    }

    private func persist() {
        snapshotHandler(makeSnapshot())
    }
}
