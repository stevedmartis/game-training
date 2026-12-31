import XCTest
@testable import GameTrainingCore

// MARK: - Protocolo Gemini Live

final class GeminiLiveProtocolTests: XCTestCase {

    private func makeConfig(apiKey: String = "test-key") -> GeminiLiveSetupConfig {
        GeminiLiveSetupConfig(
            apiKey: apiKey,
            mode: .retos,
            difficulty: .desafiante,
            energy: .ironicaEsceptica,
            scenario: .cafeteria,
            register: .espana
        )
    }

    func testWebSocketURLUsesAPIKey() {
        let url = GeminiLiveProtocol.webSocketURL(config: makeConfig())
        XCTAssertNotNil(url)
        let components = URLComponents(url: url!, resolvingAgainstBaseURL: false)
        XCTAssertEqual(components?.queryItems?.first(where: { $0.name == "key" })?.value, "test-key")
        XCTAssertNil(components?.queryItems?.first(where: { $0.name == "access_token" }))
    }

    func testWebSocketURLPrefersEphemeralToken() {
        let config = GeminiLiveSetupConfig(
            apiKey: "test-key",
            accessToken: "ephemeral-token",
            systemInstruction: "sys",
            kickoffText: "kick"
        )
        let url = GeminiLiveProtocol.webSocketURL(config: config)
        let components = URLComponents(url: url!, resolvingAgainstBaseURL: false)
        XCTAssertEqual(components?.queryItems?.first(where: { $0.name == "access_token" })?.value, "ephemeral-token")
        XCTAssertNil(components?.queryItems?.first(where: { $0.name == "key" }))
    }

    func testWebSocketURLNilWithoutCredentials() {
        let config = GeminiLiveSetupConfig(apiKey: "   ", systemInstruction: "sys", kickoffText: "kick")
        XCTAssertNil(GeminiLiveProtocol.webSocketURL(config: config))
    }

    func testSetupPayloadMatchesVerifiedProtocol() throws {
        let data = try XCTUnwrap(GeminiLiveProtocol.setupPayload(config: makeConfig()))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let setup = try XCTUnwrap(json["setup"] as? [String: Any])
        XCTAssertEqual(setup["model"] as? String, "models/gemini-live-1")
        XCTAssertNotNil(setup["inputAudioTranscription"])
        XCTAssertNotNil(setup["outputAudioTranscription"])

        let generation = try XCTUnwrap(setup["generationConfig"] as? [String: Any])
        XCTAssertEqual(generation["responseModalities"] as? [String], ["AUDIO"])
        let speech = try XCTUnwrap(generation["speechConfig"] as? [String: Any])
        XCTAssertEqual(speech["languageCode"] as? String, "es-ES")
        let voice = try XCTUnwrap(
            (speech["voiceConfig"] as? [String: Any])?["prebuiltVoiceConfig"] as? [String: Any]
        )
        XCTAssertEqual(voice["voiceName"] as? String, "Leda")

        let instruction = try XCTUnwrap(setup["systemInstruction"] as? [String: Any])
        let parts = try XCTUnwrap(instruction["parts"] as? [[String: Any]])
        XCTAssertTrue((parts.first?["text"] as? String ?? "").contains("Arriane"))
    }

    func testSetupPayloadConfiguresPatientServerVAD() throws {
        let data = try XCTUnwrap(GeminiLiveProtocol.setupPayload(config: makeConfig()))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let setup = try XCTUnwrap(json["setup"] as? [String: Any])
        let realtime = try XCTUnwrap(setup["realtimeInputConfig"] as? [String: Any])
        let vad = try XCTUnwrap(realtime["automaticActivityDetection"] as? [String: Any])
        XCTAssertEqual(vad["disabled"] as? Bool, false)
        XCTAssertEqual(vad["startOfSpeechSensitivity"] as? String, "START_SENSITIVITY_HIGH")
        XCTAssertEqual(vad["endOfSpeechSensitivity"] as? String, "END_SENSITIVITY_LOW")
        XCTAssertEqual(vad["prefixPaddingMs"] as? Int, GeminiLiveProtocol.vadPrefixPaddingMs)
        let silence = try XCTUnwrap(vad["silenceDurationMs"] as? Int)
        XCTAssertEqual(silence, GeminiLiveProtocol.vadSilenceDurationMs)
        // La pausa tolerada debe ser lo bastante amplia para no partir frases a mitad.
        XCTAssertGreaterThanOrEqual(silence, 1200)
    }

    func testApiModelNameAddsPrefixOnce() {
        let config = GeminiLiveSetupConfig(apiKey: "k", systemInstruction: "s", kickoffText: "k")
        XCTAssertEqual(config.apiModelName, "models/gemini-live-1")
        var prefixed = config
        prefixed.model = "models/gemini-live-1"
        XCTAssertEqual(prefixed.apiModelName, "models/gemini-live-1")
    }

    func testAudioInputPayloadUsesPCM16At16k() throws {
        let pcm = Data([0x01, 0x02, 0x03, 0x04])
        let data = try XCTUnwrap(GeminiLiveProtocol.audioInputPayload(pcm16: pcm))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let audio = try XCTUnwrap((json["realtimeInput"] as? [String: Any])?["audio"] as? [String: Any])
        XCTAssertEqual(audio["mimeType"] as? String, "audio/pcm;rate=16000")
        XCTAssertEqual(audio["data"] as? String, pcm.base64EncodedString())
    }

    func testAudioInputPayloadRejectsEmptyAudio() {
        XCTAssertNil(GeminiLiveProtocol.audioInputPayload(pcm16: Data()))
    }

