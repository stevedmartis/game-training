import XCTest
@testable import GameTrainingCore

// MARK: - Catálogo de avatares

final class AvatarCatalogTests: XCTestCase {

    func testBuiltInAvatarsStartWithArrianeAndAreAllAdultsWithDistinctContexts() {
        let builtIns = AvatarCatalog.builtInAvatars
        XCTAssertGreaterThanOrEqual(builtIns.count, 4)
        XCTAssertEqual(builtIns.first?.id, AvatarCatalog.arrianeID)
        XCTAssertEqual(builtIns.first?.name, "Arriane")
        XCTAssertEqual(AvatarCatalog.defaultAvatar.id, AvatarCatalog.arrianeID)

        let ids = Set(builtIns.map(\.id))
        XCTAssertEqual(ids.count, builtIns.count)
        let contexts = Set(builtIns.map(\.contextTitle))
        XCTAssertEqual(contexts.count, builtIns.count)

        for avatar in builtIns {
            XCTAssertGreaterThanOrEqual(avatar.age, 18, "\(avatar.name) debe ser adulto")
            XCTAssertFalse(avatar.location.isEmpty)
            XCTAssertFalse(avatar.activity.isEmpty)
            XCTAssertFalse(avatar.outfit.isEmpty)
            XCTAssertFalse(avatar.situation.isEmpty)
            XCTAssertFalse(avatar.greetingLines.isEmpty)
            XCTAssertFalse(avatar.sampleOpeners.isEmpty)
            XCTAssertFalse(avatar.voiceName.isEmpty)
        }

        // Los nombres de serie son poco comunes y cada uno tiene su propia paleta.
        let names = builtIns.map(\.name)
        XCTAssertTrue(names.contains("Nayeli"))
        XCTAssertTrue(names.contains("Xiomara"))
        XCTAssertTrue(names.contains("Zenaida"))
        let palettes = Set(builtIns.map(\.palette))
        XCTAssertEqual(palettes.count, builtIns.count)
    }

    func testEveryAvatarUsesADistinctFemaleVoice() {
        let maleVoices: Set<String> = ["Puck", "Charon", "Fenrir", "Orus"]
        for avatar in AvatarCatalog.builtInAvatars {
            XCTAssertTrue(
                AvatarVoice.isFemale(avatar.voiceName),
                "\(avatar.name) debe usar voz femenina, no \(avatar.voiceName)"
            )
            XCTAssertFalse(maleVoices.contains(avatar.voiceName), "\(avatar.name) usa voz masculina: \(avatar.voiceName)")
        }
        let voices = Set(AvatarCatalog.builtInAvatars.map(\.voiceName))
        XCTAssertEqual(voices.count, AvatarCatalog.builtInAvatars.count, "Cada avatar de serie debe tener una voz femenina distinta")
        XCTAssertEqual(AvatarCatalog.arriane.voiceName, "Leda")
        XCTAssertEqual(AvatarCatalog.nayeli.voiceName, "Aoede")
        XCTAssertEqual(AvatarCatalog.xiomara.voiceName, "Kore")
        XCTAssertEqual(AvatarCatalog.zenaida.voiceName, "Zephyr")

        for _ in 0..<30 {
            let random = AvatarCatalog.randomProfile()
            XCTAssertTrue(
                AvatarVoice.isFemale(random.voiceName),
                "Avatar aleatorio con voz no femenina: \(random.voiceName)"
            )
        }
        // La asignación por clave es determinista entre ejecuciones.
        XCTAssertEqual(AvatarVoice.femaleVoice(forKey: "custom-abc"), AvatarVoice.femaleVoice(forKey: "custom-abc"))
        XCTAssertTrue(AvatarVoice.femaleVoices.allSatisfy { AvatarVoice.isFemale($0) })
        XCTAssertFalse(AvatarVoice.isFemale("Charon"))

        // Un perfil construido con voz masculina se corrige automáticamente.
        let legacy = AvatarProfile(
            id: "custom-legacy",
            name: "Legacy",
            age: 24,
            occupation: "x",
            personality: "x",
            contextTitle: "x",
            location: "x",
            activity: "x",
            outfit: "x",
            situation: "x",
            voiceName: "Charon"
        )
        XCTAssertTrue(AvatarVoice.isFemale(legacy.voiceName))
        XCTAssertNotEqual(legacy.voiceName, "Charon")
    }

    func testRandomProfileIsAdultAndAvoidsUsedNames() {
        let excluded: Set<String> = ["aurelia", "nayeli", "xiomara", "zenaida"]
        for _ in 0..<25 {
            let profile = AvatarCatalog.randomProfile(excluding: excluded)
            XCTAssertGreaterThanOrEqual(profile.age, 18)
            XCTAssertLessThanOrEqual(profile.age, 25)
            XCTAssertFalse(excluded.contains(profile.name.lowercased()))
            XCTAssertFalse(profile.isBuiltIn)
            XCTAssertTrue(profile.id.hasPrefix("custom-"))
            XCTAssertNotEqual(profile.palette, .arriane)
            XCTAssertFalse(profile.contextTitle.isEmpty)
            XCTAssertFalse(profile.greetingLines.isEmpty)
            XCTAssertFalse(profile.sampleOpeners.isEmpty)
        }
    }

    func testProfileJSONRoundTripKeepsAllFields() throws {
        let profile = AvatarCatalog.nayeli
        let data = try JSONEncoder().encode(profile)
        let decoded = try JSONDecoder().decode(AvatarProfile.self, from: data)
        XCTAssertEqual(decoded, profile)
    }
}

// MARK: - Persistencia de avatares y memoria por avatar

final class AvatarStoreTests: XCTestCase {

    private func makeDefaults() throws -> (String, UserDefaults) {
        let suiteName = "AvatarStoreTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        addTeardownBlock { defaults.removePersistentDomain(forName: suiteName) }
        return (suiteName, defaults)
    }

