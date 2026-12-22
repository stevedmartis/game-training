import Foundation
import AVFoundation

/// Voz de Arriane para el modo texto y para el fallback local (TTS del sistema en español).
/// En modo voz en vivo no se usa: el audio lo genera Gemini Live.
public final class ArrianeSpeechPlayer: NSObject, @unchecked Sendable {
    /// Se invoca en el hilo principal cuando empieza o termina de hablar.
    public var onSpeakingChanged: ((Bool) -> Void)?

    private let synthesizer = AVSpeechSynthesizer()
    private let stateLock = NSLock()
    private var speaking = false
    private var currentUtterance: AVSpeechUtterance?

    public override init() {
        super.init()
        synthesizer.delegate = self
    }

    public var isSpeaking: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return speaking
    }

    public func speak(_ text: String, languageCode: String = ArrianePersona.languageCode) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }

        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
        #endif

        let utterance = AVSpeechUtterance(string: clean)
        utterance.voice = resolvedVoice(for: languageCode)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.94
        utterance.pitchMultiplier = 1.06
        utterance.postUtteranceDelay = 0.04

        if synthesizer.isSpeaking {
            stateLock.lock()
            currentUtterance = nil
            stateLock.unlock()
            synthesizer.stopSpeaking(at: .immediate)
        }

        let shouldNotifyStart: Bool = {
            stateLock.lock()
            defer { stateLock.unlock() }
            currentUtterance = utterance
            let wasSpeaking = speaking
            speaking = true
            return !wasSpeaking
        }()

        synthesizer.speak(utterance)

        if shouldNotifyStart {
            notify(true)
        }
    }

    /// `AVSpeechSynthesisVoice(language: "es-US")` puede no existir en todos los dispositivos;
    /// se prueban variantes latinoamericanas y, por último, español de España.
    private func resolvedVoice(for languageCode: String) -> AVSpeechSynthesisVoice? {
        if let voice = AVSpeechSynthesisVoice(language: languageCode) {
            return voice
        }
        let fallbacks: [String]
        switch languageCode {
        case "es-US":
            fallbacks = ["es-CL", "es-MX", "es-419", "es-ES"]
        default:
            fallbacks = ["es-ES"]
        }
        for code in fallbacks {
            if let voice = AVSpeechSynthesisVoice(language: code) {
                return voice
            }
        }
        return nil
    }

    public func stop() {
        let shouldNotify: Bool = {
            stateLock.lock()
            defer { stateLock.unlock() }
            currentUtterance = nil
            let wasSpeaking = speaking
            speaking = false
            return wasSpeaking
        }()
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        if shouldNotify {
            notify(false)
        }
    }

    private func handleUtteranceEnd(_ utterance: AVSpeechUtterance) {
        let shouldNotify: Bool = {
            stateLock.lock()
            defer { stateLock.unlock() }
            guard currentUtterance === utterance else { return false }
            currentUtterance = nil
            let wasSpeaking = speaking
            speaking = false
            return wasSpeaking
        }()
        if shouldNotify {
            notify(false)
        }
    }

    private func notify(_ isSpeaking: Bool) {
        if Thread.isMainThread {
            onSpeakingChanged?(isSpeaking)
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.onSpeakingChanged?(isSpeaking)
            }
        }
    }
}

extension ArrianeSpeechPlayer: AVSpeechSynthesizerDelegate {
    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        handleUtteranceEnd(utterance)
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        handleUtteranceEnd(utterance)
    }
}
