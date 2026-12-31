import XCTest
@testable import GameTrainingCore

final class OpenerLibraryTests: XCTestCase {

    private func makeDefaults() throws -> (String, UserDefaults) {
        let suiteName = "OpenerLibraryTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        addTeardownBlock { defaults.removePersistentDomain(forName: suiteName) }
        return (suiteName, defaults)
    }

    func testStoresOnlyPositiveReusableOpeners() throws {
        let (_, defaults) = try makeDefaults()
        let library = OpenerLibrary(defaults: defaults)

        XCTAssertNil(library.add(text: "Hola, ¿qué tal?", verdict: .mejorable))
        XCTAssertNil(library.add(text: "Hola, ¿qué tal?", verdict: .sinRespuesta))
        // Léxico de España, contenido irrespetuoso, presión y exceso de longitud se descartan.
        XCTAssertNil(library.add(text: "Ese café está de vicio, tío", verdict: .solida))
        XCTAssertNil(library.add(text: "No vendo drogas, pero ese vino te queda bien", verdict: .solida))
        XCTAssertNil(library.add(text: "Dame tu instagram insiste hasta que te lo pase", verdict: .correcta))
        let long = (0..<25).map { "palabra\($0)" }.joined(separator: " ")
        XCTAssertNil(library.add(text: long, verdict: .solida))

        let creative = library.add(
            text: "Vengo a entregar mi currículum para el puesto de persona interesante, ¿me aceptas?",
            verdict: .solida,
            avatarName: "Nayeli",
            contextTitle: "Calle · librería de viejo"
        )
        XCTAssertNotNil(creative)
        let safe = library.add(text: "¿Siempre miras así a la gente o hoy vengo con suerte?", verdict: .correcta)
        XCTAssertNotNil(safe)

        let stored = library.load()
        XCTAssertEqual(stored.count, 2)
        XCTAssertEqual(stored.first(where: { $0.avatarName == "Nayeli" })?.scoreOutOfTen, 9.0)
        XCTAssertEqual(stored.first(where: { $0.text.hasPrefix("¿Siempre") })?.scoreOutOfTen, 7.0)
    }