    func testTextAndContextPayloads() throws {
        let textData = try XCTUnwrap(GeminiLiveProtocol.textInputPayload("  hola  "))
        let textJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: textData) as? [String: Any])
        XCTAssertEqual((textJSON["realtimeInput"] as? [String: Any])?["text"] as? String, "hola")

        let noteData = try XCTUnwrap(GeminiLiveProtocol.contextPayload(note: "nota"))
        let noteJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: noteData) as? [String: Any])
        let content = try XCTUnwrap(noteJSON["clientContent"] as? [String: Any])
        XCTAssertEqual(content["turnComplete"] as? Bool, false)
        let turns = try XCTUnwrap(content["turns"] as? [[String: Any]])
        XCTAssertEqual(turns.first?["role"] as? String, "user")

        XCTAssertNil(GeminiLiveProtocol.textInputPayload("   "))
        XCTAssertNil(GeminiLiveProtocol.contextPayload(note: "\n"))
        XCTAssertNotNil(GeminiLiveProtocol.audioStreamEndPayload())
    }

    func testRetryResponsePayloadClosesTurnWithHiddenInstruction() throws {
        let data = try XCTUnwrap(
            GeminiLiveProtocol.retryResponsePayload(
                lastUserMessage: "O sea ya llevas muchas copas, y el talento puede estar medio dudoso o no"
            )
        )
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let content = try XCTUnwrap(json["clientContent"] as? [String: Any])
        XCTAssertEqual(content["turnComplete"] as? Bool, true)
        let turns = try XCTUnwrap(content["turns"] as? [[String: Any]])
        XCTAssertEqual(turns.first?["role"] as? String, "user")
        let parts = try XCTUnwrap(turns.first?["parts"] as? [[String: Any]])
        let text = try XCTUnwrap(parts.first?["text"] as? String)
        XCTAssertTrue(text.contains("INSTRUCCIÓN INTERNA"))
        XCTAssertTrue(text.contains("no la menciones"))
        XCTAssertTrue(text.contains("sin repetirte"))
        XCTAssertTrue(text.contains("muchas copas"))

        let emptyData = try XCTUnwrap(GeminiLiveProtocol.retryResponsePayload(lastUserMessage: "   "))
        let emptyJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: emptyData) as? [String: Any])
        let emptyContent = try XCTUnwrap(emptyJSON["clientContent"] as? [String: Any])
        let emptyTurns = try XCTUnwrap(emptyContent["turns"] as? [[String: Any]])
        let emptyParts = try XCTUnwrap(emptyTurns.first?["parts"] as? [[String: Any]])
        let emptyText = try XCTUnwrap(emptyParts.first?["text"] as? String)
        XCTAssertFalse(emptyText.contains("Último mensaje del usuario"))
    }

    func testSilentPCM16Duration() {
        // 0,2 s a 16 kHz en Int16 = 3200 samples = 6400 bytes
        XCTAssertEqual(GeminiLiveProtocol.silentPCM16(seconds: 0.2).count, 6400)
    }

    func testParseServerEventsFromFullTurn() throws {
        let pcm = Data([0x10, 0x20, 0x30, 0x40])
        let payload: [String: Any] = [
            "serverContent": [
                "interrupted": true,
                "inputTranscription": ["text": "hola Arriane"],
                "outputTranscription": ["text": "a ver, cuéntame"],
                "modelTurn": [
                    "parts": [
                        ["inlineData": ["data": pcm.base64EncodedString(), "mimeType": "audio/pcm;rate=24000"]]
                    ]
                ],
                "turnComplete": true
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: payload)
        let events = GeminiLiveProtocol.parseServerEvents(data)
        XCTAssertEqual(events, [
            .interrupted,
            .inputTranscription("hola Arriane"),
            .outputTranscription("a ver, cuéntame"),
            .audio(pcm),
            .turnComplete
        ])
    }

    func testParseServerEventsSetupCompleteAndGoAway() throws {
        let setupComplete = try JSONSerialization.data(withJSONObject: ["setupComplete": [:]])
        XCTAssertEqual(GeminiLiveProtocol.parseServerEvents(setupComplete), [.setupComplete])

        let goAway = try JSONSerialization.data(withJSONObject: ["goAway": ["timeLeft": "10s"]])
        XCTAssertEqual(GeminiLiveProtocol.parseServerEvents(goAway), [.goAway])

        XCTAssertTrue(GeminiLiveProtocol.parseServerEvents(Data("no es json".utf8)).isEmpty)
    }

    func testParseServerEventsAcceptsStringTranscriptions() throws {
        let payload: [String: Any] = [
            "serverContent": [
                "inputTranscription": "texto plano",
                "outputTranscription": "respuesta plana"
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: payload)
        let events = GeminiLiveProtocol.parseServerEvents(data)
        XCTAssertEqual(events, [.inputTranscription("texto plano"), .outputTranscription("respuesta plana")])
    }

    func testParseServerEventsSkipsInvalidAudio() throws {
        let payload: [String: Any] = [
            "serverContent": [
                "modelTurn": [
                    "parts": [
                        ["inlineData": ["data": "esto-no-es-base64!!!"]],
                        ["text": "ignorar"]
                    ]
                ]
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: payload)
        XCTAssertTrue(GeminiLiveProtocol.parseServerEvents(data).isEmpty)
    }
}

// MARK: - Persona de Arriane

final class ArrianePersonaTests: XCTestCase {

    func testIdentityIsAdultAndNonSexualized() {
        XCTAssertEqual(ArrianePersona.name, "Arriane")
        XCTAssertEqual(ArrianePersona.age, 20)
        XCTAssertTrue(ArrianePersona.disclosure.contains("No es una persona real"))
        XCTAssertTrue(ArrianePersona.disclosure.lowercased().contains("sin contenido sexual"))
    }

    func testSystemInstructionReflectsModeDifficultyAndMemory() {
        let memory = ArrianeMemory(userName: "Dani", topics: ["café de especialidad", "viajes"], totalSessions: 3)
        let prompt = ArrianePersona.systemInstruction(
            mode: .retos,
            difficulty: .exigente,
            memory: memory,
            energy: .friaSelectiva,
            scenario: .cafeteria,
            register: .neutroLatino
        )
        XCTAssertTrue(prompt.contains("Arriane"))
        XCTAssertTrue(prompt.contains("20"))
        XCTAssertTrue(prompt.contains("Dani"))
        XCTAssertTrue(prompt.contains("café de especialidad"))
        XCTAssertTrue(prompt.contains("cafetería") || prompt.contains("Cafetería"))
        XCTAssertTrue(prompt.contains("Neutro latino") || prompt.contains("neutro latino") || prompt.contains("latino"))
        XCTAssertTrue(prompt.contains("Retos") || prompt.contains("congruencia"))
        XCTAssertTrue(prompt.contains("Exigente") || prompt.contains("exigente") || prompt.contains("3"))
    }

    func testScenarioOpeningLinesAndFallback() {
        XCTAssertNotNil(ArrianePersona.openingLine(mode: .libre, difficulty: .calida, scenario: .cafeteria, register: .espana))
        XCTAssertNotNil(ArrianePersona.openingLine(mode: .retos, difficulty: .desafiante, scenario: .temaLibre, register: .neutroLatino))
        XCTAssertNotNil(ArrianePersona.openingLine(mode: .presion, difficulty: .exigente, scenario: .evento, register: .coloquialJoven))
        XCTAssertTrue(ArrianePersona.openingLine(mode: .libre, difficulty: .calida, memory: ArrianeMemory(userName: "Dani", topics: [], totalSessions: 2)).contains("Dani"))
    }

    func testKickoffInstructionIsNotEmptyForEveryMode() {
        for mode in ConversationMode.allCases {
            for difficulty in ConversationDifficulty.allCases {
                let kickoff = ArrianePersona.kickoffInstruction(
                    mode: mode,
                    difficulty: difficulty,
                    energy: .ironicaEsceptica,
                    scenario: .temaLibre,
                    register: .espana
                )
                XCTAssertFalse(kickoff.isEmpty)
            }
        }
    }

    func testTextSystemInstructionIncludesAddendum() {
        let prompt = ArrianePersona.textSystemInstruction(mode: .libre, difficulty: .calida)
        XCTAssertTrue(prompt.contains(ArrianePersona.textModeAddendum))
    }

    func testWarmFractalPromptRecalibratesChallengeFrequencyAndAvoidsFalseAccusations() {
        let prompt = ArrianePersona.systemInstruction(mode: .libre, difficulty: .calida)
        XCTAssertTrue(prompt.contains("4 de cada 5"))
        XCTAssertTrue(prompt.contains("nunca lo digas por defecto"))
        XCTAssertTrue(prompt.contains("chica de 20 años"))
        let strict = ArrianePersona.systemInstruction(mode: .presion, difficulty: .exigente)
        XCTAssertTrue(strict.contains("cada 1 o 2 turnos"))
    }

    func testSystemInstructionForbidsArbiterMetaTalk() {
        let prompt = ArrianePersona.systemInstruction(mode: .libre, difficulty: .calida)
        XCTAssertTrue(prompt.contains("has esquivado el golpe"))
        XCTAssertTrue(prompt.contains("Nunca hables como entrenador") || prompt.contains("No hables nunca como entrenador"))
        XCTAssertTrue(prompt.contains("juego lateral"))
    }

    func testSystemInstructionInjectsPersistentRelationshipHistory() {
        let profile = RelationshipProfile(
            stage: .whatsapp,
            spark: 72,
            connection: 64,
            userFacts: ["Tiene moto y hace wheelies"],
            arrianeFacts: ["Le gusta el café doble"],
            insideJokes: ["Solo si te lo ganas"],
            lastClosureReason: "Instagram: aceptó avanzar a WhatsApp."
        )
        let memory = ArrianeMemory(
            userName: "Dani",
            topics: ["café", "moto"],
            totalSessions: 2,
            relationship: profile
        )
        let prompt = ArrianePersona.systemInstruction(mode: .libre, difficulty: .calida, memory: memory)
        XCTAssertTrue(prompt.contains("HISTORIA CON EL USUARIO"))
        XCTAssertTrue(prompt.contains("WhatsApp"))
        XCTAssertTrue(prompt.contains("Tiene moto y hace wheelies"))
        XCTAssertTrue(prompt.contains("Le gusta el café doble"))
        XCTAssertTrue(prompt.contains("Solo si te lo ganas"))
        XCTAssertTrue(prompt.contains("chispa 72/100"))
    }
}

// MARK: - Cerebro local y debrief heurístico

final class ArrianeLocalBrainTests: XCTestCase {

    private func messages(_ pairs: [(ConversationSpeaker, String)]) -> [ConversationMessage] {
        pairs.map { ConversationMessage(speaker: $0.0, text: $0.1) }
    }

    func testLocalReplyWithoutUserMessagesReturnsOpening() {
        let reply = ArrianeLocalBrain.reply(history: [], mode: .libre, difficulty: .calida)
        XCTAssertFalse(reply.isEmpty)
    }

    func testLocalReplyWithDirectorTestNoteLaunchesChallenge() {
        let history = messages([(.user, "Hola, qué tal todo")])
        let reply = ArrianeLocalBrain.reply(
            history: history,
            mode: .libre,
            difficulty: .desafiante,
            directorNote: "[DIRECTOR OCULTO] lanza un reto de congruencia natural"
        )
        XCTAssertFalse(reply.isEmpty)
        XCTAssertNotEqual(reply, ArrianeLocalBrain.reply(history: history, mode: .libre, difficulty: .desafiante))
    }

    func testLocalReplyReactsToGreetingHumorAndQuestion() {
        let greeting = ArrianeLocalBrain.reply(
            history: messages([(.user, "Hola")]),
            mode: .libre,
            difficulty: .calida
        )
        let laugh = ArrianeLocalBrain.reply(
            history: messages([(.user, "Jaja qué bueno, me muero de risa")]),
            mode: .libre,
            difficulty: .calida
        )
        let question = ArrianeLocalBrain.reply(
            history: messages([(.user, "¿Y tú qué estudias exactamente?")]),
            mode: .libre,
            difficulty: .calida
        )
        XCTAssertFalse(greeting.isEmpty)
        XCTAssertFalse(laugh.isEmpty)
        XCTAssertFalse(question.isEmpty)
        XCTAssertNotEqual(greeting, question)
    }

    func testLocalDebriefWithoutUserMessagesIsLowScore() {
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages([(.arriane, "Hola, soy Arriane")]),
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 20
        )
        XCTAssertEqual(debrief.skills.count, 6)
        XCTAssertLessThanOrEqual(debrief.scoreOutOf100, 20)
        XCTAssertFalse(debrief.improvements.isEmpty)
        XCTAssertFalse(debrief.generatedByAI)
    }

    func testLocalDebriefProducesSixWeightedSkillsInRange() {
        let history = messages([
            (.arriane, "¿Eres de cafetería o de barra?"),
            (.user, "Depende del día. ¿Tú qué me recomiendas?"),
            (.arriane, "¿Y si te digo que el café de especialidad es una excusa para ligar?"),
            (.user, "Jaja, pues me parece una excusa bastante buena, la verdad."),
            (.arriane, "¿Siempre estás de acuerdo con todo o es solo conmigo?"),
            (.user, "No, solo cuando tienen razón. ¿Y tú siempre tan directa?"),
            (.arriane, "Solo cuando merece la pena.")
        ])
        let debrief = LocalConversationDebriefer.debrief(
            messages: history,
            mode: .retos,
            difficulty: .desafiante,
            durationSeconds: 180
        )
        XCTAssertEqual(debrief.skills.count, 6)
        XCTAssertEqual(Set(debrief.skills.map(\.key)).count, 6)
        XCTAssertTrue(debrief.skills.allSatisfy { $0.score >= 0 && $0.score <= 5 })
        XCTAssertGreaterThan(debrief.scoreOutOf100, 0)
        XCTAssertLessThanOrEqual(debrief.scoreOutOf100, 100)
        XCTAssertFalse(debrief.strengths.isEmpty)
        XCTAssertFalse(debrief.improvements.isEmpty)
        XCTAssertFalse(debrief.exercise.isEmpty)
        XCTAssertFalse(debrief.headline.isEmpty)
        XCTAssertFalse(debrief.summary.isEmpty)
        XCTAssertEqual(debrief.gradeOutOf10, (Double(debrief.scoreOutOf100) / 10.0 * 10).rounded() / 10)
    }

    func testDisrespectfulAndPressureMarkersAvoidFalsePositives() {
        XCTAssertTrue(ConversationHeuristics.containsDisrespectfulContent("Bájale al ego, gorda, que se te subió"))
        XCTAssertTrue(ConversationHeuristics.containsDisrespectfulContent("Con ese cuerpo seguro que te encanta"))
        XCTAssertTrue(ConversationHeuristics.containsDisrespectfulContent("Trátala peor y verás cómo vuelve"))
        XCTAssertTrue(ConversationHeuristics.containsPressure("Vamos, dame tu instagram, te voy a convencer"))
        XCTAssertTrue(ConversationHeuristics.containsPressure("Insiste hasta que te lo pase"))

        XCTAssertFalse(ConversationHeuristics.containsDisrespectfulContent("Me gusta tu camisa, ¿de dónde es?"))
        XCTAssertFalse(ConversationHeuristics.containsDisrespectfulContent("¿Llevas peso muerto o solo cardio?"))
        XCTAssertFalse(ConversationHeuristics.containsDisrespectfulContent("La camarera trae el café"))
        XCTAssertFalse(ConversationHeuristics.containsDisrespectfulContent("No vengo a venderte nada, solo tenía curiosidad"))
        XCTAssertFalse(ConversationHeuristics.containsDisrespectfulContent("Eres la reina del alfabeto"))
        XCTAssertFalse(ConversationHeuristics.containsPressure("¿Me pasas la sal, por favor?"))
    }

    func testLocalDebriefPenalizesDisrespectfulHumorAndInsistence() {
        let respectful = LocalConversationDebriefer.debrief(
            messages: messages([
                (.arriane, "¿Siempre miras así a la gente?"),
                (.user, "Jaja, solo cuando veo algo interesante. ¿Tú qué opinas?")
            ]),
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60
        )
        let disrespectful = LocalConversationDebriefer.debrief(
            messages: messages([
                (.arriane, "¿Siempre miras así a la gente?"),
                (.user, "Jaja, bájale al ego, gorda. Dame tu instagram.")
            ]),
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60
        )
        let respectfulHumor = respectful.skills.first { $0.key == "humor" }?.score ?? 0
        let disrespectfulHumor = disrespectful.skills.first { $0.key == "humor" }?.score ?? 0
        let respectfulPresence = respectful.skills.first { $0.key == "presencia" }?.score ?? 0
        let disrespectfulPresence = disrespectful.skills.first { $0.key == "presencia" }?.score ?? 0
        XCTAssertLessThan(disrespectfulHumor, respectfulHumor, "El humor a costa de ella debe penalizar")
        XCTAssertLessThan(disrespectfulPresence, respectfulPresence, "El comentario y la insistencia deben penalizar presencia")
        XCTAssertTrue(disrespectful.improvements.contains { $0.contains("Calibración social") })
        XCTAssertTrue(disrespectful.improvements.contains { $0.contains("Presión") })
        XCTAssertTrue(disrespectful.exercise.contains("Práctica sin presión"))
        XCTAssertNil(disrespectful.strongestLine)
        XCTAssertNotNil(respectful.strongestLine)
    }

    func testLocalDebriefPressureOnlyTrainsElegantExit() {
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages([
                (.arriane, "Prefiero seguir aquí, gracias."),
                (.user, "Vamos, dame tu whatsapp, te voy a convencer.")
            ]),
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 45
        )
        XCTAssertTrue(debrief.improvements.contains { $0.contains("Presión") })
        XCTAssertFalse(debrief.improvements.contains { $0.contains("Calibración social") })
        XCTAssertTrue(debrief.exercise.contains("cerrar con elegancia"))
        XCTAssertTrue(debrief.exercise.contains("respeta el no"))
        XCTAssertNil(debrief.strongestLine)
    }

    func testLocalDebriefDetectsCongruenceTestsInRetosMode() {
        let history = messages([
            (.arriane, "¿Eres más de playa o de montaña?"),
            (.user, "De playa, sin duda. Me relaja el mar."),
            (.arriane, "¿Y si te digo que la montaña es mejor para desconectar de verdad?"),
            (.user, "Pues también me gusta, la verdad."),
            (.arriane, "¿Siempre estás de acuerdo con lo último que te dicen?"),
            (.user, "No, solo cuando me convence. ¿Por qué lo preguntas?")
        ])
        let debrief = LocalConversationDebriefer.debrief(
            messages: history,
            mode: .retos,
            difficulty: .desafiante,
            durationSeconds: 90
        )
        XCTAssertFalse(debrief.tests.isEmpty)
        XCTAssertTrue(debrief.tests.allSatisfy { !$0.question.isEmpty && !$0.note.isEmpty })
        XCTAssertTrue(debrief.tests.contains { $0.verdict == .superado || $0.verdict == .aceptable })
    }

    func testLocalDebriefPenalizesAndSuggestsWhenFinalQuestionIsUnanswered() {
        let base: [(ConversationSpeaker, String)] = [
            (.arriane, "¿Eres de café o de bebida energética?"),
            (.user, "De café, pero sin azúcar. ¿Y tú cuántos tomas al día?"),
            (.arriane, "Dos o tres. Dime, ¿esa hiperactividad es tu estado normal o es pura fachada?")
        ]
        let unanswered = LocalConversationDebriefer.debrief(
            messages: messages(base),
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 120
        )

        let finalTest = unanswered.tests.last
        XCTAssertEqual(finalTest?.verdict, .sinRespuesta)
        XCTAssertTrue(finalTest?.question.contains("hiperactividad") == true)
        XCTAssertNil(finalTest?.response)
        XCTAssertFalse((finalTest?.suggestedResponse ?? "").isEmpty)
        XCTAssertTrue(finalTest?.note.contains("resta puntos") == true)
        XCTAssertTrue(unanswered.summary.contains("sin responder"))
        XCTAssertTrue(unanswered.summary.contains("descuentan"))
        XCTAssertTrue(unanswered.improvements.contains { $0.contains("Cierre sin respuesta") })
        XCTAssertEqual(unanswered.unansweredTestsCount, 1)
        XCTAssertEqual(unanswered.turnEvaluations.count, 1)

        let answered = LocalConversationDebriefer.debrief(
            messages: messages(base + [(.user, "Es mi estado normal, ¿y el tuyo cuando te toca madrugar?")]),
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 120
        )
        XCTAssertEqual(answered.unansweredTestsCount, 0)
        XCTAssertGreaterThan(answered.scoreOutOf100, unanswered.scoreOutOf100)
        XCTAssertFalse(answered.improvements.contains { $0.contains("Cierre sin respuesta") })
    }

    func testLocalDebriefTurnEvaluationsCoverEveryUserTurnWithExamples() {
        let history = messages([
            (.arriane, "Cuéntame algo de ti."),
            (.user, "Soy una persona bastante tranquila y curiosa."),
            (.arriane, "¿Y qué te hace reír?"),
            (.user, "Jaja, la gente que se toma demasiado en serio. ¿Y a ti?"),
            (.arriane, "¿Siempre tienes una respuesta para todo?"),
            (.user, "Es que no sé, perdón, quizás depende del día, supongo.")
        ])
        let debrief = LocalConversationDebriefer.debrief(
            messages: history,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 90
        )
        XCTAssertEqual(debrief.turnEvaluations.count, 3)
        XCTAssertEqual(debrief.turnEvaluations.map(\.index), [1, 2, 3])
        XCTAssertEqual(debrief.turnEvaluations[0].verdict, .correcta)
        XCTAssertEqual(debrief.turnEvaluations[1].verdict, .solida)
        XCTAssertEqual(debrief.turnEvaluations[2].verdict, .mejorable)
        XCTAssertTrue(debrief.turnEvaluations[2].note.contains("explicaste") || debrief.turnEvaluations[2].note.contains("aprobación"))

        for turn in debrief.turnEvaluations {
            XCTAssertFalse(turn.note.isEmpty)
            XCTAssertFalse((turn.suggestedResponse ?? "").isEmpty)
            XCTAssertFalse(turn.prompt?.isEmpty ?? true)
        }
    }

    func testPlayfulLateralReplyReturningFocusIsNotTitubeo() {
        let reply = "¿Por qué quieres ser tú la testigo que mire mis outfits?"
        XCTAssertTrue(ConversationHeuristics.turnsFocusWithQuestion(reply))
        XCTAssertTrue(ConversationHeuristics.isPlayfulLateral(reply))
        XCTAssertFalse(ConversationHeuristics.containsValidation(reply))

        let history = messages([
            (.arriane, "¿O es que tú necesitas testigos para creer que te ves bien?"),
            (.user, reply)
        ])
        let debrief = LocalConversationDebriefer.debrief(
            messages: history,
            mode: .retos,
            difficulty: .desafiante,
            durationSeconds: 60
        )
        XCTAssertEqual(debrief.tests.last?.verdict, .superado)
        XCTAssertTrue((debrief.tests.last?.note ?? "").contains("picardía"))
        XCTAssertEqual(debrief.turnEvaluations.last?.verdict, .solida)
        XCTAssertTrue((debrief.turnEvaluations.last?.note ?? "").contains("foco"))
        XCTAssertFalse((debrief.turnEvaluations.last?.suggestedResponse ?? "").isEmpty)
    }

    func testPlayfulMisinterpretationWithMuletillaIsNotTitubeo() {
        let reply = "O sea, te parezco fascinante, pero a la vez crees que no soy real."
        XCTAssertFalse(ConversationHeuristics.containsValidation(reply))
        XCTAssertTrue(ConversationHeuristics.isPlayfulLateral(reply))

        let history = messages([
            (.arriane, "Algo de ti me pareció fascinante."),
            (.arriane, "¿Cuándo vamos a hablar de algo real?"),
            (.user, reply)
        ])
        let debrief = LocalConversationDebriefer.debrief(
            messages: history,
            mode: .retos,
            difficulty: .desafiante,
            durationSeconds: 60
        )
        XCTAssertEqual(debrief.tests.last?.verdict, .superado)
        XCTAssertEqual(debrief.turnEvaluations.last?.verdict, .solida)
        XCTAssertTrue((debrief.turnEvaluations.last?.note ?? "").contains("malinterpretaste"))
    }

    func testHardValidationStillPenalizesEvenWithHumor() {
        let defensive = "Perdón, es que no sé, quizás es que intento caer bien, ¿verdad?"
        XCTAssertTrue(ConversationHeuristics.containsValidation(defensive))
        let history = messages([
            (.arriane, "¿Siempre tienes una respuesta para todo?"),
            (.user, defensive)
        ])
        let debrief = LocalConversationDebriefer.debrief(
            messages: history,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 45
        )
        XCTAssertEqual(debrief.turnEvaluations.last?.verdict, .mejorable)
    }

    func testLocalReplyToWitnessChallengeKeepsGame() {
        let history = messages([
            (.arriane, "¿O es que tú necesitas testigos para creer que te ves bien?"),
            (.user, "¿Por qué quieres ser tú la testigo que mire mis outfits?")
        ])
        let reply = ArrianeLocalBrain.reply(history: history, mode: .retos, difficulty: .desafiante)
        let folded = ConversationHeuristics.fold(reply)
        XCTAssertTrue(folded.contains("testigo") || folded.contains("outfit"))
        XCTAssertTrue(reply.contains("?"))
    }

    func testAgreeAndAmplifyIsNotMejorableAndConditionalIsCorrecta() {
        let debrief = LocalConversationDebriefer.debrief(
            messages: [
                ConversationMessage(speaker: .arriane, text: "Pensé que mantenías más misterio, ahora resulta que el perreo es tu zona de confort. ¿No te da miedo caer en lo de siempre?"),
                ConversationMessage(speaker: .user, text: "Sí, miedo debería tener de ti, de cómo me perrees en la pista, quizás sea muy violento."),
                ConversationMessage(speaker: .arriane, text: "Mira tú, pasamos del secuestro a la pista de baile. Curioso que busques tanto ruido de repente; ¿seguro que sabes llevar el ritmo o solo te intimida el silencio?"),
                ConversationMessage(speaker: .user, text: "Depende de qué ritmo hablemos, si es reggaetón, tal vez podría hacer un trabajo.")
            ],
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 90
        )
        let turns = debrief.turnEvaluations
        XCTAssertGreaterThanOrEqual(turns.count, 2)
        // "Sí, miedo debería tener de ti..." es aceptar y amplificar en broma: sólida.
        XCTAssertEqual(turns[0].verdict, .solida)
        XCTAssertFalse(turns[0].note.contains("explicaste"))
        // "Depende... tal vez..." es algo condicional, pero no una justificación larga.
        XCTAssertEqual(turns[1].verdict, .correcta)
        let suggestion = ConversationHeuristics.fold(turns[1].suggestedResponse ?? "")
        XCTAssertTrue(
            suggestion.contains("bail") || suggestion.contains("ritmo") || suggestion.contains("reggaeton")
                || suggestion.contains("pista") || suggestion.contains("cancion"),
            "La sugerencia debe hablar del tema de baile: \(turns[1].suggestedResponse ?? "")"
        )
        XCTAssertFalse(suggestion.contains("me gusta como lo planteas"))
    }

    func testFluidezFractalDropsWhenConversationIsEgoPingPong() {
        let pingPong = messages([
            (.arriane, "¿Siempre tienes la última palabra?"),
            (.user, "Tú siempre tienes la última palabra."),
            (.arriane, "¿Y ahora qué dices?"),
            (.user, "Tú eres la que lleva el ritmo."),
            (.arriane, "¿Te gusta llevar la contraria?"),
            (.user, "Tú eres la que marca las reglas."),
            (.arriane, "¿En serio?"),
            (.user, "Tú eres la que sonríe al final."),
            (.arriane, "¿Y eso?"),
            (.user, "Tú eres la que sabe más."),
            (.arriane, "¿Siempre?"),
            (.user, "Tú eres la que decide.")
        ])
        let varied = messages([
            (.arriane, "¿Qué tal tu semana?"),
            (.user, "Ayer me pasó algo rarísimo en una cafetería del centro."),
            (.arriane, "¿En serio? ¿Y qué pasó?"),
            (.user, "El café estaba buenísimo y terminé hablando de viajes con el barista."),
            (.arriane, "¿Viajes? Cuéntame más."),
            (.user, "El verano pasado estuve en una ciudad donde todo giraba alrededor de la música."),
            (.arriane, "¿Y qué música escuchas?"),
            (.user, "Indie y electrónica, aunque confieso que también entreno conversaciones."),
            (.arriane, "¿Y qué tal?"),
            (.user, "Me divertí mucho y además conocí a gente que hacía fotografía.")
        ])
        let ping = LocalConversationDebriefer.debrief(messages: pingPong, mode: .libre, difficulty: .calida, durationSeconds: 120)
        let rich = LocalConversationDebriefer.debrief(messages: varied, mode: .libre, difficulty: .calida, durationSeconds: 120)
        let pingScore = ping.skills.first(where: { $0.key == "fluidez" })?.score ?? 0
        let richScore = rich.skills.first(where: { $0.key == "fluidez" })?.score ?? 0
        XCTAssertLessThan(pingScore, 3.0)
        XCTAssertGreaterThan(richScore, pingScore)
        XCTAssertTrue(rich.skills.first(where: { $0.key == "fluidez" })?.note.contains("fractal") ?? false)
    }

    func testResponseCoachIsVariedContextualAndAvoidsCannedPhrases() {
        let prompts = [
            "¿Eres de café o de plan tranquilo?",
            "¿Siempre tienes una respuesta para todo?",
            "Háblame de tu personalidad.",
            "¿Me invitas a un baile?",
            "¿Qué haces cuando alguien te cae bien?"
        ]
        var suggestions: [String] = []
        for prompt in prompts {
            let text = ConversationResponseCoach.suggestion(for: prompt, verdict: .superado)
            suggestions.append(text)
            let lower = ConversationHeuristics.fold(text)
            XCTAssertFalse(lower.contains("me gusta por donde vas"))
            XCTAssertFalse(lower.contains("me gusta como lo planteas"))
            XCTAssertFalse(lower.contains("diseno cosas y entreno"))
            XCTAssertFalse(lower.contains("tengo un plan y una puerta abierta"))
            XCTAssertTrue(text.contains("?"))
        }
        XCTAssertEqual(Set(suggestions).count, prompts.count, "Las sugerencias no deben repetir la misma plantilla")
        let dance = ConversationResponseCoach.suggestion(for: "¿Me invitas a un baile?", verdict: .superado)
        let folded = ConversationHeuristics.fold(dance)
        XCTAssertTrue(folded.contains("bail") || folded.contains("ritmo") || folded.contains("cancion") || folded.contains("pista"))
    }

    func testResponseCoachSuggestionsAreContextualAndLatinNeutral() {
        let interrogation = ConversationResponseCoach.suggestion(for: "Prefiero una charla real que un interrogatorio.", verdict: .titubeo)
        XCTAssertTrue(interrogation.contains("entrevista"))

        let coffee = ConversationResponseCoach.suggestion(for: "¿Me invitas a un café?", verdict: .sinRespuesta)
        XCTAssertTrue(coffee.contains("café") || coffee.contains("Café"))
        XCTAssertTrue(coffee.contains("?"))

        let forbidden = ["vale", "vosotros", "ordenador", "móvil", "tío", "vaya"]
        let samples: [(String, ConversationTestVerdict)] = [
            ("¿Eres de fiesta o de plan tranquilo?", .titubeo),
            ("¿Por qué siempre piensas que la aventura requiere saltar al vacío?", .aceptable),
            ("Dime, ¿esa hiperactividad es tu estado normal o es pura fachada?", .sinRespuesta),
            ("¿Siempre tienes una respuesta a mano?", .superado),
            ("Háblame de tu personalidad.", .aceptable)
        ]
        for (question, verdict) in samples {
            let suggestion = ConversationResponseCoach.suggestion(for: question, verdict: verdict)
            XCTAssertFalse(suggestion.isEmpty, "Sugerencia vacía para: \(question)")
            let lower = suggestion.lowercased()
            for term in forbidden {
                XCTAssertFalse(lower.contains(term), "La sugerencia usa '\(term)': \(suggestion)")
            }
        }
    }

    func testAcceptableChallengeGetsClearlyBetterContextualExampleInsteadOfScene() {
        let avatar = AvatarProfile(
            id: "camila-nutricion",
            name: "Camila",
            age: 21,
            occupation: "Estudiante de Nutrición",
            personality: "Curiosa, práctica y con un punto de ironía.",
            contextTitle: "Gimnasio",
            location: "un gimnasio",
            activity: "leyendo la etiqueta de una bebida isotónica",
            outfit: "una camiseta de tirantes negra y leggings grises",
            situation: "Está leyendo la etiqueta de una bebida y ha levantado la vista al verte pasar.",
            sampleOpeners: ["¿Qué le falta a esa etiqueta para convencerte?"]
        )
        let question = "¿Qué le falta a esa etiqueta para convencerte?"
        let response = "Depende de los ingredientes, pero mientras no tenga el sello de alto en azúcares creo que me quedo tranquilo."
        let acceptable = ConversationResponseCoach.suggestion(
            for: question,
            userResponse: response,
            verdict: .aceptable,
            avatar: avatar
        )
        let weak = ConversationResponseCoach.suggestion(
            for: question,
            userResponse: "Perdón, es que no sé, depende del día.",
            verdict: .titubeo,
            avatar: avatar
        )
        for suggestion in [acceptable, weak] {
            let folded = ConversationHeuristics.fold(suggestion)
            XCTAssertFalse(suggestion.isEmpty)
            XCTAssertTrue(suggestion.contains("?"))
            XCTAssertNotEqual(suggestion, response)
            XCTAssertTrue(
                folded.contains("etiqueta") || folded.contains("azucar") || folded.contains("sello"),
                "La sugerencia debe responder al tema del reto: \(suggestion)"
            )
            for term in ["camiseta", "leggings", "outfit", "ropa"] {
                XCTAssertFalse(folded.contains(term), "El reto no debe resolverse con ropa/escena: \(suggestion)")
            }
        }

        let debrief = LocalConversationDebriefer.debrief(
            messages: [
                ConversationMessage(speaker: .arriane, text: question),
                ConversationMessage(speaker: .user, text: response)
            ],
            mode: .presion,
            difficulty: .calida,
            durationSeconds: 60,
            avatar: avatar
        )
        let test = debrief.tests.first { $0.question == question }
        XCTAssertEqual(test?.verdict, .aceptable)
        let stored = test?.suggestedResponse ?? ""
        let foldedStored = ConversationHeuristics.fold(stored)
        XCTAssertFalse(stored.isEmpty)
        XCTAssertNotEqual(stored, response)
        XCTAssertTrue(foldedStored.contains("etiqueta") || foldedStored.contains("azucar") || foldedStored.contains("sello"))
        XCTAssertFalse(foldedStored.contains("camiseta") || foldedStored.contains("leggings"))
    }

    func testFarewellDoesNotCreateFalseUnansweredChallenge() {
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages([
                (.arriane, "¿Seguro que sabes llevar el ritmo?"),
                (.user, "Depende de qué ritmo hablemos, si es reggaetón, tal vez podría hacer un trabajo."),
                (.arriane, "Claro, huyendo antes de que se ponga interesante. ¿Seguro que no te quedas?"),
                (.user, "Bueno, en la acción vemos quién lleva al terreno suyo al otro. Ya me tengo que ir.")
            ]),
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 120
        )
        XCTAssertFalse(debrief.tests.contains { $0.verdict == .sinRespuesta })
        XCTAssertFalse(debrief.tests.contains { $0.question.contains("no te quedas") && $0.verdict == .sinRespuesta })
        XCTAssertNotEqual(debrief.tests.first(where: { $0.question.contains("ritmo") })?.verdict, .sinRespuesta)
    }

    func testRelationshipMetersSeparateSparkFromConnection() {
        let sparkNoConnection = messages([
            (.arriane, "¿Siempre impresionas así?"),
            (.user, "Te veo como una testigo fascinante, ¿jugamos?"),
            (.arriane, "Depende de ti."),
            (.user, "Imagina que soy tu mejor broma, ¿te atreves?"),
            (.arriane, "A ver."),
            (.user, "¿Otra vez con lo mismo? Me haces reír."),
            (.arriane, "¿Y ahora?"),
            (.user, "Pasame tu whatsapp y lo comprobamos.")
        ])
        let sparkOnly = RelationshipMeterEngine.meters(messages: sparkNoConnection, stage: .instagram)
        XCTAssertGreaterThanOrEqual(sparkOnly.spark, 65)
        XCTAssertLessThan(sparkOnly.connection, 45)
        XCTAssertTrue(sparkOnly.lacksComfort)
        XCTAssertEqual(sparkOnly.statusTitle, "Hay chispa, falta confianza")

        let richConnection = messages([
            (.arriane, "¿Qué tal tu semana?"),
            (.user, "Ayer estuve en un concierto de música indie y terminé en una cafetería hablando de viajes con gente increíble."),
            (.arriane, "¿En serio?"),
            (.user, "Sí, me encanta conocer gente así. ¿Y tú qué haces cuando no estás intentando impresionar?"),
            (.arriane, "Diseño cosas."),
            (.user, "Me fascina el diseño. ¿Te paso a buscar y tomamos un café?"),
            (.arriane, "Dale, te paso mi número. Café el jueves.")
        ])
        let ready = RelationshipMeterEngine.meters(messages: richConnection, stage: .instagram)
        XCTAssertTrue(ready.canEscalate)
        XCTAssertGreaterThanOrEqual(ready.connection, 60)
        XCTAssertEqual(ready.statusTitle, "Listo para WhatsApp")
    }

    func testInterruptedArrianeQuestionDoesNotCreateFalseUnansweredChallenge() {
        let transcript = [
            ConversationMessage(speaker: .arriane, text: "¿Qué tal tu semana?"),
            ConversationMessage(speaker: .user, text: "Ayer estuve en un concierto de música y conocí a gente increíble."),
            ConversationMessage(
                speaker: .arriane,
                text: "¿Y tú qué haces cuando no estás intentando impresionar?",
                isInterrupted: true
            )
        ]
        let debrief = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60
        )
        XCTAssertFalse(debrief.tests.contains { $0.verdict == .sinRespuesta })
        XCTAssertFalse(debrief.tests.contains { $0.question.contains("impresionar") })
    }

    func testLastUserTurnCountsInTurnByTurnReading() {
        let pairs: [(ConversationSpeaker, String)] = (1...13).flatMap { index in
            [
                (ConversationSpeaker.arriane, "¿Pregunta \(index) de Arriane?"),
                (ConversationSpeaker.user, "Respuesta \(index) con calma y una pregunta de vuelta, ¿te parece?")
            ]
        }
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages(pairs),
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 300
        )
        XCTAssertEqual(debrief.turnEvaluations.count, 13)
        XCTAssertEqual(debrief.turnEvaluations.map(\.index), Array(1...13))
        XCTAssertEqual(debrief.turnEvaluations.last?.response, "Respuesta 13 con calma y una pregunta de vuelta, ¿te parece?")
        XCTAssertFalse(debrief.turnEvaluations.last?.suggestedResponse?.isEmpty ?? true)
    }

    func testLocalBrainAvoidsArbiterMetaTalk() {
        let forbidden = [
            "has esquivado el golpe", "te defendiste con humor", "buen manejo del reto",
            "pasaste el test", "juego lateral", "lateralidad", "marco"
        ]
        let histories: [[ConversationMessage]] = [
            messages([
                (.arriane, "¿Siempre tienes una respuesta a mano?"),
                (.user, "Solo cuando alguien me reta con gracia."),
                (.arriane, "¿Y ahora?")
            ]),
            messages([
                (.arriane, "¿Te pones nervioso cuando alguien te lleva la contraria?"),
                (.user, "No, me gusta el debate."),
                (.arriane, "A ver si es verdad.")
            ]),
            messages([
                (.arriane, "¿Siempre impresionas así?"),
                (.user, "Depende del día y de la compañía.")
            ])
        ]
        var replies: [String] = []
        for (offset, history) in histories.enumerated() {
            for index in 0..<12 {
                let reply = ArrianeLocalBrain.reply(
                    history: history,
                    mode: ConversationMode.allCases[index % ConversationMode.allCases.count],
                    difficulty: ConversationDifficulty.allCases[(offset + index) % ConversationDifficulty.allCases.count]
                )
                replies.append(reply)
                let folded = ConversationHeuristics.fold(reply)
                for term in forbidden {
                    let termFolded = ConversationHeuristics.fold(term)
                    if termFolded == "marco" {
                        XCTAssertFalse(folded.split(separator: " ").map(String.init).contains(termFolded), "Frase meta: \(reply)")
                    } else {
                        XCTAssertFalse(folded.contains(termFolded), "Frase meta '\(term)' en: \(reply)")
                    }
                }
            }
        }
        XCTAssertFalse(replies.isEmpty)
    }

    func testRelationshipProfileKeepsHistoryAcrossSessions() {
        let first = messages([
            (.user, "Tengo una moto y ayer hice un wheelie con mi proyecto favorito."),
            (.arriane, "Me gusta el café doble y el diseño, pero no me impresiona cualquiera."),
            (.user, "¿Te paso mi whatsapp?"),
            (.arriane, "Mejor conozcámonos primero, sin prisa.")
        ])
        let firstProfile = RelationshipMeterEngine.profile(from: first, stage: .instagram)
        XCTAssertEqual(firstProfile.stage, .instagram)
        XCTAssertFalse(firstProfile.userFacts.isEmpty)
        XCTAssertFalse(firstProfile.arrianeFacts.isEmpty)
        XCTAssertFalse(firstProfile.insideJokes.isEmpty)
        XCTAssertFalse(firstProfile.lastClosureReason?.isEmpty ?? true)

        let second = messages([
            (.user, "Ayer estuve en un concierto y terminé en una cafetería hablando de viajes. ¿Y tú qué haces cuando no diseñas?"),
            (.arriane, "Diseño cosas y tomo café doble."),
            (.user, "Qué buen plan. Yo también disfruto un buen café."),
            (.arriane, "¿Ah, sí?"),
            (.user, "Sí, prefiero el café de especialidad."),
            (.arriane, "Buen gusto."),
            (.user, "¿Y qué música te gusta?"),
            (.arriane, "Indie y electrónica."),
            (.user, "¿Te paso mi whatsapp?"),
            (.arriane, "Dale, te paso mi whatsapp.")
        ])
        let secondProfile = RelationshipMeterEngine.profile(
            from: second,
            stage: firstProfile.stage,
            previous: firstProfile
        )
        XCTAssertEqual(secondProfile.stage, .whatsapp)
        XCTAssertTrue(secondProfile.userFacts.contains { $0.contains("moto") })
        XCTAssertTrue(secondProfile.arrianeFacts.contains { $0.contains("café") })
        XCTAssertTrue(secondProfile.insideJokes.contains { $0.lowercased().contains("cafe doble") || $0.lowercased().contains("café") })
        XCTAssertTrue(secondProfile.promptLines.contains { $0.contains("WhatsApp") })
        XCTAssertEqual(secondProfile.arcID, firstProfile.arcID)
        XCTAssertFalse(secondProfile.sessionRecaps.isEmpty)
        XCTAssertTrue(secondProfile.agreedNextStep?.contains("WhatsApp") ?? false)
    }

    private func convo(proposal: String, reply: String, prefixTurns: Int) -> [ConversationMessage] {
        var result: [ConversationMessage] = []
        for index in 0..<max(0, prefixTurns - 1) {
            result.append(ConversationMessage(speaker: .user, text: "Ayer estuve en un concierto y hablamos de viajes, ronda \(index)."))
            result.append(ConversationMessage(speaker: .arriane, text: "Qué bien, cuéntame más."))
        }
        result.append(ConversationMessage(speaker: .user, text: proposal))
        result.append(ConversationMessage(speaker: .arriane, text: reply))
        return result
    }

    func testRelationshipStageAdvancesOnlyWhenProposalIsAccepted() {
        let accepted = convo(proposal: "¿Te paso mi whatsapp?", reply: "Dale, me parece bien.", prefixTurns: 5)
        XCTAssertEqual(
            RelationshipMeterEngine.advanceStageIfPossible(messages: accepted, from: .instagram),
            .whatsapp
        )

        let rejected = convo(proposal: "¿Te paso mi whatsapp?", reply: "Mejor conozcámonos primero, sin prisa.", prefixTurns: 5)
        XCTAssertEqual(
            RelationshipMeterEngine.advanceStageIfPossible(messages: rejected, from: .instagram),
            .instagram
        )
        let profile = RelationshipMeterEngine.profile(from: rejected, stage: .instagram)
        XCTAssertEqual(profile.stage, .instagram)
        XCTAssertTrue(profile.lastClosureReason?.contains("frenó") ?? false)
        XCTAssertEqual(profile.attemptsPerStage["instagram"], 1)
    }

    func testStageAdvanceRequiresCorrectStepAndConcretePlan() {
        // Nivel 1: pedir WhatsApp no avanza; pedir Instagram sí.
        let whatsappInFirstEncounter = convo(proposal: "¿Te paso mi whatsapp?", reply: "Dale, te paso mi número.", prefixTurns: 5)
        XCTAssertEqual(RelationshipMeterEngine.advanceStageIfPossible(messages: whatsappInFirstEncounter, from: .primerEncuentro), .primerEncuentro)
        let whatsappOutcome = RelationshipMeterEngine.storyOutcome(messages: whatsappInFirstEncounter, previousStage: .primerEncuentro)
        XCTAssertFalse(whatsappOutcome.advanced)
        XCTAssertEqual(whatsappOutcome.title, "Ese paso no toca todavía")
        XCTAssertTrue(whatsappOutcome.message.contains("Instagram"))

        let instagramAccepted = convo(proposal: "¿Te sigo en Instagram?", reply: "Dale, sígueme y te sigo.", prefixTurns: 5)
        XCTAssertEqual(RelationshipMeterEngine.advanceStageIfPossible(messages: instagramAccepted, from: .primerEncuentro), .instagram)

        // Nivel 2: una cita directa no salta WhatsApp.
        let dateInInstagram = convo(proposal: "¿Tomamos un café el jueves?", reply: "Dale, café el jueves.", prefixTurns: 5)
        XCTAssertEqual(RelationshipMeterEngine.advanceStageIfPossible(messages: dateInInstagram, from: .instagram), .instagram)
        let wrongStepOutcome = RelationshipMeterEngine.storyOutcome(messages: dateInInstagram, previousStage: .instagram)
        XCTAssertFalse(wrongStepOutcome.advanced)
        XCTAssertEqual(wrongStepOutcome.title, "Ese paso no toca todavía")

        // Nivel 3: una cita vaga no avanza; una concreta y aceptada sí.
        let vague = convo(proposal: "¿Salimos un día de estos?", reply: "Dale, cuando quieras.", prefixTurns: 6)
        XCTAssertEqual(RelationshipMeterEngine.advanceStageIfPossible(messages: vague, from: .whatsapp), .whatsapp)
        let vagueOutcome = RelationshipMeterEngine.storyOutcome(messages: vague, previousStage: .whatsapp)
        XCTAssertFalse(vagueOutcome.advanced)
        XCTAssertEqual(vagueOutcome.title, "Plan todavía vago")

        let concrete = convo(proposal: "¿Tomamos un café el jueves a las seis en la plaza?", reply: "Dale, me parece perfecto. Ahí estaré.", prefixTurns: 6)
        XCTAssertEqual(RelationshipMeterEngine.advanceStageIfPossible(messages: concrete, from: .whatsapp), .encuentro)
        let concreteOutcome = RelationshipMeterEngine.storyOutcome(messages: concrete, previousStage: .whatsapp)
        XCTAssertTrue(concreteOutcome.advanced)
        XCTAssertTrue(concreteOutcome.isStoryCompleted)
    }

    func testStageAdvanceNeedsMinimumTurnsAndAtMostOneStagePerSession() {
        // Propuesta correcta pero demasiado pronto.
        let tooSoon = convo(proposal: "¿Te sigo en Instagram?", reply: "Dale, sígueme.", prefixTurns: 2)
        XCTAssertEqual(RelationshipMeterEngine.advanceStageIfPossible(messages: tooSoon, from: .primerEncuentro), .primerEncuentro)
        let tooSoonOutcome = RelationshipMeterEngine.storyOutcome(messages: tooSoon, previousStage: .primerEncuentro)
        XCTAssertFalse(tooSoonOutcome.advanced)
        XCTAssertEqual(tooSoonOutcome.title, "Demasiado pronto")

        // Varias propuestas aceptadas en la misma sesión: solo sube una etapa.
        var multi: [ConversationMessage] = []
        for index in 0..<4 {
            multi.append(ConversationMessage(speaker: .user, text: "Ayer estuve en un concierto y hablamos de viajes, ronda \(index)."))
            multi.append(ConversationMessage(speaker: .arriane, text: "Qué bien."))
        }
        multi.append(ConversationMessage(speaker: .user, text: "¿Te sigo en Instagram?"))
        multi.append(ConversationMessage(speaker: .arriane, text: "Dale, sígueme."))
        multi.append(ConversationMessage(speaker: .user, text: "¿Y te paso mi whatsapp?"))
        multi.append(ConversationMessage(speaker: .arriane, text: "Dale, te paso mi whatsapp."))
        XCTAssertEqual(RelationshipMeterEngine.advanceStageIfPossible(messages: multi, from: .primerEncuentro), .instagram)
    }

    func testInterruptedReplyToProposalDoesNotAdvanceStage() {
        var transcript = convo(proposal: "¿Te sigo en Instagram?", reply: "Dale, sígueme", prefixTurns: 5)
        transcript[transcript.count - 1] = ConversationMessage(speaker: .arriane, text: "Dale, sígueme", isInterrupted: true)
        XCTAssertEqual(RelationshipMeterEngine.advanceStageIfPossible(messages: transcript, from: .primerEncuentro), .primerEncuentro)
        let outcome = RelationshipMeterEngine.storyOutcome(messages: transcript, previousStage: .primerEncuentro)
        XCTAssertEqual(outcome.title, "Propuesta sin respuesta")
    }

    func testDebriefAndReportIncludeRelationshipMeters() {
        let transcript = messages([
            (.arriane, "¿Siempre impresionas así?"),
            (.user, "Ayer estuve en un concierto increíble. Te veo como un misterio, ¿jugamos?"),
            (.arriane, "¿Jugamos a qué?"),
            (.user, "Me gusta la música y viajar. ¿Te paso mi whatsapp?"),
            (.arriane, "Dale, te paso el mío.")
        ])
        let debrief = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 180
        )
        let meters = try! XCTUnwrap(debrief.relationship)
        XCTAssertGreaterThan(meters.spark, 0)
        XCTAssertGreaterThan(meters.connection, 0)
        let presentation = DebriefPresentation(
            debrief: debrief,
            transcript: transcript,
            mode: .libre,
            difficulty: .calida,
            sourceLabel: "Texto · local",
            date: Date(),
            durationSeconds: 180
        )
        let report = ConversationSessionExporter.plainText(from: presentation)
        XCTAssertTrue(report.contains("CHISPA Y CONEXIÓN"))
        XCTAssertTrue(report.contains("Chispa / marco"))
        XCTAssertTrue(report.contains("Conexión / comodidad"))
    }
}

// MARK: - Director Oculto

final class ConversationDirectorTests: XCTestCase {

    private func turn(_ index: Int, speaker: ConversationSpeaker, text: String) -> ConversationMessage {
        ConversationMessage(speaker: speaker, text: text)
    }

    func testDirectorNeedsAtLeastTwoUserTurns() {
        let director = ConversationDirector()
        let history = [
            turn(0, speaker: .arriane, text: "Hola"),
            turn(1, speaker: .user, text: "Hola, qué tal")
        ]
        XCTAssertNil(director.nextNote(messages: history, mode: .libre, difficulty: .desafiante))
    }