    func testSelectedAvatarDefaultsToArriane() throws {
        let (_, defaults) = try makeDefaults()
        let store = AvatarStore(defaults: defaults)
        XCTAssertEqual(store.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertEqual(store.allAvatars().first?.id, AvatarCatalog.arrianeID)
    }

    func testCustomAvatarsArePersistedAndDeletionFallsBackToArriane() throws {
        let (_, defaults) = try makeDefaults()
        let store = AvatarStore(defaults: defaults)
        let custom = AvatarCatalog.randomProfile()

        store.add(custom)
        store.selectedAvatarID = custom.id
        XCTAssertEqual(store.loadCustomAvatars().map(\.id), [custom.id])
        XCTAssertEqual(store.selectedAvatarID, custom.id)
        XCTAssertEqual(store.avatar(id: custom.id)?.name, custom.name)
        XCTAssertEqual(store.allAvatars().last?.id, custom.id)

        store.delete(id: custom.id)
        XCTAssertTrue(store.loadCustomAvatars().isEmpty)
        XCTAssertEqual(store.selectedAvatarID, AvatarCatalog.arrianeID)
    }

    func testLegacyCustomAvatarsWithMaleVoiceAreMigratedToFemaleVoice() throws {
        let (_, defaults) = try makeDefaults()
        let profile = AvatarCatalog.randomProfile()
        let encoded = try JSONEncoder().encode([profile])
        var json = try XCTUnwrap(String(data: encoded, encoding: .utf8))
        json = json.replacingOccurrences(
            of: "\"voiceName\":\"\(profile.voiceName)\"",
            with: "\"voiceName\":\"Charon\""
        )
        defaults.set(Data(json.utf8), forKey: "game_training_custom_avatars_v1")

        let store = AvatarStore(defaults: defaults)
        let loaded = store.loadCustomAvatars()
        XCTAssertEqual(loaded.count, 1)
        XCTAssertTrue(AvatarVoice.isFemale(loaded[0].voiceName), "Debe migrar Charon a voz femenina")
        XCTAssertNotEqual(loaded[0].voiceName, "Charon")

        let persistedData = try XCTUnwrap(defaults.data(forKey: "game_training_custom_avatars_v1"))
        let persisted = try JSONDecoder().decode([AvatarProfile].self, from: persistedData)
        XCTAssertEqual(persisted.first?.voiceName, loaded.first?.voiceName)
    }
}

final class MultiAvatarConversationStoreTests: XCTestCase {

    private func makeStore() throws -> (UserDefaults, ConversationStore) {
        let suiteName = "MultiAvatarStoreTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        addTeardownBlock { defaults.removePersistentDomain(forName: suiteName) }
        return (defaults, ConversationStore(defaults: defaults))
    }

    private func makeRecord(avatarID: String, xp: Int = 40) -> ConversationSessionRecord {
        let messages = [
            ConversationMessage(speaker: .user, text: "Hola, ¿qué tal?"),
            ConversationMessage(speaker: .arriane, text: "Bien, ¿y tú?")
        ]
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60
        )
        return ConversationSessionRecord(
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60,
            messages: messages,
            debrief: debrief,
            engineSource: "Texto · local",
            xpEarned: xp,
            avatarID: avatarID
        )
    }

    func testLegacyMemoryWithoutAvatarMigratesToArriane() throws {
        let (defaults, store) = try makeStore()
        let legacy = ArrianeMemory(
            userName: "Dani",
            topics: ["café"],
            totalSessions: 2,
            relationship: RelationshipProfile(spark: 30, connection: 25)
        )
        defaults.set(try JSONEncoder().encode(legacy), forKey: "game_training_conversation_memory_v1")

        let migrated = store.loadMemory(avatarID: AvatarCatalog.arrianeID)
        XCTAssertEqual(migrated.userName, "Dani")
        XCTAssertEqual(migrated.topics, ["café"])

        // Los demás avatares empiezan limpios y no pisan la memoria de Arriane.
        let emptyNayeli = store.loadMemory(avatarID: "nayeli")
        XCTAssertNil(emptyNayeli.userName)
        XCTAssertTrue(emptyNayeli.topics.isEmpty)
        XCTAssertNil(emptyNayeli.relationship)
        var nayeliMemory = ArrianeMemory(userName: "Dani", topics: ["libros"])
        nayeliMemory.relationship = RelationshipProfile(avatarID: "nayeli", spark: 10, connection: 12)
        store.saveMemory(nayeliMemory, avatarID: "nayeli")

        XCTAssertEqual(store.loadMemory(avatarID: "nayeli").topics, ["libros"])
        XCTAssertEqual(store.loadMemory(avatarID: AvatarCatalog.arrianeID).topics, ["café"])
    }

    func testSessionsAreFilteredByAvatarAndResetOnlyTouchesOne() throws {
        let (_, store) = try makeStore()
        let arianeRecord = makeRecord(avatarID: AvatarCatalog.arrianeID)
        let nayeliRecord = makeRecord(avatarID: "nayeli")
        store.saveSession(arianeRecord)
        store.saveSession(nayeliRecord)

        XCTAssertEqual(store.loadSessions().count, 2)
        XCTAssertEqual(store.loadSessions(avatarID: AvatarCatalog.arrianeID).map(\.id), [arianeRecord.id])
        XCTAssertEqual(store.loadSessions(avatarID: "nayeli").map(\.id), [nayeliRecord.id])

        let fresh = store.resetStory(avatarID: "nayeli")
        XCTAssertEqual(fresh.relationship?.avatarID, "nayeli")
        XCTAssertEqual(fresh.relationship?.stage, .primerEncuentro)
        XCTAssertTrue(store.loadSessions(avatarID: "nayeli").isEmpty)
        XCTAssertEqual(store.loadSessions(avatarID: AvatarCatalog.arrianeID).map(\.id), [arianeRecord.id])
        let resetMemory = store.loadMemory(avatarID: "nayeli")
        XCTAssertNil(resetMemory.userName)
        XCTAssertTrue(resetMemory.topics.isEmpty)
        XCTAssertEqual(resetMemory.relationship?.stage, .primerEncuentro)
        XCTAssertEqual(resetMemory.relationship?.avatarID, "nayeli")
    }