    func testDeduplicatesByFoldedTextAndKeepsBestScore() throws {
        let (_, defaults) = try makeDefaults()
        let library = OpenerLibrary(defaults: defaults)

        library.add(text: "¿Siempre miras así a la gente o hoy vengo con suerte?", verdict: .correcta)
        library.add(text: "siempre miras asi a la gente o hoy vengo con suerte", verdict: .solida)
        library.add(text: "¿Siempre miras así a la gente o hoy vengo con suerte?", verdict: .mejorable)

        let stored = library.load()
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored.first?.scoreOutOfTen, 9.0)
        XCTAssertEqual(library.exampleOpeners().count, 1)
    }

    func testCapsStoredOpenersAtMaximum() throws {
        let (_, defaults) = try makeDefaults()
        let library = OpenerLibrary(defaults: defaults)

        for index in 0..<(OpenerLibrary.maxOpeners + 8) {
            library.add(text: "Frase numero \(index) con algo de juego", verdict: .correcta)
        }
        XCTAssertEqual(library.load().count, OpenerLibrary.maxOpeners)
    }

    func testRecordsSessionOpenersAndStoreClearEmptiesLibrary() throws {
        let (_, defaults) = try makeDefaults()
        let store = ConversationStore(defaults: defaults)
        let debrief = LocalConversationDebriefer.debrief(
            messages: [
                ConversationMessage(speaker: .arriane, text: "Hola."),
                ConversationMessage(speaker: .user, text: "Vengo a entregar mi currículum para el puesto de persona interesante, ¿me aceptas?")
            ],
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60
        )
        XCTAssertEqual(debrief.openerEvaluation?.openerVerdict, .solida)

        let record = ConversationSessionRecord(
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60,
            messages: [
                ConversationMessage(speaker: .arriane, text: "Hola."),
                ConversationMessage(speaker: .user, text: "Vengo a entregar mi currículum para el puesto de persona interesante, ¿me aceptas?")
            ],
            debrief: debrief,
            engineSource: "Texto · local"
        )
        store.saveSession(record)
        XCTAssertEqual(store.openerLibrary.load().map(\.text), [debrief.openerEvaluation?.opener ?? ""])

        store.clearAll()
        XCTAssertTrue(store.openerLibrary.load().isEmpty)
    }

    func testLibraryExamplesAreInjectedIntoDebriefPromptAndContextualSuggestions() throws {
        let (_, defaults) = try makeDefaults()
        let library = OpenerLibrary(defaults: defaults)
        let nayeliOpener = "¿Esa pila de libros es para vender o es tu plan para no mirar a la gente?"
        library.add(text: nayeliOpener, verdict: .solida, avatarName: "Nayeli")
        library.add(text: "No vendo drogas, pero ese vino te queda muy bien", verdict: .mejorable)

        let service = ArrianeAIService(apiKeyProvider: { "" })
        let prompt = service.debriefPrompt(
            messages: [
                ConversationMessage(speaker: .user, text: "Hola"),
                ConversationMessage(speaker: .arriane, text: "Hola")
            ],
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 40,
            avatar: AvatarCatalog.nayeli,
            goodOpeners: library.exampleOpeners()
        )
        XCTAssertTrue(prompt.contains("ABRIDORES QUE YA LE HAN FUNCIONADO"))
        XCTAssertTrue(prompt.contains(nayeliOpener))
        XCTAssertFalse(prompt.contains("No vendo drogas"))
        XCTAssertTrue(prompt.contains("drogas"))

        let contextual = library.contextualOpeners(for: AvatarCatalog.nayeli, limit: 3)
        XCTAssertTrue(contextual.contains(nayeliOpener))
        XCTAssertFalse(contextual.contains(where: { $0.lowercased().contains("drogas") }))
    }

    func testDrugJokeOpenerIsMejorableLocallyAndNeverCelebrated() {
        let messages = [
            ConversationMessage(speaker: .arriane, text: "Hola, ¿qué tal?"),
            ConversationMessage(
                speaker: .user,
                text: "Hola, primero que nada no ando vendiendo drogas y lo otro es que ese color vino te queda muy bien eres promotora o solo consumidora"
            ),
            ConversationMessage(speaker: .arriane, text: "Jaja, gracias.")
        ]
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 90
        )
        let opener = debrief.openerEvaluation
        XCTAssertEqual(opener?.openerVerdict, .mejorable)
        XCTAssertTrue(opener?.openerNote.contains("drogas") ?? false)
        XCTAssertFalse(opener?.openerNote.lowercased().contains("excelente") ?? false)
        XCTAssertFalse(opener?.openerNote.lowercased().contains("buen abridor") ?? false)
        XCTAssertFalse(debrief.strengths.contains(where: { $0.lowercased().contains("droga") }))
        XCTAssertFalse(debrief.suggestedOpeners.contains(where: { $0.lowercased().contains("droga") }))
    }

    func testParseDebriefRejectsAIPositiveVerdictForUnsafeOpener() throws {
        let service = ArrianeAIService(apiKeyProvider: { "" })
        let transcript = [
            ConversationMessage(speaker: .arriane, text: "Hola, ¿qué tal?"),
            ConversationMessage(
                speaker: .user,
                text: "No ando vendiendo drogas, pero ese color vino te queda muy bien"
            )
        ]
        let local = LocalConversationDebriefer.debrief(
            messages: transcript,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 60
        )
        XCTAssertEqual(local.openerEvaluation?.openerVerdict, .mejorable)

        let raw = """
        {
          "scoreOutOf100": 74,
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
          "openerEvaluation": {
            "opener": "Texto inventado por la IA",
            "openerVerdict": "solida",
            "openerNote": "Excelente abridor, muy divertido.",
            "openerSuggestion": null,
            "secondOpener": null,
            "secondOpenerVerdict": null,
            "secondOpenerNote": null,
            "secondOpenerSuggestion": null
          },
          "suggestedOpeners": ["Prueba algo situacional con la bebida."],
          "strengths": ["Juego", "Calma"],
          "improvements": ["Sé más situacional", "Acorta"],
          "exercise": "Practica aperturas situacionales.",
          "strongestLine": null
        }
        """
        let debrief = try XCTUnwrap(service.parseDebrief(raw, local: local))
        XCTAssertEqual(debrief.openerEvaluation?.openerVerdict, .mejorable)
        XCTAssertFalse(debrief.openerEvaluation?.openerNote.contains("Excelente") ?? false)
    }

    func testPromptForbidsFormalNameOccupationIntroAndEncouragesBrevityVariation() {
        let prompt = ArrianePersona.systemInstruction(
            mode: .libre,
            difficulty: .calida,
            memory: .empty,
            energy: .calidaJuguetona,
            scenario: .temaLibre,
            register: .neutroLatino,
            avatar: AvatarCatalog.nayeli
        )
        XCTAssertTrue(prompt.contains("PROHIBIDO presentarte con tu nombre acompañado de tu ocupación"))
        XCTAssertTrue(prompt.contains("estudiante de relaciones públicas"))
        XCTAssertTrue(prompt.contains("VARIACIÓN DE EXTENSIÓN"))
        XCTAssertTrue(prompt.contains("monosilábica"))
        XCTAssertTrue(prompt.contains("PRECISIÓN"))
        XCTAssertTrue(prompt.contains("TONO RELAJADO"))

        let kickoff = ArrianePersona.kickoffInstruction(
            mode: .libre,
            difficulty: .calida,
            avatar: AvatarCatalog.nayeli
        )
        XCTAssertTrue(kickoff.contains("No te presentes formalmente ni digas tu nombre con ocupación"))
    }

    func testLocalRoleAnswerIsCasualAndAvoidsFichePresentation() {
        let nayeli = ArrianeLocalBrain.reply(
            history: [ConversationMessage(speaker: .user, text: "¿A qué te dedicas?")],
            mode: .libre,
            difficulty: .calida,
            avatar: AvatarCatalog.nayeli
        )
        XCTAssertTrue(nayeli.contains("Estudio Letras"))
        XCTAssertFalse(nayeli.contains("Estudiante de Letras"))
        XCTAssertFalse(nayeli.contains("Casi:"))
        XCTAssertTrue(nayeli.contains("ayudo en una librería") || nayeli.contains("Nada del otro mundo") || nayeli.hasSuffix("de viejo.") || nayeli.contains("Suena más serio"))

        let relations = AvatarCatalog.nayeli.withOccupation("Estudiante de Comunicación en prácticas de relaciones públicas")
        let reply = ArrianeLocalBrain.reply(
            history: [ConversationMessage(speaker: .user, text: "¿Qué estudias?")],
            mode: .libre,
            difficulty: .calida,
            avatar: relations
        )
        XCTAssertTrue(reply.contains("Estudio Comunicación"))
        XCTAssertTrue(reply.contains("prácticas en relaciones públicas"))
        XCTAssertFalse(reply.contains("Un gusto"))
        XCTAssertFalse(reply.contains("Yo soy"))
    }

    func testFormalNameOccupationOpenerIsMejorable() {
        let formal = LocalConversationDebriefer.debrief(
            messages: [
                ConversationMessage(speaker: .arriane, text: "Hola, ¿qué tal?"),
                ConversationMessage(
                    speaker: .user,
                    text: "Hola, soy Dante, estudiante de relaciones públicas. ¿Y tú?"
                )
            ],
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 40
        )
        XCTAssertEqual(formal.openerEvaluation?.openerVerdict, .mejorable)
        XCTAssertTrue(formal.openerEvaluation?.openerNote.contains("presentación genérica") ?? false)
    }
}

private extension AvatarProfile {
    func withOccupation(_ occupation: String) -> AvatarProfile {
        AvatarProfile(
            id: id,
            name: name,
            age: age,
            occupation: occupation,
            personality: personality,
            contextTitle: contextTitle,
            location: location,
            activity: activity,
            outfit: outfit,
            situation: situation,
            greetingLines: greetingLines,
            sampleOpeners: sampleOpeners,
            palette: palette,
            accessory: accessory,
            voiceName: voiceName,
            isBuiltIn: isBuiltIn,
            origin: origin,
            locationID: locationID,
            metAt: metAt
        )
    }
}
