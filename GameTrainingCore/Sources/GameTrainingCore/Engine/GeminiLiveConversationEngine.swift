import Foundation
import AVFoundation

/// Eventos que el motor Live entrega a la capa de presentación.
public enum GeminiLiveEvent: Sendable {
    case setupComplete
    case inputTranscription(String)
    /// Llegó tarde una transcripción que completa el turno anterior del usuario mientras
    /// Arriane ya está respondiendo; se fusiona con su último mensaje, sin crear otro turno.
    case lateInputTranscription(String)
    /// El servidor reenvió una transcripción de usuario duplicada; se descarta el borrador en curso.
    case userTranscriptionDiscarded
    case outputTranscription(String)
    case turnComplete
    case interrupted
    /// El turno del avatar degeneró (bucle de repetición o audio sin transcripción):
    /// se corta y se descarta sin guardar el fragmento corrupto en la transcripción.
    case outputDiscarded(reason: String)
    /// El servidor nunca cerró un turno descartado: el motor ya liberó la supresión
    /// y avisa a la presentación para que pueda reintentar la respuesta.
    case outputTurnReleased
    case arrianeSpeakingChanged(Bool)
    case inputLevel(Float)
    case outputLevel(Float)
    case goAway
    case closed(code: Int, reason: String?)
    case failed(String)
}

/// Permiso de micrófono para la sesión de voz.
public enum LiveAudioPermission {
    /// Devuelve true si la app puede grabar. En iOS pide permiso si aún no se ha concedido.
    public static func requestRecordPermission() async -> Bool {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        switch session.recordPermission {
        case .granted:
            return true
        case .denied:
            return false
        case .undetermined:
            return await withCheckedContinuation { continuation in
                AVAudioApplication.requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            }
        @unknown default:
            return false
        }
        #else
        return true
        #endif
    }
}

// MARK: - Motor Live (WebSocket + audio full-duplex)

/// Motor de conversación en vivo con Gemini Live (`BidiGenerateContent`):
/// - WebSocket nativo con `URLSessionWebSocketTask` y setup con `gemini-live-1`.
/// - Captura de micrófono PCM16 16 kHz mono y reproducción PCM16 24 kHz mono.
/// - Barge-in: al recibir `interrupted` se vacía la cola de reproducción al instante.
/// - Las notas del Director Oculto se inyectan como contexto sin disparar audio.
public final class GeminiLiveConversationEngine: NSObject, @unchecked Sendable {
    public var onEvent: (@Sendable (GeminiLiveEvent) -> Void)?

    private let stateQueue = DispatchQueue(label: "com.gametraining.arriane.live.state")
    private let audioIO = LiveAudioIO()

    private var urlSession: URLSession?
    private var webSocket: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var keepaliveTimer: DispatchSourceTimer?
    private var playbackWatchdogTimer: DispatchSourceTimer?

    private var connectionGeneration = 0
    private var wasSetupComplete = false
    private var isMuted = false
    private var microphoneStreamingEnabled = true
    private var isDisconnecting = false
    private var terminationReported = false
    private var lastAudioSentAt: Double = 0
    private var kickoffText: String?

    // Control de turno y anti-eco (protegido por stateQueue)
    private var modelTurnInProgress = false
    private var playbackActive = false
    private var playbackStartedAt: Double = 0
    private var lastPlaybackProgressAt: Double = 0
    private var micGateUntil: Double = 0
    private var suppressIncomingAudio = false
    private var localBargeInActive = false
    private var micGateLogged = false
    private var receivedAudioChunks = 0
    private var suppressedAudioChunks = 0
    private var sentAudioChunks = 0

    // Deduplicación de turnos de usuario (protegido por stateQueue)
    private var pendingUserText = ""
    private var lastCompletedUserText = ""
    private var lastCompletedUserAt: Double = 0
    private var suppressDuplicateTurn = false
    private var duplicateSuppressDeadline: Double = 0

    // Protección contra deriva de idioma / audio sin transcripción (protegido por stateQueue)
    private var outputTurnStartedAt: Double = 0
    private var lastOutputTranscriptionAt: Double = 0
    private var lastAudibleOutputAt: Double = 0
    private var languageDriftSuppressDeadline: Double = 0
    private var currentOutputTranscription = ""

    /// Margen anti-eco tras terminar un turno: da tiempo a que decaiga la reverberación
    /// del altavoz y evita que un resto de audio dispare un turno fantasma.
    private let postTurnMicHangover: Double = 0.6
    /// Ventana en la que una repetición literal del último turno de usuario se considera duplicado del servidor.
    private let duplicateUserTurnWindow: Double = 20
    /// Si hay audio audible y el servidor no manda transcripción durante este tiempo,
    /// se asume deriva de idioma/sonido anómalo y se corta el turno.
    private let maxUntranscribedOutputGap: Double = 4.0

    public override init() {
        super.init()
        wireAudioCallbacks()
    }

    private func wireAudioCallbacks() {
        audioIO.onInputPCM = { [weak self] data in
            self?.sendAudio(data)
        }
        audioIO.onInputLevel = { [weak self] level in
            self?.emit(.inputLevel(level))
        }
        audioIO.onOutputLevel = { [weak self] level in
            guard let self else { return }
            if level >= 0.08 {
                let now = ProcessInfo.processInfo.systemUptime
                self.stateQueue.sync {
                    if self.playbackActive && self.modelTurnInProgress && !self.suppressIncomingAudio {
                        self.lastAudibleOutputAt = now
                    }
                }
            }
            self.emit(.outputLevel(level))
        }
        audioIO.onPlayingChanged = { [weak self] playing in
            guard let self else { return }
            let now = ProcessInfo.processInfo.systemUptime
            self.stateQueue.sync {
                self.playbackActive = playing
                if playing {
                    self.playbackStartedAt = now
                    self.lastPlaybackProgressAt = now
                } else {
                    // Pequeño margen para que decaiga la reverberación del altavoz antes de abrir el micro.
                    self.micGateUntil = max(self.micGateUntil, now + 0.35)
                }
            }
            self.emit(.arrianeSpeakingChanged(playing))
        }
        audioIO.onPlaybackProgress = { [weak self] in
            guard let self else { return }
            let now = ProcessInfo.processInfo.systemUptime
            self.stateQueue.sync {
                self.lastPlaybackProgressAt = now
            }
        }
    }