    func testRelationshipProfileFromMessagesKeepsAvatarID() {
        let messages = [
            ConversationMessage(speaker: .user, text: "Me llamo Dani y me encanta el café."),
            ConversationMessage(speaker: .arriane, text: "¿Y qué café te gusta?")
        ]
        let profile = RelationshipMeterEngine.profile(
            from: messages,
            stage: .primerEncuentro,
            avatarID: "xiomara"
        )
        XCTAssertEqual(profile.avatarID, "xiomara")
    }

    func testLegacySessionRecordWithoutAvatarIDDecodesAsArriane() throws {
        let messages = [
            ConversationMessage(speaker: .user, text: "Hola"),
            ConversationMessage(speaker: .arriane, text: "Hola")
        ]
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 30
        )
        let record = ConversationSessionRecord(
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 30,
            messages: messages,
            debrief: debrief,
            engineSource: "Texto · local"
        )
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(record)) as? [String: Any])
        json.removeValue(forKey: "avatarID")
        let stripped = try JSONSerialization.data(withJSONObject: json)
        let decoded = try JSONDecoder().decode(ConversationSessionRecord.self, from: stripped)
        XCTAssertEqual(decoded.avatarID, AvatarCatalog.arrianeID)
        XCTAssertEqual(DebriefPresentation(record: decoded).avatarID, AvatarCatalog.arrianeID)
    }
}

// MARK: - Prompts, aperturas y cerebro local por avatar

final class AvatarPersonaTests: XCTestCase {

    func testSystemInstructionUsesAvatarIdentityAndContext() {
        let avatar = AvatarCatalog.xiomara
        let prompt = ArrianePersona.systemInstruction(
            mode: .retos,
            difficulty: .exigente,
            memory: .empty,
            energy: .calidaJuguetona,
            scenario: .temaLibre,
            register: .neutroLatino,
            avatar: avatar
        )
        XCTAssertTrue(prompt.contains("Eres Xiomara"))
        XCTAssertTrue(prompt.contains("22 años"))
        XCTAssertTrue(prompt.contains(avatar.location))
        XCTAssertTrue(prompt.contains(avatar.activity))
        XCTAssertTrue(prompt.contains(avatar.outfit))
        XCTAssertTrue(prompt.contains(avatar.situation))
        XCTAssertFalse(prompt.contains("Eres Arriane"))
        XCTAssertFalse(prompt.contains("Arriane, 20 años"))

        let textPrompt = ArrianePersona.textSystemInstruction(
            mode: .libre,
            difficulty: .calida,
            memory: .empty,
            avatar: avatar
        )
        XCTAssertTrue(textPrompt.contains("Eres Xiomara"))
    }

    func testOpeningLineUsesAvatarGreeting() {
        let avatar = AvatarCatalog.nayeli
        for energy in ArrianeEnergy.allCases {
            let line = ArrianePersona.openingLine(
                mode: .libre,
                difficulty: .calida,
                memory: .empty,
                energy: energy,
                scenario: .temaLibre,
                register: .neutroLatino,
                avatar: avatar
            )
            XCTAssertTrue(avatar.greetingLines.contains(line), "La apertura de \(avatar.name) debe salir de su contexto")
        }
    }

    func testLiveSetupConfigUsesAvatarVoiceAndPrompt() throws {
        let avatar = AvatarCatalog.zenaida
        let firstMeeting = GeminiLiveSetupConfig(
            apiKey: "test-key",
            mode: .libre,
            difficulty: .calida,
            memory: .empty,
            avatar: avatar
        )
        // En primer encuentro el usuario habla primero: no hay kickoff de la IA.
        XCTAssertTrue(firstMeeting.kickoffText.isEmpty)

        var completedMemory = ArrianeMemory()
        completedMemory.relationship = RelationshipProfile(
            avatarID: avatar.id,
            stage: .encuentro,
            spark: 80,
            connection: 80
        )
        let config = GeminiLiveSetupConfig(
            apiKey: "test-key",
            mode: .libre,
            difficulty: .calida,
            memory: completedMemory,
            avatar: avatar
        )
        XCTAssertEqual(config.voiceName, avatar.voiceName)
        XCTAssertTrue(config.systemInstruction.contains("Eres Zenaida"))
        XCTAssertTrue(config.systemInstruction.contains(avatar.location))
        XCTAssertTrue(config.kickoffText.contains("Zenaida"))

        let data = try XCTUnwrap(GeminiLiveProtocol.setupPayload(config: config))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let setup = try XCTUnwrap(json["setup"] as? [String: Any])
        let generation = try XCTUnwrap(setup["generationConfig"] as? [String: Any])
        let speech = try XCTUnwrap(generation["speechConfig"] as? [String: Any])
        let voice = try XCTUnwrap((speech["voiceConfig"] as? [String: Any])?["prebuiltVoiceConfig"] as? [String: Any])
        XCTAssertEqual(voice["voiceName"] as? String, avatar.voiceName)
    }

    func testLiveSetupConfigRejectsMaleVoiceNames() {
        let config = GeminiLiveSetupConfig(
            apiKey: "test-key",
            voiceName: "Charon",
            systemInstruction: "x",
            kickoffText: ""
        )
        XCTAssertTrue(AvatarVoice.isFemale(config.voiceName))
        XCTAssertNotEqual(config.voiceName, "Charon")

        // Zenaida viaja a Live con su voz femenina propia.
        let zenaidaConfig = GeminiLiveSetupConfig(
            apiKey: "test-key",
            mode: .libre,
            difficulty: .calida,
            avatar: AvatarCatalog.zenaida
        )
        XCTAssertEqual(zenaidaConfig.voiceName, "Zephyr")
        XCTAssertTrue(AvatarVoice.isFemale(zenaidaConfig.voiceName))
    }

