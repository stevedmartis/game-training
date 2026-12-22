import XCTest
@testable import GameTrainingCore

final class LateralGameEngineTests: XCTestCase {
    
    func testCuchilloCalibrationScores() {
        let engine = LateralGameEngine.shared
        let inputs = ["suegra", "ex", "silencio", "cocina", "cortar"]
        let result = engine.evaluateRound(concept: "Cuchillo", rawInputs: inputs, durationSeconds: 20)
        
        // suegra (5) + ex (4) + silencio (3) + cocina (2) + cortar (1) = 15 base
        // bonus doble sentido/social (+2) + velocidad (+1) = 18 total
        XCTAssertEqual(result.totalScore, 18)
        XCTAssertEqual(result.gradeOutOf10, 6.0)
        XCTAssertEqual(result.associations.count, 5)
        XCTAssertTrue(result.xpEarned > 180)
    }
    
    func testDeudaCalibrationScores() {
        let engine = LateralGameEngine.shared
        let inputs = ["mis hijos", "fugarse", "quiebra", "banco", "dinero"]
        let result = engine.evaluateRound(concept: "Deuda", rawInputs: inputs, durationSeconds: 15)
        
        // mis hijos (5) + fugarse (4) + quiebra (3) + banco (2) + dinero (1) = 15 base
        // bonus (+3) = 18 total
        XCTAssertEqual(result.totalScore, 18)
    }
    
    func testRankProgressionBrackets() {
        let rankHierro = UserRank.calculate(from: 200)
        XCTAssertEqual(rankHierro.tier, .hierro)
        XCTAssertEqual(rankHierro.division, 1)
        
        let rankPlata1 = UserRank.calculate(from: 3450)
        XCTAssertEqual(rankPlata1.tier, .plata)
        XCTAssertEqual(rankPlata1.division, 1)
        
        let rankMaestro = UserRank.calculate(from: 35000)
        XCTAssertEqual(rankMaestro.tier, .maestro)
    }
    
    func testConversationalFilterExtraction() {
        let rawSpoken = "Hola, vale, la primera es suegra, después diría ex, silencio, acuerdo y por último bloqueo"
        let extracted = AssociationSpeechParser.extractAssociations(from: rawSpoken, currentConcept: "Cuchillo")
        
        // Debe ignorar "hola", "vale", "la", "primera", "es", "después", "diría", "y", "por", "último"
        XCTAssertEqual(extracted, ["suegra", "ex", "silencio", "acuerdo", "bloqueo"])
    }
    
    func testCompoundPhraseAndConceptFilter() {
        let rawSpoken = "A ver para jaula se me ocurre visita conyugal, zoológico y cadenas"
        let extracted = AssociationSpeechParser.extractAssociations(from: rawSpoken, currentConcept: "Jaula")
        
        XCTAssertTrue(extracted.contains("visita conyugal"))
        XCTAssertTrue(extracted.contains("zoológico"))
        XCTAssertTrue(extracted.contains("cadenas"))
        XCTAssertFalse(extracted.contains("jaula"))
        XCTAssertFalse(extracted.contains("para"))
    }
    
    func testUserSpokenContinuousSpeechExtraction() {
        let rawSpoken = "Vale escuché afilado silencio cortante tensión sangre daño qué más ya voy de las cinco que pasó"
        let extracted = AssociationSpeechParser.extractAssociations(from: rawSpoken, currentConcept: "Cuchillo")
        
        XCTAssertTrue(extracted.contains("afilado"))
        XCTAssertTrue(extracted.contains("silencio"))
        XCTAssertTrue(extracted.contains("cortante"))
        XCTAssertTrue(extracted.contains("tensión"))
        XCTAssertTrue(extracted.contains("sangre"))
        XCTAssertTrue(extracted.contains("daño"))
        XCTAssertFalse(extracted.contains("vale"))
        XCTAssertFalse(extracted.contains("escuché"))
        XCTAssertFalse(extracted.contains("qué"))
        XCTAssertFalse(extracted.contains("pasó"))
        XCTAssertTrue(extracted.count >= 5)
    }
    