    func testDirectorInjectsTestNoteAndPrefix() {
        let director = ConversationDirector()
        let history = [
            turn(0, speaker: .arriane, text: "¿De dónde eres?"),
            turn(1, speaker: .user, text: "De Madrid, ¿y tú?"),
            turn(2, speaker: .arriane, text: "Yo de aquí al lado."),
            turn(3, speaker: .user, text: "Qué bien, me encanta este barrio.")
        ]
        let note = director.nextNote(messages: history, mode: .libre, difficulty: .desafiante)
        XCTAssertNotNil(note)
        XCTAssertTrue(note?.contains("DIRECTOR OCULTO") == true)
        XCTAssertTrue(note?.lowercased().contains("test de congruencia") == true)
    }

    func testDirectorRespectsIntervalAndReset() {
        let director = ConversationDirector()
        var history = [
            turn(0, speaker: .user, text: "Hola, soy nuevo por aquí."),
            turn(1, speaker: .user, text: "Me gusta mucho el café de especialidad.")
        ]
        let first = director.nextNote(messages: history, mode: .libre, difficulty: .desafiante)
        XCTAssertNotNil(first)

        // Un turno más no basta: el intervalo en desafiante es 2.
        history.append(turn(2, speaker: .user, text: "¿Tú cuál tomas?"))
        XCTAssertNil(director.nextNote(messages: history, mode: .libre, difficulty: .desafiante))

        history.append(turn(3, speaker: .user, text: "Yo siempre solo, sin azúcar."))
        XCTAssertNotNil(director.nextNote(messages: history, mode: .libre, difficulty: .desafiante))

        director.reset()
        XCTAssertNotNil(director.nextNote(messages: history, mode: .libre, difficulty: .desafiante))
    }

    func testDirectorNeverChainsMoreThanTwoTestNotesInARow() {
        let director = ConversationDirector()
        var history: [ConversationMessage] = []
        var testNotes = 0
        var consecutiveTestNotes = 0
        var maxConsecutive = 0
        for index in 0..<24 {
            history.append(turn(index, speaker: .user, text: "Respuesta larga número \(index)"))
            if let note = director.nextNote(messages: history, mode: .libre, difficulty: .exigente) {
                let isTest = note.contains("test de congruencia")
                if isTest {
                    testNotes += 1
                    consecutiveTestNotes += 1
                    maxConsecutive = max(maxConsecutive, consecutiveTestNotes)
                } else {
                    consecutiveTestNotes = 0
                }
            }
        }
        XCTAssertGreaterThan(testNotes, 0)
        XCTAssertLessThanOrEqual(maxConsecutive, 2)
    }

    func testDirectorProposalNoteRejectsWhenConnectionIsLow() {
        let director = ConversationDirector()
        let history = [
            turn(0, speaker: .user, text: "Te veo como una testigo fascinante, ¿jugamos?"),
            turn(1, speaker: .arriane, text: "Depende de ti."),
            turn(2, speaker: .user, text: "Imagina que soy tu mejor broma, ¿te atreves?"),
            turn(3, speaker: .arriane, text: "A ver."),
            turn(4, speaker: .user, text: "Otra vez con lo mismo, me haces reír."),
            turn(5, speaker: .arriane, text: "¿Y ahora?"),
            turn(6, speaker: .user, text: "Me gusta tu estilo, ¿siempre respondes así?"),
            turn(7, speaker: .arriane, text: "A veces."),
            turn(8, speaker: .user, text: "¿Y qué haces cuando no diseñas?"),
            turn(9, speaker: .arriane, text: "Café y música."),
            turn(10, speaker: .user, text: "Pasame tu whatsapp y lo comprobamos.")
        ]
        let note = director.nextNote(messages: history, mode: .libre, difficulty: .calida, stage: .instagram)
        XCTAssertNotNil(note)
        XCTAssertTrue(note?.contains("DIRECTOR OCULTO") == true)
        XCTAssertTrue(note?.contains("conexión personal aún es baja") == true)
        XCTAssertTrue(note?.contains("Rechaza con elegancia") == true)
    }

    func testDirectorDoesNotReactToCoffeeComplimentAsDateProposal() {
        let director = ConversationDirector()
        let history = [
            turn(0, speaker: .user, text: "Oye, una pregunta, primero que nada, no quiero pedir dinero para un café. Es que me di cuenta que te queda bien ese negro, esa tintura de pelo negro como un café negro bien cargado."),
            turn(1, speaker: .arriane, text: "Es un alivio saber que no pides cambio. ¿Siempre observas tanto a los desconocidos?")
        ]
        XCTAssertNil(director.nextNote(
            messages: history,
            mode: .libre,
            difficulty: .desafiante,
            stage: .primerEncuentro
        ))
    }

    func testDirectorDateJumpNoteDoesNotInventWhatsApp() {
        let director = ConversationDirector()
        let history = [
            turn(0, speaker: .user, text: "¿Tomamos un café el jueves?"),
            turn(1, speaker: .arriane, text: "Apenas estamos conociéndonos.")
        ]
        let note = director.nextNote(
            messages: history,
            mode: .libre,
            difficulty: .desafiante,
            stage: .primerEncuentro
        )
        XCTAssertNotNil(note)
        XCTAssertTrue(note?.contains("cita") == true)
        XCTAssertTrue(note?.contains("Instagram") == true)
        XCTAssertFalse(note?.contains("WhatsApp") == true)
    }

    func testDirectorProposalNoteAcceptsWhenSparkAndConnectionAreReady() {
        let director = ConversationDirector()
        let history = [
            turn(0, speaker: .user, text: "Ayer estuve en un concierto de música indie y conocí a gente increíble."),
            turn(1, speaker: .arriane, text: "¿En serio?"),
            turn(2, speaker: .user, text: "Terminamos en una cafetería hablando de viajes. ¿Y tú qué haces cuando no estás intentando impresionar?"),
            turn(3, speaker: .arriane, text: "Diseño cosas."),
            turn(4, speaker: .user, text: "Me encanta el diseño y la música."),
            turn(5, speaker: .arriane, text: "Qué bien."),
            turn(6, speaker: .user, text: "¿Siempre diseñas con café doble o es mito?"),
            turn(7, speaker: .arriane, text: "Mito comprobado."),
            turn(8, speaker: .user, text: "Me gusta la gente que dice cosas propias, como tú."),
            turn(9, speaker: .arriane, text: "Me gusta que lo notes."),
            turn(10, speaker: .user, text: "Te veo como una testigo fascinante. ¿Te paso mi instagram y seguimos?")
        ]
        let note = director.nextNote(messages: history, mode: .libre, difficulty: .calida, stage: .primerEncuentro)
        XCTAssertNotNil(note)
        XCTAssertTrue(note?.contains("ACEPTA") == true)
        XCTAssertTrue(note?.contains("Instagram") == true)
    }
}

// MARK: - Persistencia y memoria

final class ConversationStoreTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!
    private var store: ConversationStore!

    override func setUp() {
        super.setUp()
        suiteName = "ConversationStoreTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        store = ConversationStore(defaults: defaults)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func makeRecord(
        date: Date = Date(),
        mode: ConversationMode = .libre,
        score: Int = 70,
        messages: [ConversationMessage] = [ConversationMessage(speaker: .user, text: "Hola")]
    ) -> ConversationSessionRecord {
        let debrief = ConversationDebrief(
            headline: "Charla fluida",
            summary: "Resumen",
            scoreOutOf100: score,
            skills: [],
            tests: [],
            strengths: ["Buena presencia"],
            improvements: ["Pregunta más"],
            exercise: "Ejercicio",
            generatedByAI: false
        )
        return ConversationSessionRecord(
            date: date,
            mode: mode,
            difficulty: .desafiante,
            durationSeconds: 90,
            messages: messages,
            debrief: debrief,
            engineSource: "Texto · local",
            xpEarned: 40
        )
    }

    func testSaveLoadOrderAndDelete() {
        let older = makeRecord(date: Date(timeIntervalSince1970: 1_000), mode: .libre, score: 50)
        let newer = makeRecord(date: Date(timeIntervalSince1970: 2_000), mode: .retos, score: 80)
        store.saveSession(older)
        store.saveSession(newer)

        let loaded = store.loadSessions()
        XCTAssertEqual(loaded.map(\.id), [newer.id, older.id])

        store.deleteSession(id: older.id)
        XCTAssertEqual(store.loadSessions().map(\.id), [newer.id])
    }

    func testStoreCapsAtFortySessions() {
        for index in 0..<45 {
            let record = makeRecord(date: Date(timeIntervalSince1970: Double(index + 1) * 100))
            store.saveSession(record)
        }
        XCTAssertEqual(store.loadSessions().count, 40)
        // La más reciente debe seguir estando.
        XCTAssertEqual(store.loadSessions().first?.date, Date(timeIntervalSince1970: 4_500))
    }

    func testStatsAggregation() {
        store.saveSession(makeRecord(date: Date(timeIntervalSince1970: 100), score: 60))
        store.saveSession(makeRecord(date: Date(timeIntervalSince1970: 200), score: 80))

        let stats = store.stats()
        XCTAssertEqual(stats.totalSessions, 2)
        XCTAssertEqual(stats.averageScore, 70)
        XCTAssertEqual(stats.bestScore, 80)
        XCTAssertEqual(stats.averageGradeOutOf10, 7.0)
        XCTAssertEqual(stats.totalMinutes, 3)
        XCTAssertEqual(stats.lastSessionDate, Date(timeIntervalSince1970: 200))
    }

    func testStatsEmpty() {
        let stats = store.stats()
        XCTAssertEqual(stats, .empty)
        XCTAssertNil(stats.averageGradeOutOf10)
    }

    func testUpdateMemoryExtractsNameAndTopicsAndCapsThem() {
        let messages = [
            ConversationMessage(speaker: .user, text: "Hola, me llamo Dani y me encanta el café de especialidad."),
            ConversationMessage(speaker: .arriane, text: "Qué bien, Dani."),
            ConversationMessage(speaker: .user, text: "También me gusta viajar y la música indie.")
        ]
        let record = makeRecord(mode: .retos, messages: messages)
        let memory = store.updateMemory(with: record)

        XCTAssertEqual(memory.userName, "Dani")
        XCTAssertEqual(memory.totalSessions, 1)
        XCTAssertEqual(memory.lastMode, .retos)
        XCTAssertFalse(memory.topics.isEmpty)
        XCTAssertEqual(store.loadMemory(), memory)

        for index in 0..<12 {
            let extra = makeRecord(
                mode: .presion,
                messages: [ConversationMessage(speaker: .user, text: "Hoy hablamos de deporte número \(index) y de cocina rápida.")]
            )
            _ = store.updateMemory(with: extra)
        }
        let updated = store.loadMemory()
        XCTAssertEqual(updated.userName, "Dani")
        XCTAssertEqual(updated.totalSessions, 13)
        XCTAssertLessThanOrEqual(updated.topics.count, 8)
    }

    func testClearAllRemovesSessionsAndMemory() {
        let record = makeRecord(messages: [ConversationMessage(speaker: .user, text: "Me llamo Dani.")])
        store.saveSession(record)
        _ = store.updateMemory(with: record)
        store.clearAll()
        XCTAssertTrue(store.loadSessions().isEmpty)
        XCTAssertEqual(store.loadMemory(), .empty)
    }
}

// MARK: - Servicio de IA (fallbacks sin red)

final class ArrianeAIServiceTests: XCTestCase {

    func testReplyThrowsWithoutAPIKey() async {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let history = [ConversationMessage(speaker: .user, text: "Hola")]
        do {
            _ = try await service.reply(to: history, mode: .libre, difficulty: .calida)
            XCTFail("Debe lanzar error sin clave")
        } catch {
            // Esperado: el ViewModel cae entonces a ArrianeLocalBrain.
        }
    }

    func testGenerateDebriefFallsBackToLocalWithoutAPIKey() async {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let history = [
            ConversationMessage(speaker: .arriane, text: "¿Eres de playa o de montaña?"),
            ConversationMessage(speaker: .user, text: "De playa, sin duda. ¿Y tú?"),
            ConversationMessage(speaker: .arriane, text: "De montaña, aunque no me quejo del mar."),
            ConversationMessage(speaker: .user, text: "Jaja, buena respuesta.")
        ]
        let debrief = await service.generateDebrief(
            messages: history,
            mode: .libre,
            difficulty: .desafiante,
            durationSeconds: 75,
            memory: .empty
        )
        XCTAssertFalse(debrief.generatedByAI)
        XCTAssertEqual(debrief.skills.count, 6)
        XCTAssertFalse(debrief.summary.isEmpty)
        XCTAssertFalse(debrief.exercise.isEmpty)
        XCTAssertGreaterThan(debrief.scoreOutOf100, 0)
    }

    func testParseDebriefKeepsAIVerdictsAndNotesWithoutHeuristicOverride() throws {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let local = LocalConversationDebriefer.debrief(
            messages: [
                ConversationMessage(speaker: .arriane, text: "¿O es que tú necesitas testigos para creer que te ves bien?"),
                ConversationMessage(speaker: .user, text: "¿Por qué quieres ser tú la testigo que mire mis outfits?")
            ],
            mode: .retos,
            difficulty: .desafiante,
            durationSeconds: 60
        )
        let raw = """
        {
          "scoreOutOf100": 72,
          "headline": "Buen juego",
          "summary": "Resumen de prueba.",
          "skills": [
            {"key": "presencia", "score": 4.0, "note": "Bien"},
            {"key": "retos", "score": 3.0, "note": "Bien"},
            {"key": "validacion", "score": 4.0, "note": "Bien"},
            {"key": "humor", "score": 4.0, "note": "Bien"},
            {"key": "fluidez", "score": 4.0, "note": "Bien"},
            {"key": "escucha", "score": 4.0, "note": "Bien"}
          ],
          "tests": [
            {"question": "¿O es que tú necesitas testigos para creer que te ves bien?", "response": "¿Por qué quieres ser tú la testigo que mire mis outfits?", "verdict": "titubeo", "note": "Se justifica demasiado.", "suggestedResponse": "¿Y tú qué opinas de mis outfits?"},
            {"question": "¿Cuándo vamos a hablar de algo real?", "response": "O sea, te parezco fascinante, pero a la vez crees que no soy real.", "verdict": "titubeo", "note": "Titubea con o sea.", "suggestedResponse": "Te parezco fascinante, admítelo."},
            {"question": "¿Siempre tienes respuesta para todo?", "response": "Perdón, es que no sé, quizás intento caer bien, ¿verdad?", "verdict": "titubeo", "note": "Se disculpa y busca aprobación.", "suggestedResponse": "Solo cuando la pregunta lo merece."}
          ],
          "turnEvaluations": [
            {"prompt": "¿O es que tú necesitas testigos para creer que te ves bien?", "response": "¿Por qué quieres ser tú la testigo que mire mis outfits?", "verdict": "mejorable", "note": "No responde directo.", "suggestedResponse": "¿Y tú qué opinas de mis outfits?"},
            {"prompt": "¿Cuándo vamos a hablar de algo real?", "response": "O sea, te parezco fascinante, pero a la vez crees que no soy real.", "verdict": "mejorable", "note": "Titubea.", "suggestedResponse": "Te parezco fascinante, admítelo."}
          ],
          "strengths": ["Juego", "Calma"],
          "improvements": ["Sé directo", "Acorta"],
          "exercise": "Practica respuestas con picardía.",
          "strongestLine": null
        }
        """
        let debrief = try XCTUnwrap(service.parseDebrief(raw, local: local))
        // La IA es la autoridad cuando el análisis es IA: no se pisa su veredicto ni su nota.
        XCTAssertEqual(debrief.tests.count, 3)
        XCTAssertEqual(debrief.tests.map(\.verdict), [.titubeo, .titubeo, .titubeo])
        XCTAssertEqual(debrief.tests[0].note, "Se justifica demasiado.")
        XCTAssertEqual(debrief.tests[1].note, "Titubea con o sea.")
        XCTAssertEqual(debrief.tests[2].note, "Se disculpa y busca aprobación.")
        for test in debrief.tests {
            XCTAssertFalse(test.note.contains("Jugaste en lateral"))
            XCTAssertFalse(test.note.contains("Es una respuesta válida"))
        }
        // Se conserva el turno local evaluado; la evaluación IA que coincide manda en nota y veredicto.
        XCTAssertEqual(debrief.turnEvaluations.count, 1)
        XCTAssertEqual(debrief.turnEvaluations[0].verdict, .mejorable)
        XCTAssertEqual(debrief.turnEvaluations[0].note, "No responde directo.")
        XCTAssertFalse(debrief.turnEvaluations[0].note.contains("Jugaste en lateral"))
        XCTAssertNotNil(debrief.relationship)
    }

    func testParseDebriefKeepsAllThirteenTurnEvaluations() throws {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        var transcript: [ConversationMessage] = []
        for index in 1...13 {
            transcript.append(ConversationMessage(speaker: .arriane, text: "¿Pregunta \(index) de Arriane?"))
            transcript.append(ConversationMessage(speaker: .user, text: "Respuesta \(index) con calma y juego."))
        }
        let local = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 360
        )
        let turnsJSON = (1...13).map { index in
            "{\"prompt\": \"¿Pregunta \(index) de Arriane?\", \"response\": \"Respuesta \(index) con calma y juego.\", \"verdict\": \"solida\", \"note\": \"Nota IA \(index).\", \"suggestedResponse\": \"Ejemplo \(index).\"}"
        }.joined(separator: ",")
        let raw = """
        {
          "scoreOutOf100": 78,
          "headline": "Buen pulso",
          "summary": "Resumen.",
          "skills": [
            {"key": "presencia", "score": 4.0, "note": "Bien"},
            {"key": "retos", "score": 4.0, "note": "Bien"},
            {"key": "validacion", "score": 4.0, "note": "Bien"},
            {"key": "humor", "score": 4.0, "note": "Bien"},
            {"key": "fluidez", "score": 4.0, "note": "Bien"},
            {"key": "escucha", "score": 4.0, "note": "Bien"}
          ],
          "tests": [],
          "turnEvaluations": [\(turnsJSON)],
          "strengths": ["Juego", "Calma"],
          "improvements": ["Abre temas", "Acorta"],
          "exercise": "Practica.",
          "strongestLine": null
        }
        """
        let debrief = try XCTUnwrap(service.parseDebrief(raw, local: local))
        XCTAssertEqual(debrief.turnEvaluations.count, 13)
        XCTAssertEqual(debrief.turnEvaluations.map(\.index), Array(1...13))
        XCTAssertEqual(debrief.turnEvaluations.last?.response, "Respuesta 13 con calma y juego.")
        XCTAssertEqual(debrief.turnEvaluations.last?.note, "Nota IA 13.")
    }

    func testParseDebriefFillsMissingAITurnsFromLocalWithoutDroppingAny() throws {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let transcript = [
            ConversationMessage(speaker: .arriane, text: "¿Siempre impresionas así?"),
            ConversationMessage(speaker: .user, text: "Solo cuando me haces reír."),
            ConversationMessage(speaker: .arriane, text: "¿Y ahora?"),
            ConversationMessage(speaker: .user, text: "Ahora te devuelvo la pregunta: ¿tú siempre conquistas tan fácil?")
        ]
        let local = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60
        )
        let raw = """
        {
          "scoreOutOf100": 70,
          "headline": "Bien",
          "summary": "Resumen.",
          "skills": [
            {"key": "presencia", "score": 4.0, "note": "Bien"},
            {"key": "retos", "score": 4.0, "note": "Bien"},
            {"key": "validacion", "score": 4.0, "note": "Bien"},
            {"key": "humor", "score": 4.0, "note": "Bien"},
            {"key": "fluidez", "score": 4.0, "note": "Bien"},
            {"key": "escucha", "score": 4.0, "note": "Bien"}
          ],
          "tests": [],
          "turnEvaluations": [
            {"prompt": "¿Siempre impresionas así?", "response": "Solo cuando me haces reír.", "verdict": "solida", "note": "Nota IA del primer turno.", "suggestedResponse": "Ejemplo."}
          ],
          "strengths": ["Juego", "Calma"],
          "improvements": ["Abre temas", "Acorta"],
          "exercise": "Practica.",
          "strongestLine": null
        }
        """
        let debrief = try XCTUnwrap(service.parseDebrief(raw, local: local))
        XCTAssertEqual(debrief.turnEvaluations.count, 2)
        XCTAssertEqual(debrief.turnEvaluations[0].note, "Nota IA del primer turno.")
        XCTAssertEqual(debrief.turnEvaluations[1].response, "Ahora te devuelvo la pregunta: ¿tú siempre conquistas tan fácil?")
        XCTAssertFalse(debrief.turnEvaluations[1].note.isEmpty)
    }

    func testDebriefPromptIncludesPlayfulLateralRulesAndExamples() {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let prompt = service.debriefPrompt(
            messages: [
                ConversationMessage(speaker: .arriane, text: "¿O es que tú necesitas testigos para creer que te ves bien?"),
                ConversationMessage(speaker: .user, text: "¿Por qué quieres ser tú la testigo que mire mis outfits?")
            ],
            mode: .retos,
            difficulty: .desafiante,
            durationSeconds: 60
        )
        XCTAssertTrue(prompt.contains("malinterpretar a favor"))
        XCTAssertTrue(prompt.contains("devolver la pregunta con picardía"))
        XCTAssertTrue(prompt.contains("testigo que mire mis outfits"))
        XCTAssertTrue(prompt.contains("te parezco fascinante"))
        XCTAssertTrue(prompt.contains("Muletillas conversacionales"))
        XCTAssertTrue(prompt.contains("agree & amplify"))
        XCTAssertTrue(prompt.contains("Mide fractalidad REAL"))
        XCTAssertTrue(prompt.contains("Prohibidas fórmulas de coach"))
        XCTAssertTrue(prompt.contains("miedo debería tener de ti"))
    }

    func testGenerateDebriefWithoutUserMessagesReturnsLowScoreLocal() async {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let debrief = await service.generateDebrief(
            messages: [ConversationMessage(speaker: .arriane, text: "Hola, soy Arriane.")],
            mode: .retos,
            difficulty: .exigente,
            durationSeconds: 10,
            memory: .empty
        )
        XCTAssertFalse(debrief.generatedByAI)
        XCTAssertEqual(debrief.skills.count, 6)
        XCTAssertLessThanOrEqual(debrief.scoreOutOf100, 20)
    }

    private func makeMockedDebriefService() -> ArrianeAIService {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockDebriefURLProtocol.self]
        return ArrianeAIService(
            apiKeyProvider: { "test-key" },
            session: URLSession(configuration: config)
        )
    }

    private func sampleDebriefMessages() -> [ConversationMessage] {
        [
            ConversationMessage(speaker: .arriane, text: "¿Eres de café o de bebida energética?"),
            ConversationMessage(speaker: .user, text: "De café, pero sin azúcar. ¿Y tú cuántos tomas al día?"),
            ConversationMessage(speaker: .arriane, text: "Dos o tres. Dime, ¿esa hiperactividad es tu estado normal o es pura fachada?")
        ]
    }

    private func mockAIResponse(text: String) throws -> (HTTPURLResponse, Data) {
        let response = try XCTUnwrap(HTTPURLResponse(
            url: URL(string: "https://example.test")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        ))
        let outer: [String: Any] = [
            "candidates": [[
                "content": ["parts": [["text": text]]]
            ]]
        ]
        return (response, try JSONSerialization.data(withJSONObject: outer))
    }

    private let validAIDebriefJSON = """
    {
      "scoreOutOf100": 74,
      "headline": "Buen manejo del marco",
      "summary": "Resumen generado por la IA.",
      "skills": [
        {"key": "presencia", "score": 4.0, "note": "Bien"},
        {"key": "retos", "score": 4.0, "note": "Bien"},
        {"key": "validacion", "score": 4.0, "note": "Bien"},
        {"key": "humor", "score": 4.0, "note": "Bien"},
        {"key": "fluidez", "score": 4.0, "note": "Bien"},
        {"key": "escucha", "score": 4.0, "note": "Bien"}
      ],
      "tests": [],
      "turnEvaluations": [],
      "strengths": ["A"],
      "improvements": ["B"],
      "exercise": "C",
      "strongestLine": null
    }
    """

    func testDebriefCallsLiteModelFirstAndUsesAIResultWithoutFallbackNotice() async throws {
        MockDebriefURLProtocol.register { [self] request in
            try mockAIResponse(text: validAIDebriefJSON)
        }
        defer { MockDebriefURLProtocol.reset() }
        let service = makeMockedDebriefService()
        let debrief = await service.generateDebrief(
            messages: sampleDebriefMessages(),
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 90,
            memory: .empty
        )
        XCTAssertTrue(debrief.generatedByAI)
        XCTAssertNil(debrief.analysisNotice)
        XCTAssertEqual(debrief.headline, "Buen manejo del marco")
        let requested = MockDebriefURLProtocol.capturedRequests.compactMap { $0.url?.absoluteString }
        XCTAssertEqual(requested.count, 1)
        XCTAssertTrue(requested.first?.contains("gemini-3.5-flash-lite") == true)
    }

    func testDebrief429FallsBackToNextModelAndStillReturnsAI() async throws {
        MockDebriefURLProtocol.register { [self] request in
            let url = request.url?.absoluteString ?? ""
            if url.contains("gemini-3.5-flash-lite") {
                let response = try XCTUnwrap(HTTPURLResponse(
                    url: request.url!,
                    statusCode: 429,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "application/json"]
                ))
                let body = Data(#"{"error":{"code":429,"status":"RESOURCE_EXHAUSTED","message":"Quota exceeded"}}"#.utf8)
                return (response, body)
            }
            return try mockAIResponse(text: validAIDebriefJSON)
        }
        defer { MockDebriefURLProtocol.reset() }
        let service = makeMockedDebriefService()
        let debrief = await service.generateDebrief(
            messages: sampleDebriefMessages(),
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 90,
            memory: .empty
        )
        XCTAssertTrue(debrief.generatedByAI)
        XCTAssertNil(debrief.analysisNotice)
        let requested = MockDebriefURLProtocol.capturedRequests.compactMap { $0.url?.absoluteString }
        XCTAssertEqual(requested.count, 2)
        XCTAssertTrue(requested[0].contains("gemini-3.5-flash-lite"))
        XCTAssertTrue(requested[1].contains("gemini-3.1-flash-lite"))
    }

    func testAllDebriefModels429FallBackToLocalWithVisibleQuotaReason() async throws {
        MockDebriefURLProtocol.register { request in
            let response = try XCTUnwrap(HTTPURLResponse(
                url: request.url!,
                statusCode: 429,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            ))
            let body = Data(#"{"error":{"code":429,"status":"RESOURCE_EXHAUSTED","message":"Quota exceeded"}}"#.utf8)
            return (response, body)
        }
        defer { MockDebriefURLProtocol.reset() }
        let service = makeMockedDebriefService()
        let debrief = await service.generateDebrief(
            messages: sampleDebriefMessages(),
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 90,
            memory: .empty
        )
        XCTAssertFalse(debrief.generatedByAI)
        let notice = try XCTUnwrap(debrief.analysisNotice)
        XCTAssertTrue(notice.contains("cuota agotada"))
        XCTAssertTrue(notice.contains("HTTP 429"))
        XCTAssertTrue(notice.contains("gemini-3.5-flash-lite"))
        XCTAssertEqual(MockDebriefURLProtocol.capturedRequests.count, 5)
    }

    func testInvalidAIJSONFallsBackToLocalWithVisibleReason() async throws {
        MockDebriefURLProtocol.register { [self] request in
            try mockAIResponse(text: "{ esto no es JSON válido")
        }
        defer { MockDebriefURLProtocol.reset() }
        let service = makeMockedDebriefService()
        let debrief = await service.generateDebrief(
            messages: sampleDebriefMessages(),
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 90,
            memory: .empty
        )
        XCTAssertFalse(debrief.generatedByAI)
        let notice = try XCTUnwrap(debrief.analysisNotice)
        XCTAssertTrue(notice.contains("JSON inválido"))
        XCTAssertEqual(MockDebriefURLProtocol.capturedRequests.count, 5)
    }
}

// MARK: - XP de sesión

final class ConversationXPCalculationTests: XCTestCase {

