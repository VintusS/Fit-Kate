import Foundation

enum StarterContent {
    static func plans(language: AppLanguage = .english) -> [WorkoutPlan] {
        let squat = ExerciseReference(id: "body.squat", fallbackName: "Air Squat")
        let pushup = ExerciseReference(id: "body.pushup", fallbackName: "Push-up")
        let climber = ExerciseReference(id: "body.mountain", fallbackName: "Mountain Climber")
        let burpee = ExerciseReference(id: "body.burpee", fallbackName: "Burpee")
        let lunge = ExerciseReference(id: "body.lunge", fallbackName: "Reverse Lunge")

        return [
            WorkoutPlan(
                title: "HIIT 40 / 20",
                category: .hiit,
                isFavorite: true,
                isStarter: true,
                blocks: [.interval(IntervalBlock(title: "HIIT", rounds: 8, workSeconds: 40, restSeconds: 20))]
            ),
            WorkoutPlan(
                title: "Tabata 20 / 10",
                category: .hiit,
                isFavorite: true,
                isStarter: true,
                blocks: [.interval(IntervalBlock(title: "Tabata", rounds: 8, workSeconds: 20, restSeconds: 10))]
            ),
            WorkoutPlan(
                title: "10-minute EMOM",
                category: .strength,
                isStarter: true,
                blocks: [.emom(EMOMBlock(title: "EMOM", minutes: 10, exercises: [squat, pushup]))]
            ),
            WorkoutPlan(
                title: "Five-station circuit",
                category: .circuit,
                isStarter: true,
                blocks: [
                    .circuit(CircuitBlock(
                        title: "Main circuit",
                        rounds: 3,
                        workSeconds: 45,
                        transitionSeconds: 15,
                        roundRestSeconds: 60,
                        stations: [
                            CircuitStation(name: "Squats", exercise: squat),
                            CircuitStation(name: "Push-ups", exercise: pushup),
                            CircuitStation(name: "Climbers", exercise: climber),
                            CircuitStation(name: "Burpees", exercise: burpee),
                            CircuitStation(name: "Lunges", exercise: lunge)
                        ]
                    ))
                ]
            ),
            WorkoutPlan(
                title: "Boxing 3 x 3",
                category: .boxing,
                isStarter: true,
                blocks: [.boxing(BoxingBlock(title: "Boxing rounds", rounds: 3, roundSeconds: 180, restSeconds: 60))]
            ),
            WorkoutPlan(
                title: "Full-body stretch",
                category: .mobility,
                isStarter: true,
                blocks: [
                    .stretch(StretchBlock(
                        title: "Cool down",
                        items: [
                            StretchItem(exercise: ExerciseReference(id: "stretch.hamstring", fallbackName: "Hamstring Stretch"), durationSeconds: 45),
                            StretchItem(exercise: ExerciseReference(id: "stretch.quad", fallbackName: "Standing Quad Stretch"), durationSeconds: 45),
                            StretchItem(exercise: ExerciseReference(id: "stretch.child", fallbackName: "Child's Pose"), durationSeconds: 60),
                            StretchItem(exercise: ExerciseReference(id: "stretch.chest", fallbackName: "Chest Opener"), durationSeconds: 45)
                        ]
                    ))
                ]
            )
        ]
    }
}