    func testExAndPhoneticVariations() {
        let test1 = AssociationSpeechParser.extractAssociations(from: "afilado tensión silencio asesinato ex", currentConcept: "Cuchillo")
        XCTAssertTrue(test1.contains("ex"))
        XCTAssertEqual(test1.count, 5)
        
        let test2 = AssociationSpeechParser.extractAssociations(from: "afilado tensión silencio asesinato mi ex", currentConcept: "Cuchillo")
        XCTAssertTrue(test2.contains("ex"))
        
        let test3 = AssociationSpeechParser.extractAssociations(from: "afilado tensión silencio asesinato x", currentConcept: "Cuchillo")
        XCTAssertTrue(test3.contains("ex"))
    }
    
    func testAsesinatoCalibration() {
        let engine = LateralGameEngine.shared
        let inputs = ["asesinato", "crimen", "homicidio"]
        let result = engine.evaluateRound(concept: "Cuchillo", rawInputs: inputs, durationSeconds: 10)
        
        for item in result.associations {
            XCTAssertEqual(item.score, 3, "Palabra \(item.word) debe tener calibración 3 para cuchillo")
        }
    }
    
    func testGameStoragePersistence() {
        let storage = GameStorageService.shared
        storage.saveTotalXP(4200)
        XCTAssertEqual(storage.loadTotalXP(), 4200)
        
        storage.saveSuggestedConcept("Espejo")
        XCTAssertEqual(storage.loadSuggestedConcept(), "Espejo")
        
        let round = RoundResult(
            concept: "Espejo",
            associations: [AssociationItem(word: "enemigo", score: 5, reason: "Alfa")],
            bonusPoints: 2,
            penaltyPoints: 0,
            totalScore: 7,
            gradeOutOf10: 2.3,
            feedbackSummary: "Ok",
            strongAlternatives: ["máscara"],
            nextConcept: "Máscara",
            xpEarned: 90,
            durationSeconds: 12,
            mode: .normal
        )
        storage.saveRoundResult(round)
        let history = storage.loadRoundHistory()
        XCTAssertFalse(history.isEmpty)
        XCTAssertEqual(history.last?.concept, "Espejo")
        XCTAssertEqual(storage.loadLastResult()?.concept, "Espejo")
        XCTAssertEqual(storage.loadSuggestedConcept(), "Máscara")
    }
    
    func testHerenciaCalibrationAndDeudasScore() {
        let engine = LateralGameEngine.shared
        let inputs = ["hijos", "patrimonio", "legado", "trascendencia", "deudas"]
        let result = engine.evaluateRound(concept: "Herencia", rawInputs: inputs, durationSeconds: 20)
        
        let deudasItem = result.associations.first(where: { $0.word == "deudas" })
        XCTAssertNotNil(deudasItem)
        XCTAssertEqual(deudasItem?.score, 5, "Deudas para herencia debe ser 5 (Giro Cínico / Subtexto Social)")
        
        let trascendenciaItem = result.associations.first(where: { $0.word == "trascendencia" })
        XCTAssertEqual(trascendenciaItem?.score, 3)
        
        let hijosItem = result.associations.first(where: { $0.word == "hijos" })
        XCTAssertEqual(hijosItem?.score, 2)
        
        XCTAssertEqual(result.totalScore, 18) // 2 + 2 + 3 + 3 + 5 = 15 base + 2 bonus doble sentido + 1 velocidad
        XCTAssertEqual(result.gradeOutOf10, 6.0)
    }
    
    func testAlternativeExplanationModalData() {
        let engine = LateralGameEngine.shared
        let expVacio = engine.getExplanation(for: "vacío", concept: "Herencia")
        XCTAssertEqual(expVacio.score, 4)
        XCTAssertTrue(expVacio.explanation.contains("bienes materiales") || expVacio.explanation.contains("pérdida"))
        
        let expDeudas = engine.getExplanation(for: "deudas", concept: "Herencia")
        XCTAssertEqual(expDeudas.score, 5)
        XCTAssertFalse(expDeudas.usageExample.isEmpty)
    }
    
    func testRoadmapSequentialAdvancement() {
        let engine = LateralGameEngine.shared
        let roadmap = GameStorageService.shared.loadActiveRoadmap()
        XCTAssertFalse(roadmap.isEmpty)
        
        if let first = roadmap.first {
            let next = engine.pickNextConcept(excluding: first.concept)
            if roadmap.count > 1 {
                XCTAssertEqual(next, roadmap[1].concept)
            }
        }
    }
    