    func testLocalBrainAnswersWithAvatarContext() {
        let avatar = AvatarCatalog.nayeli
        let history = [ConversationMessage(speaker: .user, text: "Hola")]
        let reply = ArrianeLocalBrain.reply(
            history: history,
            mode: .libre,
            difficulty: .calida,
            memory: .empty,
            avatar: avatar
        )
        XCTAssertTrue(avatar.greetingLines.contains(reply), "Un saludo debe responder con el saludo del avatar")

        let contextual = ArrianeLocalBrain.reply(
            history: [ConversationMessage(speaker: .user, text: "Me gusta pasear por esta calle los sábados")],
            mode: .libre,
            difficulty: .calida,
            memory: .empty,
            avatar: avatar
        )
        let mentionsContext = [avatar.location, avatar.activity, avatar.outfit].contains { contextual.contains($0) }
        XCTAssertTrue(mentionsContext, "La respuesta local debe anclarse al contexto del avatar: \(contextual)")
    }
}

// MARK: - Debrief: abridores sugeridos y prompt

final class AvatarDebriefTests: XCTestCase {

    func testDebriefPromptIncludesAvatarContextAndOpenerRules() {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let avatar = AvatarCatalog.nayeli
        let prompt = service.debriefPrompt(
            messages: [
                ConversationMessage(speaker: .user, text: "Hola"),
                ConversationMessage(speaker: .arriane, text: "Hola")
            ],
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 40,
            avatar: avatar
        )
        XCTAssertTrue(prompt.contains("llamado Nayeli"))
        XCTAssertTrue(prompt.contains(avatar.location))
        XCTAssertTrue(prompt.contains(avatar.activity))
        XCTAssertTrue(prompt.contains(avatar.outfit))
        XCTAssertTrue(prompt.contains("ABRIDORES SUGERIDOS"))
        XCTAssertTrue(prompt.contains("\"suggestedOpeners\""))
        XCTAssertTrue(prompt.contains("NAYELI:"))
        XCTAssertFalse(prompt.contains("ARRIANE:"))
        XCTAssertTrue(prompt.contains("Calibración social"))
        XCTAssertTrue(prompt.contains("sin presión de resultado"))
        XCTAssertTrue(prompt.contains("no vengo a venderte nada"))
        XCTAssertTrue(prompt.contains("Prohibido: comentarios sobre el cuerpo"))
    }

    func testSystemPromptIncludesSocialCalibrationGuardrails() {
        let prompt = ArrianePersona.systemInstruction(
            mode: .libre,
            difficulty: .calida,
            memory: .empty,
            avatar: AvatarCatalog.nayeli
        )
        XCTAssertTrue(prompt.contains("Calibración social"))
        XCTAssertTrue(prompt.contains("negging"))
        XCTAssertTrue(prompt.contains("Si el usuario insiste después de un no"))
        XCTAssertTrue(prompt.contains("Reírse con alguien no es reírse de alguien"))
    }

    func testLocalSuggestedOpenersAreShortSituationalAndSkipUsedOpener() {
        let avatar = AvatarCatalog.xiomara
        let usedOpener = avatar.sampleOpeners[0]
        let openers = LocalConversationDebriefer.suggestedOpeners(
            for: avatar,
            messages: [ConversationMessage(speaker: .user, text: usedOpener)]
        )
        XCTAssertGreaterThanOrEqual(openers.count, 2)
        XCTAssertLessThanOrEqual(openers.count, 3)
        XCTAssertFalse(openers.contains(usedOpener))
        for opener in openers {
            XCTAssertLessThanOrEqual(ConversationHeuristics.wordCount(opener), 20, "Abridor demasiado largo: \(opener)")
            XCTAssertFalse(ConversationHeuristics.containsSpainLexicon(opener), "Léxico de España: \(opener)")
        }

        // Sin ejemplos curados, el respaldo sigue ofreciendo 3 abridores propios del contexto.
        let bare = AvatarProfile(
            id: "custom-bare",
            name: "Olimpia",
            age: 24,
            occupation: "Panadera",
            personality: "Directa y con humor seco.",
            contextTitle: "Panadería de barrio",
            location: "una panadería de barrio",
            activity: "sacando hogazas del horno",
            outfit: "un delantal de lino",
            situation: "Estáis en la panadería antes de abrir."
        )
        let fallback = LocalConversationDebriefer.suggestedOpeners(for: bare)
        XCTAssertEqual(fallback.count, 3)
        XCTAssertTrue(fallback.contains(where: { $0.contains("sacar") || $0.contains("horno") || $0.contains("delantal") || $0.contains("outfit") }))
    }

    func testLocalDebriefAlwaysCarriesSuggestedOpenersForAvatar() {
        let avatar = AvatarCatalog.zenaida
        let messages = [
            ConversationMessage(speaker: .user, text: "¿Vienes mucho a las inauguraciones?"),
            ConversationMessage(speaker: .arriane, text: "Solo cuando la obra merece la pena. ¿Y tú?")
        ]
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60,
            avatar: avatar
        )
        XCTAssertGreaterThanOrEqual(debrief.suggestedOpeners.count, 2)
        XCTAssertLessThanOrEqual(debrief.suggestedOpeners.count, 3)
        XCTAssertFalse(debrief.suggestedOpeners.contains("¿Vienes mucho a las inauguraciones?"))

