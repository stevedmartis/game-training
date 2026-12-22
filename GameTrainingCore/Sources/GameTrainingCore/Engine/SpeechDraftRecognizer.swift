import Foundation
import AVFoundation
import Combine
#if canImport(Speech)
import Speech
#endif

/// Puente thread-safe entre el tap de audio (hilo de audio) y la petición de reconocimiento.
/// Añade buffers, mide el nivel y registra diagnóstico sin saltar al MainActor por cada buffer.
final class SpeechDictationAudioBridge: @unchecked Sendable {
    let request: SFSpeechAudioBufferRecognitionRequest
    private let sessionTag: String
    private let lock = NSLock()
    private var bufferCount = 0
    private var totalFrames = 0
    private var lastLevelEmit: Double = 0
    private var lastStatsLog: Double = 0
    private var peakLevel: Float = 0
    private var loggedFirstBuffer = false
    private var onLevel: (@Sendable (Float, Date) -> Void)?

    init(request: SFSpeechAudioBufferRecognitionRequest, sessionTag: String) {
        self.request = request
        self.sessionTag = sessionTag
    }

    func setLevelHandler(_ handler: (@Sendable (Float, Date) -> Void)?) {
        lock.lock()
        onLevel = handler
        lock.unlock()
    }

    var receivedBuffers: Int {
        lock.lock()
        defer { lock.unlock() }
        return bufferCount
    }

    func consume(_ buffer: AVAudioPCMBuffer) {
        // `append` es seguro desde el hilo de audio del tap.
        request.append(buffer)
        let frames = Int(buffer.frameLength)
        let rms = Self.rms(of: buffer)
        let level = Self.normalizedLevel(rms: rms)
        let now = ProcessInfo.processInfo.systemUptime

        var shouldLogFirst = false
        var firstFormat = ""
        var statsLog: String?
        var levelToEmit: Float?
        var emitHandler: (@Sendable (Float, Date) -> Void)?

        lock.lock()
        bufferCount += 1
        totalFrames += frames
        if level > peakLevel { peakLevel = level }
        if !loggedFirstBuffer {
            loggedFirstBuffer = true
            shouldLogFirst = true
            firstFormat = "\(Int(buffer.format.sampleRate)) Hz · \(buffer.format.channelCount) ch · frames=\(frames) · commonFormat=\(buffer.format.commonFormat.rawValue) · interleaved=\(buffer.format.isInterleaved)"
        }
        if now - lastStatsLog >= 1.0 {
            lastStatsLog = now
            statsLog = String(
                format: "🎚️ [dictado %@] buffers=%d frames=%d · rms=%.4f · nivel=%.2f · pico=%.2f",
                sessionTag, bufferCount, totalFrames, rms, level, peakLevel
            )
            peakLevel = 0
        }
        if now - lastLevelEmit >= 0.06 {
            lastLevelEmit = now
            levelToEmit = level
            emitHandler = onLevel
        }
        lock.unlock()

        if shouldLogFirst {
            GameLogger.stt("🎚️ [dictado \(sessionTag)] Primer buffer recibido: \(firstFormat) · rms=\(String(format: "%.4f", rms))")
        }
        if let statsLog {
            GameLogger.stt(statsLog)
        }
        if let levelToEmit, let emitHandler {
            emitHandler(levelToEmit, Date())
        }
    }

    static func rms(of buffer: AVAudioPCMBuffer) -> Float {
        let count = Int(buffer.frameLength)
        guard count > 0 else { return 0 }
        if let data = buffer.floatChannelData?[0] {
            var sum: Float = 0
            for index in 0..<count {
                let value = data[index]
                sum += value * value
            }
            return sqrt(sum / Float(count))
        }
        if let data = buffer.int16ChannelData?[0] {
            var sum: Double = 0
            for index in 0..<count {
                let value = Double(data[index]) / 32768.0
                sum += value * value
            }
            return Float(sqrt(sum / Double(count)))
        }
        if let data = buffer.int32ChannelData?[0] {
            var sum: Double = 0
            for index in 0..<count {
                let value = Double(data[index]) / 2147483648.0
                sum += value * value
            }
            return Float(sqrt(sum / Double(count)))
        }
        return 0
    }