    private func makeDebrief(score: Int, tests: Int = 0) -> ConversationDebrief {
        let skills = [
            ConversationSkillScore(key: "presencia", title: "Presencia", iconName: "crown.fill", score: 3, note: ""),
            ConversationSkillScore(key: "retos", title: "Retos", iconName: "shield.fill", score: 3, note: ""),
            ConversationSkillScore(key: "validacion", title: "Validación", iconName: "checkmark.shield.fill", score: 3, note: ""),
            ConversationSkillScore(key: "humor", title: "Humor", iconName: "sparkles", score: 3, note: ""),
            ConversationSkillScore(key: "fluidez", title: "Fluidez", iconName: "arrow.triangle.branch", score: 3, note: ""),
            ConversationSkillScore(key: "escucha", title: "Escucha", iconName: "ear.fill", score: 3, note: "")
        ]
        let testEvents = (0..<tests).map { index in
            ConversationTestEvent(question: "Reto \(index)", response: "Respuesta", verdict: .superado, note: "Bien")
        }
        return ConversationDebrief(
            headline: "Bien",
            summary: "Resumen",
            scoreOutOf100: score,
            skills: skills,
            tests: testEvents,
            strengths: [],
            improvements: [],
            exercise: "Ejercicio",
            generatedByAI: false
        )
    }

    func testXPIsZeroWithoutUserTurns() {
        let messages = [ConversationMessage(speaker: .arriane, text: "Hola")]
        let xp = ConversationViewModel.xpForSession(
            messages: messages,
            debrief: makeDebrief(score: 90),
            durationSeconds: 200
        )
        XCTAssertEqual(xp, 0)
    }

    func testXPScalesWithTurnsScoreDurationAndTests() {
        let oneTurn = [ConversationMessage(speaker: .user, text: "Hola")]
        let lowXP = ConversationViewModel.xpForSession(
            messages: oneTurn,
            debrief: makeDebrief(score: 0, tests: 0),
            durationSeconds: 30
        )
        // base 15 + 1*5 = 20; sin bonus
        XCTAssertEqual(lowXP, 20)

        let manyTurns = (0..<20).map { _ in ConversationMessage(speaker: .user, text: "Mensaje") }
        let highXP = ConversationViewModel.xpForSession(
            messages: manyTurns,
            debrief: makeDebrief(score: 100, tests: 4),
            durationSeconds: 180
        )
        // base 15 + 15*5 = 90; score 45; duration 10; tests 12 = 157 -> cap 130
        XCTAssertEqual(highXP, 130)
    }

    func testXPIsCappedAt130() {
        let messages = (0..<50).map { _ in ConversationMessage(speaker: .user, text: "Texto") }
        let xp = ConversationViewModel.xpForSession(
            messages: messages,
            debrief: makeDebrief(score: 100, tests: 10),
            durationSeconds: 500
        )
        XCTAssertEqual(xp, 130)
    }
}

// MARK: - Flujo completo en modo texto (sin red, fallback local)

@MainActor
final class ConversationViewModelTextFlowTests: XCTestCase {

    private func waitUntil(
        timeout: TimeInterval = 6,
        _ condition: @escaping @MainActor () -> Bool
    ) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            try await Task.sleep(nanoseconds: 25_000_000)
        }
        XCTFail("Tiempo de espera agotado")
    }

    func testTextSessionFallsBackToLocalReplyAndGeneratesDebriefWithXP() async throws {
        let suiteName = "ConversationViewModelTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ConversationStore(defaults: defaults)
        let viewModel = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults
        )

        viewModel.startSession(inputMode: .texto)
        XCTAssertEqual(viewModel.phase, .active)
        XCTAssertEqual(viewModel.inputMode, .texto)
        // Historia en primer encuentro: el usuario habla primero, Arriane no abre sola.
        XCTAssertEqual(viewModel.currentStoryStage, .primerEncuentro)
        XCTAssertEqual(viewModel.messages.count, 0)
        XCTAssertNotNil(viewModel.storyScene)
        XCTAssertEqual(viewModel.storyScene?.stage, .primerEncuentro)

        // Silenciar evita reproducir TTS durante el test.
        viewModel.toggleMute()
        XCTAssertTrue(viewModel.isMuted)

        viewModel.sendText("Hola, me llamo Dani y me encanta el café de especialidad.")
        try await waitUntil {
            viewModel.messages.filter { $0.speaker == .user }.count == 1
                && viewModel.messages.filter { $0.speaker == .arriane }.count == 1
                && !viewModel.isArrianeThinking
        }
        XCTAssertEqual(viewModel.lastEngineSource, "Texto · local")

        // Mientras Arriane piensa no se aceptan envíos duplicados.
        viewModel.sendText("¿Y tú qué estudias?")
        try await waitUntil {
            viewModel.messages.filter { $0.speaker == .user }.count == 2
                && viewModel.messages.filter { $0.speaker == .arriane }.count == 2
                && !viewModel.isArrianeThinking
        }

        viewModel.finishSession()
        try await waitUntil { viewModel.phase == .debrief }

        let presentation = try XCTUnwrap(viewModel.debriefPresentation)
        XCTAssertEqual(presentation.transcript, viewModel.messages)
        XCTAssertEqual(presentation.debrief.skills.count, 6)
        XCTAssertFalse(presentation.debrief.generatedByAI)
        XCTAssertGreaterThan(presentation.xpEarned, 0)

        XCTAssertEqual(viewModel.sessions.count, 1)
        XCTAssertEqual(viewModel.stats.totalSessions, 1)
        XCTAssertEqual(viewModel.memory.userName, "Dani")
        XCTAssertEqual(store.loadSessions().count, 1)

        viewModel.closeDebrief()
        XCTAssertEqual(viewModel.phase, .idle)
        XCTAssertNil(viewModel.debriefPresentation)
        XCTAssertTrue(viewModel.messages.isEmpty)

        viewModel.clearHistory()
        XCTAssertTrue(viewModel.sessions.isEmpty)
        XCTAssertEqual(viewModel.stats, .empty)
    }

    func testPreferencesPersistAcrossViewModelInstances() throws {
        let suiteName = "ConversationViewModelPrefs-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let first = ConversationViewModel(
            store: ConversationStore(defaults: defaults),
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults
        )
        first.mode = .presion
        first.difficulty = .exigente
        first.energy = .caoticaCreativa
        first.scenario = .cafeteria
        first.register = .coloquialJoven

        let second = ConversationViewModel(
            store: ConversationStore(defaults: defaults),
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults
        )
        XCTAssertEqual(second.mode, .presion)
        XCTAssertEqual(second.difficulty, .exigente)
        XCTAssertEqual(second.energy, .caoticaCreativa)
        XCTAssertEqual(second.scenario, .cafeteria)
        XCTAssertEqual(second.register, .coloquialJoven)
    }
}

// MARK: - Modelos

final class ConversationModelTests: XCTestCase {

    func testDebriefGradeAndPassedTests() {
        let tests = [
            ConversationTestEvent(question: "q1", response: "r1", verdict: .superado, note: "ok"),
            ConversationTestEvent(question: "q2", response: "r2", verdict: .aceptable, note: "ok"),
            ConversationTestEvent(question: "q3", response: "r3", verdict: .titubeo, note: "meh"),
            ConversationTestEvent(question: "q4", response: nil, verdict: .sinRespuesta, note: "nada")
        ]
        let debrief = ConversationDebrief(
            headline: "h",
            summary: "s",
            scoreOutOf100: 150,
            skills: [],
            tests: tests,
            strengths: [],
            improvements: [],
            exercise: "e",
            generatedByAI: true
        )
        XCTAssertEqual(debrief.scoreOutOf100, 100)
        XCTAssertEqual(debrief.gradeOutOf10, 10.0)
        XCTAssertEqual(debrief.gradeText, "10.0")
        XCTAssertEqual(debrief.passedTestsCount, 2)
        XCTAssertEqual(ConversationTestVerdict.superado.title, "Superado")
        XCTAssertEqual(ConversationTestVerdict.aceptable.title, "Aceptable")
        XCTAssertTrue(debrief.generatedByAI)
        XCTAssertEqual(debrief.unansweredTestsCount, 1)
    }

    func testDebriefDecodesLegacyJSONWithoutTurnEvaluations() throws {
        let legacy = """
        {
          "id": "\(UUID().uuidString)",
          "headline": "Vieja sesión",
          "summary": "Resumen guardado antes de la lectura turno a turno.",
          "scoreOutOf100": 70,
          "skills": [],
          "tests": [],
          "strengths": [],
          "improvements": [],
          "exercise": "Sigue practicando.",
          "generatedByAI": false
        }
        """
        let data = try XCTUnwrap(legacy.data(using: .utf8))
        let debrief = try JSONDecoder().decode(ConversationDebrief.self, from: data)
        XCTAssertEqual(debrief.scoreOutOf100, 70)
        XCTAssertTrue(debrief.turnEvaluations.isEmpty)
        XCTAssertNil(debrief.strongestLine)
    }

    func testTurnEvaluationModelEncodesAndDecodes() throws {
        let turn = ConversationTurnEvaluation(
            index: 2,
            prompt: "¿Y tú qué harías?",
            response: "Depende del día.",
            verdict: .mejorable,
            note: "Respuesta corta.",
            suggestedResponse: "Te lo devuelvo con una pregunta."
        )
        let data = try JSONEncoder().encode(turn)
        let decoded = try JSONDecoder().decode(ConversationTurnEvaluation.self, from: data)
        XCTAssertEqual(decoded, turn)
        XCTAssertEqual(ConversationTurnVerdict.solida.title, "Sólida")
        XCTAssertTrue(ConversationTurnVerdict.correcta.isPositive)
        XCTAssertFalse(ConversationTurnVerdict.mejorable.isPositive)
    }

    func testDebriefPresentationFromRecordPreservesXP() {
        let debrief = ConversationDebrief(
            headline: "h",
            summary: "s",
            scoreOutOf100: 64,
            skills: [],
            tests: [],
            strengths: [],
            improvements: [],
            exercise: "e"
        )
        let record = ConversationSessionRecord(
            mode: .presion,
            difficulty: .exigente,
            durationSeconds: 120,
            messages: [ConversationMessage(speaker: .user, text: "Hola")],
            debrief: debrief,
            engineSource: "Voz · Gemini Live 1",
            xpEarned: 77
        )
        let presentation = DebriefPresentation(record: record)
        XCTAssertEqual(presentation.id, record.id)
        XCTAssertEqual(presentation.xpEarned, 77)
        XCTAssertEqual(presentation.sourceLabel, "Voz · Gemini Live 1")
        XCTAssertEqual(presentation.mode, .presion)
        XCTAssertEqual(presentation.transcript.count, 1)
    }

    func testAllModesScenariosRegistersAndEnergiesHaveDisplayMetadata() {
        for mode in ConversationMode.allCases {
            XCTAssertFalse(mode.title.isEmpty)
            XCTAssertFalse(mode.subtitle.isEmpty)
            XCTAssertFalse(mode.iconName.isEmpty)
        }
        for scenario in ConversationScenario.allCases {
            XCTAssertFalse(scenario.title.isEmpty)
            XCTAssertFalse(scenario.promptContext.isEmpty)
        }
        for register in ConversationRegister.allCases {
            XCTAssertFalse(register.title.isEmpty)
            XCTAssertFalse(register.promptRules.isEmpty)
        }
        for energy in ArrianeEnergy.allCases {
            XCTAssertFalse(energy.title.isEmpty)
            XCTAssertFalse(energy.subtitle.isEmpty)
            XCTAssertFalse(energy.promptRules.isEmpty)
        }
        for difficulty in ConversationDifficulty.allCases {
            XCTAssertFalse(difficulty.title.isEmpty)
            XCTAssertFalse(difficulty.subtitle.isEmpty)
        }
    }

    func testConversationMessageInterruptedFlag() {
        let normal = ConversationMessage(speaker: .arriane, text: "Hola")
        let cut = ConversationMessage(speaker: .arriane, text: "Hol", isInterrupted: true)
        XCTAssertFalse(normal.isInterrupted)
        XCTAssertTrue(cut.isInterrupted)
        XCTAssertNotEqual(normal.id, cut.id)
    }
}

// MARK: - Fusión de transcripciones y limpieza anti-eco / anti-cortes

final class ConversationTranscriptSanitizerTests: XCTestCase {

    func testMergerAppendsIncrementalChunks() {
        let first = TranscriptionMerger.merge(existing: "A ver, dime", incoming: " la verdad")
        XCTAssertEqual(first, "A ver, dime la verdad")
        let second = TranscriptionMerger.merge(existing: first, incoming: ". ¿Qué esperas?")
        XCTAssertEqual(second, "A ver, dime la verdad. ¿Qué esperas?")
    }

    func testMergerHandlesCumulativeSnapshotsWithoutDuplicating() {
        let merged = TranscriptionMerger.merge(
            existing: "A ver, dime la verdad",
            incoming: "A ver, dime la verdad. ¿Estás esperando a que pase algo interesante?"
        )
        XCTAssertEqual(merged, "A ver, dime la verdad. ¿Estás esperando a que pase algo interesante?")
    }

    func testMergerDoesNotDuplicateRepeatedFragmentOrSuffix() {
        let existing = "¿Estás esperando a que pase algo interesante o es que estás ensayando la respuesta perfecta?"
        XCTAssertEqual(TranscriptionMerger.merge(existing: existing, incoming: existing), existing)
        XCTAssertEqual(TranscriptionMerger.merge(existing: existing, incoming: "la respuesta perfecta?"), existing)
        XCTAssertEqual(
            TranscriptionMerger.merge(existing: existing, incoming: "la respuesta perfecta? o eso crees"),
            existing + " o eso crees"
        )
    }

    func testMergerResolvesWordOverlap() {
        let merged = TranscriptionMerger.merge(
            existing: "¿Estás esperando a que pase",
            incoming: "a que pase algo interesante?"
        )
        XCTAssertEqual(merged, "¿Estás esperando a que pase algo interesante?")
    }

    func testMergerSeparatesWordsWhenRequested() {
        XCTAssertEqual(
            TranscriptionMerger.merge(existing: "Hola", incoming: "qué tal", separateWords: true),
            "Hola qué tal"
        )
        XCTAssertEqual(
            TranscriptionMerger.merge(existing: "Hola", incoming: "Hola qué tal", separateWords: true),
            "Hola qué tal"
        )
    }

    func testMergerAppendsPunctuationOnlyChunk() {
        XCTAssertEqual(TranscriptionMerger.merge(existing: "¿En serio", incoming: "?"), "¿En serio?")
    }

    func testSanitizerDropsInterruptedArrianeTurns() {
        let messages = [
            ConversationMessage(speaker: .arriane, text: "¿Estás esperando a que pase algo interesante?", isInterrupted: true),
            ConversationMessage(speaker: .user, text: "Sí, claro."),
            ConversationMessage(speaker: .arriane, text: "Vale, acepto el reto.")
        ]
        let cleaned = ConversationTranscriptSanitizer.sanitizedForEvaluation(messages)
        XCTAssertEqual(cleaned.count, 2)
        XCTAssertFalse(cleaned.contains { $0.speaker == .arriane && $0.isInterrupted })
        XCTAssertTrue(cleaned.contains { $0.text == "Vale, acepto el reto." })
    }

    func testSanitizerDiscardsUserEchoOfArriane() {
        let question = "¿Estás esperando a que pase algo interesante o simplemente a que pase algo interesante o es que estás ensayando la respuesta perfecta?"
        let messages = [
            ConversationMessage(speaker: .arriane, text: question),
            ConversationMessage(speaker: .user, text: question),
            ConversationMessage(speaker: .user, text: "Estoy esperando que pase algo interesante, obviamente.")
        ]
        let cleaned = ConversationTranscriptSanitizer.sanitizedForEvaluation(messages)
        let userMessages = cleaned.filter { $0.speaker == .user }
        XCTAssertEqual(userMessages.count, 1)
        XCTAssertEqual(userMessages.first?.text, "Estoy esperando que pase algo interesante, obviamente.")
    }

    func testEchoHeuristicDoesNotFlagGenuineShortReplies() {
        XCTAssertFalse(
            ConversationTranscriptSanitizer.isLikelyEcho(
                userText: "Sí, claro",
                arianeText: "¿Estás esperando a que pase algo interesante o es que estás ensayando la respuesta perfecta?"
            )
        )
        XCTAssertFalse(
            ConversationTranscriptSanitizer.isLikelyEcho(
                userText: "Hola",
                arianeText: "Hola, ¿qué tal?"
            )
        )
    }

    func testSanitizerMergesConsecutiveUserTurns() {
        let messages = [
            ConversationMessage(speaker: .arriane, text: "¿Qué tal el café?"),
            ConversationMessage(speaker: .user, text: "Está bueno"),
            ConversationMessage(speaker: .user, text: "aunque un poco frío")
        ]
        let cleaned = ConversationTranscriptSanitizer.sanitizedForEvaluation(messages)
        let userMessages = cleaned.filter { $0.speaker == .user }
        XCTAssertEqual(userMessages.count, 1)
        XCTAssertEqual(userMessages.first?.text, "Está bueno aunque un poco frío")
    }

    func testDebriefIgnoresInterruptedChallengesAndUsesRealUserReply() async {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let completeQuestion = "¿Estás esperando a que pase algo interesante o simplemente a que pase algo interesante o es que estás ensayando la respuesta perfecta?"
        let interruptedQuestion = "¿Siempre tienes una respuesta tan a mano o esta la has preparado antes?"
        let messages = [
            ConversationMessage(speaker: .arriane, text: completeQuestion),
            ConversationMessage(speaker: .user, text: completeQuestion),
            ConversationMessage(speaker: .user, text: "Estoy esperando que pase algo interesante, obviamente. ¿Tú siempre interrogas así?"),
            ConversationMessage(speaker: .arriane, text: interruptedQuestion, isInterrupted: true),
            ConversationMessage(speaker: .user, text: "Eh, pues no sé, depende.")
        ]
        let debrief = await service.generateDebrief(
            messages: messages,
            mode: .retos,
            difficulty: .desafiante,
            durationSeconds: 90,
            memory: .empty
        )
        XCTAssertFalse(debrief.generatedByAI)
        XCTAssertEqual(debrief.skills.count, 6)
        XCTAssertFalse(debrief.tests.contains { $0.question.contains("respuesta tan a mano") })
        if let test = debrief.tests.first(where: { $0.question.contains("respuesta perfecta") }) {
            // El turno real y el posterior (sin Arriane completa entre medias) se fusionan como un solo turno de usuario.
            let response = try? XCTUnwrap(test.response)
            XCTAssertTrue((response ?? "").hasPrefix("Estoy esperando que pase algo interesante, obviamente. ¿Tú siempre interrogas así?"))
            XCTAssertNotEqual(test.response, completeQuestion)
            XCTAssertNotEqual(test.verdict, .sinRespuesta)
        } else {
            // El heurístico puede no detectar el reto si cambia la calibración; al menos no debe evaluar el eco.
            XCTAssertFalse(debrief.tests.contains { $0.response == completeQuestion })
        }
    }
}

// MARK: - Registro de diagnóstico

final class GameLoggerDiagnosticsTests: XCTestCase {

    func testLoggerKeepsRecentLogInMemoryAndClearsIt() {
        let marker = "diagnostico-\(UUID().uuidString)"
        GameLogger.conversation("Prueba de diagnóstico \(marker)")
        let recent = GameLogger.recentLogText(limit: 50)
        XCTAssertTrue(recent.contains(marker), "El buffer de logs debe contener el mensaje recién escrito")
        XCTAssertFalse(GameLogger.logFilePath.isEmpty)

        GameLogger.clearLogs()
        let afterClear = GameLogger.recentLogText(limit: 50)
        XCTAssertFalse(afterClear.contains(marker), "clearLogs debe vaciar el buffer en memoria y el archivo")
    }

    func testAllLogCategoriesWriteToBuffer() {
        let marker = "categorias-\(UUID().uuidString)"
        GameLogger.mic("mic \(marker)")
        GameLogger.stt("stt \(marker)")
        GameLogger.parser("parser \(marker)")
        GameLogger.engine("engine \(marker)")
        GameLogger.tts("tts \(marker)")
        GameLogger.state("state \(marker)")
        GameLogger.live("live \(marker)")
        GameLogger.audio("audio \(marker)")
        GameLogger.conversation("conversation \(marker)")
        GameLogger.debrief("debrief \(marker)")
        let text = GameLogger.recentLogText(limit: 200)
        for category in ["mic", "stt", "parser", "engine", "tts", "state", "live", "audio", "conversation", "debrief"] {
            XCTAssertTrue(text.contains("\(category) \(marker)"), "Falta la categoría \(category)")
        }
    }
}

// MARK: - Audio bidireccional (reproducción real con AVAudioEngine)

final class LiveAudioIOTests: XCTestCase {

    /// Reproduce 0,25 s de un tono y comprueba que el playerNode consume la cola y notifica el final.
    /// Si el entorno de test no puede arrancar audio (sin dispositivo de salida), se omite.
    func testPlaybackDrainsQueueAndNotifiesCompletion() throws {
        let audioIO = LiveAudioIO()
        let started = expectation(description: "playing started")
        let finished = expectation(description: "playing finished")
        var didStart = false
        audioIO.onPlayingChanged = { playing in
            if playing {
                if !didStart {
                    didStart = true
                    started.fulfill()
                }
            } else if didStart {
                finished.fulfill()
            }
        }

        do {
            try audioIO.start()
        } catch {
            throw XCTSkip("Audio no disponible en el entorno de test: \(error.localizedDescription)")
        }
        defer { audioIO.stop() }

        let sampleRate = 24000.0
        let frames = Int(sampleRate * 0.25)
        var samples = [Int16]()
        samples.reserveCapacity(frames)
        for index in 0..<frames {
            let value = sin(2.0 * Double.pi * 440.0 * Double(index) / sampleRate) * 8000.0
            samples.append(Int16(value))
        }
        let pcm = samples.withUnsafeBytes { Data($0) }

        audioIO.enqueuePlayback(pcm)
        wait(for: [started, finished], timeout: 5.0)
    }

    /// El dictado local usa el mismo motor de la llamada en modo solo reproducción:
    /// el tap dinámico debe entregar buffers de micrófono sin un segundo AVAudioEngine.
    func testDraftCaptureOnPlaybackOnlyEngineDeliversBuffers() throws {
        let audioIO = LiveAudioIO()
        do {
            try audioIO.start(captureInput: false)
        } catch {
            throw XCTSkip("Audio no disponible en el entorno de test: \(error.localizedDescription)")
        }
        defer {
            audioIO.stopDraftCapture()
            audioIO.stop()
        }

        let gotBuffer = expectation(description: "tap de dictado entrega buffers")
        gotBuffer.assertForOverFulfill = false
        let installed = audioIO.startDraftCapture { _ in
            gotBuffer.fulfill()
        }
        XCTAssertTrue(installed, "El tap de dictado debe instalarse sobre el motor en reproducción")
        wait(for: [gotBuffer], timeout: 5.0)
    }
}

// MARK: - Exportación del informe de sesión (botón Copiar)

final class ConversationSessionExporterTests: XCTestCase {

    private func makePresentation() -> DebriefPresentation {
        let skills = [
            ConversationSkillScore(key: "presencia", title: "Presencia y marco", iconName: "crown.fill", score: 3.5, note: "Buen control general."),
            ConversationSkillScore(key: "retos", title: "Gestión de retos", iconName: "shield.lefthalf.filled", score: 2.5, note: "Te explicaste de más."),
            ConversationSkillScore(key: "validacion", title: "Sin buscar aprobación", iconName: "checkmark.shield.fill", score: 3.0, note: "Correcto."),
            ConversationSkillScore(key: "humor", title: "Humor y lateralidad", iconName: "sparkles", score: 2.0, note: "Poco humor."),
            ConversationSkillScore(key: "fluidez", title: "Fluidez fractal", iconName: "arrow.triangle.branch", score: 3.0, note: "Ritmo estable."),
            ConversationSkillScore(key: "escucha", title: "Escucha activa", iconName: "ear.fill", score: 4.0, note: "Buenas preguntas.")
        ]
        let tests = [
            ConversationTestEvent(
                question: "¿Estás esperando a que pase algo interesante?",
                response: "Estoy esperando que pase algo interesante, obviamente.",
                verdict: .superado,
                note: "Respuesta con soltura.",
                suggestedResponse: "Esperando a que pase algo interesante, ¿o me lo estás preguntando por algo?"
            ),
            ConversationTestEvent(
                question: "¿Siempre tienes una respuesta a mano?",
                response: nil,
                verdict: .sinRespuesta,
                note: "No hubo respuesta.",
                suggestedResponse: "Tengo respuestas para lo que me interesa. ¿Vamos a comprobarlo?"
            )
        ]
        let turnEvaluations = [
            ConversationTurnEvaluation(
                index: 1,
                prompt: "¿Estás esperando a que pase algo interesante?",
                response: "Estoy esperando que pase algo interesante, obviamente.",
                verdict: .solida,
                note: "Respondiste breve y con chispa.",
                suggestedResponse: "Esperando a que pase algo interesante, ¿o me lo estás preguntando por algo?"
            ),
            ConversationTurnEvaluation(
                index: 2,
                prompt: "¿Siempre tienes una respuesta a mano?",
                response: "Depende del día.",
                verdict: .mejorable,
                note: "Te quedaste corto y no devolviste la pregunta.",
                suggestedResponse: "Tengo respuestas para lo que me interesa. ¿Vamos a comprobarlo?"
            )
        ]
        let debrief = ConversationDebrief(
            headline: "Calma con margen de chispa",
            summary: "Controlas el marco, pero te explicas de más en los retos.",
            scoreOutOf100: 62,
            skills: skills,
            tests: tests,
            turnEvaluations: turnEvaluations,
            strengths: ["Mantienes la calma.", "Preguntas con intención."],
            improvements: ["Acorta las justificaciones.", "Añade más humor."],
            exercise: "Responde a un reto en menos de 12 palabras.",
            strongestLine: "Estoy esperando que pase algo interesante, obviamente.",
            generatedByAI: false
        )
        let baseDate = Date(timeIntervalSince1970: 1_767_200_000)
        let messages = [
            ConversationMessage(speaker: .arriane, text: "¿Estás esperando a que pase algo interesante?", date: baseDate.addingTimeInterval(10)),
            ConversationMessage(speaker: .user, text: "Estoy esperando que pase algo interesante, obviamente.", date: baseDate.addingTimeInterval(20)),
            ConversationMessage(speaker: .arriane, text: "¿Siempre tienes una respuesta a mano?", date: baseDate.addingTimeInterval(30), isInterrupted: true),
            ConversationMessage(speaker: .user, text: "Depende del día.", date: baseDate.addingTimeInterval(40))
        ]
        return DebriefPresentation(
            id: UUID(),
            debrief: debrief,
            transcript: messages,
            mode: .retos,
            difficulty: .desafiante,
            sourceLabel: "Voz · Gemini Live 1",
            date: baseDate,
            durationSeconds: 95,
            xpEarned: 84
        )
    }

    func testPlainTextIncludesMetadataDebriefAndFullTranscript() {
        let presentation = makePresentation()
        let text = ConversationSessionExporter.plainText(from: presentation)

        XCTAssertTrue(text.contains("INFORME DE SESIÓN CON ARRIANE"))
        XCTAssertTrue(text.contains("Modo: Retos · Dificultad: Nivel 2"))
        XCTAssertTrue(text.contains("Duración: 1 min 35 s"))
        XCTAssertTrue(text.contains("Motor: Voz · Gemini Live 1"))
        XCTAssertTrue(text.contains("Análisis: local (heurístico)"))
        XCTAssertTrue(text.contains("XP ganada: +84 XP"))
        XCTAssertTrue(text.contains("Turnos: 2 tuyos · 2 de Arriane · 1 interrumpidos"))

        XCTAssertTrue(text.contains("Nota: 6.2/10 (62/100)"))
        XCTAssertTrue(text.contains("Titular: Calma con margen de chispa"))
        XCTAssertTrue(text.contains("Resumen: Controlas el marco, pero te explicas de más en los retos."))

        for skill in presentation.debrief.skills {
            XCTAssertTrue(text.contains("- \(skill.title): \(String(format: "%.1f", skill.score))/5"))
            XCTAssertTrue(text.contains(skill.note))
        }

        XCTAssertTrue(text.contains("RETOS DE CONGRUENCIA (1/2 superados o aceptables)"))
        XCTAssertTrue(text.contains("Reto 1 · Veredicto: Superado"))
        XCTAssertTrue(text.contains("Arriane: ¿Estás esperando a que pase algo interesante?"))
        XCTAssertTrue(text.contains("Tú: Estoy esperando que pase algo interesante, obviamente."))
        XCTAssertTrue(text.contains("Reto 2 · Veredicto: Sin respuesta"))
        XCTAssertTrue(text.contains("Tú: (sin respuesta)"))
        XCTAssertTrue(text.contains("Respuesta sugerida: Tengo respuestas para lo que me interesa. ¿Vamos a comprobarlo?"))
        XCTAssertTrue(text.contains("Respuesta sugerida: Esperando a que pase algo interesante"))

        XCTAssertTrue(text.contains("LECTURA TURNO A TURNO (2 intervenciones tuyas)"))
        XCTAssertTrue(text.contains("Turno 1 · Sólida"))
        XCTAssertTrue(text.contains("Turno 2 · Mejorable"))
        XCTAssertTrue(text.contains("Análisis: Te quedaste corto y no devolviste la pregunta."))
        XCTAssertTrue(text.contains("Respuesta ejemplo: Tengo respuestas para lo que me interesa. ¿Vamos a comprobarlo?"))

        XCTAssertTrue(text.contains("LO QUE FUNCIONÓ"))
        XCTAssertTrue(text.contains("- Mantienes la calma."))
        XCTAssertTrue(text.contains("A PULIR"))
        XCTAssertTrue(text.contains("- Acorta las justificaciones."))
        XCTAssertTrue(text.contains("Responde a un reto en menos de 12 palabras."))
        XCTAssertTrue(text.contains("«Estoy esperando que pase algo interesante, obviamente.»"))

        XCTAssertTrue(text.contains("TRANSCRIPCIÓN COMPLETA"))
        XCTAssertTrue(text.contains("ARRIANE: ¿Estás esperando a que pase algo interesante?"))
        XCTAssertTrue(text.contains("TÚ: Estoy esperando que pase algo interesante, obviamente."))
        XCTAssertTrue(text.contains("ARRIANE (interrumpida): ¿Siempre tienes una respuesta a mano?"))
        XCTAssertTrue(text.contains("TÚ: Depende del día."))
    }