    // MARK: API pública

    /// Abre la conexión WebSocket y envía el setup. Al recibir `setupComplete` arranca el audio y el kickoff.
    /// - Parameter streamMicrophone: si es false, el motor solo reproduce la voz de Arriane;
    ///   el micrófono local transcribe a un borrador editable y el usuario decide cuándo enviarlo.
    public func connect(config: GeminiLiveSetupConfig, streamMicrophone: Bool = true) {
        disconnect()

        guard let url = GeminiLiveProtocol.webSocketURL(config: config),
              let setupPayload = GeminiLiveProtocol.setupPayload(config: config) else {
            GameLogger.live("❌ Configuración de Gemini Live inválida (sin URL o sin payload de setup).")
            emit(.failed("La configuración de Gemini Live no es válida."))
            return
        }

        let generation: Int = stateQueue.sync {
            connectionGeneration += 1
            isDisconnecting = false
            terminationReported = false
            wasSetupComplete = false
            isMuted = false
            microphoneStreamingEnabled = streamMicrophone
            lastAudioSentAt = 0
            kickoffText = config.kickoffText
            modelTurnInProgress = false
            playbackActive = false
            micGateUntil = 0
            suppressIncomingAudio = false
            localBargeInActive = false
            micGateLogged = false
            receivedAudioChunks = 0
            suppressedAudioChunks = 0
            sentAudioChunks = 0
            pendingUserText = ""
            lastCompletedUserText = ""
            lastCompletedUserAt = 0
            suppressDuplicateTurn = false
            duplicateSuppressDeadline = 0
            outputTurnStartedAt = 0
            lastOutputTranscriptionAt = 0
            lastAudibleOutputAt = 0
            languageDriftSuppressDeadline = 0
            return connectionGeneration
        }
        GameLogger.live("🔌 Conectando a Gemini Live · gen=\(generation) · modelo=\(config.model) · voz=\(config.voiceName) · idioma=\(config.languageCode) · kickoff=\(config.kickoffText.count) car. · audio=\(config.systemInstruction.count) car. de instrucciones")

        let sessionConfig = URLSessionConfiguration.default
        sessionConfig.timeoutIntervalForRequest = 30
        sessionConfig.waitsForConnectivity = false
        let delegateQueue = OperationQueue()
        delegateQueue.name = "com.gametraining.arriane.live.ws"
        delegateQueue.maxConcurrentOperationCount = 1

        let session = URLSession(configuration: sessionConfig, delegate: self, delegateQueue: delegateQueue)
        let task = session.webSocketTask(with: url)

        stateQueue.sync {
            self.urlSession = session
            self.webSocket = task
        }

        task.resume()
        task.send(.data(setupPayload)) { [weak self] error in
            if let error {
                GameLogger.live("❌ Error enviando setup: \(error.localizedDescription)")
                self?.reportTermination(
                    generation: generation,
                    code: 1006,
                    reason: error.localizedDescription
                )
            } else {
                GameLogger.live("📤 Setup enviado (\(setupPayload.count) bytes).")
            }
        }

        startReceiveLoop(task: task, generation: generation)
        startKeepalive(generation: generation)
        startPlaybackWatchdog(generation: generation)
    }

    /// Engancha un tap de micrófono al motor de audio de la llamada para dictado local.
    /// El handler se invoca en el hilo de audio con cada buffer capturado.
    @discardableResult
    public func startDraftCapture(_ handler: @escaping @Sendable (AVAudioPCMBuffer) -> Void) -> Bool {
        audioIO.startDraftCapture(handler)
    }

    /// Retira el tap de dictado del motor de la llamada.
    public func stopDraftCapture() {
        audioIO.stopDraftCapture()
    }

    /// Envía un texto escrito por el usuario en modo voz (se responde con audio).
    public func sendText(_ text: String) {
        guard let payload = GeminiLiveProtocol.textInputPayload(text) else { return }
        GameLogger.live("⌨️ Texto enviado a Live (\(text.count) car.): \(text)")
        sendData(payload)
    }

    /// Inyecta una nota interna del Director Oculto sin disparar una respuesta inmediata.
    public func sendContextNote(_ note: String) {
        guard let payload = GeminiLiveProtocol.contextPayload(note: note) else { return }
        GameLogger.live("🎬 Nota del Director inyectada en Live: \(note)")
        sendData(payload)
    }

    /// Pide al modelo que regenere su respuesta al último mensaje del usuario después
    /// de descartar un turno corrupto (bucle de repetición o audio sin transcripción).
    public func requestResponseRetry(lastUserMessage: String) {
        guard let payload = GeminiLiveProtocol.retryResponsePayload(lastUserMessage: lastUserMessage) else { return }
        GameLogger.live("🔁 Petición de reintento de respuesta enviada a Live (último mensaje: \(lastUserMessage.count) car.).")
        sendData(payload)
    }

    public func setMuted(_ muted: Bool) {
        stateQueue.sync {
            isMuted = muted
            micGateLogged = false
        }
        GameLogger.live(muted ? "🔇 Micrófono silenciado por el usuario." : "🔊 Micrófono reactivado por el usuario.")
        if muted, let endPayload = GeminiLiveProtocol.audioStreamEndPayload() {
            sendData(endPayload)
        }
        emit(.inputLevel(0))
    }

    /// Interrupción manual (botón "Interrumpir"): vacía la reproducción local al instante,
    /// abre el micrófono y descarta el audio restante del turno antiguo hasta que el servidor
    /// confirme la interrupción o cierre el turno. Evita cortes por eco de la propia voz.
    public func interruptPlayback() {
        let shouldEmit: Bool = stateQueue.sync {
            guard wasSetupComplete, !isDisconnecting, !terminationReported else { return false }
            if modelTurnInProgress {
                suppressIncomingAudio = true
                localBargeInActive = true
            }
            micGateUntil = 0
            micGateLogged = false
            return true
        }
        guard shouldEmit else { return }
        GameLogger.audio("⏹️ Interrupción manual solicitada: vaciando cola de reproducción y abriendo micrófono.")
        audioIO.stopPlayback()
        emit(.interrupted)
    }