    static func normalizedLevel(rms: Float) -> Float {
        min(1, max(0, rms / 0.06))
    }
}

/// Reconocimiento de voz local para el composer de Arriane.
///
/// Captura el micrófono y transcribe en tiempo real a un borrador editable; nunca
/// envía el mensaje a Gemini. El usuario revisa/corrige el texto en el campo de
/// entrada y pulsa enviar cuando quiere. Se detiene solo tras un silencio breve.
///
/// En la llamada de voz usa el mismo `AVAudioEngine` que reproduce a Arriane
/// (`externalCaptureStarter` / `externalCaptureStopper`): un único motor evita
/// conflictos de formato/sesión del segundo motor y entrega buffers estables
/// durante toda la frase. Si no hay motor externo (o no entrega buffers), usa
/// su propio motor como respaldo.
@MainActor
public final class SpeechDraftRecognizer: ObservableObject {
    /// Vocabulario frecuente del entrenamiento para sesgar el reconocedor hacia
    /// términos que el dictado en español suele confundir (p. ej. extensiones).
    public static let contextualStrings: [String] = [
        "Arriane", "extensiones", "extensión", "Instagram", "WhatsApp",
        "café", "cita", "citas", "moto", "wheelie", "Chispa", "Conexión"
    ]

    @Published public private(set) var isListening: Bool = false
    @Published public private(set) var transcript: String = ""
    @Published public private(set) var audioLevel: Float = 0

    /// True mientras haya una ronda abierta (grabando o esperando el resultado final),
    /// para que una edición manual pueda cerrarla y evitar que llegue texto tardío.
    public private(set) var isSessionOpen: Bool = false
    public var hasOpenSession: Bool { isSessionOpen }

    /// Texto completo del borrador (base existente + lo dictado en esta ronda).
    public var onTranscript: ((String) -> Void)?
    public var onListeningChanged: ((Bool) -> Void)?
    public var onLevel: ((Float) -> Void)?
    public var onError: ((String) -> Void)?

    /// Engancha la captura al motor de audio de la llamada (modo solo reproducción).
    /// Debe devolver true si instaló el tap; recibe el handler que consume cada buffer.
    public var externalCaptureStarter: ((@escaping @Sendable (AVAudioPCMBuffer) -> Void) -> Bool)?
    /// Retira el tap del motor de la llamada.
    public var externalCaptureStopper: (() -> Void)?

    private let audioEngine = AVAudioEngine()
    #if canImport(Speech)
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    #endif

    private var bridge: SpeechDictationAudioBridge?
    private var usingExternalCapture = false
    private var baseText: String = ""
    private var latestDictated: String = ""
    private var sessionID = UUID()
    private var activeTag: String = ""
    private var durationTask: Task<Void, Never>?
    private var finishTask: Task<Void, Never>?
    private var captureCheckTask: Task<Void, Never>?
    private var hasInputTap = false
    private var roundProducedText = false
    private var startedAt = Date()

    /// Duración máxima de una ronda de dictado antes de rotarla. El dictado ya no
    /// se corta por silencios: mientras el usuario esté en su turno sigue escuchando
    /// y, al llegar al máximo, el ViewModel encadena una ronda nueva con el borrador.
    public var maxDuration: TimeInterval = 60
    /// Se invoca cuando una ronda se cierra de verdad (resultado final, ventana
    /// final agotada o error del reconocedor). `producedText` indica si en esa ronda
    /// apareció texto nuevo; el ViewModel decide si reanuda o reintenta.
    public var onRoundClosed: ((String, Bool) -> Void)?