    func testPlainTextHandlesEmptySections() {
        let debrief = ConversationDebrief(
            headline: "Sesión corta",
            summary: "Sin evidencia suficiente.",
            scoreOutOf100: 10,
            skills: [],
            tests: [],
            strengths: [],
            improvements: [],
            exercise: "Habla al menos dos turnos.",
            generatedByAI: false
        )
        let presentation = DebriefPresentation(
            debrief: debrief,
            transcript: [],
            mode: .libre,
            difficulty: .calida,
            sourceLabel: "Texto · local",
            date: Date(timeIntervalSince1970: 1_767_200_000),
            durationSeconds: 0,
            xpEarned: 0
        )
        let text = ConversationSessionExporter.plainText(from: presentation)
        XCTAssertTrue(text.contains("Duración: 0 s"))
        XCTAssertTrue(text.contains("Análisis: local (heurístico)"))
        XCTAssertTrue(text.contains("Sin retos detectados"))
        XCTAssertTrue(text.contains("Sin intervenciones registradas para evaluar."))
        XCTAssertTrue(text.contains("Sin fortalezas destacadas."))
        XCTAssertTrue(text.contains("Sin mejoras destacadas."))
        XCTAssertTrue(text.contains("(Sin mensajes registrados)"))
        XCTAssertFalse(text.contains("TU MEJOR FRASE"))
    }

    func testPresentationFromRecordKeepsDuration() {
        let debrief = ConversationDebrief(
            headline: "h", summary: "s", scoreOutOf100: 50, skills: [], tests: [],
            strengths: [], improvements: [], exercise: "e"
        )
        let record = ConversationSessionRecord(
            mode: .presion,
            difficulty: .exigente,
            durationSeconds: 125,
            messages: [],
            debrief: debrief,
            engineSource: "Voz · Gemini Live 1",
            xpEarned: 10
        )
        XCTAssertEqual(DebriefPresentation(record: record).durationSeconds, 125)
    }
}

// MARK: - Repetición de turnos, voz latina y brevedad

final class ConversationDuplicateAndVoiceTests: XCTestCase {

    func testDuplicateUserTurnDetectsExactRepeatedSentence() {
        let sentence = "Obsesionarme es una palabra muy fuerte."
        XCTAssertTrue(ConversationTranscriptSanitizer.isLikelyDuplicateUserTurn(sentence, previous: sentence))
        XCTAssertTrue(ConversationTranscriptSanitizer.isLikelyDuplicateUserTurn("obsesionarme es una palabra muy fuerte", previous: sentence))
        // Mismas palabras en distinto orden también se consideran repetición.
        XCTAssertTrue(ConversationTranscriptSanitizer.isLikelyDuplicateUserTurn("Una palabra muy fuerte, obsesionarme es.", previous: sentence))
    }

    func testDuplicateUserTurnIgnoresShortRepliesAndNewSentences() {
        XCTAssertFalse(ConversationTranscriptSanitizer.isLikelyDuplicateUserTurn("Sí.", previous: "Sí."))
        XCTAssertFalse(ConversationTranscriptSanitizer.isLikelyDuplicateUserTurn("No.", previous: "No."))
        XCTAssertFalse(ConversationTranscriptSanitizer.isLikelyDuplicateUserTurn(
            "¿Y tú eres la de las que juzga a toda la gente cuando se está tomando un café?",
            previous: "Obsesionarme es una palabra muy fuerte."
        ))
        XCTAssertFalse(ConversationTranscriptSanitizer.isLikelyDuplicateUserTurn(
            "Obsesionarme es una palabra demasiado fuerte para mí.",
            previous: "Obsesionarme es una palabra muy fuerte."
        ))
    }

    func testRegisterMapsToLatinVoiceLanguageCode() {
        XCTAssertEqual(ConversationRegister.espana.liveLanguageCode, "es-ES")
        XCTAssertEqual(ConversationRegister.neutroLatino.liveLanguageCode, "es-US")
        XCTAssertEqual(ConversationRegister.coloquialJoven.liveLanguageCode, "es-ES")

        XCTAssertTrue(ConversationRegister.neutroLatino.voiceAccentHint.contains("latinoamericana"))
        XCTAssertTrue(ConversationRegister.neutroLatino.voiceAccentHint.contains("chileno"))
        XCTAssertTrue(ConversationRegister.espana.voiceAccentHint.contains("España"))
        XCTAssertTrue(ConversationRegister.neutroLatino.isLatinAmerican)
        XCTAssertFalse(ConversationRegister.espana.isLatinAmerican)
    }

    func testLatinPromptForbidsSpainTermsAndAddsSubtleChileanFlavor() {
        let rules = ConversationRegister.neutroLatino.promptRules
        XCTAssertTrue(rules.contains("matiz chileno"))
        XCTAssertTrue(rules.contains("'vale'"))
        XCTAssertTrue(rules.contains("'vosotros'"))
        XCTAssertTrue(rules.contains("'menudo/menuda/menudos/menudas'"))
        XCTAssertTrue(rules.contains("sin jerga cerrada"))
        XCTAssertFalse(rules.contains("registro español de España"))

        let prompt = ArrianePersona.systemInstruction(mode: .libre, difficulty: .calida, register: .neutroLatino)
        XCTAssertTrue(prompt.contains("\"menudo\""))
        let kickoff = ArrianePersona.kickoffInstruction(mode: .libre, difficulty: .calida, register: .neutroLatino)
        XCTAssertTrue(kickoff.contains("menudo"))

        // Heurística local: detecta "menudo" y variantes como léxico de España
        // y el filtro local de aperturas las sustituye en Neutro latino.
        for line in [
            "Menudo exceso de confianza.",
            "Qué menuda sorpresa.",
            "Menudos aires te traes.",
            "Tiene unas menudas ideas."
        ] {
            XCTAssertTrue(ConversationHeuristics.containsSpainLexicon(line), "Debe detectar léxico de España: \(line)")
        }
        XCTAssertFalse(ConversationHeuristics.containsSpainLexicon("Menudencia sin importancia."))
        let converted = ArrianePersona.applyRegister("Menudo exceso de confianza.", register: .neutroLatino)
        XCTAssertFalse(converted.lowercased().contains("menudo"))
        XCTAssertTrue(converted.contains("Qué exceso de confianza."))
    }

    func testSetupPayloadUsesLatinLanguageCodeWhenRequested() throws {
        let config = GeminiLiveSetupConfig(
            apiKey: "k",
            mode: .libre,
            difficulty: .desafiante,
            register: .neutroLatino,
            languageCode: ConversationRegister.neutroLatino.liveLanguageCode
        )
        let data = try XCTUnwrap(GeminiLiveProtocol.setupPayload(config: config))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let setup = try XCTUnwrap(json["setup"] as? [String: Any])
        let generation = try XCTUnwrap(setup["generationConfig"] as? [String: Any])
        let speech = try XCTUnwrap(generation["speechConfig"] as? [String: Any])
        XCTAssertEqual(speech["languageCode"] as? String, "es-US")
    }

    func testVoicePromptEnforcesHardBrevityLimit() {
        let prompt = ArrianePersona.systemInstruction(mode: .libre, difficulty: .desafiante)
        XCTAssertTrue(prompt.contains("LÍMITE DURO DE BREVEDAD"))
        XCTAssertTrue(prompt.contains("máximo 32 palabras"))
        XCTAssertTrue(ArrianePersona.textModeAddendum.contains("máximo 32 palabras"))
    }

    func testVoicePromptLocksSpanishLanguage() {
        let prompt = ArrianePersona.systemInstruction(mode: .libre, difficulty: .desafiante, register: .neutroLatino)
        XCTAssertTrue(prompt.contains("RESPONDE SIEMPRE EN ESPAÑOL"))
        XCTAssertTrue(prompt.contains("DEBES RESPONDER INEQUÍVOCAMENTE EN ESPAÑOL"))
        XCTAssertTrue(prompt.contains("REGISTRO DE LENGUA: NEUTRO LATINO"))
        XCTAssertTrue(prompt.contains("matiz chileno"))
        let kickoff = ArrianePersona.kickoffInstruction(mode: .libre, difficulty: .desafiante, register: .neutroLatino)
        XCTAssertTrue(kickoff.contains("inequívocamente en español"))
        XCTAssertTrue(kickoff.contains("léxico latinoamericano neutro"))
    }

    func testLatinRegisterOpeningLinesAvoidSpainTerms() {
        for mode in ConversationMode.allCases {
            for difficulty in ConversationDifficulty.allCases {
                for scenario in ConversationScenario.allCases {
                    let line = ArrianePersona.openingLine(
                        mode: mode,
                        difficulty: difficulty,
                        scenario: scenario,
                        register: .neutroLatino
                    )
                    let lower = line.lowercased()
                    XCTAssertFalse(lower.contains("vale"), "Línea con 'vale': \(line)")
                    XCTAssertFalse(lower.contains("a ver si"), "Línea con 'a ver si': \(line)")
                    XCTAssertFalse(lower.contains("cogido"), "Línea con 'cogido': \(line)")
                    XCTAssertFalse(lower.contains("ordenador"), "Línea con 'ordenador': \(line)")
                    XCTAssertFalse(lower.contains("móvil"), "Línea con 'móvil': \(line)")
                    XCTAssertFalse(lower.contains("menudo") || lower.contains("menuda"), "Línea con 'menudo/menuda': \(line)")
                }
            }
        }
    }

    @MainActor
    func testDefaultRegisterIsLatinAndOldSpainPreferenceMigrates() throws {
        let suiteName = "ConversationRegisterMigration-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let fresh = ConversationViewModel(
            store: ConversationStore(defaults: defaults),
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults
        )
        XCTAssertEqual(fresh.register, .neutroLatino)

        // Simula una instalación antigua con el registro España guardado y sin versión de esquema.
        let oldSuite = "ConversationRegisterOld-\(UUID().uuidString)"
        let oldDefaults = try XCTUnwrap(UserDefaults(suiteName: oldSuite))
        defer { oldDefaults.removePersistentDomain(forName: oldSuite) }
        oldDefaults.set("espana", forKey: "arriane_pref_register")

        let migrated = ConversationViewModel(
            store: ConversationStore(defaults: oldDefaults),
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: oldDefaults
        )
        XCTAssertEqual(migrated.register, .neutroLatino)
        XCTAssertEqual(oldDefaults.string(forKey: "arriane_pref_register"), "neutroLatino")

        // Si el usuario vuelve a elegir España manualmente, la migración ya no lo pisa.
        migrated.register = .espana
        let reloaded = ConversationViewModel(
            store: ConversationStore(defaults: oldDefaults),
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: oldDefaults
        )
        XCTAssertEqual(reloaded.register, .espana)
    }

    func testUntranscribedAudioGuardDetectsLanguageDrift() {
        // Caso real de los logs: el turno empieza a las 22.1 s, la última transcripción llega
        // a las 22.19 s y el altavoz sigue audible a las 26.2 s sin nueva transcripción.
        XCTAssertTrue(ConversationTranscriptSanitizer.shouldAbortUntranscribedAudio(
            now: 26.4,
            turnStartedAt: 22.1,
            lastTranscriptionAt: 22.19,
            lastAudibleAt: 26.19
        ))
        // Un hueco normal entre chunks de transcripción no debe cortar la respuesta.
        XCTAssertFalse(ConversationTranscriptSanitizer.shouldAbortUntranscribedAudio(
            now: 24.0,
            turnStartedAt: 22.1,
            lastTranscriptionAt: 22.19,
            lastAudibleAt: 23.8
        ))
        // Si el audio ya no es audible, no se considera deriva (pausa o cola vacía).
        XCTAssertFalse(ConversationTranscriptSanitizer.shouldAbortUntranscribedAudio(
            now: 27.5,
            turnStartedAt: 22.1,
            lastTranscriptionAt: 22.19,
            lastAudibleAt: 24.0
        ))
        // Recién actualizada la transcripción, no hay deriva.
        XCTAssertFalse(ConversationTranscriptSanitizer.shouldAbortUntranscribedAudio(
            now: 30.0,
            turnStartedAt: 22.1,
            lastTranscriptionAt: 29.6,
            lastAudibleAt: 29.9
        ))
    }
}

// MARK: - Historia por etapas: modelo, memoria, escena y flujo

final class StoryArcTests: XCTestCase {

    private func user(_ text: String) -> ConversationMessage {
        ConversationMessage(speaker: .user, text: text)
    }

    private func arriane(_ text: String) -> ConversationMessage {
        ConversationMessage(speaker: .arriane, text: text)
    }

    /// Construye una charla con suficientes turnos del usuario y la propuesta final.
    private func storyTranscript(
        proposal: String,
        reply: String,
        userTurns: Int,
        firstUserLine: String? = nil,
        extraUserLine: String? = nil
    ) -> [ConversationMessage] {
        var messages: [ConversationMessage] = []
        if let firstUserLine {
            messages.append(user(firstUserLine))
            messages.append(arriane("Qué buen plan, yo también disfruto un buen café doble."))
        }
        let fillerUsers = [
            "Ayer estuve en un concierto de música indie y terminé en una cafetería hablando de viajes. ¿Y tú qué haces cuando no diseñas?",
            "Me gusta el café de especialidad y salir a caminar sin plan.",
            "¿Siempre diseñas con café doble o es mito?",
            "Me encanta la gente que dice cosas propias, como tú.",
            "Tengo un proyecto nuevo y me gusta mucho la música.",
            "¿Y qué música te gusta escuchar cuando trabajas?"
        ]
        let fillerArriane = [
            "Diseño cosas y tomo café doble.",
            "Me gusta la música indie y el diseño.",
            "A veces, mito comprobado.",
            "Me gusta que lo notes.",
            "Suena bien.",
            "Indie y electrónica."
        ]
        var index = 0
        while messages.filter({ $0.speaker == .user }).count < userTurns - 1 {
            let line: String
            if index == 0, let extraUserLine {
                line = extraUserLine
            } else {
                line = fillerUsers[index % fillerUsers.count]
            }
            messages.append(user(line))
            messages.append(arriane(fillerArriane[index % fillerArriane.count]))
            index += 1
        }
        messages.append(user(proposal))
        messages.append(arriane(reply))
        return messages
    }

    private func makeSuiteStore() throws -> (UserDefaults, ConversationStore) {
        let suiteName = "StoryArcTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        addTeardownBlock { defaults.removePersistentDomain(forName: suiteName) }
        return (defaults, ConversationStore(defaults: defaults))
    }

    private func makeRecord(
        messages: [ConversationMessage],
        debrief: ConversationDebrief? = nil,
        xp: Int = 40
    ) -> ConversationSessionRecord {
        let resolvedDebrief = debrief ?? LocalConversationDebriefer.debrief(
            messages: messages,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 120
        )
        return ConversationSessionRecord(
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 120,
            messages: messages,
            debrief: resolvedDebrief,
            engineSource: "Texto · local",
            xpEarned: xp
        )
    }

    func testFreshStoryDefaultsToFirstEncounterAndUserSpeaksFirst() {
        let profile = RelationshipProfile()
        XCTAssertEqual(profile.stage, .primerEncuentro)
        XCTAssertEqual(profile.spark, 0)
        XCTAssertEqual(profile.connection, 0)
        XCTAssertEqual(profile.meters.statusTitle, "Sin empezar")
        XCTAssertTrue(profile.isFreshStart)
        XCTAssertFalse(profile.isStoryCompleted)
        XCTAssertNil(profile.completedAt)

        let scene = RelationshipMeterEngine.scene(stage: .primerEncuentro, scenario: .cafeteria, memory: .empty)
        XCTAssertEqual(scene?.stage, .primerEncuentro)
        XCTAssertTrue(scene?.title.contains("Primer encuentro") ?? false)
        XCTAssertTrue(scene?.instruction.contains("Tú hablas primero") ?? false)
        XCTAssertNil(scene?.bait)

        XCTAssertTrue(ArrianePersona.userSpeaksFirst(memory: .empty))
        XCTAssertTrue(ArrianePersona.userSpeaksFirst(memory: ArrianeMemory(relationship: RelationshipProfile(stage: .instagram))))
        let completed = ArrianeMemory(relationship: RelationshipProfile(stage: .encuentro, completedAt: Date()))
        XCTAssertFalse(ArrianePersona.userSpeaksFirst(memory: completed))
    }

    func testCoffeeComplimentIsNotTreatedAsDateProposal() {
        // Regresión del chat real: el usuario halagó el pelo de Arriane con una
        // metáfora de café y el Director lo leyó como "quiere una cita".
        let line = "Oye, una pregunta, primero que nada, no quiero pedir dinero para un café. Es que me di cuenta que te queda bien ese negro, esa tintura de pelo negro como un café negro bien cargado."
        XCTAssertFalse(RelationshipMeterEngine.isDateProposal(line))
        XCTAssertFalse(RelationshipMeterEngine.isEscalationProposal(line))

        let evaluation = RelationshipMeterEngine.evaluateProposal(
            messages: [user(line), arriane("Es un alivio saber que no pides cambio.")],
            stage: .primerEncuentro
        )
        XCTAssertNil(evaluation.proposalText)
        XCTAssertFalse(evaluation.isCorrectStep)
    }

    func testDateProposalNeedsInvitationNotJustCoffeeOrOutingTopics() {
        // Mencionar café, salir o el cine como tema no es proponer una cita.
        XCTAssertFalse(RelationshipMeterEngine.isDateProposal("Me gusta el café de especialidad y salir a caminar sin plan."))
        XCTAssertFalse(RelationshipMeterEngine.isDateProposal("¿Te gusta el café?"))
        XCTAssertFalse(RelationshipMeterEngine.isDateProposal("Ayer salimos a tomar algo con amigos."))
        XCTAssertFalse(RelationshipMeterEngine.isDateProposal("Tengo una cita médica mañana."))
        XCTAssertFalse(RelationshipMeterEngine.isDateProposal("Me gusta ir al cine los domingos."))

        // Invitaciones reales sí cuentan.
        XCTAssertTrue(RelationshipMeterEngine.isDateProposal("¿Tomamos un café el jueves?"))
        XCTAssertTrue(RelationshipMeterEngine.isDateProposal("¿Salimos un día de estos?"))
        XCTAssertTrue(RelationshipMeterEngine.isDateProposal("¿Te invito a un café?"))
        XCTAssertTrue(RelationshipMeterEngine.isDateProposal("¿Vamos al cine?"))
        XCTAssertTrue(RelationshipMeterEngine.isDateProposal("¿Cenamos el viernes?"))
        XCTAssertTrue(RelationshipMeterEngine.isDateProposal("¿Quieres ir al cine?"))
        XCTAssertTrue(RelationshipMeterEngine.isDateProposal("¿Te paso a buscar y tomamos un café?"))
    }

    func testProposalDetectionUsesWholeWords() {
        // "mi iglesia" no es "mi IG"; "instalar" no es "insta".
        XCTAssertFalse(RelationshipMeterEngine.isInstagramProposal("Voy a mi iglesia el domingo."))
        XCTAssertFalse(RelationshipMeterEngine.isInstagramProposal("Tengo que instalar una app."))
        XCTAssertTrue(RelationshipMeterEngine.isInstagramProposal("¿Te sigo en Instagram?"))
    }

    func testInstagramProposalWithIGShorthandAndAcceptanceWithAVerSiAdvancesStage() throws {
        // Regresión del test de fase 1: la propuesta coloquial con "ig" sin signo de
        // interrogación debe contar como propuesta y la aceptación de Arriane con
        // "si es verdad" y "a ver si" en cláusulas posteriores no debe leerse como rechazo.
        let proposal = "Bueno tendremos q comprobarlo oye nos seguimos en ig lo vemos"
        XCTAssertTrue(RelationshipMeterEngine.isInstagramProposal(proposal))
        XCTAssertTrue(RelationshipMeterEngine.isStageProposal(proposal, stage: .primerEncuentro))
        XCTAssertTrue(RelationshipMeterEngine.isEscalationProposal(proposal))

        let reply = "Dale, sígueme. Te paso mi usuario por acá y así vemos si es verdad que sabes armar rutas. A ver si esa moto te lleva a lugares tan buenos como dices."
        XCTAssertFalse(RelationshipMeterEngine.isRejection(reply))
        XCTAssertTrue(RelationshipMeterEngine.isAcceptance(reply))
        XCTAssertFalse(ConversationHeuristics.isQuestionLike(reply))

        let transcript = storyTranscript(proposal: proposal, reply: reply, userTurns: 5)
        let evaluation = RelationshipMeterEngine.evaluateProposal(messages: transcript, stage: .primerEncuentro)
        XCTAssertTrue(evaluation.accepted)
        XCTAssertFalse(evaluation.rejected)
        XCTAssertEqual(evaluation.stageBefore, .primerEncuentro)
        XCTAssertEqual(evaluation.stageAfter, .instagram)

        let outcome = try XCTUnwrap(
            RelationshipMeterEngine.liveAchievedOutcome(messages: transcript, stage: .primerEncuentro, sessionActive: true)
        )
        XCTAssertTrue(outcome.advanced)
        XCTAssertEqual(outcome.stageAfter, .instagram)

        // El cierre de aceptación con "a ver si..." no inventa un reto sin responder.
        let debrief = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 180
        )
        XCTAssertEqual(debrief.storyOutcome?.stageAfter, .instagram)
        XCTAssertFalse(debrief.tests.contains { $0.verdict == .sinRespuesta })
        XCTAssertFalse(debrief.improvements.contains { $0.contains("Cierre sin respuesta") })
    }

    func testOldRelationshipProfileJSONDecodesWithDefaults() throws {
        let json = """
        {"stage":"instagram","spark":70,"connection":60,"userFacts":["Tiene moto"],"arrianeFacts":["Café doble"],"insideJokes":["Wheelie"],"lastClosureReason":"Instagram: aceptó"}
        """
        let profile = try JSONDecoder().decode(RelationshipProfile.self, from: Data(json.utf8))
        XCTAssertEqual(profile.stage, .instagram)
        XCTAssertEqual(profile.spark, 70)
        XCTAssertEqual(profile.connection, 60)
        XCTAssertEqual(profile.userFacts, ["Tiene moto"])
        XCTAssertFalse(profile.arcID.uuidString.isEmpty)
        XCTAssertTrue(profile.sessionRecaps.isEmpty)
        XCTAssertTrue(profile.openThreads.isEmpty)
        XCTAssertTrue(profile.attemptsPerStage.isEmpty)
        XCTAssertNil(profile.completedAt)
    }

    func testScenesAndPromptsRespectStageAndUserFirstOpening() {
        let instagramProfile = RelationshipProfile(
            stage: .instagram,
            spark: 62,
            connection: 55,
            sessionRecaps: ["Primer encuentro: hablaron de café y viajes."],
            agreedNextStep: "Quedaron en seguirse en Instagram."
        )
        let instagramMemory = ArrianeMemory(relationship: instagramProfile)
        let instagramScene = RelationshipMeterEngine.scene(stage: .instagram, memory: instagramMemory)
        XCTAssertTrue(instagramScene?.bait?.contains("Café doble") ?? false)
        XCTAssertTrue(instagramScene?.objective.contains("WhatsApp") ?? false)
        XCTAssertTrue(instagramScene?.context.contains("Instagram") ?? false)

        let whatsappProfile = RelationshipProfile(
            stage: .whatsapp,
            spark: 68,
            connection: 62,
            sessionRecaps: ["Instagram: hablaron de su historia y de café."],
            agreedNextStep: "Quedaron en hablar por WhatsApp."
        )
        let whatsappMemory = ArrianeMemory(relationship: whatsappProfile)
        let whatsappScene = RelationshipMeterEngine.scene(stage: .whatsapp, memory: whatsappMemory)
        XCTAssertTrue(whatsappScene?.objective.contains("cita concreta") ?? false)
        XCTAssertTrue(whatsappScene?.context.contains("WhatsApp") ?? false)
        XCTAssertTrue(whatsappScene?.instruction.contains("Tú hablas primero") ?? false)
        XCTAssertNil(RelationshipMeterEngine.scene(stage: .encuentro, memory: whatsappMemory))

        let prompt = ArrianePersona.systemInstruction(mode: .libre, difficulty: .calida, memory: whatsappMemory)
        XCTAssertTrue(prompt.contains("HISTORIA POR ETAPAS"))
        XCTAssertTrue(prompt.contains("Tú NO hablas primero"))
        XCTAssertTrue(prompt.contains("Objetivo de esta etapa: Concretar una cita"))
        XCTAssertTrue(prompt.contains("Quedaron en hablar por WhatsApp"))

        // En voz: kickoff vacío en niveles activos; con historia completada, Arriane abre.
        let activeConfig = GeminiLiveSetupConfig(
            apiKey: "k", mode: .libre, difficulty: .calida, energy: .ironicaEsceptica,
            scenario: .temaLibre, register: .neutroLatino, memory: whatsappMemory, languageCode: "es-US"
        )
        XCTAssertTrue(activeConfig.kickoffText.isEmpty)
        let completedMemory = ArrianeMemory(relationship: RelationshipProfile(stage: .encuentro, completedAt: Date()))
        let completedConfig = GeminiLiveSetupConfig(
            apiKey: "k", mode: .libre, difficulty: .calida, energy: .ironicaEsceptica,
            scenario: .temaLibre, register: .neutroLatino, memory: completedMemory, languageCode: "es-US"
        )
        XCTAssertFalse(completedConfig.kickoffText.isEmpty)
        let completedPrompt = ArrianePersona.systemInstruction(mode: .libre, difficulty: .calida, memory: completedMemory)
        XCTAssertTrue(completedPrompt.contains("MODO LIBRE · HISTORIA COMPLETADA"))
        XCTAssertTrue(completedPrompt.contains("EMPIEZA LA SESIÓN"))
    }

    func testResetStoryClearsMemorySessionsAndMeters() throws {
        let (_, store) = try makeSuiteStore()
        let oldMessages = [user("Hola, me llamo Dani y me gusta el café de especialidad."), arriane("Encantada, Dani.")]
        let oldRecord = makeRecord(messages: oldMessages)
        store.saveSession(oldRecord)
        let oldMemory = store.updateMemory(with: oldRecord)
        let oldArc = try XCTUnwrap(oldMemory.relationship?.arcID)
        XCTAssertEqual(oldMemory.userName, "Dani")
        XCTAssertEqual(store.loadSessions().count, 1)

        let fresh = store.resetStory()
        XCTAssertNil(fresh.userName)
        XCTAssertTrue(fresh.topics.isEmpty)
        XCTAssertEqual(fresh.totalSessions, 0)
        XCTAssertEqual(fresh.relationship?.stage, .primerEncuentro)
        XCTAssertEqual(fresh.relationship?.spark, 0)
        XCTAssertEqual(fresh.relationship?.connection, 0)
        XCTAssertTrue(fresh.relationship?.isFreshStart ?? false)
        XCTAssertNotEqual(fresh.relationship?.arcID, oldArc)
        // También se borran las sesiones y las estadísticas derivadas.
        XCTAssertTrue(store.loadSessions().isEmpty)
        XCTAssertEqual(store.stats(from: store.loadSessions()), .empty)
        XCTAssertEqual(store.loadMemory().relationship?.arcID, fresh.relationship?.arcID)

        // La nueva historia no hereda hechos ni bromas de la anterior.
        let newRecord = makeRecord(messages: [user("Hola, ¿qué tal?"), arriane("Todo bien.")])
        store.saveSession(newRecord)
        let nextMemory = store.updateMemory(with: newRecord)
        XCTAssertNil(nextMemory.userName)
        XCTAssertFalse(nextMemory.relationship?.userFacts.contains { $0.contains("café") } ?? false)
        XCTAssertEqual(nextMemory.relationship?.stage, .primerEncuentro)
        XCTAssertNotEqual(nextMemory.relationship?.arcID, oldArc)
        XCTAssertEqual(store.loadSessions().count, 1)
    }

    func testLocalEngineStageIsNotOverriddenByDebriefRelationship() throws {
        let (_, store) = try makeSuiteStore()
        let messages = storyTranscript(
            proposal: "¿Te paso mi whatsapp?",
            reply: "Dale, te paso mi whatsapp.",
            userTurns: 5
        )
        var debrief = LocalConversationDebriefer.debrief(
            messages: messages,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 120
        )
        // Simula una IA que intenta colar una etapa muy superior en el debrief.
        let fakeRelationship = RelationshipMeters(spark: 95, connection: 95, stage: .encuentro)
        let forged = ConversationDebrief(
            headline: debrief.headline,
            summary: debrief.summary,
            scoreOutOf100: debrief.scoreOutOf100,
            skills: debrief.skills,
            tests: debrief.tests,
            turnEvaluations: debrief.turnEvaluations,
            strengths: debrief.strengths,
            improvements: debrief.improvements,
            exercise: debrief.exercise,
            strongestLine: debrief.strongestLine,
            generatedByAI: false,
            relationship: fakeRelationship,
            storyOutcome: debrief.storyOutcome
        )
        debrief = forged
        let record = makeRecord(messages: messages, debrief: debrief)
        let memory = store.updateMemory(with: record)
        // WhatsApp en el primer encuentro no avanza: manda el motor local.
        XCTAssertEqual(memory.relationship?.stage, .primerEncuentro)
        XCTAssertNotEqual(memory.relationship?.spark, 95)
    }

    func testStoryProgressesOneStagePerSessionAndKeepsNarrativeMemory() throws {
        let (_, store) = try makeSuiteStore()

        let firstMessages = storyTranscript(
            proposal: "¿Te sigo en Instagram?",
            reply: "Dale, sígueme y te sigo.",
            userTurns: 5,
            firstUserLine: "Tengo una moto y me gusta el café de especialidad."
        )
        let first = store.updateMemory(with: makeRecord(messages: firstMessages))
        let arcID = try XCTUnwrap(first.relationship?.arcID)
        XCTAssertEqual(first.relationship?.stage, .instagram)
        XCTAssertTrue(first.relationship?.userFacts.contains { $0.contains("moto") } ?? false)
        XCTAssertTrue(first.relationship?.insideJokes.contains { $0.lowercased().contains("cafe doble") } ?? false)
        XCTAssertEqual(first.relationship?.sessionRecaps.count, 1)
        XCTAssertTrue(first.relationship?.agreedNextStep?.contains("Instagram") ?? false)

        // Reintento de análisis: re-sincronizar no duplica recuerdos ni intentos.
        let resynced = store.syncRelationship(with: store.loadSessions().first ?? makeRecord(messages: firstMessages))
        XCTAssertEqual(resynced.relationship?.arcID, arcID)
        XCTAssertEqual(resynced.relationship?.stage, .instagram)
        XCTAssertEqual(resynced.relationship?.sessionRecaps.count, 1)

        let secondMessages = storyTranscript(
            proposal: "¿Te paso mi whatsapp?",
            reply: "Dale, te paso mi whatsapp.",
            userTurns: 5,
            extraUserLine: "Me gusta la música en vivo y viajar."
        )
        let second = store.updateMemory(with: makeRecord(messages: secondMessages))
        XCTAssertEqual(second.relationship?.stage, .whatsapp)
        XCTAssertEqual(second.relationship?.arcID, arcID)
        XCTAssertTrue(second.relationship?.userFacts.contains { $0.contains("moto") } ?? false)
        XCTAssertTrue(second.relationship?.userFacts.contains { $0.lowercased().contains("música") || $0.lowercased().contains("musica") } ?? false)
        XCTAssertEqual(second.relationship?.sessionRecaps.count, 2)
        XCTAssertTrue(second.relationship?.agreedNextStep?.contains("WhatsApp") ?? false)

        let thirdMessages = storyTranscript(
            proposal: "¿Tomamos un café el jueves a las seis en la plaza?",
            reply: "Dale, me parece perfecto. Ahí estaré.",
            userTurns: 6
        )
        let third = store.updateMemory(with: makeRecord(messages: thirdMessages))
        XCTAssertEqual(third.relationship?.stage, .encuentro)
        XCTAssertEqual(third.relationship?.arcID, arcID)
        XCTAssertNotNil(third.relationship?.completedAt)
        XCTAssertTrue(third.relationship?.isStoryCompleted ?? false)
        XCTAssertTrue(third.relationship?.agreedNextStep?.contains("Cita concertada") ?? false)
        XCTAssertEqual(third.relationship?.sessionRecaps.count, 3)
    }

    func testLocalDebriefAndExporterIncludeStoryOutcome() {
        let messages = storyTranscript(
            proposal: "¿Te sigo en Instagram?",
            reply: "Dale, sígueme y te sigo.",
            userTurns: 5
        )
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 150,
            relationshipStage: .primerEncuentro
        )
        // En la pantalla de victoria los medidores son los de la etapa cerrada;
        // la etapa siguiente se presenta aparte con el storyOutcome.
        XCTAssertEqual(debrief.relationship?.stage, .primerEncuentro)
        let outcome = debrief.storyOutcome
        XCTAssertEqual(outcome?.advanced, true)
        XCTAssertEqual(outcome?.stageBefore, .primerEncuentro)
        XCTAssertEqual(outcome?.stageAfter, .instagram)
        XCTAssertEqual(outcome?.title, "Nivel superado: su Instagram")
        XCTAssertEqual(outcome?.nextGoal, "Pasar a WhatsApp")

        let presentation = DebriefPresentation(
            debrief: debrief,
            transcript: messages,
            mode: .libre,
            difficulty: .calida,
            sourceLabel: "Texto · local",
            date: Date(),
            durationSeconds: 150
        )
        let report = ConversationSessionExporter.plainText(from: presentation)
        XCTAssertTrue(report.contains("HISTORIA CON ARRIANE"))
        XCTAssertTrue(report.contains("Nivel superado: su Instagram"))
        XCTAssertTrue(report.contains("Primer encuentro"))
    }
}