    /// Cierre limpio (código 1000). Invalida cualquier callback pendiente de la conexión anterior.
    public func disconnect() {
        let (task, session): (URLSessionWebSocketTask?, URLSession?) = stateQueue.sync {
            connectionGeneration += 1
            isDisconnecting = true
            terminationReported = true
            keepaliveTimer?.cancel()
            keepaliveTimer = nil
            playbackWatchdogTimer?.cancel()
            playbackWatchdogTimer = nil
            let currentTask = webSocket
            let currentSession = urlSession
            webSocket = nil
            urlSession = nil
            wasSetupComplete = false
            isMuted = false
            modelTurnInProgress = false
            playbackActive = false
            micGateUntil = 0
            suppressIncomingAudio = false
            localBargeInActive = false
            micGateLogged = false
            pendingUserText = ""
            lastCompletedUserText = ""
            lastCompletedUserAt = 0
            suppressDuplicateTurn = false
            duplicateSuppressDeadline = 0
            outputTurnStartedAt = 0
            lastOutputTranscriptionAt = 0
            lastAudibleOutputAt = 0
            languageDriftSuppressDeadline = 0
            return (currentTask, currentSession)
        }
        if task != nil {
            GameLogger.live("🔌 Desconectando Gemini Live (cierre limpio).")
        }

        receiveTask?.cancel()
        receiveTask = nil
        audioIO.stop()

        if let task {
            task.cancel(with: .normalClosure, reason: nil)
        }
        session?.finishTasksAndInvalidate()

        emit(.arrianeSpeakingChanged(false))
        emit(.outputLevel(0))
        emit(.inputLevel(0))
    }

    // MARK: - Envío

    private func sendData(_ payload: Data) {
        let (task, generation): (URLSessionWebSocketTask?, Int) = stateQueue.sync {
            (webSocket, connectionGeneration)
        }
        guard let task else { return }
        task.send(.data(payload)) { [weak self] error in
            if let error {
                GameLogger.live("❌ Error enviando mensaje al WebSocket: \(error.localizedDescription)")
                self?.reportTermination(
                    generation: generation,
                    code: 1006,
                    reason: error.localizedDescription
                )
            }
        }
    }

    private func sendAudio(_ pcm: Data) {
        guard microphoneStreamingEnabled else { return }
        guard let payload = GeminiLiveProtocol.audioInputPayload(pcm16: pcm) else { return }
        let (task, generation, shouldSend, gateTransition): (URLSessionWebSocketTask?, Int, Bool, String?) = stateQueue.sync {
            // Anti-eco: mientras Arriane tiene un turno activo no enviamos el micro al servidor,
            // salvo que el usuario haya interrumpido manualmente. Así el VAD del servidor no
            // confunde la voz de Arriane (altavoz → micro) con una interrupción del usuario.
            let now = ProcessInfo.processInfo.systemUptime
            let gatedByModelTurn = (modelTurnInProgress || playbackActive || now < micGateUntil) && !localBargeInActive
            let canSend = wasSetupComplete && !isMuted && !isDisconnecting && !terminationReported && !gatedByModelTurn
            var transition: String?
            if wasSetupComplete && gatedByModelTurn && !micGateLogged {
                micGateLogged = true
                transition = "Arriane está hablando: micrófono en pausa (anti-eco)."
            } else if wasSetupComplete && !gatedByModelTurn && !isMuted && micGateLogged {
                micGateLogged = false
                transition = "Micrófono abierto de nuevo."
            }
            if canSend {
                lastAudioSentAt = ProcessInfo.processInfo.systemUptime
                sentAudioChunks += 1
            }
            return (webSocket, connectionGeneration, canSend, transition)
        }
        if let gateTransition {
            GameLogger.audio("🎙️ \(gateTransition)")
        }
        guard shouldSend, let task else { return }
        task.send(.data(payload)) { [weak self] error in
            if let error {
                GameLogger.live("❌ Error enviando audio al WebSocket: \(error.localizedDescription)")
                self?.reportTermination(
                    generation: generation,
                    code: 1006,
                    reason: error.localizedDescription
                )
            }
        }
    }

    // MARK: - Recepción