    public init() {}

    /// Pide permiso de reconocimiento de voz (el micrófono se pide aparte).
    public static func requestSpeechPermission() async -> Bool {
        #if canImport(Speech)
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
        #else
        return false
        #endif
    }

    /// Arranca una ronda de dictado. `existingText` se conserva como prefijo y lo
    /// dictado se fusiona con él. Los resultados parciales se notifican por `onTranscript`.
    public func start(localeIdentifiers: [String], existingText: String = "") {
        guard !isListening else { return }
        #if canImport(Speech)
        cancelPendingFinish()
        cancelCaptureCheck()
        cancelRecognitionTask()
        if usingExternalCapture {
            externalCaptureStopper?()
            usingExternalCapture = false
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        bridge?.setLevelHandler(nil)
        bridge = nil
        isSessionOpen = false

        baseText = existingText.trimmingCharacters(in: .whitespacesAndNewlines)
        latestDictated = ""
        transcript = baseText
        roundProducedText = false
        startedAt = Date()
        let id = UUID()
        sessionID = id
        activeTag = String(id.uuidString.prefix(6))
        let tag = activeTag

        guard let recognizer = Self.makeRecognizer(localeIdentifiers: localeIdentifiers) else {
            GameLogger.stt("❌ [dictado \(tag)] Ningún SFSpeechRecognizer disponible para locales=\(localeIdentifiers.joined(separator: ",")).")
            onError?("El reconocimiento de voz no está disponible en este dispositivo. Puedes escribir tu mensaje.")
            return
        }
        guard recognizer.isAvailable else {
            GameLogger.stt("❌ [dictado \(tag)] SFSpeechRecognizer no disponible ahora mismo (locale=\(recognizer.locale.identifier)).")
            onError?("El reconocimiento de voz no está disponible ahora mismo. Puedes escribir tu mensaje.")
            return
        }
        speechRecognizer = recognizer

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.contextualStrings = Self.contextualStrings
        if #available(iOS 16.0, macOS 13.0, *) {
            request.addsPunctuation = true
        }
        // Se permite el reconocimiento en servidor de Apple para priorizar precisión;
        // el texto sigue siendo solo un borrador local hasta que el usuario envía.
        request.requiresOnDeviceRecognition = false
        recognitionRequest = request

        let bridge = SpeechDictationAudioBridge(request: request, sessionTag: tag)
        bridge.setLevelHandler { [weak self] level, date in
            Task { @MainActor [weak self] in
                self?.handleAudioLevel(level, at: date)
            }
        }
        self.bridge = bridge

        GameLogger.stt("🎙️ [dictado \(tag)] Inicio · locales=\(localeIdentifiers.joined(separator: ",")) → elegido=\(recognizer.locale.identifier) · onDeviceSoportado=\(recognizer.supportsOnDeviceRecognition) · borradorBase=\(baseText.count) car. · máximo=\(Int(maxDuration))s · escucha continua")

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            var message: String?
            if let error {
                let nsError = error as NSError
                message = "\(nsError.domain) (\(nsError.code)): \(error.localizedDescription)"
            }
            Task { @MainActor [weak self] in
                self?.handleRecognitionUpdate(
                    sessionID: id,
                    tag: tag,
                    text: text,
                    isFinal: isFinal,
                    errorMessage: message
                )
            }
        }