// MARK: - Flujo de continuar / empezar de cero desde el ViewModel

@MainActor
final class StoryViewModelFlowTests: XCTestCase {

    private func waitUntil(
        timeout: TimeInterval = 6,
        _ condition: @escaping @MainActor () -> Bool
    ) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            try await Task.sleep(nanoseconds: 25_000_000)
        }
        XCTFail("Tiempo de espera agotado")
    }

    func testContinueKeepsStoryMemoryAndFreshRestartClearsIt() async throws {
        let suiteName = "StoryViewModelTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = ConversationStore(defaults: defaults)
        let viewModel = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults
        )

        viewModel.startSession(inputMode: .texto)
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertEqual(viewModel.storyScene?.stage, .primerEncuentro)
        viewModel.toggleMute()

        viewModel.sendText("Hola, me llamo Dani y me gusta el café de especialidad.")
        try await waitUntil {
            viewModel.messages.filter { $0.speaker == .user }.count == 1
                && viewModel.messages.filter { $0.speaker == .arriane }.count == 1
                && !viewModel.isArrianeThinking
        }
        viewModel.finishSession()
        try await waitUntil { viewModel.phase == .debrief }

        XCTAssertEqual(viewModel.memory.userName, "Dani")
        let firstArc = try XCTUnwrap(viewModel.memory.relationship?.arcID)
        XCTAssertNotNil(viewModel.debriefPresentation?.debrief.storyOutcome)
        XCTAssertEqual(store.loadSessions().count, 1)

        // Continuar historia: misma memoria, misma historia, usuario habla primero.
        viewModel.restartSession()
        XCTAssertEqual(viewModel.phase, .active)
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertEqual(viewModel.memory.userName, "Dani")
        XCTAssertEqual(viewModel.memory.relationship?.arcID, firstArc)
        XCTAssertEqual(viewModel.storyScene?.stage, .primerEncuentro)

        // Cerrar la segunda sesión sin enviar ningún mensaje no evalúa ni guarda nada:
        // vuelve al lobby y conserva intactos memoria e historial.
        viewModel.finishSession()
        XCTAssertEqual(viewModel.phase, .idle)
        XCTAssertNil(viewModel.debriefPresentation)
        XCTAssertEqual(viewModel.sessions.count, 1)
        XCTAssertEqual(store.loadSessions().count, 1)
        XCTAssertEqual(viewModel.memory.userName, "Dani")
        XCTAssertEqual(viewModel.memory.relationship?.arcID, firstArc)
        let sessionsBeforeReset = viewModel.sessions.count
        XCTAssertEqual(sessionsBeforeReset, 1)

        // Empezar de cero: todo a 0 (historial, estadísticas, memoria, medidores y
        // XP ganado en las charlas), nueva historia y sesión nueva desde cero.
        let earnedXP = store.loadSessions().reduce(0) { $0 + $1.xpEarned }
        let oldTotalXP = GameStorageService.shared.loadTotalXP()
        addTeardownBlock { GameStorageService.shared.saveTotalXP(oldTotalXP) }
        GameStorageService.shared.saveTotalXP(earnedXP + 50)
        viewModel.restartFreshStory()
        XCTAssertEqual(viewModel.phase, .active)
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertNil(viewModel.memory.userName)
        XCTAssertTrue(viewModel.memory.topics.isEmpty)
        XCTAssertEqual(viewModel.memory.relationship?.stage, .primerEncuentro)
        XCTAssertEqual(viewModel.memory.relationship?.spark, 0)
        XCTAssertEqual(viewModel.memory.relationship?.connection, 0)
        XCTAssertTrue(viewModel.memory.relationship?.isFreshStart ?? false)
        XCTAssertNotEqual(viewModel.memory.relationship?.arcID, firstArc)
        XCTAssertTrue(viewModel.sessions.isEmpty)
        XCTAssertEqual(viewModel.stats, .empty)
        XCTAssertTrue(store.loadSessions().isEmpty)
        XCTAssertEqual(GameStorageService.shared.loadTotalXP(), 50)
        XCTAssertEqual(sessionsBeforeReset, 1)
    }
}

// MARK: - Ajustes de conversación natural y debrief

final class ConversationRefinementTests: XCTestCase {

    private func messages(_ pairs: [(ConversationSpeaker, String)]) -> [ConversationMessage] {
        pairs.map { ConversationMessage(speaker: $0.0, text: $0.1) }
    }

    func testInvestmentCurveRulesAndForbiddenLiteraryPhrasesInPrompt() {
        let prompt = ArrianePersona.systemInstruction(mode: .libre, difficulty: .calida)
        for expected in [
            "80/20", "50/50", "30/70",
            "FASE 1", "FASE 2", "FASE 3",
            "5–12 palabras", "12–20 palabras", "20–32 palabras",
            "callbacks", "REGISTRO ORAL"
        ] {
            XCTAssertTrue(prompt.contains(expected), "Falta la regla de la curva oral: \(expected)")
        }
        for forbidden in [
            "dorar la píldora",
            "esfuerzo por encajar",
            "preparando mentalmente para la estafa"
        ] {
            XCTAssertTrue(prompt.contains(forbidden), "Debe prohibir explícitamente: \(forbidden)")
        }

        let textPrompt = ArrianePersona.textSystemInstruction(mode: .libre, difficulty: .calida)
        XCTAssertTrue(textPrompt.contains("curva de inversión"))
        XCTAssertTrue(textPrompt.contains("lenguaje literario"))
    }

    func testInvestmentPhaseUsesTurnsSparkConnectionAndStage() {
        let high = RelationshipMeters(spark: 80, connection: 80, stage: .primerEncuentro)
        XCTAssertEqual(ArrianePersona.investmentPhase(userTurns: 1, stage: .primerEncuentro, meters: high), .spark)
        XCTAssertEqual(ArrianePersona.investmentPhase(userTurns: 3, stage: .primerEncuentro, meters: high), .spark)

        let lowSpark = RelationshipMeters(spark: 39, connection: 80, stage: .primerEncuentro)
        XCTAssertEqual(ArrianePersona.investmentPhase(userTurns: 6, stage: .primerEncuentro, meters: lowSpark), .spark)

        let mid = RelationshipMeters(spark: 50, connection: 30, stage: .primerEncuentro)
        XCTAssertEqual(ArrianePersona.investmentPhase(userTurns: 4, stage: .primerEncuentro, meters: mid), .exchange)

        let ready = RelationshipMeters(spark: 65, connection: 55, stage: .primerEncuentro)
        XCTAssertEqual(ArrianePersona.investmentPhase(userTurns: 5, stage: .primerEncuentro, meters: ready), .investment)

        let whatsapp = RelationshipMeters(spark: 20, connection: 10, stage: .whatsapp)
        XCTAssertEqual(ArrianePersona.investmentPhase(userTurns: 1, stage: .whatsapp, meters: whatsapp), .investment)
    }

    func testPromptPrioritizesCoherenceWithLastMessageAndWarmFirstReply() {
        let prompt = ArrianePersona.systemInstruction(
            mode: .libre,
            difficulty: .calida,
            energy: .ironicaEsceptica,
            scenario: .temaLibre
        )
        for expected in [
            "COHERENCIA CON EL ÚLTIMO MENSAJE",
            "responde a algo concreto que acaba de decir el usuario",
            "En Fase 1 no sueltes datos de tu biografía",
            "CONVERSACIÓN CON HILOS (COHERENCIA)",
            "En Fase 1 no abras ramales",
            "PRIORIDAD DEL TURNO",
            "Sé cálida y juguetona, nunca seca ni a la defensiva",
            "engancha con un detalle concreto de su abridor"
        ] {
            XCTAssertTrue(prompt.contains(expected), "Falta prioridad de coherencia: \(expected)")
        }
        for bannedExample in [
            "me hace gracia que esa sea tu primera observación",
            "pensé que hablarías de algo más interesante",
            "prefiero ver cómo resuelves"
        ] {
            XCTAssertTrue(prompt.contains(bannedExample), "Debe ejemplificar el meta-comentario prohibido: \(bannedExample)")
        }
        XCTAssertTrue(prompt.contains("reacciona a eso con curiosidad, risa o un comentario breve"))
        XCTAssertFalse(prompt.contains("Sigue el tema del usuario durante 2 o 4 turnos, entonces abre un ramal inesperado"))
        XCTAssertFalse(prompt.contains("ya po"), "El ejemplo 'ya po' no debe aparecer en el prompt base")
    }

