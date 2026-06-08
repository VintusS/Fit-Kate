import Foundation

struct WorkoutCompiler {
    func compile(plan: WorkoutPlanSnapshot, roster: [ParticipantSeed]) throws -> CompiledWorkout {
        guard !plan.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw WorkoutValidationError.emptyTitle
        }
        guard !plan.blocks.isEmpty else { throw WorkoutValidationError.emptyWorkout }
        guard plan.blocks.reduce(0, { $0 + $1.estimatedDuration }) <= 28_800 else {
            throw WorkoutValidationError.tooLong
        }

        var phases = [
            RuntimePhase(
                kind: .prepare,
                title: "Get ready",
                durationSeconds: 5,
                announcement: "Get ready"
            )
        ]

        for block in plan.blocks {
            phases.append(contentsOf: try compile(block: block, roster: roster))
        }

        return CompiledWorkout(plan: plan, participants: roster, phases: phases)
    }

    private func compile(block: WorkoutBlockDefinition, roster: [ParticipantSeed]) throws -> [RuntimePhase] {
        switch block {
        case .interval(let interval):
            guard interval.rounds > 0, interval.workSeconds > 0, interval.restSeconds >= 0 else {
                throw WorkoutValidationError.invalidDuration(interval.title)
            }
            var phases: [RuntimePhase] = []
            for round in 1...interval.rounds {
                phases.append(RuntimePhase(
                    kind: .work,
                    title: interval.exercise?.fallbackName ?? interval.title,
                    subtitle: "Round \(round) of \(interval.rounds)",
                    durationSeconds: interval.workSeconds,
                    round: round,
                    totalRounds: interval.rounds
                ))
                if interval.restSeconds > 0, round < interval.rounds {
                    phases.append(RuntimePhase(
                        kind: .rest,
                        title: "Rest",
                        subtitle: "Next: round \(round + 1)",
                        durationSeconds: interval.restSeconds,
                        round: round,
                        totalRounds: interval.rounds
                    ))
                }
            }
            return phases

        case .emom(let emom):
            guard emom.minutes > 0 else { throw WorkoutValidationError.invalidDuration(emom.title) }
            return (1...emom.minutes).map { minute in
                let exercise = emom.exercises.isEmpty
                    ? emom.title
                    : emom.exercises[(minute - 1) % emom.exercises.count].fallbackName
                return RuntimePhase(
                    kind: .work,
                    title: exercise,
                    subtitle: "Minute \(minute) of \(emom.minutes)",
                    durationSeconds: 60,
                    round: minute,
                    totalRounds: emom.minutes
                )
            }

        case .circuit(let circuit):
            guard circuit.rounds > 0, circuit.workSeconds > 0, !circuit.stations.isEmpty else {
                throw WorkoutValidationError.noStations
            }
            return compileCircuit(circuit, roster: roster)

        case .boxing(let boxing):
            guard boxing.rounds > 0, boxing.roundSeconds > 0, boxing.restSeconds >= 0 else {
                throw WorkoutValidationError.invalidDuration(boxing.title)
            }
            var phases: [RuntimePhase] = []
            for round in 1...boxing.rounds {
                phases.append(RuntimePhase(
                    kind: .work,
                    title: boxing.title,
                    subtitle: "Round \(round) of \(boxing.rounds)",
                    durationSeconds: boxing.roundSeconds,
                    round: round,
                    totalRounds: boxing.rounds
                ))
                if boxing.restSeconds > 0, round < boxing.rounds {
                    phases.append(RuntimePhase(
                        kind: .rest,
                        title: "Corner rest",
                        subtitle: "Next: round \(round + 1)",
                        durationSeconds: boxing.restSeconds,
                        round: round,
                        totalRounds: boxing.rounds
                    ))
                }
            }
            return phases

        case .stretch(let stretch):
            guard !stretch.items.isEmpty else { throw WorkoutValidationError.invalidDuration(stretch.title) }
            return stretch.items.map {
                RuntimePhase(
                    kind: .work,
                    title: $0.exercise.fallbackName,
                    subtitle: stretch.title,
                    durationSeconds: $0.durationSeconds
                )
            }

        case .breakTime(let pause):
            guard pause.durationSeconds > 0 else { throw WorkoutValidationError.invalidDuration(pause.title) }
            return [RuntimePhase(kind: .rest, title: pause.title, durationSeconds: pause.durationSeconds)]

        case .announcement(let announcement):
            guard announcement.durationSeconds > 0 else {
                throw WorkoutValidationError.invalidDuration(announcement.title)
            }
            return [
                RuntimePhase(
                    kind: .announcement,
                    title: announcement.title,
                    subtitle: announcement.message,
                    durationSeconds: announcement.durationSeconds,
                    announcement: announcement.message
                )
            ]
        }
    }

    private func compileCircuit(_ circuit: CircuitBlock, roster: [ParticipantSeed]) -> [RuntimePhase] {
        var phases: [RuntimePhase] = []
        for round in 1...circuit.rounds {
            for rotation in circuit.stations.indices {
                let assignments = roster.enumerated().map { participantIndex, participant in
                    let stationIndex = (participantIndex + rotation) % circuit.stations.count
                    let station = circuit.stations[stationIndex]
                    return ParticipantAssignment(
                        participantID: participant.id,
                        participantName: participant.name,
                        stationID: station.id,
                        stationName: station.name,
                        exerciseName: station.exercise?.fallbackName ?? station.name
                    )
                }
                let station = circuit.stations[rotation]
                phases.append(RuntimePhase(
                    kind: .work,
                    title: roster.isEmpty ? (station.exercise?.fallbackName ?? station.name) : "Rotation \(rotation + 1)",
                    subtitle: "Round \(round) of \(circuit.rounds)",
                    durationSeconds: circuit.workSeconds,
                    round: round,
                    totalRounds: circuit.rounds,
                    stationIndex: rotation + 1,
                    totalStations: circuit.stations.count,
                    assignments: assignments
                ))
                if circuit.transitionSeconds > 0 {
                    phases.append(RuntimePhase(
                        kind: .transition,
                        title: "Change stations",
                        subtitle: rotation + 1 == circuit.stations.count ? "Round complete" : "Next rotation",
                        durationSeconds: circuit.transitionSeconds,
                        round: round,
                        totalRounds: circuit.rounds,
                        stationIndex: rotation + 1,
                        totalStations: circuit.stations.count
                    ))
                }
            }
            if circuit.roundRestSeconds > 0, round < circuit.rounds {
                phases.append(RuntimePhase(
                    kind: .rest,
                    title: "Round rest",
                    subtitle: "Next: round \(round + 1)",
                    durationSeconds: circuit.roundRestSeconds,
                    round: round,
                    totalRounds: circuit.rounds
                ))
            }
        }
        return phases
    }
}

