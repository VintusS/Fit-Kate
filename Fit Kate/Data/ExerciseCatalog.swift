import Foundation

struct CatalogExercise: Identifiable, Hashable {
    let id: String
    let names: [AppLanguage: String]
    let instructions: [AppLanguage: String]
    let category: ExerciseCategory
    let muscles: String
    let equipment: String
    let symbol: String

    func name(in language: AppLanguage) -> String {
        names[language] ?? names[.english] ?? id
    }

    func instruction(in language: AppLanguage) -> String {
        instructions[language] ?? instructions[.english] ?? ""
    }

    func muscles(in language: AppLanguage) -> String {
        Self.localizedMetadata[muscles]?[language] ?? muscles
    }

    func equipment(in language: AppLanguage) -> String {
        Self.localizedMetadata[equipment]?[language] ?? equipment
    }

    func reference(in language: AppLanguage) -> ExerciseReference {
        ExerciseReference(id: id, fallbackName: name(in: language))
    }

    private static let localizedMetadata: [String: [AppLanguage: String]] = [
        "Quads, glutes": [.romanian: "Cvadricepși, fesieri", .russian: "Квадрицепсы, ягодицы"],
        "Chest, triceps": [.romanian: "Piept, tricepși", .russian: "Грудь, трицепсы"],
        "Legs, glutes": [.romanian: "Picioare, fesieri", .russian: "Ноги, ягодицы"],
        "Full body": [.romanian: "Tot corpul", .russian: "Всё тело"],
        "Core": [.romanian: "Zona centrală", .russian: "Мышцы кора"],
        "Core, shoulders": [.romanian: "Zona centrală, umeri", .russian: "Мышцы кора, плечи"],
        "Glutes, hamstrings": [.romanian: "Fesieri, bicepși femurali", .russian: "Ягодицы, задняя поверхность бедра"],
        "Cardio, legs": [.romanian: "Cardio, picioare", .russian: "Кардио, ноги"],
        "Hamstrings, back": [.romanian: "Bicepși femurali, spate", .russian: "Задняя поверхность бедра, спина"],
        "Back, biceps": [.romanian: "Spate, bicepși", .russian: "Спина, бицепсы"],
        "Shoulders, triceps": [.romanian: "Umeri, tricepși", .russian: "Плечи, трицепсы"],
        "Biceps": [.romanian: "Bicepși", .russian: "Бицепсы"],
        "Spine": [.romanian: "Coloană vertebrală", .russian: "Позвоночник"],
        "Hips, thoracic spine": [.romanian: "Șolduri, coloană toracică", .russian: "Тазобедренные суставы, грудной отдел"],
        "Hips": [.romanian: "Șolduri", .russian: "Тазобедренные суставы"],
        "Shoulders": [.romanian: "Umeri", .russian: "Плечи"],
        "Ankles": [.romanian: "Glezne", .russian: "Голеностопы"],
        "Upper back": [.romanian: "Partea superioară a spatelui", .russian: "Верх спины"],
        "Posterior chain": [.romanian: "Lanț posterior", .russian: "Задняя мышечная цепь"],
        "Hips, ankles": [.romanian: "Șolduri, glezne", .russian: "Тазобедренные суставы, голеностопы"],
        "Hamstrings": [.romanian: "Bicepși femurali", .russian: "Задняя поверхность бедра"],
        "Quads": [.romanian: "Cvadricepși", .russian: "Квадрицепсы"],
        "Calves": [.romanian: "Gambe", .russian: "Икры"],
        "Back, hips": [.romanian: "Spate, șolduri", .russian: "Спина, тазобедренные суставы"],
        "Abdominals, spine": [.romanian: "Abdominali, coloană vertebrală", .russian: "Пресс, позвоночник"],
        "Glutes, hips": [.romanian: "Fesieri, șolduri", .russian: "Ягодицы, тазобедренные суставы"],
        "Chest, shoulders": [.romanian: "Piept, umeri", .russian: "Грудь, плечи"],
        "Triceps": [.romanian: "Tricepși", .russian: "Трицепсы"],
        "Inner thighs": [.romanian: "Interiorul coapselor", .russian: "Внутренняя поверхность бёдер"],
        "None": [.romanian: "Fără echipament", .russian: "Без оборудования"],
        "Mat": [.romanian: "Saltea", .russian: "Коврик"],
        "Dumbbell": [.romanian: "O ganteră", .russian: "Гантель"],
        "Dumbbells": [.romanian: "Gantere", .russian: "Гантели"],
        "Wall": [.romanian: "Perete", .russian: "Стена"],
        "Band": [.romanian: "Bandă elastică", .russian: "Эспандер"]
    ]
}