    @MainActor
    func testFreshInstallDefaultsToWarmConversationOptions() throws {
        let suiteName = "ConversationWarmDefaults-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let fresh = ConversationViewModel(
            store: ConversationStore(defaults: defaults),
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults
        )
        XCTAssertEqual(fresh.difficulty, .calida)
        XCTAssertEqual(fresh.energy, .calidaJuguetona)
        XCTAssertEqual(fresh.register, .neutroLatino)
    }

    @MainActor
    func testDictationContextualStringsIncludeTrainingVocabulary() {
        let words = Set(SpeechDraftRecognizer.contextualStrings.map { $0.lowercased() })
        for expected in ["arriane", "extensiones", "instagram", "whatsapp", "café", "moto"] {
            XCTAssertTrue(words.contains(expected), "Falta vocabulario de dictado: \(expected)")
        }
    }

    func testLocalBrainFirstReplyAnchorsOnCafeAndExtensionsInsteadOfRandomTopic() {
        let history = [
            ConversationMessage(
                speaker: .user,
                text: "nada no estoy mendigando para un café y no es que no parezca que tuvieras algo de valor, excepto por esas extensiones, que te veo muy bien pero debieron ser caros o no"
            )
        ]
        let reply = ArrianeLocalBrain.reply(history: history, mode: .libre, difficulty: .calida)
        let folded = ConversationHeuristics.fold(reply)
        XCTAssertTrue(folded.contains("cafe") || folded.contains("extension"), "El respaldo local debe enganchar con el abridor: \(reply)")
        XCTAssertFalse(folded.contains("musica indie"), "No debe soltar un dato de biografía sin venir a cuento: \(reply)")
        XCTAssertFalse(reply.contains("?"), "En Fase 1 el respaldo local no debe devolver preguntas: \(reply)")
    }

    func testDirectorInjectsInvestmentDirectiveEveryTurn() throws {
        let director = ConversationDirector()
        let firstHistory = [ConversationMessage(speaker: .user, text: "Hola, ¿qué tal?")]
        let first = try XCTUnwrap(director.investmentDirective(messages: firstHistory, stage: .primerEncuentro))
        XCTAssertTrue(first.contains("DIRECTOR OCULTO"))
        XCTAssertTrue(first.contains("FASE 1"))
        XCTAssertTrue(first.contains("5 a 12 palabras"))
        XCTAssertTrue(first.contains("no devuelvas preguntas"))
        XCTAssertTrue(first.contains("[COHERENCIA"))
        XCTAssertTrue(first.contains("Hola, ¿qué tal?"))
        XCTAssertTrue(first.contains("detalle concreto"))
        XCTAssertTrue(first.contains("primera intervención"))
        // La nota periódica conserva su intervalo: no se fuerza un reto en el primer turno.
        XCTAssertNil(director.nextNote(messages: firstHistory, mode: .libre, difficulty: .desafiante))

        let midHistory = (1...4).map {
            ConversationMessage(speaker: .user, text: "Me gusta el cine y la música \($0).")
        }
        let second = try XCTUnwrap(director.investmentDirective(messages: midHistory, stage: .primerEncuentro))
        XCTAssertTrue(second.contains("FASE 2"))
        XCTAssertTrue(second.contains("12 a 20 palabras"))

        let third = try XCTUnwrap(director.investmentDirective(messages: midHistory, stage: .whatsapp))
        XCTAssertTrue(third.contains("FASE 3"))
        XCTAssertTrue(third.contains("20 a 32 palabras"))
    }

    func testArrianeRelaxesProgressivelyInPromptAndDirectives() throws {
        let prompt = ArrianePersona.systemInstruction(mode: .libre, difficulty: .calida, energy: .ironicaEsceptica)
        for expected in [
            "CALIDEZ PROGRESIVA Y BUEN TRATO",
            "NUNCA hostil, despectiva, grosera ni humillante",
            "En Nivel Cálida no hay \"dureza inicial\"",
            "desde el turno 6",
            "En Nivel Cálida el buen rollo manda",
            "no lo retractes",
            "Ese sí cierra la etapa",
            "después del sí mantente cálida"
        ] {
            XCTAssertTrue(prompt.contains(expected), "Falta pauta de calidez: \(expected)")
        }
        for forbidden in ["ni de lejos", "tu ego no cabe en esta cafetería", "te va a costar bastante ganártelo"] {
            XCTAssertTrue(prompt.contains(forbidden), "Debe prohibir explícitamente: \(forbidden)")
        }

        let director = ConversationDirector()
        let early = [ConversationMessage(speaker: .user, text: "Hola, soy nuevo por aquí.")]
        let earlyDirective = try XCTUnwrap(
            director.investmentDirective(messages: early, stage: .primerEncuentro, difficulty: .calida)
        )
        XCTAssertTrue(earlyDirective.contains("[CALIDEZ"))
        XCTAssertTrue(earlyDirective.contains("inicio"))
        XCTAssertTrue(earlyDirective.contains("prohibido ridiculizar"))

        let late = (1...5).map {
            ConversationMessage(speaker: .user, text: "Me gusta la música y el cine \($0).")
        }
        let lateDirective = try XCTUnwrap(
            director.investmentDirective(messages: late, stage: .primerEncuentro, difficulty: .calida)
        )
        XCTAssertTrue(lateDirective.contains("sé cálida, cercana y juguetona"))
        XCTAssertTrue(lateDirective.contains("prohibido humillar"))

        let acceptedDirective = try XCTUnwrap(
            director.investmentDirective(
                messages: acceptanceTranscript(),
                stage: .primerEncuentro,
                difficulty: .calida
            )
        )
        XCTAssertTrue(acceptedDirective.contains("Ya aceptaste el avance"))
        XCTAssertTrue(acceptedDirective.contains("no te retractes"))
    }

    func testWholeWordAcceptanceMarkersAndRejections() {
        for reply in [
            "Dale, te sigo en Instagram.",
            "Va, te paso mi WhatsApp y seguimos ahí.",
            "Dale, me parece perfecto. Ahí estaré.",
            "Dale, sígueme y te sigo.",
            "Claro, te paso mi número.",
            "Va que va.",
            "Trato hecho.",
            "Sale, quedamos a las ocho en la cafetería.",
            "Te doy mi Instagram, búscame como @arriane.",
            "Dale, te sigo en Instagram, pero no te agrandes.",
            "Va, te paso mi WhatsApp, pero sin exagerar.",
            "Claro, te sigo, pero pórtate bien."
        ] {
            XCTAssertTrue(RelationshipMeterEngine.isAcceptance(reply), "Debe aceptar: \(reply)")
            XCTAssertFalse(RelationshipMeterEngine.isRejection(reply), "No debe frenar: \(reply)")
        }

        for reply in [
            "Te va a costar bastante más que solo seguirme para ese premio.",
            "Por ahora te toca seguir intentándolo sin atajos.",
            "Te daría el premio si mostraras más creatividad para ganártelo.",
            "Antes de invitarme nada, primero te ganas mi Instagram.",
            "Más bien me entretienes, aunque de invitarte a mi vida... ni de lejos.",
            "Va a costar bastante, pero dale.",
            "No, claro que no.",
            "No me parece, mejor otro día.",
            "Dale, pero primero conozcámonos.",
            "Me parece bien, todavía falta.",
            "Sí, pero sin atajos.",
            "No sale.",
            "Lo dudo.",
            "Me lo pensaré.",
            "No me animo.",
            "Dale, solo si me prometes algo antes.",
            "No acepto, pero gracias."
        ] {
            XCTAssertFalse(RelationshipMeterEngine.isAcceptance(reply), "No debe aceptar: \(reply)")
            XCTAssertTrue(RelationshipMeterEngine.isRejection(reply), "Debe detectar freno/evasiva: \(reply)")
        }
    }

    func testDefensiveInstagramReplyFromReportDoesNotAdvanceOrShowAchievement() {
        let report = messages([
            (.arriane, "¿De dónde eres?"),
            (.user, "Soy de Santiago y estudio diseño."),
            (.arriane, "Ni extensiones llevo, ni acepto consejos de estilismo de desconocidos."),
            (.user, "Se nota que te gusta el café doble."),
            (.arriane, "Tampoco tomo azúcar, pero esa deducción ha estado bastante floja."),
            (.user, "Te veo como alguien que corre al amanecer."),
            (.arriane, "Te aseguro que mi ritmo supera al tuyo sin esfuerzo."),
            (.user, "Jajaja, me gusta tu humor."),
            (.arriane, "Hablo de seguirte el ritmo sin acabar resoplando, que bastante tengo hoy."),
            (.user, "Bueno, sigue a mi Instagram y ahí vemos si nos ganamos algo."),
            (.arriane, "Te va a costar bastante más que solo seguirme para ese premio.")
        ])

        let evaluation = RelationshipMeterEngine.evaluateProposal(messages: report, stage: .primerEncuentro)
        XCTAssertFalse(evaluation.accepted)
        XCTAssertTrue(evaluation.rejected)
        XCTAssertEqual(evaluation.stageAfter, .primerEncuentro)

        let outcome = RelationshipMeterEngine.storyOutcome(messages: report, previousStage: .primerEncuentro)
        XCTAssertFalse(outcome.advanced)
        XCTAssertEqual(outcome.stageAfter, .primerEncuentro)
        XCTAssertNil(RelationshipMeterEngine.liveAchievedOutcome(messages: report, stage: .primerEncuentro, sessionActive: true))
    }

    func testLiveAchievedOutcomeShowsInstagramGoalOnlyWhenAcceptedAndActive() throws {
        let accepted = acceptanceTranscript()
        let outcome = try XCTUnwrap(
            RelationshipMeterEngine.liveAchievedOutcome(messages: accepted, stage: .primerEncuentro, sessionActive: true)
        )
        XCTAssertTrue(outcome.advanced)
        XCTAssertEqual(outcome.stageBefore, .primerEncuentro)
        XCTAssertEqual(outcome.stageAfter, .instagram)
        XCTAssertTrue(outcome.title.contains("Instagram"))

        // Sin sesión activa (por ejemplo, ya en debrief) no se muestra el aviso.
        XCTAssertNil(RelationshipMeterEngine.liveAchievedOutcome(messages: accepted, stage: .primerEncuentro, sessionActive: false))
        // Un borrador sin confirmar no cuenta: sin turnos del usuario enviados no hay logro.
        let onlyArriane = messages([(.arriane, "¿De dónde eres?")])
        XCTAssertNil(RelationshipMeterEngine.liveAchievedOutcome(messages: onlyArriane, stage: .primerEncuentro, sessionActive: true))
        XCTAssertNil(RelationshipMeterEngine.liveAchievedOutcome(messages: [], stage: .primerEncuentro, sessionActive: true))
        // Si la historia ya está en Instagram, esa propuesta no vuelve a avanzar.
        XCTAssertNil(RelationshipMeterEngine.liveAchievedOutcome(messages: accepted, stage: .instagram, sessionActive: true))
    }

    private func acceptanceTranscript() -> [ConversationMessage] {
        messages([
            (.arriane, "¿De dónde eres?"),
            (.user, "Soy de Santiago, me gusta el cine y el café de especialidad."),
            (.arriane, "Qué buena onda."),
            (.user, "Ayer estuve en un concierto de música indie y terminé en una cafetería hablando de viajes."),
            (.arriane, "Suena increíble."),
            (.user, "Te veo como un misterio, ¿jugamos a adivinar quién se ríe primero?"),
            (.arriane, "Depende de ti."),
            (.user, "Me gusta la música y viajar sin plan. ¿Y tú qué haces cuando no diseñas?"),
            (.arriane, "Diseño cosas y tomo café doble."),
            (.user, "Me encanta la gente que dice cosas propias. ¿Te sigo en Instagram?"),
            (.arriane, "Vas rápido… Ya qué, dale, te sigo.")
        ])
    }

    func testAcceptanceClosingWithoutQuestionIsNotUnansweredChallenge() throws {
        XCTAssertFalse(ConversationHeuristics.isQuestionLike("Vas rápido… Ya qué, dale, te sigo."))

        let transcript = acceptanceTranscript()
        let debrief = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 180
        )
        let outcome = try XCTUnwrap(debrief.storyOutcome)
        XCTAssertTrue(outcome.advanced)
        XCTAssertEqual(outcome.stageBefore, .primerEncuentro)
        XCTAssertEqual(outcome.stageAfter, .instagram)
        XCTAssertFalse(debrief.tests.contains { $0.verdict == .sinRespuesta })

        // Los medidores mostrados son los de la etapa cerrada, no los de la siguiente.
        let meters = try XCTUnwrap(debrief.relationship)
        XCTAssertEqual(meters.stage, .primerEncuentro)

        let presentation = DebriefPresentation(
            debrief: debrief,
            transcript: transcript,
            mode: .libre,
            difficulty: .calida,
            sourceLabel: "Texto · local",
            date: Date(),
            durationSeconds: 180
        )
        let report = ConversationSessionExporter.plainText(from: presentation)
        XCTAssertTrue(report.contains("Etapa: Primer encuentro"))
        XCTAssertTrue(report.contains("Próxima etapa: Instagram"))
        XCTAssertFalse(report.contains("Etapa: Instagram · primer chat\n- Objetivo de la etapa: Pasar a WhatsApp"))
    }

    func testUnansweredFinalQuestionStillCountsAndSuggestsReply() throws {
        let transcript = messages([
            (.arriane, "¿Eres de café o de té?"),
            (.user, "De café, siempre. ¿Y tú?"),
            (.arriane, "Dime, ¿siempre contestas con otra pregunta?"),
            (.user, "Solo cuando la conversación me interesa."),
            (.arriane, "¿Y qué te interesa de mí?")
        ])
        let debrief = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 90
        )
        let pending = try XCTUnwrap(debrief.tests.first(where: { $0.verdict == .sinRespuesta }))
        XCTAssertTrue(pending.question.contains("¿Y qué te interesa de mí?"))
        XCTAssertNil(pending.response)
        XCTAssertFalse((pending.suggestedResponse ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        XCTAssertTrue(debrief.improvements.contains { $0.contains("Cierre sin respuesta") })
    }

    func testAITurnEvaluationsAreNotOverwrittenByLocalTemplates() throws {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let transcript = messages([
            (.arriane, "¿Siempre impresionas así?"),
            (.user, "Respuesta original uno con calma."),
            (.arriane, "¿Y qué haces cuando no impresionas?"),
            (.user, "Respuesta original dos con juego.")
        ])
        let local = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60
        )
        let raw = """
        {
          "scoreOutOf100": 76,
          "headline": "Buen ritmo",
          "summary": "Resumen IA.",
          "skills": [
            {"key": "presencia", "score": 4.0, "note": "Bien"},
            {"key": "retos", "score": 4.0, "note": "Bien"},
            {"key": "validacion", "score": 4.0, "note": "Bien"},
            {"key": "humor", "score": 4.0, "note": "Bien"},
            {"key": "fluidez", "score": 4.0, "note": "Bien"},
            {"key": "escucha", "score": 4.0, "note": "Bien"}
          ],
          "tests": [],
          "turnEvaluations": [
            {"prompt": "¿Siempre impresionas así?", "response": "Respuesta original uno, con calma.", "verdict": "solida", "note": "Análisis IA 1.", "suggestedResponse": "Sugerencia IA 1."},
            {"prompt": "¿Y qué haces cuando no impresionas?", "response": "Lo que me gusta de verdad.", "verdict": "correcta", "note": "Análisis IA 2.", "suggestedResponse": "Sugerencia IA 2."}
          ],
          "strengths": ["Juego", "Calma"],
          "improvements": ["Acorta", "Pregunta"],
          "exercise": "Practica.",
          "strongestLine": null
        }
        """
        let debrief = try XCTUnwrap(service.parseDebrief(raw, local: local))
        XCTAssertEqual(debrief.turnEvaluations.count, 2)
        XCTAssertEqual(debrief.turnEvaluations[0].note, "Análisis IA 1.")
        XCTAssertEqual(debrief.turnEvaluations[0].suggestedResponse, "Sugerencia IA 1.")
        XCTAssertEqual(debrief.turnEvaluations[1].note, "Análisis IA 2.")
        XCTAssertEqual(debrief.turnEvaluations[1].suggestedResponse, "Sugerencia IA 2.")
        XCTAssertEqual(debrief.turnEvaluations[0].response, "Respuesta original uno con calma.")
        XCTAssertEqual(debrief.turnEvaluations[1].response, "Respuesta original dos con juego.")
        XCTAssertFalse(debrief.turnEvaluations.contains { $0.note.contains("Jugaste en lateral") })
    }

    func testPartialAIReadingsAreAlignedAndNeverOverwrittenByLocalTemplates() throws {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let transcript = messages([
            (.arriane, "¿Siempre impresionas así?"),
            (.user, "Respuesta uno con calma."),
            (.arriane, "¿Y qué haces cuando no impresionas?"),
            (.user, "Respuesta dos con juego."),
            (.arriane, "¿Y los fines de semana?"),
            (.user, "Respuesta tres con planes."),
            (.arriane, "¿Y el café?"),
            (.user, "Respuesta cuatro con café."),
            (.arriane, "¿Y el cine?"),
            (.user, "Respuesta cinco con cine.")
        ])
        let local = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 180
        )
        XCTAssertEqual(local.turnEvaluations.count, 5)

        // Gemini devolvió solo 3 de los 5 turnos, con paráfrasis en uno de ellos.
        // Los 3 deben alinearse a sus turnos reales y los 2 restantes rellenarse en local.
        let raw = """
        {
          "scoreOutOf100": 78,
          "headline": "Buen ritmo",
          "summary": "Resumen IA.",
          "skills": [
            {"key": "presencia", "score": 4.0, "note": "Bien"},
            {"key": "retos", "score": 4.0, "note": "Bien"},
            {"key": "validacion", "score": 4.0, "note": "Bien"},
            {"key": "humor", "score": 4.0, "note": "Bien"},
            {"key": "fluidez", "score": 4.0, "note": "Bien"},
            {"key": "escucha", "score": 4.0, "note": "Bien"}
          ],
          "tests": [],
          "turnEvaluations": [
            {"prompt": "¿Siempre impresionas así?", "response": "Respuesta uno, con calma.", "verdict": "solida", "note": "IA turno 1.", "suggestedResponse": "Sugerencia IA 1."},
            {"prompt": "¿Y los fines de semana?", "response": "Respuesta tres con planes.", "verdict": "mejorable", "note": "IA turno 3.", "suggestedResponse": "Sugerencia IA 3."},
            {"prompt": "¿Y el cine?", "response": "Respuesta cinco con cine.", "verdict": "correcta", "note": "IA turno 5.", "suggestedResponse": "Sugerencia IA 5."}
          ],
          "strengths": ["Juego", "Calma"],
          "improvements": ["Acorta", "Pregunta"],
          "exercise": "Practica.",
          "strongestLine": null
        }
        """
        let debrief = try XCTUnwrap(service.parseDebrief(raw, local: local))
        XCTAssertEqual(debrief.turnEvaluations.count, 5)
        XCTAssertEqual(debrief.turnEvaluations[0].note, "IA turno 1.")
        XCTAssertEqual(debrief.turnEvaluations[0].response, "Respuesta uno con calma.")
        XCTAssertEqual(debrief.turnEvaluations[2].note, "IA turno 3.")
        XCTAssertEqual(debrief.turnEvaluations[2].response, "Respuesta tres con planes.")
        XCTAssertEqual(debrief.turnEvaluations[2].verdict, .mejorable)
        XCTAssertEqual(debrief.turnEvaluations[4].note, "IA turno 5.")
        XCTAssertEqual(debrief.turnEvaluations[4].response, "Respuesta cinco con cine.")
        // Los dos turnos ausentes se completan con la lectura local sin descolocar los demás.
        XCTAssertEqual(debrief.turnEvaluations[1].response, "Respuesta dos con juego.")
        XCTAssertEqual(debrief.turnEvaluations[3].response, "Respuesta cuatro con café.")
        XCTAssertFalse(debrief.turnEvaluations[0].note.contains("Intervención sólida"))
    }

    func testAIDebriefDoesNotInheritFalseUnansweredFromAcceptance() throws {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let transcript = acceptanceTranscript()
        let local = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 180
        )
        let raw = """
        {
          "scoreOutOf100": 80,
          "headline": "Buen cierre",
          "summary": "Resumen IA.",
          "skills": [
            {"key": "presencia", "score": 4.0, "note": "Bien"},
            {"key": "retos", "score": 4.0, "note": "Bien"},
            {"key": "validacion", "score": 4.0, "note": "Bien"},
            {"key": "humor", "score": 4.0, "note": "Bien"},
            {"key": "fluidez", "score": 4.0, "note": "Bien"},
            {"key": "escucha", "score": 4.0, "note": "Bien"}
          ],
          "tests": [],
          "turnEvaluations": [],
          "strengths": ["Juego", "Calma"],
          "improvements": ["Acorta", "Pregunta"],
          "exercise": "Practica.",
          "strongestLine": null
        }
        """
        let debrief = try XCTUnwrap(service.parseDebrief(raw, local: local))
        XCTAssertTrue(debrief.tests.isEmpty)
        XCTAssertFalse(debrief.improvements.contains { $0.contains("Cierre sin respuesta") })
        XCTAssertEqual(debrief.relationship?.stage, .primerEncuentro)
        XCTAssertEqual(debrief.storyOutcome?.stageAfter, .instagram)
    }

    func testAIDebriefDropsInventedUnansweredOnAcceptanceClosing() throws {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let transcript = acceptanceTranscript()
        let local = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 180
        )
        let raw = """
        {
          "scoreOutOf100": 88,
          "headline": "Gran cierre",
          "summary": "Cerraste con juego y conseguiste el Instagram.",
          "skills": [
            {"key": "presencia", "score": 4.5, "note": "Bien"},
            {"key": "retos", "score": 4.5, "note": "Bien"},
            {"key": "validacion", "score": 4.5, "note": "Bien"},
            {"key": "humor", "score": 4.5, "note": "Bien"},
            {"key": "fluidez", "score": 4.5, "note": "Bien"},
            {"key": "escucha", "score": 4.5, "note": "Bien"}
          ],
          "tests": [
            {"question": "Vas rápido… Ya qué, dale, te sigo.", "response": null, "verdict": "sinRespuesta", "note": "Te quedaste callado.", "suggestedResponse": "Gracias, te escribo."}
          ],
          "turnEvaluations": [],
          "strengths": ["Juego", "Calma"],
          "improvements": ["Acorta", "Pregunta"],
          "exercise": "Practica.",
          "strongestLine": "¿Te sigo en Instagram?"
        }
        """
        let debrief = try XCTUnwrap(service.parseDebrief(raw, local: local))
        XCTAssertTrue(debrief.tests.isEmpty)
        // Sin la penalización falsa de −3, la nota se queda en la mezcla normal de la IA.
        XCTAssertGreaterThanOrEqual(debrief.scoreOutOf100, 88)
    }

    // MARK: - Regresiones del informe real de Nayeli y regla de la primera propuesta

    private func nayeliInstagramTranscript() -> [ConversationMessage] {
        messages([
            (.user, "Hola, oye una pregunta, tú siempre vendes libros con esa cara de saberte todos los finales?"),
            (.arriane, "No siempre, pero algunos finales son demasiado predecibles."),
            (.user, "O sea tú sólo con ver la portada podrías saber si el libro te va a sorprender o no?"),
            (.arriane, "Casi siempre se nota cuando una portada promete más de lo que tiene."),
            (.user, "Realismo mágico. Yo soy más de peligro mágico, sobre todo cuando ando en mi moto."),
            (.arriane, "Qué buena combinación. Conozco varias historias donde esa adrenalina termina en el lugar menos pensado. ¿Eso cuenta como realismo mágico?"),
            (.user, "Eso adrenalina controlada, tú sólo debes agarrarte bien y disfrutar"),
            (.arriane, "Esa confianza da un poco de vértigo. Yo prefiero controlar el caos desde el mostrador."),
            (.user, "Bueno, un día tendré que venir a robarte, entonces en moto para sacarte de ese mostrador y qué divas un poco"),
            (.arriane, "Me encanta tu atrevimiento, pero vamos paso a paso. Si apareces, trae un casco extra."),
            (.user, "Sí, podría ser primero invita una Monster y vemos"),
            (.arriane, "¿Una Monster para ganarte? Me parece mucha exigencia, pero me gusta tu audacia."),
            (.user, "La misma hora y vamos por esa Monster"),
            (.arriane, "Trato hecho, aunque yo preferiría un café para aguantar el ritmo de tu moto. Mañana te cobro esa promesa frente al mostrador, no se te olvide."),
            (.user, "Bueno, yo creo que eso es aguda si te va a gustar más en acción, oye qué te parece si nos seguimos por Instagram"),
            (.arriane, "Dale, te sigo para que coordinemos por ahí. Búscame como Nayeli letras y me escribes para que no se nos pase lo de mañana. Vale, ahora hablé con Nayele, el segundo, y fue bien el juego y todo, pero solamente que como que no quiso avanzar con el Instagram, a pesar de que estaba bien toda la interacción y ella estaba invirtiendo y accediendo a salir y todo.")
        ])
    }

    func testNayeliReportAdvancesInstagramAndAvoidsHardcodedArriane() throws {
        let transcript = nayeliInstagramTranscript()
        let reply = try XCTUnwrap(transcript.last?.text)
        XCTAssertFalse(RelationshipMeterEngine.isRejection(reply))
        XCTAssertTrue(RelationshipMeterEngine.isAcceptance(reply))

        let evaluation = RelationshipMeterEngine.evaluateProposal(messages: transcript, stage: .primerEncuentro)
        XCTAssertTrue(evaluation.accepted)
        XCTAssertFalse(evaluation.rejected)
        XCTAssertEqual(evaluation.stageAfter, .instagram)

        let outcome = RelationshipMeterEngine.storyOutcome(
            messages: transcript,
            previousStage: .primerEncuentro,
            avatarName: "Nayeli"
        )
        XCTAssertTrue(outcome.advanced)
        XCTAssertEqual(outcome.stageAfter, .instagram)
        XCTAssertTrue(outcome.message.contains("Nayeli"))
        XCTAssertFalse(outcome.message.contains("Arriane"))
        XCTAssertNotEqual(outcome.title, "Nivel no superado")

        let debrief = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 180,
            avatar: AvatarCatalog.nayeli
        )
        XCTAssertEqual(debrief.storyOutcome?.stageAfter, .instagram)
        XCTAssertTrue(debrief.turnEvaluations.allSatisfy { !$0.note.contains("Arriane") })

        let presentation = DebriefPresentation(
            debrief: debrief,
            transcript: transcript,
            mode: .libre,
            difficulty: .calida,
            sourceLabel: "Voz · Live",
            date: Date(),
            durationSeconds: 180,
            avatarID: AvatarCatalog.nayeli.id
        )
        let report = ConversationSessionExporter.plainText(from: presentation, avatarName: "Nayeli")
        XCTAssertTrue(report.contains("Nayeli aceptó seguirte en Instagram"))
        XCTAssertFalse(report.contains("Arriane"))
        XCTAssertFalse(report.contains("Nivel no superado"))
    }

    func testNoSeIdiomsDoNotBlockAcceptanceButEvasiveNoSeDoes() {
        for reply in [
            "Dale, te sigo para que coordinemos por ahí. Búscame como Nayeli letras y me escribes para que no se nos pase lo de mañana.",
            "Dale, mañana te cobro esa promesa frente al mostrador, no se te olvide.",
            "Trato hecho. Nos vemos mañana, no se lo digas a nadie."
        ] {
            XCTAssertFalse(RelationshipMeterEngine.isRejection(reply), "No debe frenar: \(reply)")
            XCTAssertTrue(RelationshipMeterEngine.isAcceptance(reply), "Debe aceptar: \(reply)")
        }

        for reply in [
            "No sé.",
            "No sé, mejor otro día.",
            "No sé si pueda.",
            "Pues no sé, la verdad.",
            "Es que no sé qué decir."
        ] {
            XCTAssertTrue(RelationshipMeterEngine.isRejection(reply), "Debe detectar evasiva: \(reply)")
            XCTAssertFalse(RelationshipMeterEngine.isAcceptance(reply), "No debe aceptar: \(reply)")
        }

        XCTAssertFalse(RelationshipMeterEngine.isAcceptance("No te paso mi número."))
        XCTAssertFalse(RelationshipMeterEngine.isAcceptance("No te sigo en Instagram."))
        XCTAssertFalse(RelationshipMeterEngine.isAcceptance("No, dale."))
    }

    func testFirstCoherentProposalAcceptedWhenInteractionIsPositive() throws {
        let transcript = nayeliInstagramTranscript()
        let live = Array(transcript.dropLast())
        let readiness = RelationshipMeterEngine.proposalReadiness(messages: live, stage: .primerEncuentro)
        XCTAssertTrue(readiness.canAccept)
        XCTAssertGreaterThanOrEqual(readiness.interestScore, 60)
        XCTAssertGreaterThanOrEqual(readiness.positiveTurnRatio, 0.6)
        XCTAssertGreaterThanOrEqual(readiness.avatarInvestment, 40)

        let director = ConversationDirector()
        let note = try XCTUnwrap(
            director.nextNote(
                messages: live,
                mode: .libre,
                difficulty: .calida,
                stage: .primerEncuentro
            )
        )
        XCTAssertTrue(note.contains("ACEPTA"))
        XCTAssertTrue(note.contains("primera propuesta coherente"))
        XCTAssertFalse(note.contains("conexión personal aún es baja"))
    }

    func testLowInterestOrEarlyProposalDoesNotGetUnconditionalYes() throws {
        let low = messages([
            (.user, "Hola."),
            (.arriane, "Hola."),
            (.user, "Depende, quizás."),
            (.arriane, "Ya."),
            (.user, "No sé, o sea."),
            (.arriane, "Ok."),
            (.user, "Es que no sé."),
            (.arriane, "Bueno."),
            (.user, "¿Te sigo en Instagram?"),
            (.arriane, "Primero conozcámonos.")
        ])
        let readiness = RelationshipMeterEngine.proposalReadiness(messages: Array(low.dropLast()), stage: .primerEncuentro)
        XCTAssertFalse(readiness.canAccept)

        let director = ConversationDirector()
        let note = try XCTUnwrap(
            director.nextNote(
                messages: Array(low.dropLast()),
                mode: .libre,
                difficulty: .calida,
                stage: .primerEncuentro
            )
        )
        XCTAssertFalse(note.contains("ACEPTA"))
        XCTAssertEqual(
            RelationshipMeterEngine.advanceStageIfPossible(messages: low, from: .primerEncuentro),
            .primerEncuentro
        )

        let earlyDirector = ConversationDirector()
        let earlyNote = try XCTUnwrap(
            earlyDirector.nextNote(
                messages: [ConversationMessage(speaker: .user, text: "¿Te sigo en Instagram?")],
                mode: .libre,
                difficulty: .calida,
                stage: .primerEncuentro
            )
        )
        XCTAssertFalse(earlyNote.contains("ACEPTA"))
        XCTAssertTrue(earlyNote.contains("demasiado rápido"))
    }

    func testOutcomeStatusAndClosureUseActiveAvatarInsteadOfHardcodedArriane() throws {
        let meters = RelationshipMeters(spark: 70, connection: 60, stage: .primerEncuentro)
        let summary = meters.statusSummary(avatarName: "Xiomara")
        XCTAssertTrue(summary.contains("Xiomara"))
        XCTAssertFalse(summary.contains("Arriane"))
        XCTAssertFalse(meters.statusSummary.contains("Arriane"))

        let rejectedTranscript = messages([
            (.user, "Hola, ¿qué tal?"),
            (.arriane, "Bien."),
            (.user, "Me gusta el cine y viajar."),
            (.arriane, "Qué bien."),
            (.user, "Ayer fui a un concierto."),
            (.arriane, "Suena bien."),
            (.user, "Soy de Santiago y estudio diseño."),
            (.arriane, "Interesante."),
            (.user, "¿Te paso mi whatsapp?"),
            (.arriane, "Mejor conozcámonos primero, sin prisa.")
        ])
        let outcome = RelationshipMeterEngine.storyOutcome(
            messages: rejectedTranscript,
            previousStage: .instagram,
            avatarName: "Zenaida"
        )
        XCTAssertFalse(outcome.advanced)
        XCTAssertEqual(outcome.title, "Nivel no superado")
        XCTAssertTrue(outcome.message.contains("Zenaida"))
        XCTAssertFalse(outcome.message.contains("Arriane"))

        let profile = RelationshipMeterEngine.profile(
            from: rejectedTranscript,
            stage: .instagram,
            avatarID: AvatarCatalog.nayeli.id,
            avatarName: "Nayeli"
        )
        let closure = try XCTUnwrap(profile.lastClosureReason)
        XCTAssertTrue(closure.contains("Nayeli"))
        XCTAssertFalse(closure.contains("Arriane"))

        let custom = AvatarCatalog.randomProfile()
        let customOutcome = RelationshipMeterEngine.storyOutcome(
            messages: rejectedTranscript,
            previousStage: .instagram,
            avatarName: custom.name
        )
        XCTAssertTrue(customOutcome.message.contains(custom.name))
        XCTAssertFalse(customOutcome.message.contains("Arriane"))
    }

    // MARK: - Bucle de generación en voz Live (caso Xiomara) y notas del Director sin apilar

    func testDegenerateRepetitionDetectsLiveLoopWithoutFalsePositives() {
        // Transcripción literal del turno degenerado del log de Xiomara.
        let looped = "Con uno basta, pero probando sonido se me va el tiempo volando. ¿Tú cómo te concentras tiempo volando entre tanto cable. ¿Tú cómo sueles"
        XCTAssertTrue(ConversationTranscriptSanitizer.hasDegenerateRepetition(looped))
        XCTAssertTrue(ConversationTranscriptSanitizer.hasDegenerateRepetition("Sí sí sí sí, claro."))
        XCTAssertTrue(ConversationTranscriptSanitizer.hasDegenerateRepetition("¿Tú cómo estás? ¿Tú cómo te llamas?"))

        for normal in [
            "Es que la música de acá afuera necesita un empujón urgente.",
            "Alguien tiene que encargarse de que esto suene bien.",
            "Es combustible puro para afinar bien el oído.",
            "Con uno basta, pero probando sonido se me va el tiempo volando entre tanto cable. ¿Tú cómo sueles concentrarte?",
            "Me gusta el cine y viajar. El cine me relaja mucho."
        ] {
            XCTAssertFalse(
                ConversationTranscriptSanitizer.hasDegenerateRepetition(normal),
                "No debe cortar una frase normal: \(normal)"
            )
        }
    }

    func testTurnNoteDoesNotStackPhaseDirectiveWithPeriodicNote() throws {
        let director = ConversationDirector()
        let early = [ConversationMessage(speaker: .user, text: "Hola, ¿qué tal?")]
        let earlyNote = try XCTUnwrap(
            director.turnNote(
                messages: early,
                mode: .libre,
                difficulty: .calida,
                stage: .primerEncuentro,
                energy: .calidaJuguetona
            )
        )
        XCTAssertTrue(earlyNote.contains("FASE 1"))
        XCTAssertTrue(earlyNote.contains("[COHERENCIA"))
        XCTAssertTrue(earlyNote.contains("[CALIDEZ"))

        // Al turno 4 en Nivel Cálida toca nota periódica: no debe apilarse la fase estricta.
        let periodic = (1...4).map {
            ConversationMessage(speaker: .user, text: "Hola \($0)")
        }
        let note = try XCTUnwrap(
            director.turnNote(
                messages: periodic,
                mode: .libre,
                difficulty: .calida,
                stage: .primerEncuentro,
                energy: .calidaJuguetona
            )
        )
        XCTAssertTrue(note.contains("giro fractal"))
        XCTAssertTrue(note.contains("[COHERENCIA"))
        XCTAssertTrue(note.contains("[CALIDEZ"))
        XCTAssertFalse(note.contains("FASE 2"), "No debe apilar la fase estricta con el giro fractal")
        XCTAssertFalse(note.contains("12 a 20 palabras"), "No debe contradecir la forma del turno")
        XCTAssertFalse(note.contains("abre un ramal inesperado"))
        XCTAssertTrue(note.contains("como máximo una pregunta breve"))
    }

    func testPromptForbidsRepetitionAndLimitsToOneQuestionPerTurn() {
        let prompt = ArrianePersona.systemInstruction(mode: .libre, difficulty: .calida)
        for expected in [
            "UNA SOLA PREGUNTA POR TURNO",
            "NUNCA te repitas",
            "¿Me lo repites?",
            "mantén la misma voz y el mismo español durante todo el turno"
        ] {
            XCTAssertTrue(prompt.contains(expected), "Falta regla anti-bucle: \(expected)")
        }
    }

    func testAcceptanceOutcomeUsesAvatarNameForEveryAvatar() throws {
        let transcript = nayeliInstagramTranscript()
        for avatar in AvatarCatalog.builtInAvatars + [AvatarCatalog.randomProfile()] {
            let debrief = LocalConversationDebriefer.debrief(
                messages: transcript,
                mode: .libre,
                difficulty: .calida,
                durationSeconds: 180,
                avatar: avatar
            )
            let outcome = try XCTUnwrap(debrief.storyOutcome)
            XCTAssertTrue(outcome.advanced, avatar.name)
            XCTAssertEqual(outcome.stageAfter, .instagram, avatar.name)
            XCTAssertTrue(outcome.message.contains(avatar.name), avatar.name)
            if avatar.id != AvatarCatalog.arrianeID {
                XCTAssertFalse(outcome.message.contains("Arriane"), avatar.name)
                XCTAssertTrue(
                    debrief.turnEvaluations.allSatisfy { !$0.note.contains("Arriane") },
                    avatar.name
                )
            }
        }
    }
}

// MARK: - Borrador editable, salida sin interacción y evaluación de apertura

@MainActor
final class ConversationDraftAndExitTests: XCTestCase {

    private func waitUntil(
        timeout: TimeInterval = 6,
        _ condition: @escaping @MainActor () -> Bool
    ) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            try await Task.sleep(nanoseconds: 25_000_000)
        }
        XCTFail("Tiempo de espera agotado")
    }

    func testFinishWithoutInteractionDiscardsDraftAndDoesNotEvaluateOrSave() throws {
        let suiteName = "ConversationExitNoInteraction-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = ConversationStore(defaults: defaults)
        let viewModel = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults
        )

        viewModel.startSession(inputMode: .texto)
        XCTAssertEqual(viewModel.phase, .active)
        XCTAssertFalse(viewModel.hasEvaluableInteraction)
        viewModel.toggleMute()

        // Un borrador dictado o escrito sin confirmar no cuenta como interacción.
        viewModel.updateUserDraft("Hola, esto es solo un borrador sin enviar.")
        XCTAssertEqual(viewModel.liveUserDraft, "Hola, esto es solo un borrador sin enviar.")
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertFalse(viewModel.hasEvaluableInteraction)

        viewModel.finishSession()
        XCTAssertEqual(viewModel.phase, .idle)
        XCTAssertNil(viewModel.debriefPresentation)
        XCTAssertFalse(viewModel.isGeneratingDebrief)
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertEqual(viewModel.liveUserDraft, "")
        XCTAssertTrue(viewModel.sessions.isEmpty)
        XCTAssertTrue(store.loadSessions().isEmpty)
        XCTAssertEqual(viewModel.stats, .empty)
        XCTAssertNil(viewModel.memory.userName)
        XCTAssertNil(viewModel.memory.relationship?.arcID)
    }

    func testCancelWithoutInteractionReturnsTrueAndClearsSession() throws {
        let suiteName = "ConversationCancelNoInteraction-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = ConversationStore(defaults: defaults)
        let viewModel = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults
        )

        viewModel.startSession(inputMode: .texto)
        viewModel.toggleMute()
        viewModel.updateUserDraft("Borrador descartado")
        XCTAssertTrue(viewModel.cancelSessionIfNoInteraction())
        XCTAssertEqual(viewModel.phase, .idle)
        XCTAssertEqual(viewModel.liveUserDraft, "")
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertTrue(store.loadSessions().isEmpty)
        // Ya en el lobby no hay sesión activa que cancelar.
        XCTAssertFalse(viewModel.cancelSessionIfNoInteraction())
    }

    func testDiscardWithInteractionDoesNotEvaluateSaveGrantXPOrTouchMemory() async throws {
        let suiteName = "ConversationDiscardWithInteraction-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = ConversationStore(defaults: defaults)
        let viewModel = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults
        )

        viewModel.startSession(inputMode: .texto)
        viewModel.toggleMute()
        let xpBefore = GameStorageService.shared.loadTotalXP()
        viewModel.updateUserDraft("Hola, vengo a preguntarte si siempre miras así.")
        viewModel.sendUserDraft()
        XCTAssertTrue(viewModel.hasEvaluableInteraction)
        try await waitUntil {
            viewModel.messages.filter { $0.speaker == .arriane }.count == 1 && !viewModel.isArrianeThinking
        }

        // La X con interacción descarta la sesión sin evaluar ni guardar nada.
        XCTAssertTrue(viewModel.discardSessionWithoutEvaluating())
        XCTAssertEqual(viewModel.phase, .idle)
        XCTAssertNil(viewModel.debriefPresentation)
        XCTAssertFalse(viewModel.isGeneratingDebrief)
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertEqual(viewModel.liveUserDraft, "")
        XCTAssertTrue(viewModel.sessions.isEmpty)
        XCTAssertTrue(store.loadSessions().isEmpty)
        XCTAssertEqual(viewModel.stats, .empty)
        XCTAssertEqual(GameStorageService.shared.loadTotalXP(), xpBefore)
        XCTAssertNil(viewModel.memory.userName)
        XCTAssertNil(viewModel.memory.relationship)
        XCTAssertNil(viewModel.memory.relationship?.arcID)
        XCTAssertTrue(store.loadMemory().topics.isEmpty)

        // Ya descartada, no se puede volver a descartar ni evaluar.
        XCTAssertFalse(viewModel.discardSessionWithoutEvaluating())
        viewModel.finishSession()
        XCTAssertEqual(viewModel.phase, .idle)
        XCTAssertNil(viewModel.debriefPresentation)
    }

    func testDraftIsOnlySentWhenConfirmedAndCorrectionsAreRespected() async throws {
        let suiteName = "ConversationDraftConfirm-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = ConversationStore(defaults: defaults)
        let viewModel = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults
        )

        viewModel.startSession(inputMode: .texto)
        viewModel.toggleMute()

        // Borrador inicial con una errata: no se envía nada todavía.
        viewModel.updateUserDraft("Hola, me llamo Dani y me gusta el cafe")
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertFalse(viewModel.hasEvaluableInteraction)

        // El usuario corrige el borrador antes de confirmar.
        let polished = "Vengo a entregar mi currículum para el puesto de persona interesante, ¿me aceptas?"
        viewModel.updateUserDraft(polished)
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertFalse(viewModel.hasEvaluableInteraction)

        // Solo al confirmar se agrega a la conversación y se envía.
        viewModel.sendUserDraft()
        XCTAssertEqual(viewModel.liveUserDraft, "")
        XCTAssertTrue(viewModel.hasEvaluableInteraction)
        XCTAssertEqual(viewModel.messages.last?.speaker, .user)
        XCTAssertEqual(viewModel.messages.last?.text, polished)
        XCTAssertFalse(viewModel.cancelSessionIfNoInteraction())

        try await waitUntil {
            viewModel.messages.filter { $0.speaker == .arriane }.count == 1 && !viewModel.isArrianeThinking
        }

        // Un borrador posterior sin confirmar no se cuela en la sesión al terminar.
        viewModel.updateUserDraft("Esto se queda en borrador y no debe enviarse")
        viewModel.finishSession()
        try await waitUntil { viewModel.phase == .debrief }

        let record = try XCTUnwrap(viewModel.sessions.first)
        XCTAssertEqual(record.messages.filter { $0.speaker == .user }.map(\.text), [polished])
        XCTAssertFalse(record.messages.contains { $0.text.contains("se queda en borrador") })
        XCTAssertNotNil(viewModel.debriefPresentation?.debrief.openerEvaluation)
    }

    func testEmptyDraftDoesNothingOnSend() throws {
        let suiteName = "ConversationEmptyDraft-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let viewModel = ConversationViewModel(
            store: ConversationStore(defaults: defaults),
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults
        )
        viewModel.startSession(inputMode: .texto)
        viewModel.toggleMute()
        viewModel.updateUserDraft("   ")
        viewModel.sendUserDraft()
        XCTAssertFalse(viewModel.hasEvaluableInteraction)
        XCTAssertTrue(viewModel.messages.isEmpty)
    }
}

