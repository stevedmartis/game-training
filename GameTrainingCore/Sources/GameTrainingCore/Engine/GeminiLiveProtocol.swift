import Foundation

/// Configuración completa de una sesión de voz con Gemini Live.
/// Separada del motor para poder construir y testear los payloads sin abrir red ni audio.
public struct GeminiLiveSetupConfig: Sendable, Equatable {
    public var apiKey: String
    /// Token efímero opcional (para producción con backend). Si existe, se envía como access_token.
    public var accessToken: String?
    public var model: String
    public var voiceName: String
    public var languageCode: String
    public var systemInstruction: String
    public var kickoffText: String
    public var endpoint: String

    public init(
        apiKey: String,
        accessToken: String? = nil,
        model: String = ArrianePersona.defaultLiveModel,
        voiceName: String = ArrianePersona.defaultVoiceName,
        languageCode: String = ArrianePersona.languageCode,
        systemInstruction: String,
        kickoffText: String,
        endpoint: String = GeminiLiveProtocol.defaultEndpoint
    ) {
        self.apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.accessToken = accessToken?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.model = model
        // Ningún avatar puede sonar con voz masculina: si llega un nombre masculino
        // o desconocido se resuelve a una voz femenina válida.
        self.voiceName = AvatarVoice.isFemale(voiceName)
            ? voiceName
            : AvatarVoice.femaleVoice(forKey: voiceName)
        self.languageCode = languageCode
        self.systemInstruction = systemInstruction
        self.kickoffText = kickoffText
        self.endpoint = endpoint
    }

    /// Configuración lista para usar con la persona de Arriane y el estado de la sesión.
    public init(
        apiKey: String,
        mode: ConversationMode,
        difficulty: ConversationDifficulty,
        energy: ArrianeEnergy = .ironicaEsceptica,
        scenario: ConversationScenario = .temaLibre,
        register: ConversationRegister = .neutroLatino,
        memory: ArrianeMemory = .empty,
        avatar: AvatarProfile = AvatarCatalog.arriane,
        model: String = ArrianePersona.defaultLiveModel,
        voiceName: String? = nil,
        languageCode: String = ArrianePersona.languageCode,
        endpoint: String = GeminiLiveProtocol.defaultEndpoint
    ) {
        self.init(
            apiKey: apiKey,
            model: model,
            voiceName: voiceName ?? avatar.voiceName,
            languageCode: languageCode,
            systemInstruction: ArrianePersona.systemInstruction(
                mode: mode,
                difficulty: difficulty,
                memory: memory,
                energy: energy,
                scenario: scenario,
                register: register,
                avatar: avatar
            ),
            kickoffText: ArrianePersona.userSpeaksFirst(memory: memory)
                ? ""
                : ArrianePersona.kickoffInstruction(
                    mode: mode,
                    difficulty: difficulty,
                    energy: energy,
                    scenario: scenario,
                    register: register,
                    avatar: avatar
                ),
            endpoint: endpoint
        )
    }

    /// Cadena de modelo con el prefijo que espera la API.
    public var apiModelName: String {
        let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.hasPrefix("models/") ? trimmed : "models/\(trimmed)"
    }
}

/// Eventos que llegan desde el servidor de Gemini Live ya interpretados.
public enum GeminiLiveServerEvent: Equatable, Sendable {
    case setupComplete
    case audio(Data)
    case inputTranscription(String)
    case outputTranscription(String)
    case interrupted
    case turnComplete
    case goAway
}

/// Protocolo BidiGenerateContent de Gemini Live: construcción de payloads y parseo de respuestas.
/// Sin dependencias de red ni de AVFoundation para poder testearse en cualquier plataforma.
public enum GeminiLiveProtocol {
    public static let defaultEndpoint = "wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent"
    public static let inputAudioMimeType = "audio/pcm;rate=16000"
    public static let outputAudioMimeType = "audio/pcm;rate=24000"
    public static let inputSampleRate: Double = 16000
    public static let outputSampleRate: Double = 24000

    /// VAD del servidor: paciencia para pausas naturales a mitad de frase.
    /// Con `silenceDurationMs` alto y sensibilidad de fin baja, Gemini no da por terminado
    /// el turno del usuario en cuanto hace una pausa breve para pensar.
    public static let vadPrefixPaddingMs = 240
    public static let vadSilenceDurationMs = 1300

    // MARK: - URL

    /// Construye la URL del WebSocket. Si hay accessToken efímero se usa en lugar de la API key.
    public static func webSocketURL(config: GeminiLiveSetupConfig) -> URL? {
        guard var components = URLComponents(string: config.endpoint) else { return nil }
        var items = components.queryItems ?? []
        if let token = config.accessToken, !token.isEmpty {
            items.append(URLQueryItem(name: "access_token", value: token))
        } else if !config.apiKey.isEmpty {
            items.append(URLQueryItem(name: "key", value: config.apiKey))
        } else {
            return nil
        }
        components.queryItems = items
        return components.url
    }

    // MARK: - Payloads salientes

