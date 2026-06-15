import AVFoundation
import Foundation
import Observation

struct CuePhrases: Codable, Hashable {
    var prepare = "Get ready"
    var work = "Work starts now"
    var rest = "Rest starts now"
    var tenSeconds = "10 seconds remaining"
    var halfway = "Halfway"
    var paused = "Workout paused"
    var resumed = "Workout resumed"
    var complete = "Workout complete"

    static func defaults(for language: AppLanguage) -> CuePhrases {
        switch language {
        case .english:
            CuePhrases()
        case .romanian:
            CuePhrases(
                prepare: "Pregătește-te",
                work: "Începe exercițiul",
                rest: "Începe pauza",
                tenSeconds: "Au rămas 10 secunde",
                halfway: "Jumătate",
                paused: "Antrenament întrerupt",
                resumed: "Antrenament reluat",
                complete: "Antrenament finalizat"
            )
        case .russian:
            CuePhrases(
                prepare: "Приготовьтесь",
                work: "Начинаем работу",
                rest: "Начинаем отдых",
                tenSeconds: "Осталось 10 секунд",
                halfway: "Половина",
                paused: "Тренировка приостановлена",
                resumed: "Тренировка продолжена",
                complete: "Тренировка завершена"
            )
        }
    }
}

enum ExerciseChangeSound: String, CaseIterable, Codable, Identifiable {
    case boxingBell = "boxing_bell"
    case cowbell = "cowbell"
    case alertBell = "alert_bell"
    case bikeBell = "bike_bell"
    case achievement = "achievement"
    case boxingIntro = "boxing_intro"
    case fightIntro = "fight_intro"
    case roundStart = "round_start"

    var id: String { rawValue }

    var appSound: AppSound {
        switch self {
        case .boxingBell: return .boxingBell
        case .cowbell: return .cowbell
        case .alertBell: return .alertBell
        case .bikeBell: return .bikeBell
        case .achievement: return .achievement
        case .boxingIntro: return .boxingIntro
        case .fightIntro: return .fightIntro
        case .roundStart: return .roundStart
        }
    }

    func title(in language: AppLanguage) -> String {
        switch self {
        case .boxingBell: return language.localized("Boxing bell")
        case .cowbell: return language.localized("Cowbell")
        case .alertBell: return language.localized("Alert bell")
        case .bikeBell: return language.localized("Bike bell")
        case .achievement: return language.localized("Achievement")
        case .boxingIntro: return language.localized("Boxing intro")
        case .fightIntro: return language.localized("Fight intro")
        case .roundStart: return language.localized("Round start")
        }
    }
}

struct SpeechVoiceOption: Identifiable, Hashable {
    enum Quality: Int, Comparable {
        case standard = 1
        case enhanced = 2
        case premium = 3

        static func < (lhs: Quality, rhs: Quality) -> Bool {
            lhs.rawValue < rhs.rawValue
        }

        func title(in language: AppLanguage) -> String {
            switch self {
            case .standard: language.localized("Standard")
            case .enhanced: language.localized("Enhanced")
            case .premium: language.localized("Premium")
            }
        }
    }

    enum Gender: Int, Hashable {
        case unspecified
        case male
        case female
    }

    var id: String
    var name: String
    var language: String
    var quality: Quality
    var gender: Gender
    var isNovelty: Bool
    var isPersonal: Bool
}

enum SpeechVoiceCurator {
    static func curated(
        _ voices: [SpeechVoiceOption],
        languageCode: String,
        limit: Int = 6
    ) -> [SpeechVoiceOption] {
        let languagePrefix = languageCode.lowercased()
        let eligible = voices.filter {
            $0.language.lowercased().hasPrefix(languagePrefix) &&
            !$0.isNovelty &&
            !$0.isPersonal
        }
        let grouped = Dictionary(grouping: eligible) { normalizedName($0.name) }
        let deduplicated = grouped.values.compactMap { candidates in
            candidates.max {
                if $0.quality != $1.quality { return $0.quality < $1.quality }
                return $0.id > $1.id
            }
        }
        return deduplicated.sorted {
            if $0.quality != $1.quality { return $0.quality > $1.quality }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        .prefix(max(0, limit))
        .map { $0 }
    }

    private static func normalizedName(_ name: String) -> String {
        name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .folding(
                options: [.caseInsensitive, .diacriticInsensitive],
                locale: Locale(identifier: "en_US_POSIX")
            )
            .lowercased()
    }
}

@MainActor
@Observable
final class AppSettings {
    private enum Key {
        static let language = "settings.language"
        static let speechEnabled = "settings.speechEnabled"
        static let hapticsEnabled = "settings.hapticsEnabled"
        static let voiceIdentifier = "settings.voiceIdentifier"
        static let speechRate = "settings.speechRate"
        static let speechPitch = "settings.speechPitch"
        static let speechVolume = "settings.speechVolume"
        static let countdown = "settings.countdown"
        static let exerciseChangeSound = "settings.exerciseChangeSound"
        static let cuePhrases = "settings.cuePhrases"
        static let onboarding = "settings.onboarding"
    }

    private let defaults: UserDefaults