        let handler: @Sendable (AVAudioPCMBuffer) -> Void = { [bridge] buffer in
            bridge.consume(buffer)
        }
        var captureStarted = false
        if let starter = externalCaptureStarter, starter(handler) {
            usingExternalCapture = true
            captureStarted = true
            GameLogger.stt("🎙️ [dictado \(tag)] Captura enganchada al motor de la llamada (un solo AVAudioEngine).")
            captureCheckTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard !Task.isCancelled, let self, self.isListening, self.sessionID == id, self.usingExternalCapture else { return }
                guard bridge.receivedBuffers == 0 else { return }
                GameLogger.stt("⚠️ [dictado \(tag)] El tap del motor no entregó buffers en 1.5 s; arrancando captura propia de respaldo.")
                self.usingExternalCapture = false
                self.externalCaptureStopper?()
                do {
                    try self.startOwnAudioEngine(bridge: bridge, tag: tag)
                } catch {
                    GameLogger.stt("❌ [dictado \(tag)] Tampoco se pudo iniciar el motor propio: \(error.localizedDescription)")
                    self.failCapture(tag: tag, message: "No se pudo activar el micrófono para transcribir. Puedes escribir tu mensaje.")
                }
            }
        } else {
            do {
                try startOwnAudioEngine(bridge: bridge, tag: tag)
                captureStarted = true
            } catch {
                GameLogger.stt("❌ [dictado \(tag)] No se pudo iniciar el micrófono del dictado: \(error.localizedDescription)")
            }
        }

        guard captureStarted else {
            failCapture(tag: tag, message: "No se pudo activar el micrófono para transcribir. Puedes escribir tu mensaje.")
            return
        }

        isSessionOpen = true
        isListening = true
        onListeningChanged?(true)

        let started = id
        durationTask?.cancel()
        durationTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 250_000_000)
                guard !Task.isCancelled, let self, self.isListening, self.sessionID == started else { return }
                if Date().timeIntervalSince(self.startedAt) >= self.maxDuration {
                    self.finishListening(reason: "duración máxima")
                    return
                }
            }
        }
        #else
        onError?("El reconocimiento de voz no está disponible. Puedes escribir tu mensaje.")
        #endif
    }

    /// Cierra la ronda de dictado conservando el texto transcrito en el borrador.
    public func finishListening() {
        finishListening(reason: "manual")
    }

    private func finishListening(reason: String) {
        guard isListening else { return }
        #if canImport(Speech)
        isListening = false
        durationTask?.cancel()
        durationTask = nil
        cancelCaptureCheck()
        audioLevel = 0
        onLevel?(0)
        stopAudioCapture()
        recognitionRequest?.endAudio()
        onListeningChanged?(false)
        let elapsed = Date().timeIntervalSince(startedAt)
        GameLogger.stt("🛑 [dictado \(activeTag)] Detenido (\(reason)) tras \(String(format: "%.1f", elapsed)) s · borrador=\(transcript.count) car.: \(transcript)")

        // Deja una ventana breve para recibir el resultado final del reconocedor
        // antes de cancelar la tarea; si llega, enriquece el borrador. Al cerrarse
        // la ronda se avisa al ViewModel para que decida si encadena otra.
        let id = sessionID
        let tag = activeTag
        finishTask?.cancel()
        finishTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled, let self, self.sessionID == id, !self.isListening else { return }
            if self.isSessionOpen {
                GameLogger.stt("⌛️ [dictado \(tag)] Ventana de resultado final agotada; se cierra la ronda.")
            }
            self.closeOpenSession(tag: tag, reason: "timeout")
        }
        #endif
    }

    /// Detiene todo y limpia tareas pendientes (no notifica el borrador).
    public func cancel() {
        #if canImport(Speech)
        if isListening || isSessionOpen || usingExternalCapture || hasInputTap {
            GameLogger.stt("🧹 [dictado \(activeTag)] Cancelado (borrador conservado fuera del reconocedor).")
        }
        sessionID = UUID()
        isListening = false
        isSessionOpen = false
        roundProducedText = false
        durationTask?.cancel()
        durationTask = nil
        cancelPendingFinish()
        cancelCaptureCheck()
        audioLevel = 0
        stopAudioCapture()
        recognitionRequest?.endAudio()
        cancelRecognitionTask()
        recognitionRequest = nil
        speechRecognizer = nil
        bridge?.setLevelHandler(nil)
        bridge = nil
        #endif
    }

    // MARK: - Audio

    #if canImport(Speech)
    private static func makeRecognizer(localeIdentifiers: [String]) -> SFSpeechRecognizer? {
        let supported = SFSpeechRecognizer.supportedLocales().map(\.identifier)
        for identifier in localeIdentifiers {
            let match = supported.first { $0.caseInsensitiveCompare(identifier) == .orderedSame }
                ?? supported.first { $0.lowercased().hasPrefix(identifier.lowercased()) }
            let candidate = match ?? identifier
            if let recognizer = SFSpeechRecognizer(locale: Locale(identifier: candidate)) {
                return recognizer
            }
        }
        return localeIdentifiers.compactMap { SFSpeechRecognizer(locale: Locale(identifier: $0)) }.first
    }

    /// Motor propio de respaldo: solo se usa si no hay motor de llamada o su tap no entrega buffers.
    private func startOwnAudioEngine(bridge: SpeechDictationAudioBridge, tag: String) throws {
        if hasInputTap {
            audioEngine.inputNode.removeTap(onBus: 0)
            hasInputTap = false
        }
        audioEngine.stop()
        audioEngine.reset()

        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(true)
        let sessionRate = session.sampleRate
        let category = session.category.rawValue
        let mode = session.mode.rawValue
        #else
        let sessionRate: Double = 44_100
        let category = "n/a"
        let mode = "n/a"
        #endif

        let inputNode = audioEngine.inputNode
        var format = inputNode.outputFormat(forBus: 0)
        let rawRate = format.sampleRate
        let rawChannels = format.channelCount
        if format.sampleRate <= 0 || format.channelCount <= 0 {
            let rate = sessionRate > 0 ? sessionRate : 44100.0
            if let valid = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) {
                format = valid
            }
        }
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw NSError(
                domain: "SpeechDraftRecognizer",
                code: -20,
                userInfo: [NSLocalizedDescriptionKey: "El micrófono no está disponible."]
            )
        }

        GameLogger.stt("🎚️ [dictado \(tag)] Motor propio · sesión=\(category)/\(mode) \(Int(sessionRate)) Hz · inputNode=\(Int(rawRate)) Hz/\(rawChannels) ch → tap \(Int(format.sampleRate)) Hz/\(format.channelCount) ch/\(format.commonFormat.rawValue)")

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            bridge.consume(buffer)
        }
        hasInputTap = true
        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            hasInputTap = false
            throw error
        }
    }

    private func stopOwnAudioCapture() {
        if hasInputTap {
            audioEngine.inputNode.removeTap(onBus: 0)
            hasInputTap = false
        }
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.reset()
    }

    private func stopAudioCapture() {
        cancelCaptureCheck()
        if usingExternalCapture {
            externalCaptureStopper?()
            usingExternalCapture = false
        }
        stopOwnAudioCapture()
    }

    private func failCapture(tag: String, message: String) {
        cancelCaptureCheck()
        if usingExternalCapture {
            externalCaptureStopper?()
            usingExternalCapture = false
        }
        stopOwnAudioCapture()
        isListening = false
        isSessionOpen = false
        roundProducedText = false
        durationTask?.cancel()
        durationTask = nil
        onLevel?(0)
        onListeningChanged?(false)
        cancelPendingFinish()
        bridge?.setLevelHandler(nil)
        bridge = nil
        cancelRecognitionTask()
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        speechRecognizer = nil
        GameLogger.stt("❌ [dictado \(tag)] Captura fallida: \(message)")
        onError?(message)
    }

    private func cancelRecognitionTask() {
        recognitionTask?.cancel()
        recognitionTask = nil
    }

    private func cancelPendingFinish() {
        finishTask?.cancel()
        finishTask = nil
    }

    private func cancelCaptureCheck() {
        captureCheckTask?.cancel()
        captureCheckTask = nil
    }

    private func handleAudioLevel(_ level: Float, at date: Date) {
        _ = date
        guard isListening else { return }
        audioLevel = level
        onLevel?(level)
    }

    /// Limpia la tarea/request de una ronda que ya terminó y avisa al ViewModel
    /// una sola vez. No avisa si la ronda se canceló explícitamente (`cancel()`).
    private func closeOpenSession(tag: String, reason: String) {
        let wasOpen = isSessionOpen
        cancelPendingFinish()
        cancelRecognitionTask()
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        speechRecognizer = nil
        isSessionOpen = false
        bridge?.setLevelHandler(nil)
        bridge = nil
        guard wasOpen else { return }
        let progress = roundProducedText
        GameLogger.stt("🏁 [dictado \(tag)] Ronda cerrada (\(reason)) · textoNuevo=\(progress ? "sí" : "no") · borrador=\(transcript.count) car.")
        onRoundClosed?(reason, progress)
    }

    private func closeAfterRecognizerErrorWhileListening(tag: String, elapsed: TimeInterval, message: String) {
        isListening = false
        durationTask?.cancel()
        durationTask = nil
        cancelCaptureCheck()
        audioLevel = 0
        onLevel?(0)
        stopAudioCapture()
        recognitionRequest?.endAudio()
        onListeningChanged?(false)
        GameLogger.stt("⚠️ [dictado \(tag)] El reconocedor cerró la ronda a los \(String(format: "%.1f", elapsed)) s · textoNuevo=\(roundProducedText ? "sí" : "no"): \(message)")
        closeOpenSession(tag: tag, reason: "error")
    }

    private func handleRecognitionUpdate(
        sessionID id: UUID,
        tag: String,
        text: String?,
        isFinal: Bool,
        errorMessage: String?
    ) {
        guard id == sessionID else {
            GameLogger.stt("🧹 [dictado \(tag)] Resultado ignorado: pertenece a una ronda anterior.")
            return
        }

        let now = Date()
        let elapsed = now.timeIntervalSince(startedAt)

        if let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if text != latestDictated {
                latestDictated = text
                let merged = TranscriptionMerger.merge(
                    existing: baseText,
                    incoming: text,
                    separateWords: true
                )
                if merged != transcript {
                    transcript = merged
                    roundProducedText = true
                    GameLogger.stt("📝 [dictado \(tag)] Parcial \(String(format: "%.1f", elapsed)) s (\(text.count) car.): \(text)")
                    onTranscript?(merged)
                }
            }
        }

        if let errorMessage {
            if isListening {
                closeAfterRecognizerErrorWhileListening(tag: tag, elapsed: elapsed, message: errorMessage)
            } else if isSessionOpen {
                // Error durante la ventana de resultado final tras un `endAudio`.
                GameLogger.stt("⚠️ [dictado \(tag)] Error/cierre tras endAudio a los \(String(format: "%.1f", elapsed)) s · texto=\(transcript.count) car. · \(errorMessage)")
                closeOpenSession(tag: tag, reason: "error")
            } else {
                GameLogger.stt("⚠️ [dictado \(tag)] Error tardío ignorado a los \(String(format: "%.1f", elapsed)) s · \(errorMessage)")
            }
            return
        }

        if isFinal {
            GameLogger.stt("✅ [dictado \(tag)] Resultado final a los \(String(format: "%.1f", elapsed)) s · \(transcript.count) car.")
            if isListening {
                // La ronda se cerró sola con el resultado final: no hace falta
                // esperar la ventana de 1.2 s, se limpia captura y sesión ya mismo.
                isListening = false
                durationTask?.cancel()
                durationTask = nil
                cancelCaptureCheck()
                audioLevel = 0
                onLevel?(0)
                stopAudioCapture()
                recognitionRequest?.endAudio()
                onListeningChanged?(false)
            }
            closeOpenSession(tag: tag, reason: "final")
        }
    }
    #endif
}