    private func startReceiveLoop(task: URLSessionWebSocketTask, generation: Int) {
        receiveTask?.cancel()
        receiveTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let message = try await task.receive()
                    guard let self else { return }
                    let data: Data?
                    switch message {
                    case .data(let payload):
                        data = payload
                    case .string(let text):
                        data = text.data(using: .utf8)
                    @unknown default:
                        data = nil
                    }
                    if let data {
                        self.handleIncoming(data, generation: generation)
                    }
                } catch {
                    if Task.isCancelled { return }
                    guard let self else { return }
                    let nsError = error as NSError
                    if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
                        return
                    }
                    self.reportTermination(
                        generation: generation,
                        code: 1006,
                        reason: error.localizedDescription
                    )
                    return
                }
            }
        }
    }

    private func handleIncoming(_ data: Data, generation: Int) {
        let events = GeminiLiveProtocol.parseServerEvents(data)
        if events.isEmpty {
            let preview = String(data: data.prefix(260), encoding: .utf8) ?? "<binario>"
            GameLogger.live("📡 Mensaje del servidor sin eventos reconocidos (\(data.count) bytes): \(preview)")
        }
        for event in events {
            let isCurrent = stateQueue.sync { generation == connectionGeneration }
            guard isCurrent else { return }

            switch event {
            case .setupComplete:
                var isFirstSetup = false
                stateQueue.sync {
                    if !wasSetupComplete {
                        wasSetupComplete = true
                        isFirstSetup = true
                    }
                }
                guard isFirstSetup else { continue }
                GameLogger.live("✅ setupComplete recibido: iniciando audio y kickoff.")

                // El motor de audio arranca ANTES de notificar setupComplete: el
                // dictado local engancha su tap al motor apenas la sesión queda activa.
                let captureInput = stateQueue.sync { microphoneStreamingEnabled }
                do {
                    try audioIO.start(captureInput: captureInput)
                } catch {
                    GameLogger.audio("❌ No se pudo arrancar AVAudioEngine: \(error.localizedDescription)")
                    reportTermination(
                        generation: generation,
                        code: 1011,
                        reason: "No se pudo activar el audio: \(error.localizedDescription)"
                    )
                    return
                }
                emit(.setupComplete)

                if let kickoff = kickoffText,
                   !kickoff.isEmpty,
                   let payload = GeminiLiveProtocol.textInputPayload(kickoff),
                   let task = stateQueue.sync(execute: { webSocket }) {
                    GameLogger.live("📤 Enviando kickoff a Gemini Live (\(kickoff.count) car.).")
                    task.send(.data(payload)) { [weak self] error in
                        if let error {
                            GameLogger.live("❌ Error enviando kickoff: \(error.localizedDescription)")
                            self?.reportTermination(
                                generation: generation,
                                code: 1006,
                                reason: error.localizedDescription
                            )
                        }
                    }
                }

            case .audio(let pcm):
                let (shouldDrop, chunkIndex, suppressed, isDuplicate): (Bool, Int, Int, Bool) = stateQueue.sync {
                    if suppressIncomingAudio {
                        suppressedAudioChunks += 1
                        return (true, 0, suppressedAudioChunks, suppressDuplicateTurn)
                    }
                    let now = ProcessInfo.processInfo.systemUptime
                    if !modelTurnInProgress {
                        finalizePendingUserText(at: now)
                        beginModelTurn(at: now)
                    }
                    receivedAudioChunks += 1
                    return (false, receivedAudioChunks, suppressedAudioChunks, false)
                }
                if shouldDrop {
                    if isDuplicate {
                        if suppressed == 1 || suppressed % 25 == 0 {
                            GameLogger.live("🔇 Audio de respuesta duplicada descartado (\(suppressed) chunks).")
                        }
                    } else if suppressed == 1 || suppressed % 25 == 0 {
                        GameLogger.live("🧹 Audio antiguo descartado tras interrupción (\(suppressed) chunks).")
                    }
                    continue
                }
                if chunkIndex == 1 || chunkIndex % 100 == 0 {
                    GameLogger.live("🔊 Audio del avatar recibido: chunk #\(chunkIndex) (\(pcm.count) bytes) · turno activo=\(isCurrent).")
                }
                audioIO.enqueuePlayback(pcm)

            case .inputTranscription(let text):
                let now = ProcessInfo.processInfo.systemUptime
                let (shouldEmit, isDuplicate, lateText): (Bool, Bool, String?) = stateQueue.sync {
                    let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !clean.isEmpty else { return (false, false, nil) }

                    // Si ya hay una respuesta en curso, una transcripción entrante es una finalización
                    // tardía del turno anterior (el orden no está garantizado). No debe crear un turno
                    // nuevo, pero sí completar el último turno del usuario que ya se mostró o está en curso.
                    if modelTurnInProgress && !localBargeInActive {
                        let base = pendingUserText.isEmpty ? lastCompletedUserText : pendingUserText
                        let merged = TranscriptionMerger.merge(existing: base, incoming: clean)
                        if pendingUserText.isEmpty {
                            lastCompletedUserText = merged
                        } else {
                            pendingUserText = merged
                        }
                        return (false, false, merged != base ? merged : nil)
                    }

                    let mergedPending = TranscriptionMerger.merge(existing: pendingUserText, incoming: clean)
                    pendingUserText = mergedPending

                    // Gemini Live a veces reenvía la misma transcripción final (o el VAD se dispara con
                    // silencio residual) y contesta dos veces lo mismo. Se descarta el turno y su audio.
                    if now - lastCompletedUserAt <= duplicateUserTurnWindow,
                       ConversationTranscriptSanitizer.isLikelyDuplicateUserTurn(mergedPending, previous: lastCompletedUserText) {
                        suppressIncomingAudio = true
                        suppressDuplicateTurn = true
                        duplicateSuppressDeadline = now + 12
                        modelTurnInProgress = true
                        pendingUserText = ""
                        return (false, true, nil)
                    }
                    return (true, false, nil)
                }
                if isDuplicate {
                    GameLogger.stt("🔁 Transcripción de usuario duplicada detectada y descartada: \(text)")
                    emit(.userTranscriptionDiscarded)
                    continue
                }
                if let lateText, !lateText.isEmpty {
                    GameLogger.stt("🧹 Transcripción de usuario tardía recuperada para el último turno: \(lateText)")
                    emit(.lateInputTranscription(lateText))
                    continue
                }
                guard shouldEmit else {
                    GameLogger.stt("🧹 Transcripción de usuario tardía sin cambios (turno ya en curso): \(text)")
                    continue
                }
                GameLogger.stt("🎤 [usuario crudo] \(text)")
                emit(.inputTranscription(text))

            case .outputTranscription(let text):
                let (shouldDrop, isDuplicate, looped): (Bool, Bool, Bool) = stateQueue.sync {
                    if suppressIncomingAudio { return (true, suppressDuplicateTurn, false) }
                    let now = ProcessInfo.processInfo.systemUptime
                    if !modelTurnInProgress {
                        finalizePendingUserText(at: now)
                        beginModelTurn(at: now)
                    }
                    lastOutputTranscriptionAt = now
                    currentOutputTranscription = TranscriptionMerger.merge(
                        existing: currentOutputTranscription,
                        incoming: text
                    )
                    if ConversationTranscriptSanitizer.hasDegenerateRepetition(currentOutputTranscription) {
                        suppressIncomingAudio = true
                        languageDriftSuppressDeadline = now + 8
                        lastAudibleOutputAt = 0
                        micGateUntil = max(micGateUntil, now + postTurnMicHangover)
                        micGateLogged = false
                        currentOutputTranscription = ""
                        return (true, false, true)
                    }
                    return (false, false, false)
                }
                if looped {
                    GameLogger.audio("🧯 Bucle de generación detectado en la transcripción: cortando y descartando el turno.")
                    audioIO.stopPlayback()
                    emit(.outputDiscarded(reason: "bucle de repetición"))
                    continue
                }
                if shouldDrop {
                    if isDuplicate {
                        GameLogger.stt("🔇 Transcripción de respuesta duplicada descartada: \(text)")
                    } else {
                        GameLogger.stt("🧹 Transcripción del avatar descartada tras interrupción: \(text)")
                    }
                    continue
                }
                GameLogger.stt("🗣️ [Avatar crudo] \(text)")
                emit(.outputTranscription(text))

            case .interrupted:
                let (wasDuplicate, suppressedCount): (Bool, Int) = stateQueue.sync {
                    let now = ProcessInfo.processInfo.systemUptime
                    finalizePendingUserText(at: now)
                    let wasDup = suppressDuplicateTurn
                    modelTurnInProgress = false
                    suppressIncomingAudio = false
                    localBargeInActive = false
                    suppressDuplicateTurn = false
                    duplicateSuppressDeadline = 0
                    resetOutputLanguageGuard()
                    micGateLogged = false
                    micGateUntil = max(micGateUntil, now + postTurnMicHangover)
                    return (wasDup, suppressedAudioChunks)
                }
                if wasDuplicate {
                    GameLogger.live("🔇 Turno duplicado descartado (interrupted, \(suppressedCount) chunks); no se notifica a la UI.")
                    continue
                }
                GameLogger.live("⏹️ El servidor marcó la respuesta como interrumpida (interrupted).")
                audioIO.stopPlayback()
                emit(.interrupted)

            case .turnComplete:
                let (wasDuplicate, suppressedCount): (Bool, Int) = stateQueue.sync {
                    let now = ProcessInfo.processInfo.systemUptime
                    finalizePendingUserText(at: now)
                    let wasDup = suppressDuplicateTurn
                    modelTurnInProgress = false
                    suppressIncomingAudio = false
                    localBargeInActive = false
                    suppressDuplicateTurn = false
                    duplicateSuppressDeadline = 0
                    resetOutputLanguageGuard()
                    micGateLogged = false
                    micGateUntil = max(micGateUntil, now + postTurnMicHangover)
                    return (wasDup, suppressedAudioChunks)
                }
                if wasDuplicate {
                    GameLogger.live("🔇 Turno duplicado descartado por completo (\(suppressedCount) chunks); no se reproduce ni se registra.")
                    continue
                }
                GameLogger.live("✅ turnComplete recibido.")
                emit(.turnComplete)

            case .goAway:
                GameLogger.live("⚠️ goAway recibido del servidor.")
                emit(.goAway)
            }
        }
    }

    /// Guarda el borrador pendiente del usuario como último turno completo.
    /// Debe llamarse con `stateQueue` tomada (desde `handleIncoming` o el watchdog).
    private func finalizePendingUserText(at now: Double) {
        let pending = pendingUserText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pending.isEmpty else { return }
        lastCompletedUserText = pending
        lastCompletedUserAt = now
        pendingUserText = ""
    }

    /// Arranca el seguimiento de un turno de Arriane para detectar audio sin transcripción.
    /// Debe llamarse con `stateQueue` tomada.
    private func beginModelTurn(at now: Double) {
        modelTurnInProgress = true
        outputTurnStartedAt = now
        lastOutputTranscriptionAt = now
        lastAudibleOutputAt = 0
        languageDriftSuppressDeadline = 0
        currentOutputTranscription = ""
    }

    private func resetOutputLanguageGuard() {
        outputTurnStartedAt = 0
        lastOutputTranscriptionAt = 0
        lastAudibleOutputAt = 0
        languageDriftSuppressDeadline = 0
        currentOutputTranscription = ""
    }

    private func reportTermination(generation: Int, code: Int, reason: String?) {
        var wasSetup = false
        var shouldReport = false
        stateQueue.sync {
            guard generation == connectionGeneration, !isDisconnecting, !terminationReported else { return }
            terminationReported = true
            wasSetup = wasSetupComplete
            shouldReport = true
        }
        guard shouldReport else { return }

        GameLogger.live("❌ Conexión Live terminada · code=\(code) · setup=\(wasSetup) · reason=\(reason ?? "ninguno")")
        audioIO.stop()
        stateQueue.sync {
            keepaliveTimer?.cancel()
            keepaliveTimer = nil
            playbackWatchdogTimer?.cancel()
            playbackWatchdogTimer = nil
        }

        if wasSetup {
            emit(.closed(code: code, reason: reason))
        } else {
            emit(.failed(reason ?? "No se pudo conectar con Arriane."))
        }
    }

    // MARK: - Keepalive (la conexión Live cierra tras 120 s sin mensajes del cliente)

    private func startKeepalive(generation: Int) {
        let timer = DispatchSource.makeTimerSource(queue: stateQueue)
        timer.schedule(deadline: .now() + 25, repeating: 25)
        timer.setEventHandler { [weak self] in
            guard let self else { return }
            guard generation == self.connectionGeneration,
                  self.wasSetupComplete,
                  !self.isDisconnecting,
                  !self.terminationReported,
                  let task = self.webSocket else { return }

            let now = ProcessInfo.processInfo.systemUptime
            guard now - self.lastAudioSentAt > 20 else { return }
            self.lastAudioSentAt = now
            GameLogger.live("💓 Keepalive: enviando 0,2 s de silencio al WebSocket.")
            if let payload = GeminiLiveProtocol.audioInputPayload(
                pcm16: GeminiLiveProtocol.silentPCM16(seconds: 0.2)
            ) {
                task.send(.data(payload)) { [weak self] error in
                    if let error {
                        GameLogger.live("❌ Error en keepalive: \(error.localizedDescription)")
                        self?.reportTermination(
                            generation: generation,
                            code: 1006,
                            reason: error.localizedDescription
                        )
                    }
                }
            }
        }
        stateQueue.sync {
            keepaliveTimer?.cancel()
            keepaliveTimer = timer
        }
        timer.resume()
    }

    /// Vigila que la reproducción avance realmente. Si el playerNode deja de consumir buffers
    /// (por ejemplo, por un fallo de audio del sistema), libera la cola y el micrófono para que
    /// la sesión no se quede muda ni bloqueada en modo "Arriane hablando".
    private func startPlaybackWatchdog(generation: Int) {
        let timer = DispatchSource.makeTimerSource(queue: stateQueue)
        timer.schedule(deadline: .now() + 2, repeating: 2)
        timer.setEventHandler { [weak self] in
            guard let self else { return }
            guard generation == self.connectionGeneration,
                  self.wasSetupComplete,
                  !self.isDisconnecting,
                  !self.terminationReported else { return }
            let now = ProcessInfo.processInfo.systemUptime

            // Si se silenció un turno duplicado y el servidor nunca envió turnComplete/interrupted,
            // se libera el micrófono para no dejar la sesión bloqueada.
            if self.suppressDuplicateTurn && now > self.duplicateSuppressDeadline {
                self.suppressDuplicateTurn = false
                self.suppressIncomingAudio = false
                self.modelTurnInProgress = false
                self.duplicateSuppressDeadline = 0
                self.resetOutputLanguageGuard()
                self.micGateUntil = now + self.postTurnMicHangover
                self.micGateLogged = false
                GameLogger.live("⌛️ Turno duplicado sin cierre del servidor: se libera el micrófono.")
            }

            // Si se cortó un turno por deriva de idioma y el servidor no manda cierre,
            // se libera el micrófono pasado un margen.
            if self.suppressIncomingAudio && !self.suppressDuplicateTurn,
               self.languageDriftSuppressDeadline > 0,
               now > self.languageDriftSuppressDeadline {
                self.suppressIncomingAudio = false
                self.modelTurnInProgress = false
                self.resetOutputLanguageGuard()
                self.micGateUntil = now + self.postTurnMicHangover
                self.micGateLogged = false
                GameLogger.live("⌛️ Turno descartado sin cierre del servidor: se libera el micrófono y se avisa para reintentar.")
                self.emit(.outputTurnReleased)
            }

            // Deriva de idioma: audio audible sin transcripción durante demasiado tiempo.
            // Se corta la reproducción y se descarta el resto del turno hasta que el servidor lo cierre.
            if self.modelTurnInProgress && self.playbackActive && !self.suppressIncomingAudio && !self.localBargeInActive,
               ConversationTranscriptSanitizer.shouldAbortUntranscribedAudio(
                   now: now,
                   turnStartedAt: self.outputTurnStartedAt,
                   lastTranscriptionAt: self.lastOutputTranscriptionAt,
                   lastAudibleAt: self.lastAudibleOutputAt,
                   maxUntranscribedGap: self.maxUntranscribedOutputGap
               ) {
                let gap = now - max(self.outputTurnStartedAt, self.lastOutputTranscriptionAt)
                GameLogger.audio(String(format: "🧯 %.1f s de audio audible sin transcripción (posible deriva de idioma): cortando el turno.", gap))
                self.suppressIncomingAudio = true
                self.languageDriftSuppressDeadline = now + 8
                self.micGateUntil = max(self.micGateUntil, now + self.postTurnMicHangover)
                self.micGateLogged = false
                self.lastAudibleOutputAt = 0
                self.currentOutputTranscription = ""
                self.audioIO.stopPlayback()
                self.emit(.outputDiscarded(reason: "audio sin transcripción"))
                return
            }

            guard self.playbackActive else { return }
            let stalledFor = now - max(self.lastPlaybackProgressAt, self.playbackStartedAt)
            guard stalledFor > 5 else { return }
            self.lastPlaybackProgressAt = now
            self.playbackStartedAt = now
            GameLogger.audio(String(format: "⚠️ Reproducción estancada %.1f s sin completar buffers: vaciando cola y liberando micrófono.", stalledFor))
            self.micGateUntil = 0
            self.micGateLogged = false
            self.audioIO.stopPlayback()
        }
        stateQueue.sync {
            playbackWatchdogTimer?.cancel()
            playbackWatchdogTimer = timer
        }
        timer.resume()
    }

    private func emit(_ event: GeminiLiveEvent) {
        onEvent?(event)
    }
}