        // Las sesiones sin turnos también traen abridores.
        let empty = LocalConversationDebriefer.debrief(
            messages: [],
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 5,
            avatar: avatar
        )
        XCTAssertGreaterThanOrEqual(empty.suggestedOpeners.count, 2)
    }

    func testAIServiceFiltersLongAndSpainOpenersAndCompletesWithLocal() async throws {
        let json = """
        {
          "scoreOutOf100": 70,
          "headline": "Buen arranque",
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
          "turnEvaluations": [],
          "suggestedOpeners": [
            "Esa forma de caminar venía incluida con el outfit",
            "Menudo outfit llevas hoy, ¿eh?",
            "Esto es un abridor deliberadamente larguísimo que no debería pasar el filtro porque tiene muchísimas palabras de más y no se lo quiero enseñar a nadie nunca",
            "No ando vendiendo nada, pero esa cara de no haber dormido merece una explicación",
            "Con ese cuerpo seguro que estás desesperada por salir conmigo",
            "Dame tu instagram insistiendo hasta que digas que sí"
          ],
          "strengths": ["A"],
          "improvements": ["B"],
          "exercise": "C",
          "strongestLine": null
        }
        """
        MockDebriefURLProtocol.register { request in
            let response = try XCTUnwrap(HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            ))
            let outer: [String: Any] = [
                "candidates": [[
                    "content": ["parts": [["text": json]]]
                ]]
            ]
            return (response, try JSONSerialization.data(withJSONObject: outer))
        }
        defer { MockDebriefURLProtocol.reset() }

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockDebriefURLProtocol.self]
        let service = ArrianeAIService(
            apiKeyProvider: { "test-key" },
            session: URLSession(configuration: config)
        )
        let avatar = AvatarCatalog.xiomara
        let debrief = await service.generateDebrief(
            messages: [
                ConversationMessage(speaker: .user, text: "Hola, ¿qué tal?"),
                ConversationMessage(speaker: .arriane, text: "Bien. ¿Y tú?")
            ],
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60,
            memory: .empty,
            avatar: avatar
        )
        XCTAssertTrue(debrief.generatedByAI)
        XCTAssertEqual(debrief.suggestedOpeners.count, 3)
        XCTAssertEqual(debrief.suggestedOpeners.first, "Esa forma de caminar venía incluida con el outfit")
        XCTAssertTrue(debrief.suggestedOpeners.contains("No ando vendiendo nada, pero esa cara de no haber dormido merece una explicación"))
        XCTAssertFalse(debrief.suggestedOpeners.contains(where: { $0.contains("Menudo") || $0.contains("deliberadamente") }))
        XCTAssertFalse(debrief.suggestedOpeners.contains(where: {
            ConversationHeuristics.containsDisrespectfulContent($0) || ConversationHeuristics.containsPressure($0)
        }))

        // El prompt enviado a la IA incluye el contexto del avatar y pide abridores.
        let body = MockDebriefURLProtocol.capturedRequests.first.flatMap { request -> String? in
            guard let data = request.httpBody ?? request.httpBodyStream.flatMap(Self.readStream) else { return nil }
            return String(data: data, encoding: .utf8)
        } ?? ""
        XCTAssertTrue(body.contains("Xiomara"))
        XCTAssertTrue(body.contains("ABRIDORES SUGERIDOS"))
    }

    private static func readStream(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: buffer.count)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return data
    }

    func testExporterIncludesAvatarNameAndSuggestedOpeners() {
        let avatar = AvatarCatalog.nayeli
        let messages = [
            ConversationMessage(speaker: .user, text: "Hola, ¿qué tal?"),
            ConversationMessage(speaker: .arriane, text: "Bien, ¿y tú?")
        ]
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60,
            avatar: avatar
        )
        let record = ConversationSessionRecord(
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60,
            messages: messages,
            debrief: debrief,
            engineSource: "Texto · local",
            xpEarned: 30,
            avatarID: avatar.id
        )
        let text = ConversationSessionExporter.plainText(from: DebriefPresentation(record: record), avatarName: avatar.name)
        XCTAssertTrue(text.contains("INFORME DE SESIÓN CON NAYELI"))
        XCTAssertTrue(text.contains("Avatar: Nayeli"))
        XCTAssertTrue(text.contains("ABRIDORES SUGERIDOS"))
        XCTAssertTrue(text.contains(debrief.suggestedOpeners[0]))
        XCTAssertTrue(text.contains("NAYELI:"))
        XCTAssertFalse(text.contains("ARRIANE:"))
    }
}

// MARK: - ViewModel multi-avatar

@MainActor
final class AvatarViewModelTests: XCTestCase {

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

    func testSelectingAvatarIsolatesHistoryAndPersistsSelection() async throws {
        let suiteName = "AvatarViewModelTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ConversationStore(defaults: defaults)
        let avatarStore = AvatarStore(defaults: defaults)
        let viewModel = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults,
            avatarStore: avatarStore
        )
        XCTAssertEqual(viewModel.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertEqual(viewModel.avatars.first?.id, AvatarCatalog.arrianeID)

        viewModel.selectAvatar(id: "nayeli")
        XCTAssertEqual(viewModel.selectedAvatar.name, "Nayeli")
        XCTAssertEqual(viewModel.selectedAvatar.contextTitle, AvatarCatalog.nayeli.contextTitle)

        viewModel.startSession(inputMode: .texto)
        viewModel.toggleMute()
        viewModel.sendText("Hola, me llamo Dani y me gustan los libros usados.")
        try await waitUntil {
            viewModel.messages.filter { $0.speaker == .arriane }.count == 1 && !viewModel.isArrianeThinking
        }
        viewModel.finishSession()
        try await waitUntil { viewModel.phase == .debrief }

        XCTAssertEqual(viewModel.debriefPresentation?.avatarID, "nayeli")
        XCTAssertEqual(viewModel.sessions(for: "nayeli").count, 1)
        XCTAssertTrue(viewModel.sessions(for: AvatarCatalog.arrianeID).isEmpty)
        XCTAssertEqual(viewModel.memory(for: "nayeli").relationship?.avatarID, "nayeli")
        XCTAssertEqual(avatarStore.selectedAvatarID, "nayeli")

        // La selección y el historial del avatar sobreviven a una nueva instancia del ViewModel.
        let reloaded = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults,
            avatarStore: avatarStore
        )
        XCTAssertEqual(reloaded.selectedAvatarID, "nayeli")
        XCTAssertEqual(reloaded.sessions.count, 1)