struct ExerciseCatalog {
    let exercises: [CatalogExercise] = [
        item("body.squat", "Air Squat", "Genuflexiune", "Приседание", .bodyweight, "figure.strengthtraining.traditional", "Quads, glutes", "None"),
        item("body.pushup", "Push-up", "Flotare", "Отжимание", .bodyweight, "figure.strengthtraining.functional", "Chest, triceps", "None"),
        item("body.lunge", "Reverse Lunge", "Fandare inapoi", "Обратный выпад", .bodyweight, "figure.walk", "Legs, glutes", "None"),
        item("body.burpee", "Burpee", "Burpee", "Бёрпи", .bodyweight, "figure.highintensity.intervaltraining", "Full body", "None"),
        item("body.plank", "Forearm Plank", "Plansa pe antebrate", "Планка", .bodyweight, "figure.core.training", "Core", "Mat"),
        item("body.mountain", "Mountain Climber", "Alpinist", "Скалолаз", .bodyweight, "figure.climbing", "Core, shoulders", "None"),
        item("body.jumpingjack", "Jumping Jack", "Saritura departata", "Прыжки ноги вместе-врозь", .bodyweight, "figure.jumprope", "Full body", "None"),
        item("body.glutebridge", "Glute Bridge", "Podul fesier", "Ягодичный мост", .bodyweight, "figure.pilates", "Glutes, hamstrings", "Mat"),
        item("body.highknees", "High Knees", "Genunchi sus", "Высокие колени", .bodyweight, "figure.run", "Cardio, legs", "None"),
        item("db.goblinsquat", "Goblet Squat", "Genuflexiune goblet", "Гоблет-присед", .dumbbell, "dumbbell.fill", "Quads, glutes", "Dumbbell"),
        item("db.deadlift", "Dumbbell Deadlift", "Indreptari cu gantere", "Тяга с гантелями", .dumbbell, "dumbbell.fill", "Hamstrings, back", "Dumbbells"),
        item("db.row", "Bent-over Row", "Ramat aplecat", "Тяга в наклоне", .dumbbell, "dumbbell.fill", "Back, biceps", "Dumbbells"),
        item("db.press", "Shoulder Press", "Impins deasupra capului", "Жим над головой", .dumbbell, "dumbbell.fill", "Shoulders, triceps", "Dumbbells"),
        item("db.floorpress", "Floor Press", "Impins de la sol", "Жим лёжа на полу", .dumbbell, "dumbbell.fill", "Chest, triceps", "Dumbbells"),
        item("db.thruster", "Dumbbell Thruster", "Thruster cu gantere", "Трастер с гантелями", .dumbbell, "dumbbell.fill", "Full body", "Dumbbells"),
        item("db.rdl", "Romanian Deadlift", "Indreptari romanesti", "Румынская тяга", .dumbbell, "dumbbell.fill", "Hamstrings, glutes", "Dumbbells"),
        item("db.curl", "Biceps Curl", "Flexie biceps", "Сгибание на бицепс", .dumbbell, "dumbbell.fill", "Biceps", "Dumbbells"),
        item("db.russian", "Russian Twist", "Rasucire ruseasca", "Русский твист", .dumbbell, "figure.core.training", "Core", "Dumbbell"),
        item("mob.catcow", "Cat-Cow", "Pisica-vaca", "Кошка-корова", .mobility, "figure.cooldown", "Spine", "Mat"),
        item("mob.world", "World's Greatest Stretch", "Intindere globala", "Глубокий выпад с поворотом", .mobility, "figure.flexibility", "Hips, thoracic spine", "Mat"),
        item("mob.hipcircle", "Hip Circles", "Rotiri de sold", "Круги тазом", .mobility, "figure.mind.and.body", "Hips", "None"),
        item("mob.armcircle", "Arm Circles", "Rotiri de brate", "Круги руками", .mobility, "figure.cooldown", "Shoulders", "None"),
        item("mob.ankle", "Ankle Mobility", "Mobilitate glezna", "Мобилизация голеностопа", .mobility, "figure.walk", "Ankles", "Wall"),
        item("mob.tspine", "Thoracic Rotation", "Rotatie toracica", "Поворот грудного отдела", .mobility, "figure.flexibility", "Upper back", "Mat"),
        item("mob.inchworm", "Inchworm", "Mersul omizii", "Гусеница", .mobility, "figure.walk", "Posterior chain", "None"),
        item("mob.squatpry", "Squat Pry", "Mobilizare in genuflexiune", "Раскрытие в приседе", .mobility, "figure.strengthtraining.traditional", "Hips, ankles", "None"),
        item("mob.shoulder", "Shoulder Pass-through", "Mobilizare umeri", "Прокруты плеч", .mobility, "figure.cooldown", "Shoulders", "Band"),
        item("stretch.hamstring", "Hamstring Stretch", "Intindere biceps femural", "Растяжка задней поверхности бедра", .stretching, "figure.flexibility", "Hamstrings", "Mat"),
        item("stretch.quad", "Standing Quad Stretch", "Intindere cvadriceps", "Растяжка квадрицепса", .stretching, "figure.flexibility", "Quads", "None"),
        item("stretch.calf", "Calf Stretch", "Intindere gamba", "Растяжка икр", .stretching, "figure.flexibility", "Calves", "Wall"),
        item("stretch.child", "Child's Pose", "Pozitia copilului", "Поза ребёнка", .stretching, "figure.yoga", "Back, hips", "Mat"),
        item("stretch.cobra", "Cobra Stretch", "Cobra", "Поза кобры", .stretching, "figure.yoga", "Abdominals, spine", "Mat"),
        item("stretch.pigeon", "Pigeon Pose", "Pozitia porumbelului", "Поза голубя", .stretching, "figure.yoga", "Glutes, hips", "Mat"),
        item("stretch.chest", "Chest Opener", "Deschidere piept", "Раскрытие груди", .stretching, "figure.flexibility", "Chest, shoulders", "None"),
        item("stretch.triceps", "Triceps Stretch", "Intindere triceps", "Растяжка трицепса", .stretching, "figure.flexibility", "Triceps", "None"),
        item("stretch.butterfly", "Butterfly Stretch", "Fluture", "Бабочка", .stretching, "figure.yoga", "Inner thighs", "Mat")
    ]

    func exercise(id: String) -> CatalogExercise? {
        exercises.first { $0.id == id }
    }

    private static func item(
        _ id: String,
        _ english: String,
        _ romanian: String,
        _ russian: String,
        _ category: ExerciseCategory,
        _ symbol: String,
        _ muscles: String,
        _ equipment: String
    ) -> CatalogExercise {
        CatalogExercise(
            id: id,
            names: [.english: english, .romanian: romanian, .russian: russian],
            instructions: [
                .english: "Move with control, keep a stable posture, and use a pain-free range of motion.",
                .romanian: "Executa controlat, mentine o postura stabila si foloseste o amplitudine fara durere.",
                .russian: "Двигайтесь подконтрольно, сохраняйте устойчивое положение и комфортную амплитуду."
            ],
            category: category,
            muscles: muscles,
            equipment: equipment,
            symbol: symbol
        )
    }
}