// MARK: - Delegado de URLSession

extension GeminiLiveConversationEngine: URLSessionWebSocketDelegate {
    public func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
        reason: Data?
    ) {
        let reasonText = reason.flatMap { String(data: $0, encoding: .utf8) }
        let (isCurrent, generation): (Bool, Int) = stateQueue.sync {
            (self.webSocket === webSocketTask, connectionGeneration)
        }
        guard isCurrent else { return }
        GameLogger.live("🔚 WebSocket cerró · code=\(closeCode.rawValue) · reason=\(reasonText ?? "ninguno")")
        reportTermination(generation: generation, code: closeCode.rawValue, reason: reasonText)
    }

    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }
        let (isCurrent, generation): (Bool, Int) = stateQueue.sync {
            (self.urlSession === session, connectionGeneration)
        }
        guard isCurrent else { return }
        reportTermination(generation: generation, code: 1006, reason: error.localizedDescription)
    }
}

// MARK: - Audio bidireccional (captura 16 kHz + reproducción 24 kHz)

/// Gestiona AVAudioEngine: micrófono → PCM16 16 kHz mono y cola de reproducción PCM16 24 kHz mono.
final class LiveAudioIO: @unchecked Sendable {
    var onInputPCM: ((Data) -> Void)?
    var onInputLevel: ((Float) -> Void)?
    var onOutputLevel: ((Float) -> Void)?
    var onPlayingChanged: ((Bool) -> Void)?
    var onPlaybackProgress: (() -> Void)?

