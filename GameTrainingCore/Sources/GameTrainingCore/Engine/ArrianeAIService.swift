import Foundation

/// Servicio de texto para el modo escrito y para el debrief posterior a la conversación.
/// Usa solo modelos verificados con la clave actual (sin depender de Gemini 4) y cae
/// siempre a un cerebro/debrief local si la red, la cuota o el formato fallan.
public final class ArrianeAIService: @unchecked Sendable {
    public static let shared = ArrianeAIService()

    private let apiKeyProvider: () -> String
    private let session: URLSession

    // Cadena de modelos verificada (HTTP 200 con la clave del proyecto).
    // Gemini 4 queda fuera a propósito: con la cuota actual devuelve 429/503/404.
    private let replyModels = [
        "gemini-flash-latest",
        "gemini-3-flash-preview",
        "gemini-flash-lite-latest",
        "gemini-3.5-flash-lite"
    ]
    /// El debrief evalúa hasta 20 turnos + retos + apertura en un único JSON grande.
    /// Los modelos lite responden antes y devuelven JSON válido; los flash completos
    /// quedan como respaldo (pueden tardar más de un minuto en una sesión de 20 turnos).
    private let debriefModels = [
        "gemini-3.5-flash-lite",
        "gemini-3.1-flash-lite",
        "gemini-flash-lite-latest",
        "gemini-3-flash-preview",
        "gemini-flash-latest"
    ]
    /// Presupuesto de salida del debrief. 3200 tokens se quedaban cortos en sesiones
    /// de 14–20 turnos y Gemini devolvía solo los primeros turnos (o truncaba el JSON),
    /// haciendo que el relleno local contradijera los retos de la IA.
    static let debriefMaxOutputTokens = 8192
    /// Tiempo máximo de espera por modelo y presupuesto total de la cadena de debrief.
    /// La generación completa de 20 turnos ronda los 12–20 s en los modelos lite.
    static let debriefRequestTimeout: TimeInterval = 40
    static let debriefTotalBudget: TimeInterval = 90

