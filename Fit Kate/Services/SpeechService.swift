@preconcurrency import AVFoundation
import Observation
import UIKit

protocol SpeechProviding: AnyObject {
    func speak(_ text: String)
    func stop()
    func playPhaseEndDing()
    func playHaptic(_ type: UINotificationFeedbackGenerator.FeedbackType)
}

@MainActor
@Observable
final class SpeechService: NSObject, SpeechProviding {
    private let synthesizer = AVSpeechSynthesizer()
    private let settings: AppSettings
    private var pendingUtterances = 0
    private var dingPlayer: AVAudioPlayer?
    private(set) var lastAudioError: String?

    init(settings: AppSettings) {
        self.settings = settings
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String) {
        guard settings.speechEnabled, !text.isEmpty else { return }
        do {
            try activateAudio()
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

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        dingPlayer?.stop()
        dingPlayer = nil
        pendingUtterances = 0
        deactivateAudio()
    }

    func playPhaseEndDing() {
        do {
            try activateAudio()
            let player = try AVAudioPlayer(data: Self.phaseEndDingData)
            player.delegate = self
            player.volume = 1
            player.prepareToPlay()
            dingPlayer = player
            guard player.play() else {
                dingPlayer = nil
                deactivateAudioIfIdle()
                return
            }
        } catch {
            dingPlayer = nil
            lastAudioError = error.localizedDescription
            deactivateAudioIfIdle()
        }
    }

    func playHaptic(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard settings.hapticsEnabled else { return }
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(type)
    }

    fileprivate func utteranceFinished() {
        pendingUtterances = max(0, pendingUtterances - 1)
        deactivateAudioIfIdle()
    }

    fileprivate func dingFinished() {
        dingPlayer = nil
        deactivateAudioIfIdle()
    }

    private func selectedVoice() -> AVSpeechSynthesisVoice? {
        if let identifier = settings.voiceIdentifier,
           let selected = AVSpeechSynthesisVoice(identifier: identifier) {
            return selected
        }
        return AVSpeechSynthesisVoice(language: settings.language.rawValue)
    }

    private func activateAudio() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(
            .playback,
            mode: .default,
            options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers]
        )
        try session.setActive(true)
    }

    private func deactivateAudioIfIdle() {
        guard pendingUtterances == 0, dingPlayer == nil else { return }
        deactivateAudio()
    }

    private func deactivateAudio() {
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            lastAudioError = error.localizedDescription
        }
    }

    private static let phaseEndDingData: Data = {
        let sampleRate = 44_100
        let duration = 0.72
        let sampleCount = Int(Double(sampleRate) * duration)
        var samples = Data(capacity: sampleCount * MemoryLayout<Int16>.size)

        for index in 0..<sampleCount {
            let time = Double(index) / Double(sampleRate)
            let attack = min(1, time / 0.006)
            let decay = exp(-4.4 * time)
            let fundamental = sin(2 * .pi * 1_318.51 * time)
            let overtone = sin(2 * .pi * 1_975.53 * time) * 0.42
            let shimmer = sin(2 * .pi * 2_637.02 * time) * 0.18
            let normalized = tanh((fundamental + overtone + shimmer) * 1.25)
            var sample = Int16(clamping: Int(normalized * attack * decay * 31_500)).littleEndian
            withUnsafeBytes(of: &sample) { samples.append(contentsOf: $0) }
        }

        var wav = Data()
        func appendASCII(_ value: String) {
            wav.append(value.data(using: .ascii)!)
        }
        func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
            var littleEndian = value.littleEndian
            withUnsafeBytes(of: &littleEndian) { wav.append(contentsOf: $0) }
        }

        appendASCII("RIFF")
        appendLittleEndian(UInt32(36 + samples.count))
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendLittleEndian(UInt32(16))
        appendLittleEndian(UInt16(1))
        appendLittleEndian(UInt16(1))
        appendLittleEndian(UInt32(sampleRate))
        appendLittleEndian(UInt32(sampleRate * 2))
        appendLittleEndian(UInt16(2))
        appendLittleEndian(UInt16(16))
        appendASCII("data")
        appendLittleEndian(UInt32(samples.count))
        wav.append(samples)
        return wav
    }()
}

extension SpeechService: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didFinish utterance: AVSpeechUtterance
    ) {
        Task { @MainActor [weak self] in self?.utteranceFinished() }
    }

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didCancel utterance: AVSpeechUtterance
    ) {
        Task { @MainActor [weak self] in self?.utteranceFinished() }
    }
}

extension SpeechService: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in self?.dingFinished() }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: (any Error)?) {
        Task { @MainActor [weak self] in
            self?.lastAudioError = error?.localizedDescription
            self?.dingFinished()
        }
    }
}