    private let audioQueue = DispatchQueue(label: "com.gametraining.arriane.audio")
    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let playbackFormat: AVAudioFormat

    private var converter: AVAudioConverter?
    private var isStarted = false
    private var hasInputTap = false
    private var hasDraftTap = false
    private var pendingPlaybackBuffers = 0
    private var playbackGeneration = 0
    private var lastInputEmit: Double = 0
    private var lastOutputEmit: Double = 0
    private var lastInputLog: Double = 0
    private var lastOutputLog: Double = 0
    private var lastConversionErrorLog: Double = 0

    init() {
        // Formato estándar float32 no entrelazado: el mixer de AVAudioEngine hace la conversión a la salida.
        self.playbackFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: GeminiLiveProtocol.outputSampleRate,
            channels: 1,
            interleaved: false
        )!
    }

    // MARK: Arranque / parada

    func start(captureInput: Bool = true) throws {
        try audioQueue.sync {
            try startLocked(captureInput: captureInput)
        }
    }

    private func startLocked(captureInput: Bool) throws {
        guard !isStarted else { return }

        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetooth])
        try session.setPreferredIOBufferDuration(0.02)
        try session.setActive(true)
        GameLogger.audio("🔈 AVAudioSession activada: playAndRecord/voiceChat · altavoz por defecto · buffer preferido 20 ms.")
        #endif

        // Nota: no activar `setVoiceProcessingEnabled(true)` en el mismo AVAudioEngine que reproduce:
        // en iOS/simulador deja el tap de entrada sin callbacks y el playerNode sin consumir buffers
        // (Arriane no se oye y el micro no registra nada). El eco se evita con el bloqueo anti-eco
        // por turnos del motor + el modo .voiceChat de la sesión.
        let inputNode = engine.inputNode
        var inputFormat: AVAudioFormat?
        var targetFormat: AVAudioFormat?

        if captureInput {
            let format = inputNode.outputFormat(forBus: 0)
            inputFormat = format
            GameLogger.audio("🎙️ Formato de entrada: \(format.sampleRate) Hz · \(format.channelCount) canal(es) · \(String(describing: format.commonFormat)).")
            guard format.sampleRate > 8000, format.channelCount > 0 else {
                GameLogger.audio("❌ Micrófono no disponible (sampleRate=\(format.sampleRate), channels=\(format.channelCount)).")
                throw NSError(
                    domain: "ArrianeAudio",
                    code: -10,
                    userInfo: [NSLocalizedDescriptionKey: "El micrófono no está disponible en este dispositivo."]
                )
            }
            guard let target = AVAudioFormat(
                commonFormat: .pcmFormatInt16,
                sampleRate: GeminiLiveProtocol.inputSampleRate,
                channels: 1,
                interleaved: true
            ), let inputConverter = AVAudioConverter(from: format, to: target) else {
                throw NSError(
                    domain: "ArrianeAudio",
                    code: -11,
                    userInfo: [NSLocalizedDescriptionKey: "No se pudo preparar la conversión de audio."]
                )
            }
            targetFormat = target
            self.converter = inputConverter
        } else {
            self.converter = nil
            GameLogger.audio("🎧 Audio de salida iniciado sin captura de micrófono (borrador editable activado).")
        }

        engine.attach(playerNode)
        engine.connect(playerNode, to: engine.mainMixerNode, format: playbackFormat)

        if captureInput, let inputFormat, let targetFormat {
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
                self?.processInput(buffer: buffer, targetFormat: targetFormat)
            }
            hasInputTap = true
        }

        engine.prepare()
        do {
            try engine.start()
        } catch {
            if hasInputTap {
                inputNode.removeTap(onBus: 0)
                hasInputTap = false
            }
            engine.detach(playerNode)
            self.converter = nil
            throw error
        }

        playerNode.play()
        isStarted = true
        playbackGeneration += 1
        pendingPlaybackBuffers = 0
        GameLogger.audio("▶️ AVAudioEngine iniciado · reproducción \(playbackFormat.sampleRate) Hz mono float32 · captura=\(captureInput ? "sí" : "no").")
    }

    func stop() {
        audioQueue.async { [weak self] in
            guard let self else { return }
            self.playbackGeneration += 1
            self.pendingPlaybackBuffers = 0
            guard self.isStarted else { return }
            self.isStarted = false
            if self.pendingPlaybackBuffers > 0 {
                GameLogger.audio("⏹️ Parando audio con \(self.pendingPlaybackBuffers) buffers pendientes.")
            }
            if self.hasInputTap || self.hasDraftTap {
                self.engine.inputNode.removeTap(onBus: 0)
                self.hasInputTap = false
                self.hasDraftTap = false
            }
            self.playerNode.stop()
            self.engine.stop()
            self.engine.detach(self.playerNode)
            self.converter = nil
            self.onPlayingChanged?(false)
            self.onOutputLevel?(0)
            self.onInputLevel?(0)
        }
    }

    // MARK: Tap de dictado local (modo solo reproducción)

    /// Instala un tap de micrófono sobre el motor ya iniciado sin capturar para Gemini.
    /// Devuelve false si el motor no está iniciado, ya hay un tap, o el formato no es válido.
    func startDraftCapture(_ handler: @escaping @Sendable (AVAudioPCMBuffer) -> Void) -> Bool {
        audioQueue.sync {
            guard isStarted else {
                GameLogger.audio("⚠️ [dictado] No se puede instalar el tap: el motor de audio aún no está iniciado.")
                return false
            }
            guard !hasInputTap, !hasDraftTap else {
                GameLogger.audio("⚠️ [dictado] No se puede instalar el tap: ya existe un tap de entrada activo.")
                return false
            }
            let inputNode = engine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            guard format.sampleRate > 8000, format.channelCount > 0 else {
                GameLogger.audio("❌ [dictado] Formato de entrada inválido para el tap: \(format.sampleRate) Hz · \(format.channelCount) ch.")
                return false
            }
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                handler(buffer)
            }
            hasInputTap = true
            hasDraftTap = true
            GameLogger.audio("🎙️ [dictado] Tap instalado en el motor de la llamada · \(Int(format.sampleRate)) Hz · \(format.channelCount) ch · \(format.commonFormat.rawValue) · interleaved=\(format.isInterleaved) · engineRunning=\(engine.isRunning).")
            return true
        }
    }

    /// Retira el tap de dictado del motor de la llamada.
    func stopDraftCapture() {
        audioQueue.async { [weak self] in
            guard let self, self.hasDraftTap else { return }
            self.engine.inputNode.removeTap(onBus: 0)
            self.hasDraftTap = false
            self.hasInputTap = false
            GameLogger.audio("🎙️ [dictado] Tap retirado del motor de la llamada.")
        }
    }

    /// Vacía la cola de reproducción al instante (barge-in).
    func stopPlayback() {
        audioQueue.async { [weak self] in
            guard let self else { return }
            let pending = self.pendingPlaybackBuffers
            self.playbackGeneration += 1
            self.pendingPlaybackBuffers = 0
            guard self.isStarted else { return }
            if pending > 0 {
                GameLogger.audio("⏹️ Reproducción vaciada: \(pending) buffers descartados (barge-in/interrupción).")
            }
            self.playerNode.stop()
            self.playerNode.play()
            self.onPlayingChanged?(false)
            self.onOutputLevel?(0)
        }
    }

    // MARK: Captura

    private func processInput(buffer: AVAudioPCMBuffer, targetFormat: AVAudioFormat) {
        guard let converter else { return }
        let ratio = targetFormat.sampleRate / max(buffer.format.sampleRate, 1)
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard capacity > 0,
              let output = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else { return }

        var conversionError: NSError?
        var suppliedInput = false
        let status = converter.convert(to: output, error: &conversionError) { _, outStatus in
            if suppliedInput {
                outStatus.pointee = .noDataNow
                return nil
            }
            suppliedInput = true
            outStatus.pointee = .haveData
            return buffer
        }

        guard conversionError == nil,
              status != .error,
              output.frameLength > 0,
              let channel = output.int16ChannelData?[0] else {
            let now = ProcessInfo.processInfo.systemUptime
            if now - lastConversionErrorLog > 5 {
                lastConversionErrorLog = now
                GameLogger.audio("⚠️ Conversión de micro fallida/ vacía · status=\(status.rawValue) · error=\(conversionError?.localizedDescription ?? "ninguno")")
            }
            return
        }

        let frameCount = Int(output.frameLength)
        let data = Data(bytes: channel, count: frameCount * MemoryLayout<Int16>.size)
        onInputPCM?(data)

        var sum: Double = 0
        for index in 0..<frameCount {
            let value = Double(channel[index]) / 32768.0
            sum += value * value
        }
        let rms = sqrt(sum / Double(max(frameCount, 1)))
        let level = Float(min(1.0, rms / 0.08))
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastInputEmit > 0.06 {
            lastInputEmit = now
            onInputLevel?(level)
        }
        if now - lastInputLog > 2 {
            lastInputLog = now
            GameLogger.audio(String(format: "🎚️ Micro rms=%.4f nivel=%.2f · reproduciendo=%@ · buffers=%d", rms, level, pendingPlaybackBuffers > 0 ? "sí" : "no", pendingPlaybackBuffers))
        }
    }

    // MARK: Reproducción

    func enqueuePlayback(_ pcm: Data) {
        audioQueue.async { [weak self] in
            guard let self else { return }
            guard self.isStarted else {
                return
            }
            let frameCount = pcm.count / MemoryLayout<Int16>.size
            guard frameCount > 0,
                  let buffer = AVAudioPCMBuffer(pcmFormat: self.playbackFormat, frameCapacity: AVAudioFrameCount(frameCount)),
                  let destination = buffer.floatChannelData?[0] else { return }
            buffer.frameLength = AVAudioFrameCount(frameCount)

            var sum: Double = 0
            pcm.withUnsafeBytes { raw in
                let samples = raw.bindMemory(to: Int16.self)
                for index in 0..<frameCount {
                    let value = Float(samples[index]) / 32768.0
                    destination[index] = value
                    let asDouble = Double(value)
                    sum += asDouble * asDouble
                }
            }

            let rms = sqrt(sum / Double(frameCount))
            let now = ProcessInfo.processInfo.systemUptime
            if now - self.lastOutputEmit > 0.06 {
                self.lastOutputEmit = now
                self.onOutputLevel?(Float(min(1.0, rms / 0.12)))
            }
            if now - self.lastOutputLog > 2 {
                self.lastOutputLog = now
                GameLogger.audio(String(format: "🔊 Altavoz rms=%.4f · %d frames (%.0f ms) · pendientes=%d", rms, frameCount, Double(frameCount) / self.playbackFormat.sampleRate * 1000, self.pendingPlaybackBuffers))
            }

            let generation = self.playbackGeneration
            self.pendingPlaybackBuffers += 1
            if !self.playerNode.isPlaying {
                self.playerNode.play()
            }
            if self.pendingPlaybackBuffers == 1 {
                GameLogger.audio("▶️ Reproducción de Arriane iniciada (\(frameCount) frames = \(String(format: "%.0f", Double(frameCount) / self.playbackFormat.sampleRate * 1000)) ms) · engine.isRunning=\(self.engine.isRunning) · playerNode.isPlaying=\(self.playerNode.isPlaying)")
                self.onPlayingChanged?(true)
            }

            self.playerNode.scheduleBuffer(
                buffer,
                at: nil,
                options: [],
                completionCallbackType: .dataPlayedBack
            ) { [weak self] _ in
                guard let self else { return }
                self.audioQueue.async {
                    guard self.playbackGeneration == generation else { return }
                    self.pendingPlaybackBuffers = max(0, self.pendingPlaybackBuffers - 1)
                    self.onPlaybackProgress?()
                    if self.pendingPlaybackBuffers == 0 {
                        GameLogger.audio("✅ Cola de reproducción vacía: Arriane ha terminado de sonar.")
                        self.onPlayingChanged?(false)
                        self.onOutputLevel?(0)
                    }
                }
            }
        }
    }
}