        viewModel.closeDebrief()
        viewModel.selectAvatar(id: AvatarCatalog.arrianeID)
        XCTAssertTrue(viewModel.sessions.isEmpty)
        XCTAssertEqual(viewModel.selectedAvatarID, AvatarCatalog.arrianeID)
    }

    func testCustomAvatarCreationClampsAgeAndCanBeDeleted() throws {
        let suiteName = "AvatarViewModelCustomTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let viewModel = ConversationViewModel(
            store: ConversationStore(defaults: defaults),
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults,
            avatarStore: AvatarStore(defaults: defaults)
        )

        let minor = AvatarProfile(
            id: "custom-test",
            name: "Iliana",
            age: 17,
            occupation: "Estudiante",
            personality: "Curiosa.",
            contextTitle: "Biblioteca",
            location: "una biblioteca",
            activity: "leyendo",
            outfit: "un suéter",
            situation: "Estáis en la biblioteca."
        )
        let added = viewModel.addCustomAvatar(minor)
        XCTAssertEqual(added.age, 18, "Los avatares deben ser adultos")
        XCTAssertEqual(viewModel.selectedAvatarID, added.id)
        XCTAssertEqual(viewModel.avatars.last?.id, added.id)

        let random = viewModel.addRandomAvatar()
        XCTAssertTrue(viewModel.avatars.contains(where: { $0.id == random.id }))
        XCTAssertEqual(viewModel.selectedAvatarID, random.id)

        viewModel.deleteAvatar(id: added.id)
        viewModel.deleteAvatar(id: random.id)
        XCTAssertEqual(viewModel.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertEqual(viewModel.customAvatars.count, 0)
    }

    func testResetFromLobbyOnlyClearsSelectedAvatar() throws {
        let suiteName = "AvatarViewModelResetTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ConversationStore(defaults: defaults)
        let messages = [
            ConversationMessage(speaker: .user, text: "Hola"),
            ConversationMessage(speaker: .arriane, text: "Hola")
        ]
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 30
        )
        for avatarID in [AvatarCatalog.arrianeID, "nayeli"] {
            store.saveSession(ConversationSessionRecord(
                mode: .libre,
                difficulty: .calida,
                durationSeconds: 30,
                messages: messages,
                debrief: debrief,
                engineSource: "Texto · local",
                xpEarned: 10,
                avatarID: avatarID
            ))
        }

        let viewModel = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults,
            avatarStore: AvatarStore(defaults: defaults)
        )
        viewModel.selectAvatar(id: "nayeli")
        viewModel.resetStoryFromLobby()

        XCTAssertTrue(viewModel.sessions(for: "nayeli").isEmpty)
        XCTAssertEqual(viewModel.sessions(for: AvatarCatalog.arrianeID).count, 1)
        XCTAssertEqual(viewModel.memory(for: "nayeli").relationship?.avatarID, "nayeli")
    }

    func testFullResetClearsAllAvatarsStoriesAndRestoresNewInstallDefaults() throws {
        let suiteName = "AvatarViewModelFullResetTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ConversationStore(defaults: defaults)
        let avatarStore = AvatarStore(defaults: defaults)
        let custom = AvatarCatalog.randomProfile()
        avatarStore.add(custom)
        avatarStore.selectedAvatarID = custom.id

        let messages = [
            ConversationMessage(speaker: .user, text: "Hola, me llamo Dani."),
            ConversationMessage(speaker: .arriane, text: "Encantada, Dani.")
        ]
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 30
        )
        for avatarID in [AvatarCatalog.arrianeID, "nayeli", "xiomara", "zenaida", custom.id] {
            let record = ConversationSessionRecord(
                mode: .libre,
                difficulty: .calida,
                durationSeconds: 30,
                messages: messages,
                debrief: debrief,
                engineSource: "Texto · local",
                xpEarned: 10,
                avatarID: avatarID
            )
            store.saveSession(record)
            _ = store.updateMemory(with: record)
        }

        let viewModel = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults,
            avatarStore: avatarStore
        )
        viewModel.selectAvatar(id: "nayeli")
        viewModel.mode = .retos
        viewModel.difficulty = .exigente
        viewModel.energy = .friaSelectiva
        viewModel.scenario = .barra
        viewModel.register = .espana
        XCTAssertEqual(store.loadSessions().count, 5)

        viewModel.resetEverythingForNewStart()

        // Todos los avatares (de serie y el personalizado) quedan sin interacción.
        XCTAssertTrue(store.loadSessions().isEmpty)
        XCTAssertTrue(viewModel.sessions.isEmpty)
        XCTAssertEqual(viewModel.stats, .empty)
        for avatarID in [AvatarCatalog.arrianeID, "nayeli", "xiomara", "zenaida", custom.id] {
            let memory = store.loadMemory(avatarID: avatarID)
            XCTAssertEqual(memory, .empty, "\(avatarID) debe quedar sin memoria ni relación")
            XCTAssertEqual(viewModel.memory(for: avatarID), .empty)
        }

        // Avatar activo Ariane; los avatares personalizados se conservan como personajes.
        XCTAssertEqual(viewModel.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertEqual(avatarStore.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertEqual(viewModel.customAvatars.map(\.id), [custom.id])

        // Preferencias de una instalación nueva.
        XCTAssertEqual(viewModel.mode, .libre)
        XCTAssertEqual(viewModel.difficulty, .calida)
        XCTAssertEqual(viewModel.energy, .calidaJuguetona)
        XCTAssertEqual(viewModel.scenario, .temaLibre)
        XCTAssertEqual(viewModel.register, .neutroLatino)
        XCTAssertEqual(defaults.string(forKey: "arriane_pref_mode"), ConversationMode.libre.rawValue)
        XCTAssertEqual(defaults.string(forKey: "arriane_pref_register"), ConversationRegister.neutroLatino.rawValue)

        // Sin restos de sesión en memoria.
        XCTAssertEqual(viewModel.phase, .idle)
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertNil(viewModel.debriefPresentation)
    }
}

// MARK: - Escena de la llamada y guía de abridores por avatar

final class AvatarCallSceneTests: XCTestCase {