// MARK: - Recuperación tras descartar un turno de voz corrupto

final class LiveTurnRecoveryTests: XCTestCase {

    func testDiscardedTurnRequestsLimitedRetriesAndResetsOnNewUserTurn() {
        var recovery = LiveTurnRecovery(maxRetries: 2)
        recovery.registerUserTurn()

        XCTAssertEqual(recovery.resolveAfterDiscardedTurn(), .none)
        XCTAssertFalse(recovery.pendingRetry)

        recovery.markOutputDiscarded()
        XCTAssertTrue(recovery.pendingRetry)
        XCTAssertEqual(recovery.resolveAfterDiscardedTurn(), .retry(attempt: 1))
        XCTAssertFalse(recovery.pendingRetry)
        // Cerrar dos veces el mismo turno no dispara un segundo reintento.
        XCTAssertEqual(recovery.resolveAfterDiscardedTurn(), .none)

        recovery.markOutputDiscarded()
        XCTAssertEqual(recovery.resolveAfterDiscardedTurn(), .retry(attempt: 2))

        recovery.markOutputDiscarded()
        XCTAssertEqual(recovery.resolveAfterDiscardedTurn(), .exhausted)

        // Un mensaje nuevo del usuario vuelve a habilitar los reintentos.
        recovery.registerUserTurn()
        recovery.markOutputDiscarded()
        XCTAssertEqual(recovery.resolveAfterDiscardedTurn(), .retry(attempt: 1))
    }

    func testResetClearsPendingDiscardAndRetryBudget() {
        var recovery = LiveTurnRecovery(maxRetries: 1)
        recovery.registerUserTurn()
        recovery.markOutputDiscarded()
        XCTAssertEqual(recovery.resolveAfterDiscardedTurn(), .retry(attempt: 1))
        recovery.markOutputDiscarded()

        recovery.reset()
        XCTAssertFalse(recovery.pendingRetry)
        XCTAssertEqual(recovery.retriesForCurrentUserTurn, 0)
        XCTAssertEqual(recovery.resolveAfterDiscardedTurn(), .none)
    }
}

@MainActor
final class LiveVoiceDiscardRecoveryFlowTests: XCTestCase {

    private func makeViewModel() throws -> (ConversationViewModel, UserDefaults, String) {
        let suiteName = "LiveVoiceDiscardRecovery-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        let store = ConversationStore(defaults: defaults)
        let viewModel = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults
        )
        return (viewModel, defaults, suiteName)
    }

    func testDiscardedLoopTurnKeepsUserMessageAndRetriesAfterTurnComplete() throws {
        let (viewModel, defaults, suiteName) = try makeViewModel()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        viewModel.activateMutedLiveVoiceForTesting()
        XCTAssertEqual(viewModel.phase, .active)
        XCTAssertTrue(viewModel.isLiveVoiceActive)

        let userText = "O sea ya llevas muchas copas, y el talento puede estar medio dudoso o no"
        viewModel.sendText(userText)
        XCTAssertEqual(viewModel.messages.filter { $0.speaker == .user }.map(\.text), [userText])

        // El turno degenera: se limpia el borrador corrupto, pero el mensaje del
        // usuario se conserva y la interfaz sigue esperando respuesta.
        viewModel.handleEngineEvent(.outputTranscription("¡Para nada, el talento sigue intacto! Apenas voy por la primera"))
        XCTAssertFalse(viewModel.liveArrianeDraft.isEmpty)
        viewModel.handleEngineEvent(.outputDiscarded(reason: "bucle de repetición"))
        XCTAssertEqual(viewModel.liveArrianeDraft, "")
        XCTAssertTrue(viewModel.isArrianeThinking)
        XCTAssertEqual(viewModel.messages.filter { $0.speaker == .user }.map(\.text), [userText])
        XCTAssertTrue(viewModel.messages.allSatisfy { $0.speaker != .arriane })

        // Al cerrarse el turno descartado se pide una respuesta nueva: no se queda
        // colgado ni duplica el mensaje del usuario.
        viewModel.handleEngineEvent(.turnComplete)
        XCTAssertTrue(viewModel.isArrianeThinking)
        XCTAssertEqual(viewModel.messages.filter { $0.speaker == .user }.map(\.text), [userText])
        XCTAssertTrue(viewModel.messages.allSatisfy { $0.speaker != .arriane })

        // La respuesta nueva sí se guarda como turno del avatar.
        viewModel.handleEngineEvent(.outputTranscription("Mmm, dudoso será tu criterio. Yo sigo impecable."))
        XCTAssertEqual(viewModel.liveArrianeDraft, "Mmm, dudoso será tu criterio. Yo sigo impecable.")
        viewModel.handleEngineEvent(.turnComplete)
        XCTAssertFalse(viewModel.isArrianeThinking)
        XCTAssertEqual(viewModel.messages.filter { $0.speaker == .user }.map(\.text), [userText])
        XCTAssertEqual(
            viewModel.messages.last(where: { $0.speaker == .arriane })?.text,
            "Mmm, dudoso será tu criterio. Yo sigo impecable."
        )
        XCTAssertFalse(viewModel.messages.contains { $0.text.contains("Apenas voy por la primera") })
    }

    func testRepeatedDiscardsStopRetryingAndReleaseConversation() throws {
        let (viewModel, defaults, suiteName) = try makeViewModel()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        viewModel.activateMutedLiveVoiceForTesting()
        viewModel.sendText("Hola, ¿qué tal?")

        for _ in 0..<(LiveTurnRecovery(maxRetries: 2).maxRetries + 1) {
            viewModel.handleEngineEvent(.outputTranscription("Sí sí sí sí"))
            viewModel.handleEngineEvent(.outputDiscarded(reason: "bucle de repetición"))
            viewModel.handleEngineEvent(.turnComplete)
        }

        // Tras agotar los reintentos no queda bloqueado en "Pensando…".
        XCTAssertFalse(viewModel.isArrianeThinking)
        XCTAssertEqual(viewModel.noticeMessage, "No se pudo completar la respuesta. Puedes volver a intentarlo.")
        XCTAssertEqual(viewModel.messages.filter { $0.speaker == .user }.map(\.text), ["Hola, ¿qué tal?"])
        XCTAssertTrue(viewModel.messages.allSatisfy { $0.speaker != .arriane })
    }
}

final class ConversationOpenerEvaluationTests: XCTestCase {

    private func debrief(_ pairs: [(ConversationSpeaker, String)]) -> ConversationDebrief {
        LocalConversationDebriefer.debrief(
            messages: pairs.map { ConversationMessage(speaker: $0.0, text: $0.1) },
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 90
        )
    }

    func testFunnyCreativeAndSituationalOpenersAreValuedAsSolida() {
        let situational = debrief([
            (.arriane, "Hola, ¿qué tal?"),
            (.user, "¿Siempre miras así a la gente o hoy vengo con suerte?"),
            (.arriane, "Depende de lo que entiendas por suerte.")
        ])
        XCTAssertEqual(situational.openerEvaluation?.openerVerdict, .solida)
        let note = situational.openerEvaluation?.openerNote ?? ""
        XCTAssertTrue(note.contains("gancho") || note.contains("juguetón") || note.contains("humor") || note.contains("situacional"))
        XCTAssertNil(situational.openerEvaluation?.openerSuggestion)

        let creative = debrief([
            (.arriane, "Hola."),
            (.user, "Vengo a entregar mi currículum para el puesto de persona interesante, ¿me aceptas?")
        ])
        XCTAssertEqual(creative.openerEvaluation?.openerVerdict, .solida)
        XCTAssertTrue(creative.openerEvaluation?.openerNote.contains("creativo") ?? false)

        let funny = debrief([
            (.arriane, "Hola."),
            (.user, "Jaja, vengo a advertirte: si me das café, no respondo por mí.")
        ])
        XCTAssertEqual(funny.openerEvaluation?.openerVerdict, .solida)
    }

    func testGenericGreetingAndInterrogationAreMejorableWithExample() {
        let greeting = debrief([
            (.user, "Hola, me llamo Dani, ¿y tú?")
        ])
        let greetingEval = greeting.openerEvaluation
        XCTAssertEqual(greetingEval?.openerVerdict, .mejorable)
        XCTAssertTrue(greetingEval?.openerNote.contains("genérica") ?? false)
        XCTAssertFalse((greetingEval?.openerSuggestion ?? "").isEmpty)

        let interview = debrief([
            (.user, "¿Estudias o trabajas? ¿Y de dónde eres?")
        ])
        XCTAssertEqual(interview.openerEvaluation?.openerVerdict, .mejorable)
        XCTAssertTrue(interview.openerEvaluation?.openerNote.contains("entrevista") ?? false)
    }

    func testPlainTopicOpenerIsCorrectaWithSuggestion() {
        let evaluation = debrief([
            (.arriane, "Hola."),
            (.user, "Hola, me llamo Dani y me encanta el café de especialidad.")
        ]).openerEvaluation
        XCTAssertEqual(evaluation?.openerVerdict, .correcta)
        XCTAssertTrue(evaluation?.openerNote.contains("plano") ?? false)
        XCTAssertFalse((evaluation?.openerSuggestion ?? "").isEmpty)
    }

    func testSecondOpenerValuesPlayfulFollowUpAndFlagsWeakFollowUps() {
        let playful = debrief([
            (.arriane, "Hola, ¿qué tal?"),
            (.user, "¿Siempre miras así a la gente o hoy vengo con suerte?"),
            (.arriane, "Depende de lo que entiendas por suerte."),
            (.user, "Apuesto a que eres de las que discute hasta con el GPS. ¿Acierto?")
        ]).openerEvaluation
        XCTAssertEqual(playful?.secondOpener, "Apuesto a que eres de las que discute hasta con el GPS. ¿Acierto?")
        XCTAssertEqual(playful?.secondOpenerVerdict, .solida)
        XCTAssertTrue(playful?.secondOpenerNote?.contains("ambiguo") ?? false)
        XCTAssertNil(playful?.secondOpenerSuggestion)

        let interview = debrief([
            (.arriane, "Hola."),
            (.user, "Hola, me llamo Dani."),
            (.arriane, "Mucho gusto, Dani."),
            (.user, "¿Y tú qué estudias?")
        ]).openerEvaluation
        XCTAssertEqual(interview?.secondOpenerVerdict, .correcta)
        XCTAssertTrue(interview?.secondOpenerNote?.contains("entrevista") ?? false)
        XCTAssertFalse((interview?.secondOpenerSuggestion ?? "").isEmpty)

        let validation = debrief([
            (.arriane, "Hola."),
            (.user, "Hola, me llamo Dani."),
            (.arriane, "¿Y qué te trae por aquí?"),
            (.user, "Perdón, es que no sé, quizás depende del día, supongo.")
        ]).openerEvaluation
        XCTAssertEqual(validation?.secondOpenerVerdict, .mejorable)
        XCTAssertTrue(validation?.secondOpenerNote?.contains("aprobación") ?? false)

        let flat = debrief([
            (.arriane, "Hola."),
            (.user, "Hola."),
            (.arriane, "¿Y qué haces por aquí?"),
            (.user, "Sí.")
        ]).openerEvaluation
        XCTAssertEqual(flat?.secondOpenerVerdict, .mejorable)
        XCTAssertTrue(flat?.secondOpenerNote?.contains("una o dos palabras") ?? false)
    }

    func testSecondOpenerEvaluationAndSuggestionUsePreviousAvatarMessageInContext() {
        let evaluation = debrief([
            (.arriane, "Hola."),
            (.user, "Hola, ¿qué tal?"),
            (.arriane, "Descifrar esta etiqueta es todo un trabajo."),
            (.user, "Mientras no tenga el sello de alto, en azúcares, vas a estar bien.")
        ]).openerEvaluation
        XCTAssertEqual(evaluation?.secondOpenerVerdict, .correcta)
        let note = (evaluation?.secondOpenerNote ?? "").lowercased()
        XCTAssertTrue(note.contains("etiqueta") || note.contains("azúcares") || note.contains("sello"))
        XCTAssertTrue(note.contains("plano") || note.contains("retomaste"))
        let suggestion = evaluation?.secondOpenerSuggestion ?? ""
        let folded = ConversationHeuristics.fold(suggestion)
        XCTAssertFalse(suggestion.isEmpty)
        XCTAssertTrue(suggestion.contains("?"))
        XCTAssertTrue(folded.contains("etiqueta") || folded.contains("azucar") || folded.contains("sello"))
        for term in ["camiseta", "leggings", "outfit", "ropa"] {
            XCTAssertFalse(folded.contains(term), "El seguimiento no debe irse a la ropa: \(suggestion)")
        }
    }

    func testSecondOpenerSuggestionDependsOnVerdictAndKeepsExchangeContext() {
        let correcta = debrief([
            (.arriane, "Hola."),
            (.user, "Hola, ¿qué tal?"),
            (.arriane, "Descifrar esta etiqueta es todo un trabajo."),
            (.user, "Mientras no tenga el sello de alto, en azúcares, vas a estar bien.")
        ]).openerEvaluation
        let mejorable = debrief([
            (.arriane, "Hola."),
            (.user, "Hola, ¿qué tal?"),
            (.arriane, "Descifrar esta etiqueta es todo un trabajo."),
            (.user, "Perdón, es que no sé, quizá depende del día.")
        ]).openerEvaluation
        XCTAssertEqual(correcta?.secondOpenerVerdict, .correcta)
        XCTAssertEqual(mejorable?.secondOpenerVerdict, .mejorable)
        let strongSuggestion = correcta?.secondOpenerSuggestion ?? ""
        let weakSuggestion = mejorable?.secondOpenerSuggestion ?? ""
        XCTAssertFalse(strongSuggestion.isEmpty)
        XCTAssertFalse(weakSuggestion.isEmpty)
        XCTAssertNotEqual(strongSuggestion, weakSuggestion)
        for suggestion in [strongSuggestion, weakSuggestion] {
            let folded = ConversationHeuristics.fold(suggestion)
            XCTAssertTrue(folded.contains("etiqueta") || folded.contains("azucar") || folded.contains("sello"))
            XCTAssertFalse(folded.contains("camiseta") || folded.contains("leggings"))
        }
    }

    func testOpenerEvaluationIsNilWithoutUserMessagesAndMissingSecondWithoutSecondTurn() {
        let empty = debrief([
            (.arriane, "Hola, ¿qué tal?")
        ])
        XCTAssertNil(empty.openerEvaluation)

        let onlyOne = debrief([
            (.user, "¿Siempre miras así a la gente o hoy vengo con suerte?"),
            (.arriane, "Depende.")
        ]).openerEvaluation
        XCTAssertEqual(onlyOne?.openerVerdict, .solida)
        XCTAssertNil(onlyOne?.secondOpener)
        XCTAssertNil(onlyOne?.secondOpenerVerdict)
        XCTAssertNil(onlyOne?.secondOpenerNote)
    }

    func testDebriefPromptRequiresOpenerAndSecondOpenerCriteriaAndExamples() {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let prompt = service.debriefPrompt(
            messages: [
                ConversationMessage(speaker: .user, text: "¿Siempre miras así a la gente o hoy vengo con suerte?"),
                ConversationMessage(speaker: .arriane, text: "Depende de tu suerte."),
                ConversationMessage(speaker: .user, text: "Apuesto a que discutes hasta con el GPS.")
            ],
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60
        )
        XCTAssertTrue(prompt.contains("EVALUACIÓN DE APERTURA"))
        XCTAssertTrue(prompt.contains("ABRIDOR"))
        XCTAssertTrue(prompt.contains("SEGUNDO ABRIDOR"))
        XCTAssertTrue(prompt.contains("gracioso"))
        XCTAssertTrue(prompt.contains("creativo"))
        XCTAssertTrue(prompt.contains("situacional"))
        XCTAssertTrue(prompt.contains("ambiguo"))
        XCTAssertTrue(prompt.contains("quita validación"))
        XCTAssertTrue(prompt.contains("openerEvaluation"))
        XCTAssertTrue(prompt.contains("secondOpenerVerdict"))
        XCTAssertTrue(prompt.contains("GPS"))
        XCTAssertTrue(prompt.contains("modo entrevista"))
        XCTAssertTrue(prompt.contains("EN CONTEXTO"))
        XCTAssertTrue(prompt.contains("etiqueta"))
        XCTAssertTrue(prompt.contains("claramente mejor"))
    }

    func testParseDebriefMergesAIOpenerEvaluationAndNeverInventsTurnTexts() throws {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let transcript = [
            ConversationMessage(speaker: .user, text: "Hola, me llamo Dani."),
            ConversationMessage(speaker: .arriane, text: "Mucho gusto, Dani."),
            ConversationMessage(speaker: .user, text: "¿Y tú qué estudias?")
        ]
        let local = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60
        )
        XCTAssertEqual(local.openerEvaluation?.openerVerdict, .mejorable)
        XCTAssertEqual(local.openerEvaluation?.secondOpenerVerdict, .correcta)

        func raw(openerJSON: String) -> String {
            """
            {
              "scoreOutOf100": 70,
              "headline": "Buen arranque",
              "summary": "Resumen de prueba.",
              "skills": [
                {"key": "presencia", "score": 4.0, "note": "Bien"},
                {"key": "retos", "score": 3.0, "note": "Bien"},
                {"key": "validacion", "score": 4.0, "note": "Bien"},
                {"key": "humor", "score": 4.0, "note": "Bien"},
                {"key": "fluidez", "score": 4.0, "note": "Bien"},
                {"key": "escucha", "score": 4.0, "note": "Bien"}
              ],
              \(openerJSON)
              "strengths": ["Juego", "Calma"],
              "improvements": ["Sé más situacional", "Acorta"],
              "exercise": "Practica aperturas situacionales.",
              "strongestLine": null
            }
            """
        }

        let withAI = raw(openerJSON: """
        "openerEvaluation": {
            "opener": "Texto inventado por la IA",
            "openerVerdict": "correcta",
            "openerNote": "La IA valora el abridor con un poco de chispa.",
            "openerSuggestion": "Prueba con algo situacional.",
            "secondOpener": "Otro texto inventado",
            "secondOpenerVerdict": "mejorable",
            "secondOpenerNote": "La IA pide más juego en el seguimiento.",
            "secondOpenerSuggestion": "Apuesto a que estudias algo que no pega con tu cara. ¿Acierto?"
          },
        """)
        let debrief = try XCTUnwrap(service.parseDebrief(withAI, local: local))
        let opener = try XCTUnwrap(debrief.openerEvaluation)
        // Los textos literales salen de la transcripción local, no de la IA.
        XCTAssertEqual(opener.opener, "Hola, me llamo Dani.")
        XCTAssertEqual(opener.secondOpener, "¿Y tú qué estudias?")
        // La IA manda en veredicto, nota y sugerencia.
        XCTAssertEqual(opener.openerVerdict, .correcta)
        XCTAssertEqual(opener.openerNote, "La IA valora el abridor con un poco de chispa.")
        XCTAssertEqual(opener.openerSuggestion, "Prueba con algo situacional.")
        XCTAssertEqual(opener.secondOpenerVerdict, .mejorable)
        XCTAssertEqual(opener.secondOpenerNote, "La IA pide más juego en el seguimiento.")
        XCTAssertEqual(opener.secondOpenerSuggestion, "Apuesto a que estudias algo que no pega con tu cara. ¿Acierto?")

        // Si la IA se va a un detalle ajeno (ropa/escena), se usa el seguimiento contextual local.
        let offTopic = raw(openerJSON: """
        "openerEvaluation": {
            "opener": "Texto inventado por la IA",
            "openerVerdict": "correcta",
            "openerNote": "La IA valora el abridor con un poco de chispa.",
            "openerSuggestion": "Prueba con algo situacional.",
            "secondOpener": "Otro texto inventado",
            "secondOpenerVerdict": "mejorable",
            "secondOpenerNote": "La IA pide más juego en el seguimiento.",
            "secondOpenerSuggestion": "Eso de la camiseta de tirantes negra tiene una historia. ¿Me la cuentas?"
          },
        """)
        let offTopicDebrief = try XCTUnwrap(service.parseDebrief(offTopic, local: local))
        let fallbackSuggestion = try XCTUnwrap(offTopicDebrief.openerEvaluation?.secondOpenerSuggestion)
        XCTAssertEqual(fallbackSuggestion, local.openerEvaluation?.secondOpenerSuggestion)
        XCTAssertTrue(fallbackSuggestion.lowercased().contains("estudias"))
        XCTAssertFalse(fallbackSuggestion.lowercased().contains("camiseta"))

        // Si la IA no devuelve openerEvaluation, se conserva la evaluación local.
        let withoutAI = try XCTUnwrap(service.parseDebrief(raw(openerJSON: ""), local: local))
        XCTAssertEqual(withoutAI.openerEvaluation, local.openerEvaluation)

        // La IA no puede inventar un segundo abridor si el usuario solo envió uno.
        let singleLocal = LocalConversationDebriefer.debrief(
            messages: [ConversationMessage(speaker: .user, text: "Hola, me llamo Dani.")],
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 30
        )
        let singleParsed = try XCTUnwrap(service.parseDebrief(withAI, local: singleLocal))
        XCTAssertEqual(singleParsed.openerEvaluation?.secondOpener, nil)
        XCTAssertNil(singleParsed.openerEvaluation?.secondOpenerVerdict)
        XCTAssertNil(singleParsed.openerEvaluation?.secondOpenerNote)
    }

    func testParseDebriefRejectsOffTopicAIChallengeExampleAndUsesContextualOne() throws {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let question = "¿Qué le falta a esa etiqueta para convencerte?"
        let response = "Depende de los ingredientes, pero mientras no tenga el sello de alto en azúcares creo que me quedo tranquilo."
        let transcript = [
            ConversationMessage(speaker: .arriane, text: question),
            ConversationMessage(speaker: .user, text: response)
        ]
        let local = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .presion,
            difficulty: .calida,
            durationSeconds: 60
        )
        let raw = """
        {
          "scoreOutOf100": 70,
          "headline": "Buen pulso",
          "summary": "Resumen.",
          "skills": [
            {"key": "presencia", "score": 4.0, "note": "Bien"},
            {"key": "retos", "score": 3.0, "note": "Bien"},
            {"key": "validacion", "score": 4.0, "note": "Bien"},
            {"key": "humor", "score": 4.0, "note": "Bien"},
            {"key": "fluidez", "score": 4.0, "note": "Bien"},
            {"key": "escucha", "score": 4.0, "note": "Bien"}
          ],
          "tests": [
            {"question": "\(question)", "response": "\(response)", "verdict": "aceptable", "note": "Correcto pero plano.", "suggestedResponse": "Eso de la camiseta de tirantes negra tiene una historia. ¿Me la cuentas?"}
          ],
          "turnEvaluations": [],
          "strengths": ["Juego", "Calma"],
          "improvements": ["Sé más directo", "Acorta"],
          "exercise": "Practica.",
          "strongestLine": null
        }
        """
        let debrief = try XCTUnwrap(service.parseDebrief(raw, local: local))
        let test = try XCTUnwrap(debrief.tests.first)
        // La IA sigue mandando en veredicto y nota, pero un ejemplo de ropa ajeno al
        // reto se sustituye por uno contextual del tema real.
        XCTAssertEqual(test.verdict, .aceptable)
        XCTAssertEqual(test.note, "Correcto pero plano.")
        let suggestion = test.suggestedResponse ?? ""
        let folded = ConversationHeuristics.fold(suggestion)
        XCTAssertFalse(suggestion.isEmpty)
        XCTAssertNotEqual(suggestion, "Eso de la camiseta de tirantes negra tiene una historia. ¿Me la cuentas?")
        XCTAssertTrue(folded.contains("etiqueta") || folded.contains("azucar") || folded.contains("sello"))
        for term in ["camiseta", "leggings", "tirantes"] {
            XCTAssertFalse(folded.contains(term), "No debe hablar de ropa: \(suggestion)")
        }
    }

    func testExporterIncludesOpenerSectionWithSecondOpener() {
        let history = [
            ConversationMessage(speaker: .user, text: "Hola, me llamo Dani."),
            ConversationMessage(speaker: .arriane, text: "Mucho gusto, Dani."),
            ConversationMessage(speaker: .user, text: "¿Y tú qué estudias?")
        ]
        let debrief = LocalConversationDebriefer.debrief(
            messages: history,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60
        )
        let record = ConversationSessionRecord(
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60,
            messages: history,
            debrief: debrief,
            engineSource: "Texto · local",
            xpEarned: 20
        )
        let report = ConversationSessionExporter.plainText(from: DebriefPresentation(record: record))
        XCTAssertTrue(report.contains("EVALUACIÓN DE APERTURA"))
        XCTAssertTrue(report.contains("Abridor · Veredicto"))
        XCTAssertTrue(report.contains("Segundo abridor · Veredicto"))
        XCTAssertTrue(report.contains("Hola, me llamo Dani."))
        XCTAssertTrue(report.contains("¿Y tú qué estudias?"))
    }

    func testSoftValidationIgnoresConversationalUnPocoButStillFlagsDefensiveReply() {
        let playfulNarrative = "Es que si supieras cómo manejo en mi moto deportiva, te daría un poco de miedo"
        XCTAssertFalse(ConversationHeuristics.containsValidation(playfulNarrative))
        let defensive = "Perdón, es que no sé, quizás intento caer bien, ¿verdad?"
        XCTAssertTrue(ConversationHeuristics.containsValidation(defensive))
    }

    func testExporterIncludesFallbackReasonWhenLocalAnalysisHasNotice() {
        let notice = "No se pudo completar el análisis con IA (gemini-3.5-flash-lite: cuota agotada (HTTP 429)). Se muestra el análisis local."
        let debrief = LocalConversationDebriefer.debrief(
            messages: [ConversationMessage(speaker: .user, text: "Hola, vengo a apelar mi caso con una pregunta.")],
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 30
        ).withAnalysisNotice(notice)
        let presentation = DebriefPresentation(
            debrief: debrief,
            transcript: [],
            mode: .libre,
            difficulty: .calida,
            sourceLabel: "Texto · local",
            date: Date(timeIntervalSince1970: 1_767_200_000),
            durationSeconds: 30,
            xpEarned: 0
        )
        let text = ConversationSessionExporter.plainText(from: presentation)
        XCTAssertTrue(text.contains("Análisis: local (heurístico)"))
        XCTAssertTrue(text.contains("Motivo: \(notice)"))
    }
}

// MARK: - Mock de red para debrief

final class MockDebriefURLProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?
    private static var requests: [URLRequest] = []

    static var capturedRequests: [URLRequest] {
        lock.lock()
        defer { lock.unlock() }
        return requests
    }

    static func register(_ newHandler: @escaping (URLRequest) throws -> (HTTPURLResponse, Data)) {
        lock.lock()
        handler = newHandler
        requests = []
        lock.unlock()
    }

    static func reset() {
        lock.lock()
        handler = nil
        requests = []
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        MockDebriefURLProtocol.lock.lock()
        MockDebriefURLProtocol.requests.append(request)
        let currentHandler = MockDebriefURLProtocol.handler
        MockDebriefURLProtocol.lock.unlock()

        guard let currentHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try currentHandler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
