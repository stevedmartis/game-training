import Foundation
import AVFoundation
#if canImport(Speech)
import Speech
#endif
import Combine
#if canImport(UIKit)
import UIKit
#endif

/// Motor de Voz en Tiempo Real con Interrupción Inmediata (Barge-in),
/// Selección de Voz Neuronal Humana, Prevención de Auto-Interrupción (Feedback Loop) y Logging Completo.
@MainActor
public final class VoiceAgentEngine: NSObject, ObservableObject {
    @Published public var isListening: Bool = false
    @Published public var isSpeaking: Bool = false
    @Published public var isPaused: Bool = false
    @Published public var liveTranscript: String = ""
    @Published public var audioLevel: Float = 0.0
    @Published public var statusMessage: String = "Listo para comenzar"
    @Published public var detectedAssociationsPreview: [String] = []
    
    /// Cuenta regresiva de 3 segundos para enviar a evaluación automática (permite al usuario revisar y corregir)
    @Published public var evaluationCountdownRemaining: Int? = nil
    @Published public var evaluationCountdownProgress: Double = 1.0
    private var evaluationCountdownTimer: Timer? = nil
    private var evaluationCountdownStartDate: Date? = nil
    
    /// Silencio maestro del agente: desactiva locuciones TTS y previene reproducciones no deseadas
    public var isMuted: Bool = false
    
    // Concepto actual del juego para filtrar auto-referencias
    public var currentConcept: String = ""
    
    // Callbacks
    public var onFiveAssociationsDetected: (([String]) -> Void)?
    public var onAgentSpeechFinished: (() -> Void)?
    public var onNextRoundCommandDetected: (() -> Void)?
    
    /// Modo de escucha exclusiva de comandos manos libres ("siguiente", "vamos", "sí")
    public var isCommandListeningActive: Bool = false
    
    // Asociaciones acumuladas previas a una pausa
    private var prePauseAssociations: [String] = []
    
    // Audio Components
    private let audioEngine = AVAudioEngine()
    private var speechSynthesizer = AVSpeechSynthesizer()
    #if canImport(Speech)
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    #endif
    
    // Control de silencio y seguridad de auto-escucha
    private var silenceTimer: Timer?
    private var stabilizationTimer: Timer?
    private var isAgentSpeakingEvaluation: Bool = false
    private var selectedVoice: AVSpeechSynthesisVoice?
    private var ignoredWordsInCurrentRound: Set<String> = []
    private var isDeactivated: Bool = false
    