    func testCallSceneIsSpecificToEachAvatarContext() throws {
        for avatar in AvatarCatalog.builtInAvatars where avatar.id != AvatarCatalog.arrianeID {
            let scene = try XCTUnwrap(
                RelationshipMeterEngine.scene(stage: .primerEncuentro, memory: .empty, avatar: avatar)
            )
            XCTAssertTrue(scene.title.contains(avatar.contextTitle), "Título propio de \(avatar.name)")
            XCTAssertTrue(scene.context.contains(avatar.activity), "La escena debe decir qué está haciendo \(avatar.name)")
            XCTAssertTrue(scene.context.contains(avatar.outfit), "La escena debe incluir su ropa")
            XCTAssertTrue(scene.context.contains(avatar.situation), "La escena debe partir de su situación")
            XCTAssertFalse(scene.context.contains("Arriane"), "La escena de \(avatar.name) no debe hablar de Arriane")
            XCTAssertEqual(scene.placeholder, "Ej.: «\(avatar.sampleOpeners[0])»")
        }

        // Un avatar personalizado recién creado también recibe su propia escena.
        let custom = AvatarCatalog.randomProfile()
        let customScene = try XCTUnwrap(
            RelationshipMeterEngine.scene(stage: .primerEncuentro, memory: .empty, avatar: custom)
        )
        XCTAssertTrue(customScene.title.contains(custom.contextTitle))
        XCTAssertTrue(customScene.context.contains(custom.activity))
        XCTAssertTrue(customScene.context.contains(custom.outfit))

        // Arriane conserva su escena original de primer encuentro.
        let arrianeScene = try XCTUnwrap(
            RelationshipMeterEngine.scene(stage: .primerEncuentro, scenario: .cafeteria, memory: .empty, avatar: AvatarCatalog.arriane)
        )
        XCTAssertTrue(arrianeScene.title.contains("Primer encuentro"))
        XCTAssertTrue(arrianeScene.context.contains("Arriane"))
    }

    func testLaterStagesUseTheAvatarNameAndContext() throws {
        let avatar = AvatarCatalog.zenaida
        let instagram = try XCTUnwrap(
            RelationshipMeterEngine.scene(stage: .instagram, memory: .empty, avatar: avatar)
        )
        XCTAssertTrue(instagram.title.contains(avatar.name))
        XCTAssertTrue(instagram.context.contains(avatar.name))
        XCTAssertTrue(instagram.context.contains(avatar.location))

        let whatsapp = try XCTUnwrap(
            RelationshipMeterEngine.scene(stage: .whatsapp, memory: .empty, avatar: avatar)
        )
        XCTAssertTrue(whatsapp.title.contains(avatar.name))
        XCTAssertTrue(whatsapp.context.contains(avatar.name))
        XCTAssertTrue(whatsapp.bait?.contains(avatar.greetingLines[0]) ?? false)
    }

    func testSituationalOpenersAnchorToAppearanceAndVaryByAvatar() throws {
        let bannedFragments = [
            "estabas ", "te pille", "esa actitud", "me convences",
            "eso de estar", "te vi", "«", "gimnasio ·"
        ]
        for location in LocationCatalog.all {
            for seed in 0..<3 {
                let cast = LocationAvatarGenerator.generateCast(
                    for: location,
                    visitID: UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", seed * 97 + 13))!
                )
                for member in cast.members {
                    let situational = LocalConversationDebriefer.situationalOpeners(for: member)
                    XCTAssertGreaterThanOrEqual(situational.count, 3, "\(location.name) / \(member.name)")
                    XCTAssertEqual(
                        Set(situational.map { ConversationHeuristics.fold($0) }).count,
                        situational.count,
                        "Situacionales repetidos en \(member.name)"
                    )
                    XCTAssertFalse(situational.contains { $0.contains("Te vi") })
                    XCTAssertTrue(
                        situational.contains(where: { ConversationHeuristics.fold($0).hasPrefix("no vengo a") }),
                        "\(location.name) / \(member.name) debe incluir un preabridor limpio"
                    )
                    for line in situational {
                        let folded = ConversationHeuristics.fold(line)
                        XCTAssertLessThanOrEqual(ConversationHeuristics.wordCount(line), 20, line)
                        XCTAssertFalse(ConversationHeuristics.containsSpainLexicon(line), line)
                        XCTAssertFalse(ConversationHeuristics.containsDisrespectfulContent(line), line)
                        XCTAssertFalse(ConversationHeuristics.containsPressure(line), line)
                        XCTAssertFalse(line.contains(member.outfit), "No debe leer la ropa literal: \(line)")
                        XCTAssertFalse(line.contains(member.activity), "No debe leer la actividad literal: \(line)")
                        XCTAssertFalse(line.contains(member.contextTitle), "No debe citar el contexto literal: \(line)")
                        for fragment in bannedFragments {
                            XCTAssertFalse(
                                folded.contains(fragment),
                                "Fórmula mecánica «\(fragment)» en \(location.name) / \(member.name): \(line)"
                            )
                        }
                    }

                    let contextual = LocalConversationDebriefer.contextualOpeners(for: member)
                    XCTAssertEqual(
                        Set(contextual.map { ConversationHeuristics.fold($0) }).count,
                        contextual.count,
                        "No debe haber abridores duplicados en \(member.name)"
                    )

                    let suggested = LocalConversationDebriefer.suggestedOpeners(for: member)
                    XCTAssertEqual(suggested.count, 3, "\(location.name) / \(member.name)")
                    for line in suggested {
                        XCTAssertLessThanOrEqual(ConversationHeuristics.wordCount(line), 20, line)
                        XCTAssertFalse(ConversationHeuristics.containsSpainLexicon(line), line)
                        XCTAssertFalse(line.contains(member.outfit), line)
                        XCTAssertFalse(line.contains(member.activity), line)
                    }
                }
            }
        }

        // Los miembros de un mismo cast no reciben todos el mismo abridor de escena.
        let gimnasioVisit = try XCTUnwrap(UUID(uuidString: "00000000-0000-4000-8000-000000000777"))
        let gimnasio = LocationAvatarGenerator.generateCast(for: LocationCatalog.gimnasio, visitID: gimnasioVisit)
        let sceneLines = gimnasio.members.map { member in
            LocalConversationDebriefer.situationalOpeners(for: member).last ?? ""
        }
        XCTAssertGreaterThanOrEqual(Set(sceneLines).count, 2, "La escena debe variar dentro del cast")

        // Dos perfiles idénticos con distinto id no reciben siempre el mismo trío.
        let cafeteriaVisit = try XCTUnwrap(UUID(uuidString: "00000000-0000-4000-8000-000000000778"))
        let cafetería = LocationAvatarGenerator.generateCast(for: LocationCatalog.cafeteria, visitID: cafeteriaVisit)
        let base = try XCTUnwrap(cafetería.members.first)
        let variants: [[String]] = (0..<8).map { index in
            let variant = AvatarProfile(
                id: "variant-\(index)-\(base.id)",
                name: base.name,
                age: base.age,
                occupation: base.occupation,
                personality: base.personality,
                contextTitle: base.contextTitle,
                location: base.location,
                activity: base.activity,
                outfit: base.outfit,
                situation: base.situation,
                greetingLines: base.greetingLines,
                sampleOpeners: base.sampleOpeners,
                palette: base.palette,
                accessory: base.accessory
            )
            return LocalConversationDebriefer.suggestedOpeners(for: variant)
        }
        XCTAssertTrue(variants.allSatisfy { $0.count == 3 })
        XCTAssertGreaterThanOrEqual(
            Set(variants.map { $0.joined(separator: "|") }).count,
            2,
            "La selección de abridores debe variar según el avatar"
        )
    }