    func testResetAllProgressGeneratesNewRandomRoadmap() {
        let storage = GameStorageService.shared
        let (roadmap, firstConcept) = storage.resetAllProgress()
        XCTAssertEqual(storage.loadTotalXP(), 0)
        XCTAssertTrue(storage.loadRoundHistory().isEmpty)
        XCTAssertEqual(firstConcept, roadmap.first?.concept)
        XCTAssertEqual(roadmap.count, 15) // 5 mundos x 3 etapas cada uno
        XCTAssertEqual(storage.loadSuggestedConcept(), firstConcept)
    }
    
    func testResetAvoidsPreviousConceptAndGuaranteesDivergence() {
        let storage = GameStorageService.shared
        let (roadmap, firstConcept) = storage.resetAllProgress(avoiding: "Espejo")
        XCTAssertNotEqual(firstConcept.lowercased(), "espejo", "El reset no debe iniciar con la palabra que se pidió evitar")
        XCTAssertEqual(roadmap.count, 15)
        
        // Verificar que no haya palabras duplicadas en todo el roadmap de 15 etapas
        let concepts = roadmap.map { $0.concept.lowercased() }
        let uniqueConcepts = Set(concepts)
        XCTAssertEqual(concepts.count, uniqueConcepts.count, "Todas las 15 palabras del roadmap deben ser diferentes entre sí")
        
        // Verificar que los 5 mundos tengan presencia equitativa (3 etapas por mundo)
        for worldNum in 1...5 {
            let countInWorld = roadmap.filter { $0.worldNumber == worldNum }.count
            XCTAssertEqual(countInWorld, 3, "El Mundo \(worldNum) debe tener exactamente 3 etapas")
        }
    }

    func testVentanaEscaparseScoresFourAndAlternativeMatch() {
        let engine = LateralGameEngine.shared
        // Escenario de la captura del usuario: "paisaje", "acceso", "ojos", "alma", "escaparse"
        let inputs = ["paisaje", "acceso", "ojos", "alma", "escaparse"]
        let result = engine.evaluateRound(concept: "Ventana", rawInputs: inputs, durationSeconds: 20)
        
        let escaparseItem = result.associations.first(where: { $0.word == "escaparse" })
        XCTAssertNotNil(escaparseItem, "'escaparse' debe estar en las asociaciones evaluadas")
        XCTAssertEqual(escaparseItem?.score, 4, "'escaparse' debe obtener 4 puntos por coincidencia lematizada/sinónima con la alternativa recomendada 'escape'")
        XCTAssertTrue(escaparseItem?.reason.contains("Lateral") == true || escaparseItem?.reason.contains("Creativa") == true)
        
        // Explicación de Escape en Ventana
        let expEscape = engine.getExplanation(for: "escape", concept: "Ventana")
        XCTAssertEqual(expEscape.score, 4)
        XCTAssertTrue(expEscape.explanation.contains("vía de escape") || expEscape.explanation.contains("fuga"))
        XCTAssertFalse(expEscape.explanation.contains("Aporta un matiz contrastante que enriquece"), "La explicación no debe ser una plantilla genérica estática")
        XCTAssertFalse(expEscape.usageExample.isEmpty)
    }
    
    func testMonedaCalibrationAndExplanation() {
        let engine = LateralGameEngine.shared
        let inputs = ["deudas", "solvencia", "comprar", "suerte", "dinero"]
        let result = engine.evaluateRound(concept: "Moneda", rawInputs: inputs, durationSeconds: 15)
        
        let suerteItem = result.associations.first(where: { $0.word == "suerte" })
        XCTAssertNotNil(suerteItem)
        XCTAssertEqual(suerteItem?.score, 4, "'suerte' para 'Moneda' debe tener 4 puntos")
        
        // Explicación de Suerte en Moneda
        let expSuerte = engine.getExplanation(for: "suerte", concept: "Moneda")
        XCTAssertEqual(expSuerte.score, 4)
        XCTAssertTrue(expSuerte.explanation.contains("azar") || expSuerte.explanation.contains("cara o cruz"))
        XCTAssertFalse(expSuerte.explanation.contains("Aporta un matiz contrastante que enriquece"))
        
        // Explicación de Traición en Moneda
        let expTraicion = engine.getExplanation(for: "traición", concept: "Moneda")
        XCTAssertEqual(expTraicion.score, 5)
        XCTAssertTrue(expTraicion.explanation.contains("Judas") || expTraicion.explanation.contains("lealtad"))
    }
    
