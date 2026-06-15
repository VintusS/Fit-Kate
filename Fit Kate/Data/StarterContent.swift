import Foundation

enum StarterContent {
    static func plans(language: AppLanguage = .english) -> [WorkoutPlan] {
        let catalog = ExerciseCatalog()
        let squat = catalog.exercise(id: "body.squat")!.reference(in: language)
        let pushup = catalog.exercise(id: "body.pushup")!.reference(in: language)
        let climber = catalog.exercise(id: "body.mountain")!.reference(in: language)
        let burpee = catalog.exercise(id: "body.burpee")!.reference(in: language)
        let lunge = catalog.exercise(id: "body.lunge")!.reference(in: language)

        return [
            WorkoutPlan(
                title: language.localized("HIIT 40 / 20"),
                category: .hiit,
                isFavorite: true,
                isStarter: true,
                blocks: [.interval(IntervalBlock(
                    title: language.localized("HIIT"),
                    rounds: 8,
                    workSeconds: 40,
                    restSeconds: 20
                ))]
            ),
            WorkoutPlan(
                title: language.localized("Tabata 20 / 10"),
                category: .hiit,
                isFavorite: true,
                isStarter: true,
                blocks: [.interval(IntervalBlock(
                    title: language.localized("Tabata"),
                    rounds: 8,
                    workSeconds: 20,
                    restSeconds: 10
                ))]
            ),
            WorkoutPlan(
                title: language.localized("10-minute EMOM"),
                category: .strength,
                isStarter: true,
                blocks: [.emom(EMOMBlock(
                    title: language.localized("EMOM"),
                    minutes: 10,
                    exercises: [squat, pushup]
                ))]
            ),
            WorkoutPlan(
                title: language.localized("Five-station circuit"),
                category: .circuit,
                isStarter: true,
                blocks: [
                    .circuit(CircuitBlock(
                        title: language.localized("Main circuit"),
                        rounds: 3,
                        workSeconds: 45,
                        transitionSeconds: 15,
                        roundRestSeconds: 60,
                        stations: [
                            CircuitStation(name: language.localized("Squats"), exercise: squat),
                            CircuitStation(name: language.localized("Push-ups"), exercise: pushup),
                            CircuitStation(name: language.localized("Climbers"), exercise: climber),
                            CircuitStation(name: language.localized("Burpees"), exercise: burpee),
                            CircuitStation(name: language.localized("Lunges"), exercise: lunge)
                        ]
                    ))
                ]
            ),
            WorkoutPlan(
                title: language.localized("Boxing 3 x 3"),
                category: .boxing,
                isStarter: true,
                blocks: [.boxing(BoxingBlock(
                    title: language.localized("Boxing rounds"),
                    rounds: 3,
                    roundSeconds: 180,
                    restSeconds: 60
                ))]
            ),
            WorkoutPlan(
                title: language.localized("Full-body stretch"),
                category: .mobility,
                isStarter: true,
                blocks: [
                    .stretch(StretchBlock(
                        title: language.localized("Cool down"),
                        items: [
                            StretchItem(
                                exercise: catalog.exercise(id: "stretch.hamstring")!.reference(in: language),
                                durationSeconds: 45
                            ),
                            StretchItem(
                                exercise: catalog.exercise(id: "stretch.quad")!.reference(in: language),
                                durationSeconds: 45
                            ),
                            StretchItem(
                                exercise: catalog.exercise(id: "stretch.child")!.reference(in: language),
                                durationSeconds: 60
                            ),
                            StretchItem(
                                exercise: catalog.exercise(id: "stretch.chest")!.reference(in: language),
                                durationSeconds: 45
                            )
                        ]
                    ))
                ]
            )
        ]
    }

    static func localizedStarter(
        title: String,
        blocks: [WorkoutBlockDefinition],
        language: AppLanguage
    ) -> (title: String, blocks: [WorkoutBlockDefinition])? {
        let variants = AppLanguage.allCases.map { plans(language: $0) }
        guard let planIndex = variants[0].indices.first(where: { index in
            variants.contains { $0[index].title == title }
        }) else {
            return nil
        }

        let target = plans(language: language)[planIndex]
        var localizedBlocks = blocks
        for index in localizedBlocks.indices where target.blocks.indices.contains(index) {
            let candidates = variants.compactMap { plans in
                plans[planIndex].blocks.indices.contains(index)
                    ? plans[planIndex].blocks[index]
                    : nil
            }
            localizedBlocks[index] = localizedBlock(
                localizedBlocks[index],
                candidates: candidates,
                target: target.blocks[index]
            )
        }
        return (target.title, localizedBlocks)
    }