    var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: Key.language)
            if cuePhrases == CuePhrases.defaults(for: oldValue) {
                cuePhrases = CuePhrases.defaults(for: language)
            }
            validateSelectedVoice()
        }
    }

    var speechEnabled: Bool { didSet { defaults.set(speechEnabled, forKey: Key.speechEnabled) } }
    var hapticsEnabled: Bool { didSet { defaults.set(hapticsEnabled, forKey: Key.hapticsEnabled) } }
    var voiceIdentifier: String? { didSet { defaults.set(voiceIdentifier, forKey: Key.voiceIdentifier) } }
    var speechRate: Float { didSet { defaults.set(speechRate, forKey: Key.speechRate) } }
    var speechPitch: Float { didSet { defaults.set(speechPitch, forKey: Key.speechPitch) } }
    var speechVolume: Float { didSet { defaults.set(speechVolume, forKey: Key.speechVolume) } }
    var countdownEnabled: Bool { didSet { defaults.set(countdownEnabled, forKey: Key.countdown) } }
    var exerciseChangeSound: ExerciseChangeSound {
        didSet { defaults.set(exerciseChangeSound.rawValue, forKey: Key.exerciseChangeSound) }
    }
    var cuePhrases: CuePhrases {
        didSet { defaults.set(ModelCoding.encode(cuePhrases), forKey: Key.cuePhrases) }
    }
    var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Key.onboarding) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let loadedLanguage = AppLanguage(rawValue: defaults.string(forKey: Key.language) ?? "") ?? .english
        language = loadedLanguage
        speechEnabled = defaults.object(forKey: Key.speechEnabled) as? Bool ?? true
        hapticsEnabled = defaults.object(forKey: Key.hapticsEnabled) as? Bool ?? true
        voiceIdentifier = defaults.string(forKey: Key.voiceIdentifier)
        speechRate = defaults.object(forKey: Key.speechRate) as? Float ?? AVSpeechUtteranceDefaultSpeechRate
        speechPitch = defaults.object(forKey: Key.speechPitch) as? Float ?? 1
        speechVolume = defaults.object(forKey: Key.speechVolume) as? Float ?? 1
        countdownEnabled = defaults.object(forKey: Key.countdown) as? Bool ?? true
        exerciseChangeSound = ExerciseChangeSound(
            rawValue: defaults.string(forKey: Key.exerciseChangeSound) ?? ""
        ) ?? .boxingBell
        let fallback = CuePhrases.defaults(for: loadedLanguage)
        cuePhrases = defaults.data(forKey: Key.cuePhrases)
            .map { ModelCoding.decode(CuePhrases.self, from: $0, fallback: fallback) } ?? fallback
        hasCompletedOnboarding = defaults.bool(forKey: Key.onboarding)
        validateSelectedVoice()
    }

    var locale: Locale { language.locale }

    var availableVoices: [SpeechVoiceOption] {
        Self.curatedVoices(for: language)
    }

    func resetCuePhrases() {
        cuePhrases = CuePhrases.defaults(for: language)
    }

    func exportSnapshot() -> SettingsSnapshot {
        SettingsSnapshot(
            language: language,
            speechEnabled: speechEnabled,
            hapticsEnabled: hapticsEnabled,
            voiceIdentifier: voiceIdentifier,
            speechRate: speechRate,
            speechPitch: speechPitch,
            speechVolume: speechVolume,
            countdownEnabled: countdownEnabled,
            exerciseChangeSound: exerciseChangeSound,
            cuePhrases: cuePhrases
        )
    }

    func apply(_ snapshot: SettingsSnapshot) {
        language = snapshot.language
        speechEnabled = snapshot.speechEnabled
        hapticsEnabled = snapshot.hapticsEnabled
        voiceIdentifier = snapshot.voiceIdentifier
        speechRate = snapshot.speechRate
        speechPitch = snapshot.speechPitch
        speechVolume = snapshot.speechVolume
        countdownEnabled = snapshot.countdownEnabled
        exerciseChangeSound = snapshot.exerciseChangeSound ?? .boxingBell
        cuePhrases = snapshot.cuePhrases
        validateSelectedVoice()
    }

    func validateSelectedVoice() {
        guard let voiceIdentifier else { return }
        if !availableVoices.contains(where: { $0.id == voiceIdentifier }) {
            self.voiceIdentifier = nil
        }
    }

    static func curatedVoices(for language: AppLanguage) -> [SpeechVoiceOption] {
        let voices = AVSpeechSynthesisVoice.speechVoices().map { voice in
            SpeechVoiceOption(
                id: voice.identifier,
                name: voice.name,
                language: voice.language,
                quality: quality(voice.quality),
                gender: gender(voice.gender),
                isNovelty: voice.voiceTraits.contains(.isNoveltyVoice),
                isPersonal: voice.voiceTraits.contains(.isPersonalVoice)
            )
        }
        return SpeechVoiceCurator.curated(voices, languageCode: language.rawValue)
    }

    private static func quality(_ quality: AVSpeechSynthesisVoiceQuality) -> SpeechVoiceOption.Quality {
        switch quality {
        case .premium: .premium
        case .enhanced: .enhanced
        default: .standard
        }
    }

    private static func gender(_ gender: AVSpeechSynthesisVoiceGender) -> SpeechVoiceOption.Gender {
        switch gender {
        case .male: .male
        case .female: .female
        default: .unspecified
        }
    }
}

struct SettingsSnapshot: Codable {
    var language: AppLanguage
    var speechEnabled: Bool
    var hapticsEnabled: Bool
    var voiceIdentifier: String?
    var speechRate: Float
    var speechPitch: Float
    var speechVolume: Float
    var countdownEnabled: Bool
    var exerciseChangeSound: ExerciseChangeSound?
    var cuePhrases: CuePhrases
}