    func testSituationalOpenersCoverBuiltInTemplatesAndCustomAvatars() {
        var avatars = AvatarCatalog.builtInAvatars
        for _ in 0..<12 {
            avatars.append(AvatarCatalog.randomProfile())
        }
        avatars.append(
            AvatarProfile(
                id: "custom-panaderia",
                name: "Olimpia",
                age: 24,
                occupation: "Panadera",
                personality: "Directa y con humor seco.",
                contextTitle: "Panadería de barrio",
                location: "una panadería de barrio con el horno encendido",
                activity: "sacando hogazas del horno",
                outfit: "un delantal de lino",
                situation: "Estáis en la panadería antes de abrir."
            )
        )
        for avatar in avatars {
            let situational = LocalConversationDebriefer.situationalOpeners(for: avatar)
            XCTAssertGreaterThanOrEqual(situational.count, 3, avatar.name)
            for line in situational {
                XCTAssertLessThanOrEqual(ConversationHeuristics.wordCount(line), 20, line)
                XCTAssertFalse(ConversationHeuristics.containsSpainLexicon(line), line)
                XCTAssertFalse(line.contains(avatar.outfit), line)
                XCTAssertFalse(line.contains(avatar.activity), line)
                XCTAssertFalse(line.contains(avatar.contextTitle), line)
            }
            let openers = LocalConversationDebriefer.coachingOpeners(for: avatar, messages: [], limit: 3)
            XCTAssertGreaterThanOrEqual(openers.count, 2, avatar.name)
            XCTAssertLessThanOrEqual(openers.count, 3, avatar.name)
        }
    }

    func testCoachingOpenersOfferTwoToThreeShortLinesForEveryAvatar() {
        var avatars = AvatarCatalog.builtInAvatars
        avatars.append(AvatarCatalog.randomProfile())

        for avatar in avatars {
            let openers = LocalConversationDebriefer.coachingOpeners(for: avatar, messages: [], limit: 3)
            XCTAssertGreaterThanOrEqual(openers.count, 2, "\(avatar.name) debe tener al menos 2 abridores")
            XCTAssertLessThanOrEqual(openers.count, 3)
            XCTAssertEqual(Set(openers.map { ConversationHeuristics.fold($0) }).count, openers.count)
            for opener in openers {
                XCTAssertLessThanOrEqual(ConversationHeuristics.wordCount(opener), 20, "Abridor largo: \(opener)")
                XCTAssertFalse(ConversationHeuristics.containsSpainLexicon(opener), "Léxico de España: \(opener)")
            }
        }
    }

    func testCoachingOpenersSkipUsedLineButKeepTheGuideComplete() {
        let avatar = AvatarCatalog.nayeli
        let used = ConversationMessage(speaker: .user, text: avatar.sampleOpeners[0])
        let openers = LocalConversationDebriefer.coachingOpeners(for: avatar, messages: [used], limit: 3)
        XCTAssertEqual(openers.count, 3, "La guía se completa con alternativas si el usuario ya usó una")
        XCTAssertFalse(openers.contains(avatar.sampleOpeners[0]))
    }
}

@MainActor
final class AvatarCallSceneViewModelTests: XCTestCase {

    func testStorySceneFollowsSelectedAvatar() throws {
        let suiteName = "AvatarCallSceneViewModelTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let viewModel = ConversationViewModel(
            store: ConversationStore(defaults: defaults),
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults,
            avatarStore: AvatarStore(defaults: defaults)
        )

        let arrianeScene = try XCTUnwrap(viewModel.storyScene)
        XCTAssertTrue(arrianeScene.context.contains("Arriane"))

        viewModel.selectAvatar(id: "xiomara")
        let xiomaraScene = try XCTUnwrap(viewModel.storyScene)
        XCTAssertTrue(xiomaraScene.title.contains(AvatarCatalog.xiomara.contextTitle))
        XCTAssertTrue(xiomaraScene.context.contains(AvatarCatalog.xiomara.activity))
        XCTAssertFalse(xiomaraScene.context.contains("Arriane"))

        let openers = LocalConversationDebriefer.coachingOpeners(
            for: viewModel.selectedAvatar,
            messages: viewModel.messages,
            limit: 3
        )
        XCTAssertGreaterThanOrEqual(openers.count, 2)
        XCTAssertTrue(openers.allSatisfy { ConversationHeuristics.wordCount($0) <= 20 })
    }
}