    public static func setupPayload(config: GeminiLiveSetupConfig) -> Data? {
        let setup: [String: Any] = [
            "model": config.apiModelName,
            "generationConfig": [
                "responseModalities": ["AUDIO"],
                "speechConfig": [
                    "languageCode": config.languageCode,
                    "voiceConfig": [
                        "prebuiltVoiceConfig": [
                            "voiceName": config.voiceName
                        ]
                    ]
                ]
            ],
            "systemInstruction": [
                "parts": [
                    ["text": config.systemInstruction]
                ]
            ],
            "inputAudioTranscription": [:],
            "outputAudioTranscription": [:],
            "realtimeInputConfig": [
                "automaticActivityDetection": [
                    "disabled": false,
                    "startOfSpeechSensitivity": "START_SENSITIVITY_HIGH",
                    "endOfSpeechSensitivity": "END_SENSITIVITY_LOW",
                    "prefixPaddingMs": vadPrefixPaddingMs,
                    "silenceDurationMs": vadSilenceDurationMs
                ]
            ]
        ]
        return try? JSONSerialization.data(withJSONObject: ["setup": setup])
    }

    /// Envía audio PCM16 mono 16 kHz en base64 como realtimeInput.
    public static func audioInputPayload(pcm16: Data) -> Data? {
        guard !pcm16.isEmpty else { return nil }
        let body: [String: Any] = [
            "realtimeInput": [
                "audio": [
                    "data": pcm16.base64EncodedString(),
                    "mimeType": inputAudioMimeType
                ]
            ]
        ]
        return try? JSONSerialization.data(withJSONObject: body)
    }

    /// Texto en tiempo real (usado para kickoff o entradas escritas en modo voz).
    public static func textInputPayload(_ text: String) -> Data? {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let body: [String: Any] = [
            "realtimeInput": [
                "text": clean
            ]
        ]
        return try? JSONSerialization.data(withJSONObject: body)
    }

    /// Contexto oculto (notas del Director Oculto): se envía como turno de cliente sin cerrar turno,
    /// para que el modelo lo tenga en cuenta en su siguiente intervención sin disparar una respuesta inmediata.
    public static func contextPayload(note: String) -> Data? {
        let clean = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let body: [String: Any] = [
            "clientContent": [
                "turns": [
                    [
                        "role": "user",
                        "parts": [
                            ["text": clean]
                        ]
                    ]
                ],
                "turnComplete": false
            ]
        ]
        return try? JSONSerialization.data(withJSONObject: body)
    }

    /// Pide al modelo que regenere su última respuesta después de descartar un turno
    /// corrupto. Usa `clientContent` con `turnComplete: true` para disparar una respuesta
    /// nueva sin mostrarlo como mensaje escrito por el usuario en la transcripción.
    public static func retryResponsePayload(lastUserMessage: String) -> Data? {
        let clean = lastUserMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        let quoted = clean.isEmpty
            ? ""
            : " Último mensaje del usuario: «\(String(clean.prefix(280)))»."
        let instruction = "INSTRUCCIÓN INTERNA (no la menciones ni la expliques): Tu respuesta anterior se cortó y se descartó por una repetición o un fallo de audio. Responde ahora de nuevo al último mensaje del usuario, en español, en una o dos frases naturales, sin repetirte ni saludar de nuevo.\(quoted)"
        let body: [String: Any] = [
            "clientContent": [
                "turns": [
                    [
                        "role": "user",
                        "parts": [
                            ["text": instruction]
                        ]
                    ]
                ],
                "turnComplete": true
            ]
        ]
        return try? JSONSerialization.data(withJSONObject: body)
    }

    /// Marca el final del flujo de audio actual (al silenciar el micro).
    public static func audioStreamEndPayload() -> Data? {
        let body: [String: Any] = [
            "realtimeInput": [
                "audioStreamEnd": true
            ]
        ]
        return try? JSONSerialization.data(withJSONObject: body)
    }

    /// Silencio PCM16 de 16 kHz (por defecto 0,2 s) para mantener viva la conexión en pausas largas.
    public static func silentPCM16(seconds: Double = 0.2) -> Data {
        let sampleCount = max(1, Int(inputSampleRate * seconds))
        return Data(count: sampleCount * MemoryLayout<Int16>.size)
    }

    // MARK: - Parseo de mensajes entrantes

    public static func parseServerEvents(_ data: Data) -> [GeminiLiveServerEvent] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }
        var events: [GeminiLiveServerEvent] = []

        if json["setupComplete"] != nil {
            events.append(.setupComplete)
        }
        if json["goAway"] != nil {
            events.append(.goAway)
        }

        if let serverContent = json["serverContent"] as? [String: Any] {
            if let interrupted = serverContent["interrupted"] as? Bool, interrupted {
                events.append(.interrupted)
            }
            if let inputText = extractText(serverContent["inputTranscription"]), !inputText.isEmpty {
                events.append(.inputTranscription(inputText))
            }
            if let outputText = extractText(serverContent["outputTranscription"]), !outputText.isEmpty {
                events.append(.outputTranscription(outputText))
            }
            if let modelTurn = serverContent["modelTurn"] as? [String: Any],
               let parts = modelTurn["parts"] as? [[String: Any]] {
                for part in parts {
                    guard let inlineData = part["inlineData"] as? [String: Any],
                          let base64 = inlineData["data"] as? String,
                          let pcm = Data(base64Encoded: base64),
                          !pcm.isEmpty else { continue }
                    events.append(.audio(pcm))
                }
            }
            if let turnComplete = serverContent["turnComplete"] as? Bool, turnComplete {
                events.append(.turnComplete)
            }
        }

        return events
    }

    private static func extractText(_ raw: Any?) -> String? {
        if let text = raw as? String { return text }
        if let dict = raw as? [String: Any] { return dict["text"] as? String }
        return nil
    }
}
