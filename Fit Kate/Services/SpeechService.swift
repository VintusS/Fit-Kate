@preconcurrency import AVFoundation
import Observation
import UIKit

protocol SpeechProviding: AnyObject {
    func speak(_ text: String)
    func speakCountdown(_ value: Int)
    func stop()
    func playExerciseChangeSound()
    func playHaptic(_ type: UINotificationFeedbackGenerator.FeedbackType)
}

@MainActor
@Observable
final class SpeechService: NSObject, SpeechProviding {
    private nonisolated static let audioSessionQueue = DispatchQueue(
        label: "fitkate.audio.session.queue",
        qos: .userInitiated
    )

    private let synthesizer = AVSpeechSynthesizer()
    private let settings: AppSettings

    private var pendingUtterances = 0
    private var soundPlayer: AVAudioPlayer?

    private(set) var lastAudioError: String?

    init(settings: AppSettings) {
        self.settings = settings
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String) {
        guard settings.speechEnabled else { return }

        Task { @MainActor in
            await enqueueSpeech(text)
        }
    }

    func speakCountdown(_ value: Int) {
        guard (1...3).contains(value) else { return }

        Task { @MainActor in
            await enqueueSpeech("\(value)")
        }
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        soundPlayer?.stop()
        soundPlayer = nil
        pendingUtterances = 0

        Task {
            await deactivateAudio()
        }
    }

    func playExerciseChangeSound() {
        let sound = settings.exerciseChangeSound
        Task { @MainActor in
            await playSound(sound)
        }
    }

    func playHaptic(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard settings.hapticsEnabled else { return }

        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(type)
    }

    private func enqueueSpeech(_ text: String) async {
        guard !text.isEmpty else { return }

        do {
            try await activateAudio()

            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = selectedVoice()
            utterance.rate = settings.speechRate
            utterance.pitchMultiplier = settings.speechPitch
            utterance.volume = settings.speechVolume

            pendingUtterances += 1
            synthesizer.speak(utterance)
        } catch {
            lastAudioError = error.localizedDescription
        }
    }

    private func playSound(_ sound: ExerciseChangeSound) async {
        let appSound = sound.appSound
        guard let url = appSound.url() else {
            lastAudioError = "Sound file not found: \(appSound.rawValue).\(appSound.fileExtension)"
            return
        }

        do {
            try await activateAudio()

            soundPlayer?.stop()
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.volume = 1
            player.prepareToPlay()

            soundPlayer = player

            guard player.play() else {
                soundPlayer = nil
                await deactivateAudioIfIdle()
                return
            }
        } catch {
            soundPlayer = nil
            lastAudioError = error.localizedDescription
            await deactivateAudioIfIdle()
        }
    }

    fileprivate func utteranceFinished() {
        pendingUtterances = max(0, pendingUtterances - 1)

        Task {
            await deactivateAudioIfIdle()
        }
    }

    fileprivate func soundFinished() {
        soundPlayer = nil

        Task {
            await deactivateAudioIfIdle()
        }
    }

    private func selectedVoice() -> AVSpeechSynthesisVoice? {
        if let identifier = settings.voiceIdentifier,
           settings.availableVoices.contains(where: { $0.id == identifier }),
           let selected = AVSpeechSynthesisVoice(identifier: identifier),
           selected.language.hasPrefix(settings.language.rawValue) {
            return selected
        }

        return AVSpeechSynthesisVoice(language: settings.language.rawValue)
    }

    private func activateAudio() async throws {
        try await withCheckedThrowingContinuation { continuation in
            Self.audioSessionQueue.async {
                do {
                    let session = AVAudioSession.sharedInstance()

                    try session.setCategory(
                        .playback,
                        mode: .default,
                        options: [
                            .duckOthers,
                            .interruptSpokenAudioAndMixWithOthers
                        ]
                    )

                    try session.setActive(true)

                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func deactivateAudioIfIdle() async {
        guard pendingUtterances == 0, soundPlayer == nil else { return }
        await deactivateAudio()
    }

    private func deactivateAudio() async {
        await withCheckedContinuation { continuation in
            Self.audioSessionQueue.async {
                do {
                    try AVAudioSession.sharedInstance().setActive(
                        false,
                        options: .notifyOthersOnDeactivation
                    )
                } catch {
                    Task { @MainActor in
                        self.lastAudioError = error.localizedDescription
                    }
                }

                continuation.resume()
            }
        }
    }
}

extension SpeechService: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didFinish utterance: AVSpeechUtterance
    ) {
        Task { @MainActor [weak self] in
            self?.utteranceFinished()
        }
    }

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didCancel utterance: AVSpeechUtterance
    ) {
        Task { @MainActor [weak self] in
            self?.utteranceFinished()
        }
    }
}

extension SpeechService: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(
        _ player: AVAudioPlayer,
        successfully flag: Bool
    ) {
        Task { @MainActor [weak self] in
            self?.soundFinished()
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(
        _ player: AVAudioPlayer,
        error: (any Error)?
    ) {
        Task { @MainActor [weak self] in
            self?.lastAudioError = error?.localizedDescription
            self?.soundFinished()
        }
    }
}