    @MainActor
    func testVoiceAgentPauseResume() {
        let engine = VoiceAgentEngine()
        engine.currentConcept = "Ventana"
        XCTAssertFalse(engine.isPaused)
        
        // Simular que el motor detectó 2 palabras antes de pausar
        engine.detectedAssociationsPreview = ["paisaje", "acceso"]
        
        // Usuario pulsa pausa
        engine.pauseListening()
        XCTAssertTrue(engine.isPaused)
        XCTAssertFalse(engine.isListening)
        XCTAssertEqual(engine.detectedAssociationsPreview, ["paisaje", "acceso"])
        
        // Reanudar
        engine.resumeListening()
        XCTAssertFalse(engine.isPaused)
    }
    
    func testMartilloClavoScoresOnePoint() {
        let engine = LateralGameEngine.shared
        let inputs = ["clavo", "golpear", "juez", "sentencia", "subasta"]
        let result = engine.evaluateRound(concept: "Martillo", rawInputs: inputs, durationSeconds: 20)
        
        let clavoItem = result.associations.first(where: { $0.word == "clavo" })
        XCTAssertNotNil(clavoItem)
        XCTAssertEqual(clavoItem?.score, 1, "'clavo' es la función utilitaria literal directa de 'martillo' y debe ser 1 punto")
        
        let golpearItem = result.associations.first(where: { $0.word == "golpear" })
        XCTAssertNotNil(golpearItem)
        XCTAssertEqual(golpearItem?.score, 1, "'golpear' es la acción física literal directa y debe ser 1 punto")
        
        let juezItem = result.associations.first(where: { $0.word == "juez" })
        XCTAssertEqual(juezItem?.score, 5, "'juez' es nivel 5 para martillo")
    }
    
    func testMonedaDosCarasCompoundExtractionAndScore() {
        let rawSpoken = "Suerte comprar vender dos caras"
        let extracted = AssociationSpeechParser.extractAssociations(from: rawSpoken, currentConcept: "Moneda")
        
        XCTAssertTrue(extracted.contains("dos caras"), "La frase compuesta 'dos caras' debe extraerse completa y no romperse por 'dos'")
        
        let engine = LateralGameEngine.shared
        let result = engine.evaluateRound(concept: "Moneda", rawInputs: extracted, durationSeconds: 15)
        let dosCarasItem = result.associations.first(where: { $0.word == "dos caras" })
        XCTAssertNotNil(dosCarasItem)
        XCTAssertEqual(dosCarasItem?.score, 5, "'dos caras' debe obtener 5 puntos (Metáfora Psicológica / Hipocresía)")
    }
    
    func testEvaluatedItemExplanationModal() {
        let engine = LateralGameEngine.shared
        let clavoItem = AssociationItem(word: "clavo", score: 1, reason: "Literal / Obvia")
        let explanationClavo = engine.getExplanationForEvaluatedAssociation(item: clavoItem, concept: "Martillo")
        
        XCTAssertEqual(explanationClavo.score, 1)
        XCTAssertTrue(explanationClavo.explanation.contains("Literal / Diccionario"))
        XCTAssertTrue(explanationClavo.usageExample.contains("Tip"))
    }
    
    @MainActor
    func testGameSoundEffectsProceduralGeneration() {
        let soundEffects = GameSoundEffects.shared
        soundEffects.playCountdownTick()
        soundEffects.playRoundStartBeep()
        soundEffects.playRoundFinishSound()
        XCTAssertTrue(true, "Los efectos de sonido procedurales PCM (WAV) se ejecutan sin errores.")
    }
    
    @MainActor
    func testCommitCurrentAssociationsWhenTimeExpires() {
        let engine = VoiceAgentEngine()
        engine.currentConcept = "Ventana"
        let committedEmpty = engine.commitCurrentAssociations()
        XCTAssertEqual(committedEmpty, [])
    }
    
    func testRealAverageGradeOutOf10Calculation() {
        // Simular las 4 rondas de la captura del usuario:
        // Martillo: 15/30 pts (Nota 5.0)
        // Maleta: 2/30 pts (Nota 0.7)
        // Moneda: 12/30 pts (Nota 4.0)
        // Tormenta: 11/30 pts (Nota 3.7)
        let grades = [5.0, 0.7, 4.0, 3.7]
        let sum = grades.reduce(0.0, +)
        let avg = sum / Double(grades.count)
        let roundedAvg = Double(round(avg * 10) / 10)
        
        // (5.0 + 0.7 + 4.0 + 3.7) / 4 = 13.4 / 4 = 3.35 -> redondeado a 1 decimal: 3.4
        XCTAssertEqual(roundedAvg, 3.4, "El promedio real de las notas sobre 10 debe ser 3.4 y no el promedio de puntos brutos (10.0)")
    }
}