    public override init() {
        super.init()
        #if canImport(Speech)
        speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "es-ES"))
        #endif
        speechSynthesizer.delegate = self
        selectedVoice = selectBestSpanishVoice()
        GameLogger.state("VoiceAgentEngine inicializado con voz: \(selectedVoice?.name ?? "default") (\(selectedVoice?.language ?? "es"))")
    }
    
    // MARK: - Selección de Voz Humana Cálida y Natural (Estilo Live Director TikTok TTS)
    private func selectBestSpanishVoice() -> AVSpeechSynthesisVoice? {
        let allVoices = AVSpeechSynthesisVoice.speechVoices()
        let latinLocales = ["es-MX", "es-419", "es-CL", "es-CO", "es-US", "es-ES"]
        let preferredNames = ["Paulina", "Mónica", "Monica", "Sofia", "Sofía", "Luciana", "Alva", "Jorge", "Francisca"]
        
        // 1. Buscar voces Premium o Enhanced por nombres de alta fidelidad
        for name in preferredNames {
            if let match = allVoices.first(where: {
                $0.name.localizedCaseInsensitiveContains(name) &&
                ($0.quality == .premium || $0.quality == .enhanced) &&
                $0.language.hasPrefix("es")
            }) {
                GameLogger.tts("🎙️ Voz Neuronal Premium/Enhanced encontrada: \(match.name) (\(match.language))")
                return match
            }
        }
        
        // 2. Buscar cualquier voz Premium en español
        for loc in latinLocales {
            if let premium = allVoices.first(where: { $0.language == loc && $0.quality == .premium }) {
                GameLogger.tts("🎙️ Voz Premium por locale encontrada: \(premium.name) (\(premium.language))")
                return premium
            }
        }
        
        // 3. Buscar cualquier voz Enhanced en español
        for loc in latinLocales {
            if let enhanced = allVoices.first(where: { $0.language == loc && $0.quality == .enhanced }) {
                GameLogger.tts("🎙️ Voz Enhanced por locale encontrada: \(enhanced.name) (\(enhanced.language))")
                return enhanced
            }
        }
        
        // 4. Buscar por nombre estándar
        for name in preferredNames {
            if let match = allVoices.first(where: {
                $0.name.localizedCaseInsensitiveContains(name) && $0.language.hasPrefix("es")
            }) {
                return match
            }
        }
        
        // 5. Fallback a español latino o España
        let fallback = AVSpeechSynthesisVoice(language: "es-MX") ?? AVSpeechSynthesisVoice(language: "es-ES")
        GameLogger.tts("🎙️ Voz Fallback seleccionada: \(fallback?.name ?? "estándar")")
        return fallback
    }
    
    // MARK: - Permisos de Audio
    public func requestPermissions() async -> Bool {
        #if canImport(Speech)
        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
        #else
        let speechStatus = false
        #endif
        
        let audioStatus: Bool
        #if os(iOS)
        if #available(iOS 17.0, *) {
            audioStatus = await AVAudioApplication.requestRecordPermission()
        } else {
            audioStatus = await withCheckedContinuation { continuation in
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            }
        }
        #else
        audioStatus = true
        #endif
        
        GameLogger.state("Permisos obtenidos - Speech: \(speechStatus), Audio: \(audioStatus)")
        return speechStatus && audioStatus
    }
    
    // MARK: - Inicio de Escucha Continua
    public func startContinuousListening() {
        guard !isAgentSpeakingEvaluation else {
            GameLogger.mic("⚠️ Intento de iniciar micrófono bloqueado: el agente está hablando la evaluación.")
            return
        }
        
        stopListening()
        ignoredWordsInCurrentRound.removeAll()
        
        #if os(iOS)
        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetooth])
            try audioSession.setActive(true)
        } catch {
            GameLogger.mic("❌ Error configurando AVAudioSession: \(error.localizedDescription)")
            statusMessage = "Error de audio: \(error.localizedDescription)"
            return
        }
        #endif
        
        #if canImport(Speech)
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            GameLogger.mic("❌ SFSpeechRecognizer no disponible")
            statusMessage = "Reconocedor de voz no disponible"
            return
        }
        
        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let request = recognitionRequest else { return }
        request.shouldReportPartialResults = true
        
        audioEngine.reset()
        let inputNode = audioEngine.inputNode
        inputNode.removeTap(onBus: 0)
        
        audioEngine.prepare()
        
        var recordingFormat = inputNode.outputFormat(forBus: 0)
        if recordingFormat.sampleRate <= 0 || recordingFormat.channelCount <= 0 {
            #if os(iOS)
            let sessionRate = AVAudioSession.sharedInstance().sampleRate
            let rate = sessionRate > 0 ? sessionRate : 44100.0
            #else
            let rate = 44100.0
            #endif
            if let validFormat = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) {
                recordingFormat = validFormat
            }
        }
        
        guard recordingFormat.sampleRate > 0 && recordingFormat.channelCount > 0 else {
            GameLogger.mic("❌ Formato de grabación inválido: \(recordingFormat)")
            statusMessage = "Error de formato de audio"
            return
        }
        
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] (buffer, _) in
            guard let self = self else { return }
            // Si el agente está hablando, silenciamos el buffer para evitar auto-escucha
            if !self.isAgentSpeakingEvaluation {
                self.recognitionRequest?.append(buffer)
                self.updateAudioLevel(from: buffer)
            }
        }
        
        do {
            try audioEngine.start()
            isListening = true
            statusMessage = "Te escucho... Di 5 asociaciones para '\(currentConcept)'"
            GameLogger.mic("🎙️ Micrófono activado. Escuchando para concepto: '\(currentConcept)'")
        } catch {
            GameLogger.mic("❌ No se pudo iniciar audioEngine: \(error.localizedDescription)")
            statusMessage = "No se pudo iniciar el micrófono"
            return
        }
        
        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self = self else { return }
            
            // Si el agente está hablando la evaluación, ignoramos el audio del altavoz para no auto-interrumpirse
            if self.isAgentSpeakingEvaluation {
                return
            }
            
            if let result = result {
                let transcription = result.bestTranscription.formattedString
                
                Task { @MainActor in
                    self.liveTranscript = transcription
                    self.processIntelligentTranscription(transcription)
                }
            }
            
            if let error = error {
                GameLogger.stt("⚠️ Notificación SFSpeech: \(error.localizedDescription)")
            }
        }
        #endif
    }
    
    public func stopListening() {
        audioEngine.stop()
        audioEngine.reset()
        audioEngine.inputNode.removeTap(onBus: 0)
        #if canImport(Speech)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        #endif
        isListening = false
        silenceTimer?.invalidate()
        silenceTimer = nil
        stabilizationTimer?.invalidate()
        stabilizationTimer = nil
        cancelEvaluationCountdown()
        GameLogger.mic("🛑 Micrófono pausado/detenido")
    }
    
    // MARK: - Limpieza y Destrucción Firme de Audio
    public func cleanupAndTeardown() {
        isDeactivated = true
        interruptSpeechImmediately()
        speechSynthesizer.delegate = nil
        speechSynthesizer = AVSpeechSynthesizer()
        speechSynthesizer.delegate = self
        stopListening()
        #if canImport(Speech)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        #endif
        silenceTimer?.invalidate()
        silenceTimer = nil
        stabilizationTimer?.invalidate()
        stabilizationTimer = nil
        cancelEvaluationCountdown()
        isSpeaking = false
        isAgentSpeakingEvaluation = false
        isListening = false
        isCommandListeningActive = false
        #if os(iOS)
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            GameLogger.mic("⚠️ Error al desactivar AVAudioSession: \(error.localizedDescription)")
        }
        #endif
        GameLogger.state("🧹 VoiceAgentEngine: Teardown completo ejecutado. Audio liberado.")
    }
    
    // MARK: - Control de Pausa y Reanudación del Usuario
    public func pauseListening() {
        cancelEvaluationCountdown()
        prePauseAssociations = detectedAssociationsPreview
        stopListening()
        isPaused = true
        statusMessage = "Juego pausado. Di 'continuar' o toca el botón central para reanudar."
        GameSoundEffects.shared.playPauseSound()
        GameLogger.mic("⏸️ Micrófono pausado por el usuario. Asociaciones guardadas: \(prePauseAssociations)")
    }
    
    public func resumeListening() {
        isPaused = false
        startContinuousListening()
        statusMessage = "Te escucho... Di 5 asociaciones para '\(currentConcept)'"
        GameSoundEffects.shared.playResumeSound()
        GameLogger.mic("▶️ Micrófono reanudado por el usuario.")
    }
    
    public func togglePauseListening() {
        if isPaused {
            resumeListening()
        } else {
            pauseListening()
        }
    }
    
    /// Activa el micrófono en modo manos libres para comandos rápidos ("siguiente", "vamos", "sí")
    public func startListeningForCommands() {
        guard !isMuted else { return }
        isCommandListeningActive = true
        startContinuousListening()
        statusMessage = "Modo Manos Libres: Di 'siguiente' o 'vamos' para continuar"
        GameLogger.mic("🎙️ Escuchando comandos manos libres en segundo plano...")
    }
    
    public func resetForNewRound() {
        isDeactivated = false
        interruptSpeechImmediately()
        prePauseAssociations = []
        detectedAssociationsPreview = []
        ignoredWordsInCurrentRound.removeAll()
        liveTranscript = ""
        isPaused = false
        isAgentSpeakingEvaluation = false
    }
    
    // MARK: - Eliminación y Corrección Dinámica de Asociaciones
    public func removeAssociation(at index: Int) {
        guard index >= 0 && index < detectedAssociationsPreview.count else { return }
        let removed = detectedAssociationsPreview.remove(at: index)
        ignoredWordsInCurrentRound.insert(removed.lowercased())
        prePauseAssociations = detectedAssociationsPreview
        
        silenceTimer?.invalidate()
        silenceTimer = nil
        stabilizationTimer?.invalidate()
        stabilizationTimer = nil
        cancelEvaluationCountdown()
        
        statusMessage = "Palabra '\(removed)' eliminada. Di tu nueva asociación..."
        GameLogger.parser("🗑️ Palabra eliminada [slot \(index + 1)]: '\(removed)'. Restantes: \(detectedAssociationsPreview)")
        
        restartSpeechBufferWithPreservedWords()
    }
    
    public func removeLastAssociation() {
        if !detectedAssociationsPreview.isEmpty {
            removeAssociation(at: detectedAssociationsPreview.count - 1)
        }
    }
    
    public func replaceAssociation(at index: Int, with newWord: String) {
        let clean = newWord.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !clean.isEmpty, index >= 0 && index < detectedAssociationsPreview.count else { return }
        let old = detectedAssociationsPreview[index]
        ignoredWordsInCurrentRound.insert(old.lowercased())
        detectedAssociationsPreview[index] = clean
        prePauseAssociations = detectedAssociationsPreview
        statusMessage = "Palabra cambiada a '\(clean)'."
        GameLogger.parser("✏️ Palabra corregida [slot \(index + 1)]: '\(old)' -> '\(clean)'")
        GameSoundEffects.shared.playWordAcceptedTone(index: index + 1)
        
        restartSpeechBufferWithPreservedWords()
        
        if detectedAssociationsPreview.count >= 5 {
            startEvaluationCountdown()
        }
    }
    
    private func restartSpeechBufferWithPreservedWords() {
        #if canImport(Speech)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        
        guard let recognizer = speechRecognizer, recognizer.isAvailable else { return }
        let newRequest = SFSpeechAudioBufferRecognitionRequest()
        newRequest.shouldReportPartialResults = true
        self.recognitionRequest = newRequest
        
        recognitionTask = recognizer.recognitionTask(with: newRequest) { [weak self] result, error in
            guard let self = self, !self.isAgentSpeakingEvaluation else { return }
            if let result = result {
                let transcription = result.bestTranscription.formattedString
                Task { @MainActor in
                    self.liveTranscript = transcription
                    self.processIntelligentTranscription(transcription)
                }
            }
        }
        #endif
    }
    
    public func addAssociationManually(_ word: String) {
        let clean = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !clean.isEmpty else { return }
        guard !detectedAssociationsPreview.contains(where: { $0.caseInsensitiveCompare(clean) == .orderedSame }) else { return }
        
        detectedAssociationsPreview.append(clean)
        prePauseAssociations = detectedAssociationsPreview
        GameLogger.parser("⌨️ Palabra agregada manualmente: '\(clean)'. Total: \(detectedAssociationsPreview.count)/5")
        GameSoundEffects.shared.playWordAcceptedTone(index: detectedAssociationsPreview.count)
        
        if detectedAssociationsPreview.count >= 5 {
            startEvaluationCountdown()
        } else {
            let remaining = 5 - detectedAssociationsPreview.count
            statusMessage = "Llevas \(detectedAssociationsPreview.count)/5 (faltan \(remaining)): \(detectedAssociationsPreview.joined(separator: ", "))"
            restartSpeechBufferWithPreservedWords()
        }
    }
    
    /// Fuerza la entrega y detención del micrófono con las asociaciones acumuladas (por ejemplo al agotarse los 2 minutos de ronda)
    public func commitCurrentAssociations() -> [String] {
        var clean = detectedAssociationsPreview
        if clean.isEmpty && !liveTranscript.isEmpty {
            clean = AssociationSpeechParser.extractAssociations(from: liveTranscript, currentConcept: currentConcept)
        }
        stopListening()
        return clean
    }
    
    // MARK: - Cuenta Regresiva de Evaluación (3 Segundos fluidos a 50 FPS para revisión y corrección)
    public func startEvaluationCountdown() {
        evaluationCountdownTimer?.invalidate()
        evaluationCountdownTimer = nil
        evaluationCountdownStartDate = Date()
        evaluationCountdownRemaining = 3
        evaluationCountdownProgress = 1.0
        statusMessage = "¡5 palabras listas! Pasando a evaluación en 3s... (Toca ✕ o di otra palabra para corregir)"
        GameLogger.engine("⏱️ 5 palabras alcanzadas. Conteo regresivo fluido de 3s iniciado...")
        
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
        
        evaluationCountdownTimer = Timer.scheduledTimer(withTimeInterval: 0.02, repeats: true) { [weak self] timer in
            Task { @MainActor in
                guard let self = self else {
                    timer.invalidate()
                    return
                }
                guard self.detectedAssociationsPreview.count >= 5 else {
                    self.cancelEvaluationCountdown()
                    return
                }
                guard let startDate = self.evaluationCountdownStartDate else {
                    self.cancelEvaluationCountdown()
                    return
                }
                
                let elapsed = Date().timeIntervalSince(startDate)
                let totalDuration: Double = 3.0
                let progress = max(0.0, (totalDuration - elapsed) / totalDuration)
                self.evaluationCountdownProgress = progress
                
                let seconds = max(1, Int(ceil(totalDuration - elapsed)))
                if self.evaluationCountdownRemaining != seconds && seconds >= 1 {
                    self.evaluationCountdownRemaining = seconds
                    self.statusMessage = "Pasando a evaluación en \(seconds)s... (Toca ✕ para corregir o di otra palabra)"
                    #if canImport(UIKit)
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    #endif
                }
                
                if elapsed >= totalDuration {
                    self.evaluationCountdownRemaining = nil
                    self.evaluationCountdownProgress = 0.0
                    self.evaluationCountdownStartDate = nil
                    timer.invalidate()
                    self.evaluationCountdownTimer = nil
                    let wordsToCommit = Array(self.detectedAssociationsPreview.prefix(5))
                    GameLogger.engine("🚀 Conteo fluido de 3s concluido sin interacción. Evaluando turno...")
                    self.commitValidAssociations(wordsToCommit)
                }
            }
        }
    }
    
    public func cancelEvaluationCountdown() {
        if evaluationCountdownTimer != nil || evaluationCountdownRemaining != nil {
            evaluationCountdownTimer?.invalidate()
            evaluationCountdownTimer = nil
            evaluationCountdownRemaining = nil
            evaluationCountdownProgress = 1.0
            evaluationCountdownStartDate = nil
            GameLogger.engine("🛑 Conteo de evaluación cancelado.")
        }
    }
    
    // MARK: - Manejo de Voz Saliente (TTS)
    public func speakResponse(_ text: String) {
        guard !isDeactivated else {
            GameLogger.tts("🔇 Síntesis cancelada: VoiceAgentEngine ha sido desactivado/destruido.")
            return
        }
        guard !isMuted else {
            GameLogger.tts("🔇 Síntesis omitida: el agente de voz está silenciado por el usuario.")
            return
        }
        
        GameLogger.tts("📢 Iniciando síntesis de voz: '\(text)'")
        
        // 1. Pausar el micrófono y activar la compuerta para evitar que el altavoz se escuche a sí mismo
        isAgentSpeakingEvaluation = true
        stopListening()
        
        if speechSynthesizer.isSpeaking {
            speechSynthesizer.stopSpeaking(at: .immediate)
        }
        
        #if os(iOS)
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let audioSession = AVAudioSession.sharedInstance()
                try audioSession.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers])
                try audioSession.setActive(true)
            } catch {
                GameLogger.tts("⚠️ Error preparando AVAudioSession para habla: \(error.localizedDescription)")
            }
        }
        #endif
        
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = selectedVoice ?? selectBestSpanishVoice()
        utterance.rate = 0.50          // Cadencia conversacional suave y natural
        utterance.pitchMultiplier = 1.02 // Calidez sin robotización
        utterance.volume = 1.0
        utterance.preUtteranceDelay = 0.05
        
        isSpeaking = true
        statusMessage = "Evaluando y respondiendo..."
        speechSynthesizer.speak(utterance)
    }
    
    public func interruptSpeechImmediately() {
        if speechSynthesizer.isSpeaking {
            speechSynthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
        isAgentSpeakingEvaluation = false
        GameLogger.tts("⚡ Voz del agente detenida/interrumpida")
    }
    
    // MARK: - Extracción Semántica Inteligente (Filtro de charla vs palabras reales)
    private func processIntelligentTranscription(_ text: String) {
        guard !text.isEmpty else { return }
        GameLogger.stt("📝 Crudo recibido (\(text.count) carácteres): \"\(text)\"")
        
        // 1. Manejo de Comandos Manos Libres en Evaluación / Transición
        if isCommandListeningActive {
            let lower = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            let commandTokens = ["siguiente", "continuar", "vamos", "sí", "si", "dale", "otra", "avanzar", "listo", "pasa", "adelante"]
            for token in commandTokens {
                if lower.contains(token) {
                    GameLogger.stt("🚀 Comando de voz reconocido: '\(token)'")
                    isCommandListeningActive = false
                    stopListening()
                    GameSoundEffects.shared.playCommandSuccessSound()
                    onNextRoundCommandDetected?()
                    return
                }
            }
            return
        }
        
        let lowerText = text.lowercased()
        
        // 2. Detección de comando de borrado de voz ("borrar", "deshacer", "corregir", "quitar")
        if lowerText.contains("borrar") || lowerText.contains("deshacer") || lowerText.contains("corregir") || lowerText.contains("quitar") {
            GameLogger.stt("🗑️ Comando de voz de borrado detectado en el habla.")
            removeLastAssociation()
            GameSoundEffects.shared.playPauseSound()
            return
        }
        
        // 3. Detectar si el usuario pide pausa por voz ("pausa", "pausar", "espera")
        if lowerText.contains("pausa") || lowerText.contains("pausar") || lowerText.contains("espera") {
            GameLogger.stt("⏸️ Comando de voz de pausa detectado en el habla.")
            pauseListening()
            return
        }
        
        // 4. Comando de voz para evaluar de inmediato si ya tiene palabras ("evaluar", "terminé", "listo")
        if lowerText.contains("evaluar") || lowerText.contains("terminé") || lowerText.contains("termine") {
            if !detectedAssociationsPreview.isEmpty {
                GameLogger.stt("🚀 Comando de voz 'evaluar' detectado con \(detectedAssociationsPreview.count) palabras.")
                cancelEvaluationCountdown()
                let words = detectedAssociationsPreview
                commitValidAssociations(words)
                return
            }
        }
        
        // Extraer únicamente las asociaciones genuinas palabra por palabra o compuestas
        var cleanAssociations = AssociationSpeechParser.extractAssociations(
            from: text,
            currentConcept: currentConcept
        ).filter { !ignoredWordsInCurrentRound.contains($0.lowercased()) }
        
        // Combinar con las asociaciones que ya se habían detectado antes de pausar
        if !prePauseAssociations.isEmpty {
            var combined = prePauseAssociations.filter { !ignoredWordsInCurrentRound.contains($0.lowercased()) }
            for word in cleanAssociations {
                if !combined.contains(where: { $0.caseInsensitiveCompare(word) == .orderedSame }) {
                    combined.append(word)
                }
            }
            cleanAssociations = combined
        }
        
        let previousCount = self.detectedAssociationsPreview.count
        let previousLastWord = self.detectedAssociationsPreview.last
        self.detectedAssociationsPreview = cleanAssociations
        GameLogger.parser("🧠 Extraídas (\(cleanAssociations.count)): \(cleanAssociations)")
        
        // Feedback auditivo melódico en tiempo real: Suena un tono por cada palabra aceptada
        if cleanAssociations.count > previousCount && cleanAssociations.count < 5 {
            GameSoundEffects.shared.playWordAcceptedTone(index: cleanAssociations.count)
        }
        
        // Actualizar mensaje de estado y manejo de pausas conversacionales
        if cleanAssociations.isEmpty {
            self.statusMessage = "Te escucho... Esperando tus palabras para '\(currentConcept)'"
            silenceTimer?.invalidate()
            silenceTimer = nil
            cancelEvaluationCountdown()
        } else if cleanAssociations.count < 5 {
            let remaining = 5 - cleanAssociations.count
            self.statusMessage = "Llevas \(cleanAssociations.count)/5 (faltan \(remaining)): \(cleanAssociations.joined(separator: ", "))"
            silenceTimer?.invalidate()
            silenceTimer = nil
            cancelEvaluationCountdown()
        } else {
            // Ya tiene 5 o más palabras válidas -> Conteo regresivo de 3s para dar tiempo de revisar y corregir
            silenceTimer?.invalidate()
            silenceTimer = nil
            
            let isNewWordOrUpdate = (cleanAssociations.count > previousCount) || 
                                    (cleanAssociations.last != previousLastWord) ||
                                    (evaluationCountdownTimer == nil)
            
            if isNewWordOrUpdate {
                GameSoundEffects.shared.playWordAcceptedTone(index: 5)
                startEvaluationCountdown()
            }
        }
    }
    
    private func commitValidAssociations(_ associations: [String]) {
        guard !associations.isEmpty else { return }
        cancelEvaluationCountdown()
        stabilizationTimer?.invalidate()
        stabilizationTimer = nil
        silenceTimer?.invalidate()
        silenceTimer = nil
        
        // Pausar reconocimiento antes de llamar callback para evitar colisión de audio
        isAgentSpeakingEvaluation = true
        stopListening()
        ignoredWordsInCurrentRound.removeAll()
        
        onFiveAssociationsDetected?(associations)
        liveTranscript = ""
        detectedAssociationsPreview = []
    }
    
    private func updateAudioLevel(from buffer: AVAudioPCMBuffer) {
        guard let channelData = buffer.floatChannelData?[0] else { return }
        let channelDataArray = Array(UnsafeBufferPointer(start: channelData, count: Int(buffer.frameLength)))
        var sum: Float = 0
        for sample in channelDataArray {
            sum += sample * sample
        }
        let rms = sqrt(sum / Float(buffer.frameLength))
        // Multiplicador calibrado para micrófono de iPhone (voz natural)
        let rawLevel = min(max(rms * 28.0, 0.0), 1.0)
        
        Task { @MainActor in
            // Suavizado exponencial para una onda fluida y viva
            self.audioLevel = max(rawLevel, self.audioLevel * 0.70)
        }
    }
}

// MARK: - AVSpeechSynthesizerDelegate
extension VoiceAgentEngine: AVSpeechSynthesizerDelegate {
    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = false
            self.isAgentSpeakingEvaluation = false
            GameLogger.tts("✅ Síntesis finalizada por completo. Micrófono apagado durante evaluación.")
            self.statusMessage = "Evaluación lista. Toca continuar para avanzar."
            self.onAgentSpeechFinished?()
            // REGLA CRÍTICA: NO reiniciar el micrófono aquí.
            // El micrófono solo debe reactivarse cuando el usuario pulse 'CONTINUAR A LA SIGUIENTE'.
        }
    }
    
    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = false
            self.isAgentSpeakingEvaluation = false
            GameLogger.tts("⏸️ Síntesis cancelada.")
        }
    }
}