    private static func localizedBlock(
        _ block: WorkoutBlockDefinition,
        candidates: [WorkoutBlockDefinition],
        target: WorkoutBlockDefinition
    ) -> WorkoutBlockDefinition {
        switch (block, target) {
        case (.interval(var value), .interval(let targetValue)):
            value.title = replace(
                value.title,
                candidates: candidates.compactMap(\.intervalValue?.title),
                target: targetValue.title
            )
            value.exercise = localizedReference(
                value.exercise,
                candidates: candidates.compactMap(\.intervalValue?.exercise),
                target: targetValue.exercise
            )
            return .interval(value)

        case (.emom(var value), .emom(let targetValue)):
            value.title = replace(
                value.title,
                candidates: candidates.compactMap(\.emomValue?.title),
                target: targetValue.title
            )
            for index in value.exercises.indices where targetValue.exercises.indices.contains(index) {
                value.exercises[index] = localizedReference(
                    value.exercises[index],
                    candidates: candidates.compactMap {
                        $0.emomValue?.exercises[safe: index]
                    },
                    target: targetValue.exercises[index]
                ) ?? value.exercises[index]
            }
            return .emom(value)

        case (.circuit(var value), .circuit(let targetValue)):
            value.title = replace(
                value.title,
                candidates: candidates.compactMap(\.circuitValue?.title),
                target: targetValue.title
            )
            for index in value.stations.indices where targetValue.stations.indices.contains(index) {
                let candidateStations = candidates.compactMap {
                    $0.circuitValue?.stations[safe: index]
                }
                value.stations[index].name = replace(
                    value.stations[index].name,
                    candidates: candidateStations.map(\.name),
                    target: targetValue.stations[index].name
                )
                value.stations[index].exercise = localizedReference(
                    value.stations[index].exercise,
                    candidates: candidateStations.compactMap(\.exercise),
                    target: targetValue.stations[index].exercise
                )
            }
            return .circuit(value)

        case (.boxing(var value), .boxing(let targetValue)):
            value.title = replace(
                value.title,
                candidates: candidates.compactMap(\.boxingValue?.title),
                target: targetValue.title
            )
            return .boxing(value)

        case (.stretch(var value), .stretch(let targetValue)):
            value.title = replace(
                value.title,
                candidates: candidates.compactMap(\.stretchValue?.title),
                target: targetValue.title
            )
            for index in value.items.indices where targetValue.items.indices.contains(index) {
                value.items[index].exercise = localizedReference(
                    value.items[index].exercise,
                    candidates: candidates.compactMap {
                        $0.stretchValue?.items[safe: index]?.exercise
                    },
                    target: targetValue.items[index].exercise
                ) ?? value.items[index].exercise
            }
            return .stretch(value)

        default:
            return block
        }
    }

    private static func localizedReference(
        _ reference: ExerciseReference?,
        candidates: [ExerciseReference?],
        target: ExerciseReference?
    ) -> ExerciseReference? {
        guard var reference, let target else { return reference }
        reference.fallbackName = replace(
            reference.fallbackName,
            candidates: candidates.compactMap { $0?.fallbackName },
            target: target.fallbackName
        )
        return reference
    }

    private static func replace(
        _ current: String,
        candidates: [String],
        target: String
    ) -> String {
        candidates.contains(current) ? target : current
    }
}

private extension WorkoutBlockDefinition {
    var intervalValue: IntervalBlock? {
        guard case .interval(let value) = self else { return nil }
        return value
    }

    var emomValue: EMOMBlock? {
        guard case .emom(let value) = self else { return nil }
        return value
    }

    var circuitValue: CircuitBlock? {
        guard case .circuit(let value) = self else { return nil }
        return value
    }

    var boxingValue: BoxingBlock? {
        guard case .boxing(let value) = self else { return nil }
        return value
    }

    var stretchValue: StretchBlock? {
        guard case .stretch(let value) = self else { return nil }
        return value
    }
}

private extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