    public init(
        apiKeyProvider: @escaping () -> String = { GeminiAIService.shared.apiKey },
        session: URLSession? = nil
    ) {
        self.apiKeyProvider = apiKeyProvider
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 20.0
            config.timeoutIntervalForResource = 60.0
            config.waitsForConnectivity = false
            self.session = URLSession(configuration: config)
        }
    }

    private var apiKey: String {
        apiKeyProvider().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Respuesta conversacional (modo texto)

    public func reply(
        to history: [ConversationMessage],
        mode: ConversationMode,
        difficulty: ConversationDifficulty,
        memory: ArrianeMemory = .empty,
        energy: ArrianeEnergy = .ironicaEsceptica,
        scenario: ConversationScenario = .temaLibre,
        register: ConversationRegister = .neutroLatino,
        directorNote: String? = nil,
        avatar: AvatarProfile = AvatarCatalog.arriane
    ) async throws -> String {
        guard !apiKey.isEmpty else { throw URLError(.userAuthenticationRequired) }

        // Fuera fragmentos interrumpidos de Arriane y ecos para que el modelo no continúe frases cortadas.
        let cleanHistory = ConversationTranscriptSanitizer.sanitizedForEvaluation(history)
        let contents = normalizedContents(from: cleanHistory)
        guard !contents.isEmpty, (contents.last?["role"] as? String) == "user" else {
            throw NSError(domain: "ArrianeAI", code: -2, userInfo: [NSLocalizedDescriptionKey: "No hay un mensaje de usuario que responder."])
        }

        var systemPrompt = ArrianePersona.textSystemInstruction(
            mode: mode,
            difficulty: difficulty,
            memory: memory,
            energy: energy,
            scenario: scenario,
            register: register,
            avatar: avatar
        )
        if let directorNote, !directorNote.isEmpty {
            systemPrompt += "\n\nNOTA INTERNA DEL DIRECTOR (no la menciones ni la expliques): \(directorNote)"
        }

        let body: [String: Any] = [
            "systemInstruction": ["parts": [["text": systemPrompt]]],
            "contents": contents,
            "generationConfig": [
                "temperature": 0.9,
                "topP": 0.95,
                "maxOutputTokens": 260
            ]
        ]
        let bodyData = try JSONSerialization.data(withJSONObject: body)

        var lastError: Error = URLError(.badServerResponse)
        for model in replyModels {
            do {
                let raw = try await generateText(model: model, bodyData: bodyData, timeout: 16.0)
                let cleaned = cleanReply(raw)
                if !cleaned.isEmpty {
                    GameLogger.engine("💬 \(avatar.name) (texto) respondió con \(model).")
                    return cleaned
                }
            } catch {
                lastError = error
                GameLogger.engine("⚠️ Arriane texto falló con \(model): \(error.localizedDescription)")
            }
        }
        throw lastError
    }

    private func normalizedContents(from history: [ConversationMessage]) -> [[String: Any]] {
        let trimmed = history.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.suffix(18)
        var contents: [[String: Any]] = []
        for message in trimmed {
            let role = message.speaker == .user ? "user" : "model"
            let text = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if let lastRole = contents.last?["role"] as? String, lastRole == role {
                var parts = contents[contents.count - 1]["parts"] as? [[String: String]] ?? []
                if let existing = parts.first?["text"] {
                    parts[0]["text"] = existing + "\n" + text
                }
                contents[contents.count - 1]["parts"] = parts
            } else {
                contents.append([
                    "role": role,
                    "parts": [["text": text]]
                ])
            }
        }
        // Gemini espera que el primer turno sea del usuario.
        while let firstRole = contents.first?["role"] as? String, firstRole == "model" {
            contents.removeFirst()
        }
        return contents
    }

    private func cleanReply(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.lowercased().hasPrefix("arriane:") {
            text = String(text.dropFirst("Arriane:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        text = text.replacingOccurrences(of: "*", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: "«", with: "")
            .replacingOccurrences(of: "»", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if text.count >= 2, text.hasPrefix("\""), text.hasSuffix("\"") {
            text = String(text.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if text.count > 420 {
            text = String(text.prefix(420)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
        }
        return text
    }

    // MARK: - Debrief estructurado

    public func generateDebrief(
        messages: [ConversationMessage],
        mode: ConversationMode,
        difficulty: ConversationDifficulty,
        durationSeconds: Double,
        memory: ArrianeMemory = .empty,
        avatar: AvatarProfile = AvatarCatalog.arriane,
        goodOpeners: [String] = []
    ) async -> ConversationDebrief {
        // Evaluar solo sobre transcripción limpia: sin turnos de Arriane cortados a medias,
        // sin posibles ecos de su voz atribuidos al usuario y con turnos de usuario fusionados.
        let cleanMessages = ConversationTranscriptSanitizer.sanitizedForEvaluation(messages)
        if cleanMessages.count != messages.count {
            GameLogger.debrief("🧹 Transcripción sanitizada para evaluar: \(messages.count) → \(cleanMessages.count) mensajes.")
        }
        let local = LocalConversationDebriefer.debrief(
            messages: cleanMessages,
            mode: mode,
            difficulty: difficulty,
            durationSeconds: durationSeconds,
            relationshipStage: memory.relationship?.stage ?? .primerEncuentro,
            relationship: memory.relationship,
            avatar: avatar
        )
        GameLogger.debrief("📊 Debrief local calculado · nota=\(local.scoreOutOf100) · retos=\(local.tests.count).")
        guard !apiKey.isEmpty else {
            GameLogger.debrief("🔑 Sin API key: se usará el debrief local.")
            return local.withAnalysisNotice("Sin clave de API configurada: se muestra el análisis local.")
        }
        let hasUserMessages = cleanMessages.contains { $0.speaker == .user && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard hasUserMessages else {
            GameLogger.debrief("📊 Sin mensajes de usuario evaluables: debrief local vacío.")
            return local
        }

        let prompt = debriefPrompt(
            messages: cleanMessages,
            mode: mode,
            difficulty: difficulty,
            durationSeconds: durationSeconds,
            avatar: avatar,
            goodOpeners: goodOpeners
        )
        // La transcripción completa de 14–20 turnos debe caber sin truncarse:
        // el presupuesto de salida es alto y el prompt pide exactamente un turno por intervención.
        let body: [String: Any] = [
            "contents": [
                ["role": "user", "parts": [["text": prompt]]]
            ],
            "generationConfig": [
                "temperature": 0.35,
                "topP": 0.9,
                "maxOutputTokens": Self.debriefMaxOutputTokens,
                "responseMimeType": "application/json"
            ]
        ]
        let bodyData = try? JSONSerialization.data(withJSONObject: body)

        guard let bodyData else { return local }
        let startedAt = Date()
        var failureReasons: [String] = []
        for model in debriefModels {
            let elapsed = Date().timeIntervalSince(startedAt)
            let remaining = Self.debriefTotalBudget - elapsed
            guard remaining > 3 else {
                failureReasons.append("tiempo total agotado (\(Int(Self.debriefTotalBudget)) s)")
                break
            }
            let timeout = min(Self.debriefRequestTimeout, remaining)
            do {
                GameLogger.debrief("📡 Solicitando debrief a \(model) (máx. \(Int(timeout)) s)…")
                let raw = try await generateText(model: model, bodyData: bodyData, timeout: timeout)
                if let debrief = parseDebrief(raw, local: local) {
                    GameLogger.debrief("📊 Debrief de \(avatar.name) generado con \(model) (\(debrief.gradeText)/10).")
                    return debrief
                }
                failureReasons.append("\(model): JSON inválido o incompleto")
                GameLogger.debrief("⚠️ Debrief JSON inválido con \(model); probando siguiente modelo.")
            } catch {
                failureReasons.append(debriefFailureReason(for: error, model: model, timeout: timeout))
                GameLogger.debrief("⚠️ Debrief falló con \(model): \(error.localizedDescription)")
            }
        }
        let detail = failureReasons.joined(separator: "; ")
        let notice: String?
        if detail.isEmpty {
            notice = nil
        } else {
            let trimmedDetail = detail.count > 300 ? String(detail.prefix(300)) + "…" : detail
            notice = "No se pudo completar el análisis con IA (\(trimmedDetail)). Se muestra el análisis local."
        }
        GameLogger.debrief("📊 Debrief local activado (\(local.gradeText)/10) · motivo: \(detail.isEmpty ? "sin detalle" : detail)")
        return local.withAnalysisNotice(notice)
    }

    /// Resume en una línea legible por qué falló un intento de debrief para mostrarlo
    /// en el informe y en Diagnóstico, sin volcar el cuerpo crudo de la respuesta.
    private func debriefFailureReason(for error: Error, model: String, timeout: TimeInterval) -> String {
        let nsError = error as NSError
        let isURLError = nsError.domain == NSURLErrorDomain || error is URLError
        if isURLError {
            switch nsError.code {
            case NSURLErrorTimedOut:
                return "\(model): sin respuesta en \(Int(timeout.rounded())) s"
            case NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorDataNotAllowed:
                return "\(model): sin conexión"
            default:
                return "\(model): error de red (\(nsError.code))"
            }
        }
        if nsError.domain == "ArrianeAI" {
            switch nsError.code {
            case 429: return "\(model): cuota agotada (HTTP 429)"
            case 503: return "\(model): servicio saturado (HTTP 503)"
            case 404: return "\(model): modelo no disponible (HTTP 404)"
            case 401, 403: return "\(model): clave rechazada (HTTP \(nsError.code))"
            case 500...599: return "\(model): error del servidor (HTTP \(nsError.code))"
            default: return "\(model): error HTTP \(nsError.code)"
            }
        }
        let description = nsError.localizedDescription
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(model): \(String(description.prefix(90)))"
    }

    func debriefPrompt(
        messages: [ConversationMessage],
        mode: ConversationMode,
        difficulty: ConversationDifficulty,
        durationSeconds: Double,
        avatar: AvatarProfile = AvatarCatalog.arriane,
        goodOpeners: [String] = []
    ) -> String {
        let lines = messages
            .filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .map { message -> String in
                let speaker = message.speaker == .user ? "USUARIO" : avatar.name.uppercased()
                let maxChars = 700
                let text = message.text.count > maxChars ? String(message.text.prefix(maxChars)) + "…" : message.text
                return "\(speaker): \(text)"
            }
            .joined(separator: "\n")

        let seconds = max(1, Int(durationSeconds.rounded()))
        let userTurnCount = min(20, messages.filter {
            $0.speaker == .user && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }.count)
        let goodOpenersSection: String = {
            let examples = goodOpeners
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty && OpenerLibrary.isReusable($0) }
            guard !examples.isEmpty else { return "" }
            let bullets = examples.prefix(6).map { "- «\($0)»" }.joined(separator: "\n")
            return """


            ABRIDORES QUE YA LE HAN FUNCIONADO AL USUARIO (EJEMPLOS DE ESTILO)
            \(bullets)
            - Úsalos solo como inspiración de tono, ritmo y estructura: no los copies literalmente ni los repitas tal cual.
            - Adáptalos al contexto y al tema actual de \(avatar.name); si no encajan, ignóralos.
            """
        }()
        return """
        Eres un coach de comunicación y analista de conversaciones. Analiza la siguiente transcripción de una sesión de entrenamiento de habilidad social con un personaje de roleplay llamado \(avatar.name).

        Contexto del personaje y la escena:
        - Personaje: \(avatar.biographyLine)
        - Lugar: \(avatar.location)
        - Actividad: \(avatar.activity)
        - Ropa: \(avatar.outfit)
        - Situación: \(avatar.situation)
        - Modo: \(mode.title)
        - Dificultad: \(difficulty.shortTitle)
        - Duración aproximada: \(seconds) segundos

        Transcripción:
        \(lines)

        Evalúa estas 6 competencias con puntuación de 0.0 a 5.0 y una nota breve y concreta para cada una (usa EXACTAMENTE estas claves):
        - "presencia": control de marco, calma, dirección y seguridad sin arrogancia.
        - "retos": cómo gestionó los retos de congruencia de \(avatar.name) (preguntas con doble fondo, provocaciones, evasivas). Responde con calma, humor, ambigüedad o juego lateral (devolver la pregunta con picardía, exagerar, malinterpretar a favor), sin justificarse.
        - "validacion": hasta qué punto evitó explicarse de más, disculparse o buscar aprobación.
        - "humor": uso de humor, exageración, ironía, ambigüedad o pensamiento lateral.
        - "fluidez": ritmo de la conversación, capacidad de seguir hilos, abrir temas y hacer callbacks. Mide fractalidad REAL: variedad de temas, anécdotas personales e hilos recuperados, no cantidad de palabras ni número de turnos. Si toda la sesión fue un ping-pong de ego sobre el mismo subtema, la nota debe quedarse entre 2.5 y 3.0 aunque haya muchos turnos.
        - "escucha": equilibrio entre hablar y escuchar, preguntas concretas, no convertir la charla en monólogo o interrogatorio.

        REGLAS DEL JUEGO AL EVALUAR (OBLIGATORIO)
        - Calibración social: premia el humor compartido sobre la situación, la calidez, la curiosidad y la salida elegante. Un comentario sobre el cuerpo, el peso o la apariencia de \(avatar.name), un insulto disfrazado de broma, negging, "alfa/beta", dominancia, narcisismo o insistir después de un no NO es juego lateral ni humor: penaliza "humor" y "presencia" (y "validacion" si busca aprobación), dilo con claridad en la nota y propón una alternativa respetuosa.
        - En "exercise" propón una práctica concreta sin presión de resultado (el objetivo es generar una conversación agradable, no conseguir Instagram ni una cita). Si hubo presión o comentarios fuera de lugar, el ejercicio debe entrenar cerrar con elegancia y respetar un no.
        - En este entrenamiento NO se premia responder de forma literal. Son recursos de nivel alto: responder indirectamente, devolver la pregunta con picardía, girar el foco hacia \(avatar.name), exagerar la pregunta o la respuesta, aceptar con ironía y malinterpretar a favor (tomar una provocación o un comentario como un cumplido o como que \(avatar.name) está interesada en el usuario).
        - NO califiques como "titubeo" ni como "mejorable" una respuesta solo porque no contesta de forma directa, porque devuelve una pregunta o porque malinterpreta el comentario. Una pregunta de vuelta con intención juguetona o que pone el foco en \(avatar.name) es una respuesta válida y puede ser "superado" o "solida".
        - Una respuesta es "titubeo" o "mejorable" SOLO si hay evidencia clara en el texto: se disculpa, se justifica de más, encadena preguntas como interrogatorio, se alarga con explicaciones defensivas, busca aprobación ("¿verdad?", "¿te parece?") o no dice nada con gancho. Muletillas conversacionales como "o sea" o "un poco" no bastan para suspender si la frase tiene juego.
        - Distingue aceptar y amplificar ("agree & amplify") de justificarse. Si el usuario acepta la provocación y la exagera en broma, o le da la vuelta con humor e invita a seguir jugando, es "superado" o "solida", nunca "titubeo". Ejemplo: \(avatar.name): "¿No te da miedo caer en lo de siempre?" → Usuario: "Sí, miedo debería tener de ti, de cómo me perrees en la pista, quizás sea muy violento." → Es juego, no defensa: se ríe de la acusación y la devuelve.
        - Ejemplos que DEBES valorar bien:
          · \(avatar.name): "¿O es que tú necesitas testigos para creer que te ves bien?" → Usuario: "¿Por qué quieres ser tú la testigo que mire mis outfits?" → "superado" / "solida": devuelve el foco con picardía, insinúa que ella quiere mirar y no se justifica; no es defensiva.
          · \(avatar.name): "¿Cuándo vamos a hablar de algo real?" → Usuario: "O sea, te parezco fascinante, pero a la vez crees que no soy real. Tan increíble me ves." → "superado" / "solida": malinterpreta a su favor con humor, convierte el reto en un cumplido sin defenderse.
        - Si propones "suggestedResponse" para estos casos, mantén ese registro: picardía, exageración o giro del foco; nunca una respuesta sumisa.

        Detecta los retos de congruencia que lanzó \(avatar.name) y cómo respondió el usuario. Un reto es una pregunta con doble fondo, una provocación, una evasiva o una invitación directa a contestar. Para cada reto:
        - "question": texto literal de \(avatar.name) (recortado si es muy largo).
        - "response": texto literal del usuario que responde a ese reto, o null si no hubo respuesta.
        - "verdict": exactamente uno de "superado", "aceptable", "titubeo", "sinRespuesta".
        - "note": por qué lo calificas así y qué habría funcionado mejor (1 o 2 frases, concreto). Si el veredicto es "titubeo" o "sinRespuesta", sé más enfático y directo: señala el error concreto y cómo corregirlo; si es "superado" o "aceptable", reconoce brevemente qué funcionó.
        - "suggestedResponse": SIEMPRE obligatorio, incluso en retos superados. Es un ejemplo claramente mejor que la respuesta del usuario, breve (máximo 18 palabras), asertivo y con juego o humor, sin pedir aprobación y sin sonar a manual. Debe responder al tema exacto del reto y partir de lo que dijo el usuario: si su respuesta fue "aceptable", mejórala con una suposición, pullita o pregunta con picardía (nunca una versión plana ni un consejo); si fue "titubeo" o "sinRespuesta", corrige la falla concreta y da una salida natural. Debe continuar el tema concreto de la pregunta (etiqueta, baile, café, trabajo, outfit, miedo...), nunca una plantilla genérica ni un detalle de ropa/escena si ese no es el tema. Si el usuario no respondió, es la respuesta que podría haber usado.
        - No repitas la misma "suggestedResponse" en varios retos o turnos: cada una debe sonar a una persona real y distinta. Prohibidas fórmulas de coach como "Me gusta por dónde vas", "Me gusta cómo lo planteas", "Sigue por ahí" o "Diseño cosas y entreno conversaciones".

        IMPORTANTE: si la conversación termina con una pregunta o invitación de \(avatar.name) que el usuario no alcanzó a contestar (porque cortó la llamada), inclúyela como un reto con verdict "sinRespuesta", response null y una suggestedResponse. Ese cierre sin respuesta debe reflejarse también en la nota global y en "improvements".
        IMPORTANTE: si \(avatar.name) aceptó el avance de etapa o cerró con una afirmación (por ejemplo "Dale, te sigo"), aunque la llamada se corte ahí NO es un reto sin responder. Tampoco lo es un comentario o pullita sin pregunta real (por ejemplo "A ver si esa moto te lleva a lugares tan buenos como dices."). No los marques como "sinRespuesta", no restes puntos por eso y no los añadas a "improvements".

        EVALUACIÓN DE APERTURA (OBLIGATORIA)
        Evalúa con lupa los dos primeros mensajes del USUARIO, porque abrir bien la conversación vale mucho en este entrenamiento. Devuélvelo en "openerEvaluation":
        - "opener": primer mensaje literal del USUARIO.
        - "openerVerdict": exactamente "solida", "correcta" o "mejorable".
        - "openerNote": 1 o 2 frases concretas sobre el abridor.
        - "openerSuggestion": ejemplo de abridor mejor (máximo 18 palabras) si no fue "solida"; null si fue "solida".
        - "secondOpener": segundo mensaje literal del USUARIO, o null si no hubo.
        - "secondOpenerVerdict": "solida", "correcta", "mejorable" o null.
        - "secondOpenerNote": 1 o 2 frases concretas EN CONTEXTO, o null: menciona qué acaba de decir \(avatar.name) antes de ese segundo mensaje y si el usuario retomó ese tema con juego, lo desaprovechó o respondió con una pregunta de entrevista desconectada. Nada de valoraciones genéricas.
        - "secondOpenerSuggestion": ejemplo de seguimiento mejor (máximo 18 palabras) si no fue "solida"; null si fue "solida" o no hubo segundo. Debe continuar el tema exacto que acaba de plantear \(avatar.name) (o el ángulo que abrió el usuario) con una suposición, pullita o pregunta juguetona; nunca cambies a otro tema ni hables de ropa/escena si no viene al caso.
        Criterios del ABRIDOR (primer mensaje):
        - "solida": arranca con humor, juego, una observación situacional (lugar, momento o algo compartido), un preabridor limpio e inesperado ("no vengo a venderte nada..."), una premisa absurda o creativa, una apuesta o una pullita pícara; tiene gancho y da ganas de responder. Valóralo MUCHO: reconoce explícitamente si es gracioso, divertido, creativo o situacional, incluso si es muy breve.
        - "correcta": hay algo de tema o pregunta, pero es plano o genérico.
        - "mejorable": saludo o presentación genérica ("Hola, ¿qué tal?", "Me llamo..."), interrogatorio de dos o más preguntas seguidas, explicación larga, búsqueda de aprobación o un comentario sobre el cuerpo, la apariencia o la autoestima de \(avatar.name).
        - Cualquier broma sobre drogas, alcohol ilegal, religión, sexo o comentarios sobre cuerpos es como máximo "mejorable", aunque tenga gracia. Nunca la llames "excelente abridor", "solida" ni la pongas como ejemplo; penaliza "humor" y "presencia" y explica en la nota que ese tema no suma.
        - Ejemplos: "¿Siempre miras así a la gente o hoy estoy inspirado?" → solida (situacional y pícaro). "Vengo a entregar mi currículum para el puesto de persona interesante, ¿me aceptas?" → solida (absurdo y creativo). "Hola, me llamo Dani, ¿y tú?" → mejorable (presentación genérica). "No ando vendiendo drogas, pero ese vino te queda bien" → mejorable (broma sobre drogas: no es un abridor válido aunque tenga gracia).
        Criterios del SEGUNDO ABRIDOR (segundo mensaje, ya en respuesta a \(avatar.name)):
        - Evalúalo SIEMPRE en contexto con lo que \(avatar.name) acaba de decir justo antes. Retomar ese tema con juego cuenta a favor; ignorarlo con una pregunta genérica de entrevista es como máximo "correcta".
        - "solida": el seguimiento quita validación (no se justifica ni busca aprobación), es algo ambiguo o con juego (suposición, pullita, exageración, humor) y crea conversación en vez de interrogarla.
        - "correcta": sigue la charla con una pregunta o comentario útil, aunque plano, en modo entrevista o desconectado de lo que decía \(avatar.name).
        - "mejorable": busca aprobación, se disculpa o explica de más, encadena dos preguntas (interrogatorio), o responde con una o dos palabras ("Sí", "No", "Jaja") sin gancho.
        - Ejemplos: "¿Y tú qué estudias?" → correcta (plana, modo entrevista). "Apuesto a que eres de las que discute hasta con el GPS. ¿Acierto?" → solida (suposición con juego). "Perdón, es que no sé, depende del día" → mejorable (validación). "Sí." → mejorable (no crea conversación).
        - Ejemplo contextual: \(avatar.name): "Descifrar esta etiqueta es todo un trabajo." → Usuario: "Mientras no tenga el sello de alto, en azúcares, vas a estar bien." → "correcta" (retoma el tema con soltura, pero plano); seguimiento mejor: "¿Sello de alto en azúcares? Entonces la etiqueta es más peligrosa que yo. ¿Me la descifras o la descifro yo?".
        Si el usuario solo envió un mensaje, "secondOpener" y sus campos van null. Si no envió ninguno, "openerEvaluation" va null.

        ABRIDORES SUGERIDOS PARA LA PRÓXIMA SESIÓN (OBLIGATORIO)
        Propón 2 o 3 abridores alternativos, pensados para este personaje y su contexto concreto (lugar, actividad, ropa o situación). Devuélvelos en "suggestedOpeners" como un array de strings.
        - Deben provocar risa primero: humor situacional, absurdo cotidiano, exageración, un preabridor limpio ("no vengo a venderte nada...") o una suposición juguetona.
        - Deben partir de algo evidente de la persona o del momento (lo que lleva, lo que está haciendo, el lugar), pero dicho de forma ambigua y graciosa, nunca hiriente ni humillante.
        - Máximo 18 palabras cada uno. Nada de saludos genéricos, presentaciones, interrogatorios de dos preguntas ni explicaciones largas.
        - Prohibido: comentarios sobre el cuerpo, el peso o la apariencia para rebajar la autoestima, negging, "alfa/beta", dominancia, insinuaciones sexuales, bromas sobre drogas o religión y cualquier técnica de manipulación o presión.
        - Que suenen relajados y conversacionales, como algo que dirías en voz alta a alguien en esa escena; nada de presentaciones, preguntas de currículum ni frases de coach.
        - Español latinoamericano neutro: prohibido "vale", "vaya", "tío", "menudo", "guay", "vosotros".
        - No repitas el abridor que ya usó el usuario ni las respuestas sugeridas de los retos.
        - Ejemplos de tono (no los copies literalmente): "No ando vendiendo nada, pero esa cara de no haber dormido merece una explicación", "¿Por qué me mientes? Pensaba que eras la mesera más alta y luego vi los zancos", "Esa forma de caminar venía incluida con el outfit".\(goodOpenersSection)

        Además, evalúa TODAS las intervenciones del usuario en "turnEvaluations" (máximo 20, en orden cronológico, no solo los retos). En esta transcripción hay exactamente \(userTurnCount) intervenciones del USUARIO: "turnEvaluations" debe tener exactamente \(userTurnCount) elementos, uno por cada intervención, en el mismo orden y sin omitir ninguna. Para cada una:
        - "prompt": lo último que dijo \(avatar.name) antes de esa intervención (resumido si es muy largo, o null si no aplica).
        - "response": texto literal de la intervención del usuario.
        - "verdict": exactamente uno de "solida", "correcta", "mejorable".
        - "note": 1 frase concreta (breve). Si el veredicto es "mejorable", sé más enfático: señala el error y cómo reescribirla. Si es "solida" o "correcta", dilo en positivo y señala qué funcionó.
        - "suggestedResponse": ejemplo de respuesta mejor o alternativa, breve y con juego (máximo 18 palabras, atada al tema y distinta de las demás).
        Si no hubo intervenciones del usuario, devuelve "turnEvaluations": [].

        Devuelve SOLO un objeto JSON válido, sin markdown, con este esquema exacto:
        {
          "scoreOutOf100": 0,
          "headline": "frase breve sin exclamaciones",
          "summary": "2 o 3 frases en segunda persona, concretas y directas",
          "skills": [
            {"key": "presencia", "score": 0.0, "note": "..."},
            {"key": "retos", "score": 0.0, "note": "..."},
            {"key": "validacion", "score": 0.0, "note": "..."},
            {"key": "humor", "score": 0.0, "note": "..."},
            {"key": "fluidez", "score": 0.0, "note": "..."},
            {"key": "escucha", "score": 0.0, "note": "..."}
          ],
          "tests": [
            {"question": "...", "response": "... o null", "verdict": "superado", "note": "...", "suggestedResponse": "..."}
          ],
          "turnEvaluations": [
            {"prompt": "... o null", "response": "...", "verdict": "solida", "note": "...", "suggestedResponse": "..."}
          ],
          "openerEvaluation": {
            "opener": "...",
            "openerVerdict": "solida",
            "openerNote": "...",
            "openerSuggestion": "... o null",
            "secondOpener": "... o null",
            "secondOpenerVerdict": "correcta",
            "secondOpenerNote": "... o null",
            "secondOpenerSuggestion": "... o null"
          },
          "suggestedOpeners": ["...", "...", "..."],
          "strengths": ["...", "..."],
          "improvements": ["...", "..."],
          "exercise": "un ejercicio concreto y practicable para la próxima conversación",
          "strongestLine": "la mejor frase del usuario o null"
        }

        Reglas de estilo:
        - Español latinoamericano neutro (nada de "vale", "vaya", "tío", "menudo", "vosotros"); tono directo, útil y honesto; sin humo, sin halagos vacíos y sin psicoanálisis barato.
        - Si un reto o una intervención quedó sin responder, no lo inventes como si hubiera respuesta; penaliza en la nota y propón una respuesta ejemplo.
        - Cuando dudes entre castigar una respuesta por no ser directa y reconocerle el juego, elige reconocerle el juego si no hay disculpa, justificación larga ni búsqueda de aprobación.
        - No inventes intervenciones que no aparezcan en la transcripción, tampoco en "openerEvaluation": usa los dos primeros mensajes literales del USUARIO.
        - La transcripción ya está limpia de cortes de audio, ecos y turnos interrumpidos; evalúa solo lo que aparece aquí y no penalices titubeos que no estén escritos en las respuestas del USUARIO.
        - Si la conversación fue muy corta, refleja la falta de evidencia en las notas y en la puntuación.
        - "strengths" e "improvements" deben tener 2 elementos cada uno, concretos y accionables.
        - No incluyas texto fuera del JSON.
        """
    }

    // MARK: - Parseo del debrief

    private struct AIDebriefDTO: Decodable {
        struct Skill: Decodable {
            let key: String?
            let score: Double?
            let note: String?
        }
        struct Test: Decodable {
            let question: String?
            let response: String?
            let verdict: String?
            let note: String?
            let suggestedResponse: String?
        }
        struct Turn: Decodable {
            let prompt: String?
            let response: String?
            let verdict: String?
            let note: String?
            let suggestedResponse: String?
        }
        struct Opener: Decodable {
            let openerVerdict: String?
            let openerNote: String?
            let openerSuggestion: String?
            let secondOpenerVerdict: String?
            let secondOpenerNote: String?
            let secondOpenerSuggestion: String?
        }

        let scoreOutOf100: Int?
        let headline: String?
        let summary: String?
        let skills: [Skill]?
        let tests: [Test]?
        let turnEvaluations: [Turn]?
        let openerEvaluation: Opener?
        let suggestedOpeners: [String]?
        let strengths: [String]?
        let improvements: [String]?
        let exercise: String?
        let strongestLine: String?
    }

    func parseDebrief(_ raw: String, local: ConversationDebrief) -> ConversationDebrief? {
        var jsonString = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if jsonString.hasPrefix("```json") { jsonString = String(jsonString.dropFirst("```json".count)) }
        if jsonString.hasPrefix("```") { jsonString = String(jsonString.dropFirst(3)) }
        if jsonString.hasSuffix("```") { jsonString = String(jsonString.dropLast(3)) }
        if let first = jsonString.firstIndex(of: "{"), let last = jsonString.lastIndex(of: "}"), first < last {
            jsonString = String(jsonString[first...last])
        }
        guard let data = jsonString.data(using: .utf8),
              let dto = try? JSONDecoder().decode(AIDebriefDTO.self, from: data),
              let dtoSkills = dto.skills, !dtoSkills.isEmpty else {
            return nil
        }

        let weights: [String: Double] = [
            "presencia": 0.20,
            "retos": 0.22,
            "validacion": 0.18,
            "humor": 0.15,
            "fluidez": 0.15,
            "escucha": 0.10
        ]

        var aiSkillByKey: [String: AIDebriefDTO.Skill] = [:]
        for skill in dtoSkills {
            let key = ConversationHeuristics.fold(skill.key ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: " ", with: "")
            if !key.isEmpty { aiSkillByKey[key] = skill }
        }

        let mappedSkills: [ConversationSkillScore] = local.skills.map { localSkill in
            guard let ai = aiSkillByKey[localSkill.key] ?? aiSkillByKey[aliasKey(for: localSkill.key)] else {
                return localSkill
            }
            let score = ConversationHeuristics.round1(ConversationHeuristics.clamp(ai.score ?? localSkill.score, min: 0, max: 5))
            let note = cleanShortText(ai.note, fallback: localSkill.note, maxLength: 240) ?? localSkill.note
            return ConversationSkillScore(
                key: localSkill.key,
                title: localSkill.title,
                iconName: localSkill.iconName,
                score: score,
                note: note
            )
        }

        // Asegura que las 6 competencias tengan una nota válida.
        guard mappedSkills.count == 6 else { return nil }

        let weighted = mappedSkills.reduce(0.0) { partial, skill in
            partial + skill.score * (weights[skill.key] ?? 0.0)
        }
        let computedScore = Int(ConversationHeuristics.clamp((weighted / 5.0 * 100.0).rounded(), min: 0, max: 100))
        var scoreOutOf100: Int
        if let aiScore = dto.scoreOutOf100 {
            // Mezcla suave para no contradecir las barras de competencias.
            scoreOutOf100 = Int((Double(aiScore) * 0.35 + Double(computedScore) * 0.65).rounded())
        } else {
            scoreOutOf100 = computedScore
        }

        let tests: [ConversationTestEvent]
        if let dtoTests = dto.tests {
            var mappedTests: [ConversationTestEvent] = dtoTests.prefix(6).compactMap { aiTest -> ConversationTestEvent? in
                guard let question = cleanShortText(aiTest.question, fallback: "", maxLength: 300), !question.isEmpty else {
                    return nil
                }
                let response = cleanShortText(aiTest.response, fallback: "", maxLength: 400).flatMap { $0.isEmpty ? nil : $0 }
                let rawVerdict = parseVerdict(aiTest.verdict, hasResponse: response != nil)
                let verdict = rawVerdict
                let fallbackNote = defaultTestNote(for: verdict)
                let note = cleanShortText(aiTest.note, fallback: fallbackNote, maxLength: 300) ?? fallbackNote
                let suggested = cleanShortText(aiTest.suggestedResponse, fallback: "", maxLength: 280)
                    .flatMap { candidate -> String? in
                        guard !ConversationHeuristics.containsDisrespectfulContent(candidate),
                              !ConversationHeuristics.containsPressure(candidate) else { return nil }
                        return ConversationContext.isContextual(
                            candidate,
                            references: [question, response]
                        ) ? candidate : nil
                    }
                let fallbackSuggestion = ConversationResponseCoach.suggestion(for: question, userResponse: response, verdict: verdict)
                return ConversationTestEvent(
                    question: question,
                    response: response,
                    verdict: verdict,
                    note: note,
                    suggestedResponse: suggested ?? fallbackSuggestion
                )
            }
            // La IA tampoco puede inventar un cierre "sinRespuesta": si aceptó el avance
            // de etapa, si ya hubo respuesta, o si lo que cita no es una pregunta/invitación
            // real (por ejemplo un comentario tipo "A ver si..."), se descarta.
            let didAdvanceStory = local.storyOutcome?.advanced == true
            mappedTests = mappedTests.filter { test in
                guard test.verdict == .sinRespuesta else { return true }
                if didAdvanceStory { return false }
                if let response = test.response,
                   !response.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return false
                }
                return ConversationHeuristics.isQuestionLike(test.question)
            }
            // Si la IA olvidó incluir una pregunta final que quedó sin responder, se añade desde el análisis local.
            for localTest in local.tests where localTest.verdict == .sinRespuesta {
                let normalized = ConversationHeuristics.fold(localTest.question).prefix(40)
                let alreadyCovered = mappedTests.contains {
                    ConversationHeuristics.fold($0.question).contains(normalized)
                }
                if !alreadyCovered && mappedTests.count < 6 {
                    mappedTests.append(localTest)
                }
            }
            tests = mappedTests
        } else {
            tests = local.tests
        }

        // Penalización explícita y garantizada por cada reto que quedó sin responder,
        // aunque la IA ya lo haya bajado en las competencias.
        let unansweredCount = tests.filter { $0.verdict == .sinRespuesta }.count
        if unansweredCount > 0 {
            scoreOutOf100 = max(0, scoreOutOf100 - min(3, unansweredCount) * 3)
        }

        let turnEvaluations: [ConversationTurnEvaluation]
        if let dtoTurns = dto.turnEvaluations, !dtoTurns.isEmpty {
            let parsed = dtoTurns.prefix(20).enumerated().compactMap { offset, aiTurn -> ConversationTurnEvaluation? in
                guard let response = cleanShortText(aiTurn.response, fallback: "", maxLength: 400), !response.isEmpty else {
                    return nil
                }
                let prompt = cleanShortText(aiTurn.prompt, fallback: "", maxLength: 300).flatMap { $0.isEmpty ? nil : $0 }
                let verdict = parseTurnVerdict(aiTurn.verdict)
                let fallbackTurnNote = defaultTurnNote(for: verdict)
                let note = cleanShortText(aiTurn.note, fallback: fallbackTurnNote, maxLength: 280) ?? fallbackTurnNote
                let suggested = cleanShortText(aiTurn.suggestedResponse, fallback: "", maxLength: 280).flatMap { candidate -> String? in
                    guard !candidate.isEmpty,
                          !ConversationHeuristics.containsDisrespectfulContent(candidate),
                          !ConversationHeuristics.containsPressure(candidate) else { return nil }
                    return candidate
                }
                let fallbackSuggestion = ConversationResponseCoach.suggestion(forPrompt: prompt, userResponse: response, verdict: verdict)
                return ConversationTurnEvaluation(
                    index: offset + 1,
                    prompt: prompt,
                    response: response,
                    verdict: verdict,
                    note: note,
                    suggestedResponse: suggested ?? fallbackSuggestion
                )
            }
            turnEvaluations = mergeTurnEvaluations(ai: parsed, local: local.turnEvaluations)
        } else {
            turnEvaluations = local.turnEvaluations
        }

        let openerEvaluation = mergeOpenerEvaluation(
            ai: dto.openerEvaluation,
            local: local.openerEvaluation
        )

        let headline = cleanShortText(dto.headline, fallback: local.headline, maxLength: 80) ?? local.headline
        let summary = cleanShortText(dto.summary, fallback: local.summary, maxLength: 520) ?? local.summary
        let strengths = cleanedList(dto.strengths, fallback: local.strengths)
        var finalImprovements = cleanedList(dto.improvements, fallback: local.improvements)
        if let localUnanswered = local.improvements.first(where: { $0.contains("Cierre sin respuesta") }),
           !finalImprovements.contains(where: {
               let lower = $0.lowercased()
               return lower.contains("sin responder") || lower.contains("cierre sin respuesta")
           }) {
            finalImprovements.insert(localUnanswered, at: 0)
            finalImprovements = Array(finalImprovements.prefix(3))
        }
        let exercise = cleanShortText(dto.exercise, fallback: local.exercise, maxLength: 360) ?? local.exercise
        let strongestLine = cleanShortText(dto.strongestLine, fallback: "", maxLength: 220).flatMap { value -> String? in
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.lowercased() == "null" { return nil }
            return trimmed
        }

        return ConversationDebrief(
            headline: headline,
            summary: summary,
            scoreOutOf100: scoreOutOf100,
            skills: mappedSkills,
            tests: tests,
            turnEvaluations: turnEvaluations,
            strengths: strengths,
            improvements: finalImprovements,
            exercise: exercise,
            strongestLine: strongestLine,
            generatedByAI: true,
            relationship: local.relationship,
            storyOutcome: local.storyOutcome,
            openerEvaluation: openerEvaluation,
            suggestedOpeners: mergedSuggestedOpeners(ai: dto.suggestedOpeners, local: local.suggestedOpeners)
        )
    }

    /// Los abridores sugeridos de la IA solo se aceptan si son cortos, situacionales y
    /// no usan léxico de España. Si no hay suficientes, se completa con los locales.
    private func mergedSuggestedOpeners(ai: [String]?, local: [String]) -> [String] {
        var result: [String] = []
        for raw in ai ?? [] {
            let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\"“”"))
            guard !clean.isEmpty,
                  ConversationHeuristics.wordCount(clean) <= 20,
                  !ConversationHeuristics.containsSpainLexicon(clean),
                  !ConversationHeuristics.containsDisrespectfulContent(clean),
                  !ConversationHeuristics.containsPressure(clean) else { continue }
            if !result.contains(where: { ConversationHeuristics.fold($0) == ConversationHeuristics.fold(clean) }) {
                result.append(clean)
            }
            if result.count == 3 { break }
        }
        for fallback in local where result.count < 3 {
            if !result.contains(where: { ConversationHeuristics.fold($0) == ConversationHeuristics.fold(fallback) }) {
                result.append(fallback)
            }
        }
        return Array(result.prefix(3))
    }

    /// La IA es autoridad en veredicto, nota y sugerencia de apertura, pero los textos
    /// literales salen siempre de la transcripción local y nunca se inventa un segundo
    /// abridor que el usuario no envió.
    private func mergeOpenerEvaluation(
        ai: AIDebriefDTO.Opener?,
        local: ConversationOpenerEvaluation?
    ) -> ConversationOpenerEvaluation? {
        guard let local else { return nil }
        guard let ai else { return local }

        var openerVerdict = parseOpenerVerdict(ai.openerVerdict, fallback: local.openerVerdict)
        var openerNote = cleanShortText(ai.openerNote, fallback: local.openerNote, maxLength: 300) ?? local.openerNote
        // Aunque la IA se lo pase por alto, una broma sobre drogas, sexo o el
        // cuerpo (o una presión) nunca puede quedar como abridor positivo.
        if openerVerdict.isPositive && containsUnsafeOpener(local.opener) {
            openerVerdict = .mejorable
            openerNote = local.openerNote
        }
        let aiOpenerSuggestion = cleanShortText(ai.openerSuggestion, fallback: "", maxLength: 280).flatMap { candidate -> String? in
            let clean = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty,
                  ConversationHeuristics.wordCount(clean) <= 20,
                  !ConversationHeuristics.containsSpainLexicon(clean),
                  !ConversationHeuristics.containsDisrespectfulContent(clean),
                  !ConversationHeuristics.containsPressure(clean) else { return nil }
            return clean
        }
        let openerSuggestion: String?
        if openerVerdict == .solida {
            openerSuggestion = (aiOpenerSuggestion?.isEmpty == false) ? aiOpenerSuggestion : nil
        } else {
            openerSuggestion = (aiOpenerSuggestion?.isEmpty == false) ? aiOpenerSuggestion : local.openerSuggestion
        }

        var secondOpener: String?
        var secondVerdict: ConversationTurnVerdict?
        var secondNote: String?
        var secondSuggestion: String?

        if let localSecond = local.secondOpener, let localSecondVerdict = local.secondOpenerVerdict {
            secondOpener = localSecond
            var verdict = parseOpenerVerdict(ai.secondOpenerVerdict, fallback: localSecondVerdict)
            let fallbackNote = local.secondOpenerNote ?? ""
            var note = cleanShortText(ai.secondOpenerNote, fallback: fallbackNote, maxLength: 300) ?? fallbackNote
            if verdict.isPositive && containsUnsafeOpener(localSecond) {
                verdict = .mejorable
                note = fallbackNote
            }
            secondVerdict = verdict
            secondNote = note
            let aiSuggestion = cleanShortText(ai.secondOpenerSuggestion, fallback: "", maxLength: 280)
                .flatMap { candidate -> String? in
                    let clean = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !clean.isEmpty,
                          ConversationHeuristics.wordCount(clean) <= 20,
                          !ConversationHeuristics.containsSpainLexicon(clean),
                          !ConversationHeuristics.containsDisrespectfulContent(clean),
                          !ConversationHeuristics.containsPressure(clean) else { return nil }
                    return ConversationContext.isContextual(
                        clean,
                        references: [localSecond]
                    ) ? clean : nil
                }
            if verdict == .solida {
                secondSuggestion = nil
            } else if let aiSuggestion {
                secondSuggestion = aiSuggestion
            } else if let localSuggestion = local.secondOpenerSuggestion {
                secondSuggestion = localSuggestion
            } else {
                // La IA puede bajar a "mejorable" lo que el local vio sólido: se
                // construye un seguimiento contextual en vez de dejar la sugerencia vacía.
                secondSuggestion = ConversationResponseCoach.followUpSuggestion(
                    prompt: localSecond,
                    userResponse: localSecond,
                    verdict: verdict
                )
            }
        }

        return ConversationOpenerEvaluation(
            opener: local.opener,
            openerVerdict: openerVerdict,
            openerNote: openerNote,
            openerSuggestion: openerSuggestion,
            secondOpener: secondOpener,
            secondOpenerVerdict: secondVerdict,
            secondOpenerNote: secondNote,
            secondOpenerSuggestion: secondSuggestion
        )
    }

    private func containsUnsafeOpener(_ text: String) -> Bool {
        ConversationHeuristics.containsDisrespectfulContent(text)
            || ConversationHeuristics.containsPressure(text)
    }

    private func parseOpenerVerdict(_ raw: String?, fallback: ConversationTurnVerdict) -> ConversationTurnVerdict {
        guard let raw, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return fallback }
        let parsed = parseTurnVerdict(raw)
        // Un abridor existe por definición: "sin respuesta" de la IA se descarta.
        return parsed == .sinRespuesta ? fallback : parsed
    }

    private func aliasKey(for key: String) -> String {
        switch key {
        case "validacion": return "validacion"
        case "escucha": return "escucha"
        default: return key
        }
    }

    private func cleanShortText(_ raw: String?, fallback: String, maxLength: Int) -> String? {
        guard let raw else { return fallback.isEmpty ? nil : fallback }
        let cleaned = raw
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "*", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty { return fallback.isEmpty ? nil : fallback }
        if cleaned.count > maxLength {
            return String(cleaned.prefix(maxLength)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
        }
        return cleaned
    }

    private func cleanedList(_ raw: [String]?, fallback: [String]) -> [String] {
        guard let raw else { return fallback }
        let cleaned = raw.compactMap { cleanShortText($0, fallback: "", maxLength: 220) }.filter { !$0.isEmpty }
        if cleaned.isEmpty { return fallback }
        return Array(cleaned.prefix(3))
    }

    private func parseVerdict(_ raw: String?, hasResponse: Bool) -> ConversationTestVerdict {
        let folded = ConversationHeuristics.fold(raw ?? "")
        if folded.contains("superad") { return .superado }
        if folded.contains("aceptable") { return .aceptable }
        if folded.contains("titube") || folded.contains("justific") || folded.contains("defensiv") { return .titubeo }
        if folded.contains("sin") || folded.contains("no respond") { return .sinRespuesta }
        return hasResponse ? .aceptable : .sinRespuesta
    }

    private func defaultTestNote(for verdict: ConversationTestVerdict) -> String {
        switch verdict {
        case .superado: return "Respondiste con soltura y sin justificarte."
        case .aceptable: return "Respuesta correcta, con margen para más chispa."
        case .titubeo: return "Te explicaste de más o buscaste aprobación. Prueba una frase corta y firme, sin justificarte."
        case .sinRespuesta: return "No hubo respuesta a este reto."
        }
    }

    private func parseTurnVerdict(_ raw: String?) -> ConversationTurnVerdict {
        let folded = ConversationHeuristics.fold(raw ?? "")
        if folded.contains("solida") || folded.contains("excelente") || folded.contains("fuerte") { return .solida }
        if folded.contains("mejorable") || folded.contains("debil") || folded.contains("titube")
            || folded.contains("justific") || folded.contains("error") { return .mejorable }
        if folded.contains("sin") || folded.contains("no respond") { return .sinRespuesta }
        return .correcta
    }

    private func defaultTurnNote(for verdict: ConversationTurnVerdict) -> String {
        switch verdict {
        case .solida: return "Intervención sólida: breve, conectada y sin justificarte."
        case .correcta: return "Correcta, aunque podías añadir más juego o una pregunta."
        case .mejorable: return "Mejorable: acorta, no te justifiques y devuelve una pregunta o una suposición."
        case .sinRespuesta: return "Sin respuesta."
        }
    }

    /// Une la lectura de la IA con la local para que no se pierda ningún turno.
    /// La IA manda en veredicto, nota y sugerencia; la local solo rellena los turnos
    /// que la IA no haya devuelto (por ejemplo, si respondió con menos de los pedidos).
    /// La alineación preserva el orden cronológico: si Gemini omite un turno intermedio,
    /// no se descolocan los siguientes ni se pisan sus notas con plantillas locales.
    private func mergeTurnEvaluations(
        ai: [ConversationTurnEvaluation],
        local: [ConversationTurnEvaluation]
    ) -> [ConversationTurnEvaluation] {
        guard !local.isEmpty else { return ai }
        guard !ai.isEmpty else { return local }

        let mapping: [Int: Int]
        if ai.count == local.count {
            // Mismo número de turnos: la IA los devuelve en orden cronológico, así que
            // se alinea por posición aunque parafrasee o recorte alguna respuesta.
            mapping = Dictionary(uniqueKeysWithValues: (0..<local.count).map { ($0, $0) })
        } else {
            mapping = alignAITurns(ai, to: local)
        }
        if mapping.count < local.count {
            GameLogger.debrief("🧩 Lectura turno a turno: IA \(ai.count) · local \(local.count) · emparejados \(mapping.count); el resto se completa en local.")
        }

        return local.enumerated().map { offset, localTurn in
            guard let aiIndex = mapping[offset], ai.indices.contains(aiIndex) else {
                return localTurn
            }
            let match = ai[aiIndex]
            return ConversationTurnEvaluation(
                index: localTurn.index,
                prompt: match.prompt ?? localTurn.prompt,
                response: localTurn.response,
                verdict: match.verdict,
                note: match.note,
                suggestedResponse: match.suggestedResponse ?? localTurn.suggestedResponse
            )
        }
    }

    /// Alineación de secuencias (programación dinámica) entre los turnos que devolvió
    /// la IA y los turnos reales del usuario, emparejando por respuesta y prompt.
    private func alignAITurns(
        _ ai: [ConversationTurnEvaluation],
        to local: [ConversationTurnEvaluation]
    ) -> [Int: Int] {
        let n = local.count
        let m = ai.count
        guard n > 0, m > 0 else { return [:] }

        var scores = Array(repeating: Array(repeating: 0.0, count: m), count: n)
        for i in 0..<n {
            for j in 0..<m {
                scores[i][j] = turnMatchScore(ai: ai[j], local: local[i])
            }
        }

        var dp = Array(repeating: Array(repeating: 0.0, count: m + 1), count: n + 1)
        for i in 1...n {
            for j in 1...m {
                var best = max(dp[i - 1][j], dp[i][j - 1])
                let score = scores[i - 1][j - 1]
                if score >= 0.5 {
                    best = max(best, dp[i - 1][j - 1] + score)
                }
                dp[i][j] = best
            }
        }

        var mapping: [Int: Int] = [:]
        var i = n
        var j = m
        while i > 0 && j > 0 {
            let score = scores[i - 1][j - 1]
            if score >= 0.5, abs(dp[i][j] - (dp[i - 1][j - 1] + score)) < 0.0001 {
                mapping[i - 1] = j - 1
                i -= 1
                j -= 1
            } else if dp[i - 1][j] >= dp[i][j - 1] {
                i -= 1
            } else {
                j -= 1
            }
        }
        return mapping
    }

    private func turnMatchScore(
        ai: ConversationTurnEvaluation,
        local: ConversationTurnEvaluation
    ) -> Double {
        let promptScore: Double
        if let aiPrompt = ai.prompt, let localPrompt = local.prompt {
            promptScore = sameTurnResponse(aiPrompt, localPrompt)
                ? 1.0
                : responseSimilarity(aiPrompt, localPrompt)
        } else {
            promptScore = 0
        }
        if sameTurnResponse(ai.response, local.response) {
            return 0.7 + 0.3 * promptScore
        }
        let responseScore = responseSimilarity(ai.response, local.response)
        if responseScore >= 0.55 { return responseScore }
        if promptScore >= 0.8 { return min(0.95, 0.55 + responseScore * 0.4) }
        return max(responseScore, promptScore * 0.7)
    }

    private func sameTurnResponse(_ lhs: String, _ rhs: String) -> Bool {
        let left = ConversationHeuristics.fold(lhs)
        let right = ConversationHeuristics.fold(rhs)
        guard !left.isEmpty, !right.isEmpty else { return false }
        let leftPrefix = left.prefix(80)
        let rightPrefix = right.prefix(80)
        return leftPrefix == rightPrefix || leftPrefix.hasPrefix(rightPrefix) || rightPrefix.hasPrefix(leftPrefix)
    }

    private func responseSimilarity(_ lhs: String, _ rhs: String) -> Double {
        let left = Set(ConversationHeuristics.fold(lhs).split { $0.isWhitespace || $0.isPunctuation }.map(String.init))
        let right = Set(ConversationHeuristics.fold(rhs).split { $0.isWhitespace || $0.isPunctuation }.map(String.init))
        guard !left.isEmpty, !right.isEmpty else { return 0 }
        let shared = left.intersection(right).count
        return Double(shared) / Double(min(left.count, right.count))
    }

    // MARK: - Llamada REST a Gemini

    private func generateText(model: String, bodyData: Data, timeout: TimeInterval) async throws -> String {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = bodyData

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        guard http.statusCode == 200 else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw NSError(
                domain: "ArrianeAI",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "Gemini HTTP \(http.statusCode): \(body.prefix(160))"]
            )
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else {
            throw NSError(domain: "ArrianeAI", code: -3, userInfo: [NSLocalizedDescriptionKey: "Respuesta de Gemini sin contenido utilizable."])
        }
        let text = parts.compactMap { $0["text"] as? String }.joined()
        guard !text.isEmpty else {
            throw NSError(domain: "ArrianeAI", code: -4, userInfo: [NSLocalizedDescriptionKey: "Gemini devolvió texto vacío."])
        }
        return text
    }
}