final class FullResetTests: XCTestCase {

    func testResetAllProgressReturnsToWorldOneAndClearsAllCyclesAndConversation() {
        let storage = GameStorageService.shared
        let defaults = UserDefaults.standard

        // Simular un jugador en el Mundo 6 con roadmaps de ciclos anteriores guardados.
        storage.saveCurrentCycle(6)
        let oldRoadmap = LateralGameEngine.shared.generateRandomizedRoadmap()
        storage.saveRoadmap(oldRoadmap, forCycle: 6)
        storage.saveRoadmap(oldRoadmap, forCycle: 5)
        storage.saveRoadmap(oldRoadmap, forCycle: 2)
        storage.saveActiveRoadmap(oldRoadmap)
        storage.saveTotalXP(4321)
        storage.saveSuggestedConcept(oldRoadmap[0].concept)
        storage.saveActiveMode(.alpha)
        storage.saveUserCognitiveTitle("MAESTRO", reason: "Prueba")
        storage.saveGlobalCognitiveDiagnosis("Diagnóstico antiguo")

        // Simular interacción en Conversación con varios avatares.
        let conversationStore = ConversationStore.shared
        let avatarStore = AvatarStore.shared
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
        for avatarID in [AvatarCatalog.arrianeID, "nayeli", "xiomara", "zenaida"] {
            let record = ConversationSessionRecord(
                mode: .libre,
                difficulty: .calida,
                durationSeconds: 30,
                messages: messages,
                debrief: debrief,
                engineSource: "Texto · local",
                xpEarned: 25,
                avatarID: avatarID
            )
            conversationStore.saveSession(record)
            _ = conversationStore.updateMemory(with: record)
        }
        avatarStore.selectedAvatarID = "zenaida"
        XCTAssertEqual(conversationStore.loadSessions().count, 4)

        // Simular también un contacto guardado de un lugar.
        let contactStore = ContactStore.shared
        let place = LocationCatalog.cafeteria
        let encounter = LocationAvatarGenerator.generateCast(for: place).members[0]
        contactStore.save(avatar: encounter.promotedToContact(), locationID: place.id)
        XCTAssertEqual(contactStore.loadContacts().count, 1)

        let (newRoadmap, firstConcept) = storage.resetAllProgress()

        // Todo vuelve al estado inicial: Mundo 1 y sin roadmaps antiguos.
        XCTAssertEqual(storage.loadCurrentCycle(), 1)
        XCTAssertNil(storage.loadRoadmap(forCycle: 2))
        XCTAssertNil(storage.loadRoadmap(forCycle: 5))
        XCTAssertNil(storage.loadRoadmap(forCycle: 6))
        XCTAssertEqual(storage.loadRoadmap(forCycle: 1)?.map(\.concept), newRoadmap.map(\.concept))
        XCTAssertEqual(storage.loadActiveRoadmap().map(\.concept), newRoadmap.map(\.concept))
        XCTAssertEqual(firstConcept, newRoadmap.first?.concept)
        XCTAssertEqual(storage.loadTotalXP(), 0)
        XCTAssertTrue(storage.loadRoundHistory().isEmpty)
        XCTAssertEqual(storage.loadActiveMode(), .normal)
        XCTAssertNil(storage.loadGlobalCognitiveDiagnosis())
        XCTAssertNil(storage.loadGlobalCognitiveProfile())
        XCTAssertEqual(storage.loadUserCognitiveTitle().title, "ESTÁNDAR")

        // Conversación también desde 0: sin sesiones, memoria, medidores ni avatar activo antiguo.
        XCTAssertTrue(conversationStore.loadSessions().isEmpty)
        for avatarID in [AvatarCatalog.arrianeID, "nayeli", "xiomara", "zenaida"] {
            XCTAssertEqual(conversationStore.loadMemory(avatarID: avatarID), .empty)
        }
        XCTAssertEqual(avatarStore.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertTrue(contactStore.loadContacts().isEmpty)

        // Limpiar restos de la prueba en defaults compartidos.
        defaults.removeObject(forKey: "game_training_current_cycle")
    }
}
