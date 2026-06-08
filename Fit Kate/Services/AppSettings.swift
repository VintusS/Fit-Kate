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
                prepare: "Pregateste-te",
                work: "Incepe exercitiul",
                rest: "Incepe pauza",
                tenSeconds: "Au ramas 10 secunde",
                halfway: "Jumatate",
                paused: "Antrenament intrerupt",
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
        }
    }

    var speechEnabled: Bool { didSet { defaults.set(speechEnabled, forKey: Key.speechEnabled) } }
    var hapticsEnabled: Bool { didSet { defaults.set(hapticsEnabled, forKey: Key.hapticsEnabled) } }
    var voiceIdentifier: String? { didSet { defaults.set(voiceIdentifier, forKey: Key.voiceIdentifier) } }
    var speechRate: Float { didSet { defaults.set(speechRate, forKey: Key.speechRate) } }
    var speechPitch: Float { didSet { defaults.set(speechPitch, forKey: Key.speechPitch) } }
    var speechVolume: Float { didSet { defaults.set(speechVolume, forKey: Key.speechVolume) } }
    var countdownEnabled: Bool { didSet { defaults.set(countdownEnabled, forKey: Key.countdown) } }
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
        let fallback = CuePhrases.defaults(for: loadedLanguage)
        cuePhrases = defaults.data(forKey: Key.cuePhrases)
            .map { ModelCoding.decode(CuePhrases.self, from: $0, fallback: fallback) } ?? fallback
        hasCompletedOnboarding = defaults.bool(forKey: Key.onboarding)
    }

    var locale: Locale { language.locale }

    var availableVoices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix(language.rawValue) }
            .sorted { $0.name < $1.name }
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
        cuePhrases = snapshot.cuePhrases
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
    var cuePhrases: CuePhrases
}
