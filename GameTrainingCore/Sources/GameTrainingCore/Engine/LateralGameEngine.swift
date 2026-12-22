import Foundation

/// Motor de Reglas y Calibración de "5 Conexiones" (Lateral Ambiguo)
public final class LateralGameEngine: @unchecked Sendable {
    
    public static let shared = LateralGameEngine()
    
    // Pool de conceptos variados
    public let defaultConcepts: [String] = [
        "Cuchillo", "Fuego", "Herencia", "Jaula", "Silencio", "Deuda", "Trono", "Espejo",
        "Máscara", "Fuga", "Secreto", "Alianza", "Frontera", "Eco", "Ancla",
        "Veneno", "Puente", "Sombra", "Contrato", "Cicatriz", "Rehén", "Reloj", "Llave", "Jaque"
    ]
    
    // MARK: - Los 5 Mundos de Progresión de Pensamiento Lateral (Reglas Cognitivas IA)
    public static let worldsDefinition: [GameWorld] = [
        GameWorld(
            id: 1,
            worldNumber: 1,
            name: "Objetos & Cotidianidad",
            iconName: "cube.fill",
            themeColorHex: "#00E5FF", // Cyan
            description: "Rompe la función utilitaria de objetos diarios y encuentra dobles filos, trampas y metáforas.",
            conceptPool: [
                "Cuchillo", "Bisturí", "Reloj", "Espejo", "Llave", "Balanza", "Maleta",
                "Candado", "Martillo", "Moneda", "Ventana", "Puerta", "Brújula", "Filtro",
                "Mechero", "Cadena", "Botella", "Ancla", "Alfiler", "Gafas", "Escalera",
                "Paraguas", "Anillo", "Diario", "Retrato", "Campana", "Candelabro", "Tijera",
                "Baúl", "Termómetro", "Máscara", "Microscopio", "Cuerda", "Sobre",
                "Cinta", "Almohada", "Vela", "Aguja", "Linterna", "Jaula", "Escudo",
                "Libro", "Mapamundi", "Dado", "Cofre"
            ]
        ),
        GameWorld(
            id: 2,
            worldNumber: 2,
            name: "Fuerzas & Elementos",
            iconName: "flame.fill",
            themeColorHex: "#FF9500", // Naranja
            description: "Conecta elementos físicos y fenómenos naturales con estados anímicos, metamorfosis y polaridades.",
            conceptPool: [
                "Fuego", "Ceniza", "Tormenta", "Marea", "Eco", "Raíz", "Abismo",
                "Sombra", "Hielo", "Grieta", "Rayo", "Niebla", "Viento", "Derrumbe",
                "Eclipse", "Cicatriz", "Oleaje", "Desierto", "Volcán", "Pantano",
                "Vórtice", "Sequía", "Fósil", "Avalancha", "Oasis", "Manantial", "Lava",
                "Chispa", "Relámpago", "Cascada", "Glaciar", "Huracán", "Polvo",
                "Aurora", "Crepúsculo", "Bruma", "Cueva", "Tsunami", "Vendaval", "Horizonte",
                "Roca", "Estalactita", "Pradera", "Meteorito"
            ]
        ),
        GameWorld(
            id: 3,
            worldNumber: 3,
            name: "Vínculos, Secretos & Jerarquía",
            iconName: "crown.fill",
            themeColorHex: "#FFD700", // Oro
            description: "Agudeza social: status, dinámicas de poder, acuerdos tácitos, hipocresía y alianzas frágiles.",
            conceptPool: [
                "Herencia", "Máscara", "Silencio", "Secreto", "Trono", "Alianza",
                "Corona", "Testigo", "Traición", "Dote", "Contrato", "Heredero",
                "Apuesta", "Testamento", "Favor", "Cortina", "Confesión", "Soborno", "Rehén",
                "Pacto", "Juramento", "Coartada", "Padrino", "Deuda", "Tregua", "Impuesto",
                "Disculpa", "Chantaje", "Linaje", "Estatuto", "Sello", "Tributo", "Soberano",
                "Rival", "Cómplice", "Limosna", "Delegado", "Testaferro", "Voto", "Embajada",
                "Concesión", "Firma", "Cláusula"
            ]
        ),
        GameWorld(
            id: 4,
            worldNumber: 4,
            name: "Prisión Mental & Dilemas",
            iconName: "lock.shield.fill",
            themeColorHex: "#AF52DE", // Púrpura
            description: "Desafía lo intangible: ataduras invisibles, culpas morales, laberintos y consecuencias éticas.",
            conceptPool: [
                "Jaula", "Deuda", "Fuga", "Veneno", "Culpa", "Destino", "Juicio",
                "Tregua", "Insomnio", "Vértigo", "Condena", "Censura", "Chantaje",
                "Impulso", "Laberinto", "Naufragio", "Paranoia", "Remordimiento", "Tentación",
                "Atadura", "Espejismo", "Dilema", "Delirio", "Farsa", "Vacío", "Obsesión",
                "Monólogo", "Pesadilla", "Sombra", "Rencor", "Ceguera", "Trance", "Asfixia",
                "Fantasía", "Parálisis", "Apatía", "Ilusión", "Venganza", "Resentimiento", "Angustia"
            ]
        ),
        GameWorld(
            id: 5,
            worldNumber: 5,
            name: "Mente Maestra & Juicio Alfa",
            iconName: "bolt.shield.fill",
            themeColorHex: "#FF3B30", // Rojo Alfa
            description: "Control de marco en alta presión social: respuestas impredecibles, humor negro y jaques dialécticos.",
            conceptPool: [
                "Jaque", "Cebo", "Anzuelo", "Disfraz", "Sentencia", "Asedio",
                "Pacto", "Emboscada", "Ruleta", "Enroque", "Sacrificio", "Verdugo",
                "Concesión", "Faro", "Duelo", "Veredicto", "Trampa", "Mate",
                "Intruso", "Rehén", "Señuelo", "Farol", "Tregua", "Calabozo",
                "Ultimátum", "Humo", "Camuflaje", "Maniobra", "Retirada", "Gambito",
                "Desafío", "Provocación", "Jugada", "Estrategia", "Impostor", "Espía",
                "Infiltrado", "Pólvora", "Contragolpe"
            ]
        )
    ]
    
    /// Genera un Roadmap procedural con palabras aleatorias y semánticamente diferenciadas por mundo
    /// - Parameters:
    ///   - avoidingFirstConcept: Palabra opcional para garantizar que la nueva aventura comience con un concepto diferente
    ///   - avoidingConcepts: Conjunto de palabras ya cursadas o vistas en ciclos previos para priorizar conceptos 100% frescos
    public func generateRandomizedRoadmap(avoidingFirstConcept: String? = nil, avoidingConcepts: Set<String> = []) -> [RoadmapPhase] {
        var phases: [RoadmapPhase] = []
        var stageCounter = 1
        var usedInThisRoadmap = Set<String>()
        let lowerAvoiding = Set(avoidingConcepts.map { $0.lowercased() })
        
        for (index, world) in Self.worldsDefinition.enumerated() {
            var pool = world.conceptPool
                .filter { !$0.contains(" ") }
                .filter { !usedInThisRoadmap.contains($0.lowercased()) }
            
            // Priorizar conceptos que no se hayan visto/cursado recientemente
            let fresh = pool.filter { !lowerAvoiding.contains($0.lowercased()) }
            if fresh.count >= 3 {
                pool = fresh
            }
            
            // Si es el Mundo 1, garantizar que la primera palabra NUNCA sea la misma que el usuario ya tenía activa
            if index == 0, let avoiding = avoidingFirstConcept?.lowercased().trimmingCharacters(in: .whitespaces), !avoiding.isEmpty {
                let filtered = pool.filter { $0.lowercased() != avoiding }
                if filtered.count >= 3 {
                    pool = filtered
                }
            }
            
            let shuffled = pool.shuffled()
            let picked = Array(shuffled.prefix(3))
            
            for concept in picked {
                usedInThisRoadmap.insert(concept.lowercased())
                let phase = RoadmapPhase(
                    id: stageCounter,
                    stageNumber: stageCounter,
                    worldNumber: world.worldNumber,
                    worldName: world.name,
                    title: "Fase \(stageCounter): \(world.name)",
                    concept: concept,
                    focusArea: world.description,
                    unlockedMinXP: (stageCounter - 1) * 600
                )
                phases.append(phase)
                stageCounter += 1
            }
        }
        return phases
    }
    
    // Roadmap Oficial Canónico de referencia
    public static let canonicalRoadmap: [RoadmapPhase] = [
        RoadmapPhase(id: 1, stageNumber: 1, worldNumber: 1, worldName: "Objetos & Cotidianidad", title: "Fase 1: Objetos & Cotidianidad", concept: "Cuchillo", focusArea: "Romper lo utilitario"),
        RoadmapPhase(id: 2, stageNumber: 2, worldNumber: 1, worldName: "Objetos & Cotidianidad", title: "Fase 2: Objetos & Cotidianidad", concept: "Reloj", focusArea: "Presión temporal y urgencia"),
        RoadmapPhase(id: 3, stageNumber: 3, worldNumber: 2, worldName: "Fuerzas & Elementos", title: "Fase 3: Fuerzas & Elementos", concept: "Fuego", focusArea: "Pasión y consecuencias"),
        RoadmapPhase(id: 4, stageNumber: 4, worldNumber: 3, worldName: "Vínculos & Jerarquía", title: "Fase 4: Vínculos & Jerarquía", concept: "Herencia", focusArea: "Subtexto familiar y material"),
        RoadmapPhase(id: 5, stageNumber: 5, worldNumber: 4, worldName: "Prisión Mental", title: "Fase 5: Prisión Mental", concept: "Jaula", focusArea: "Prisión mental y social"),
        RoadmapPhase(id: 6, stageNumber: 6, worldNumber: 3, worldName: "Vínculos & Jerarquía", title: "Fase 6: Vínculos & Jerarquía", concept: "Silencio", focusArea: "Poder del no decir"),
        RoadmapPhase(id: 7, stageNumber: 7, worldNumber: 4, worldName: "Prisión Mental", title: "Fase 7: Prisión Mental", concept: "Deuda", focusArea: "Cargas emocionales y favores"),
        RoadmapPhase(id: 8, stageNumber: 8, worldNumber: 3, worldName: "Vínculos & Jerarquía", title: "Fase 8: Vínculos & Jerarquía", concept: "Trono", focusArea: "Dominancia y aislamiento"),
        RoadmapPhase(id: 9, stageNumber: 9, worldNumber: 1, worldName: "Objetos & Cotidianidad", title: "Fase 9: Objetos & Cotidianidad", concept: "Espejo", focusArea: "Verdad vs Proyección"),
        RoadmapPhase(id: 10, stageNumber: 10, worldNumber: 5, worldName: "Mente Maestra Alfa", title: "Fase 10: Mente Maestra Alfa", concept: "Jaque", focusArea: "Dilemas sin salida")
    ]
    
    // Motor 100% dinámico impulsado exclusivamente por Gemini AI (sin matrices estáticas fijas)
    public let semanticCalibrationMatrix: [String: [Int: Set<String>]] = [:]
    public let calibratedAlternatives: [String: [String]] = [:]
    
    public init() {}
    
    public func pickNextConcept(excluding current: String? = nil) -> String {
        guard let current = current?.lowercased().trimmingCharacters(in: .whitespaces) else {
            return GameStorageService.shared.loadSuggestedConcept()
        }
        
        // 1. Si el concepto actual está en el Roadmap activo del jugador, avanzar ordenadamente al siguiente nodo
        let activeRoadmap = GameStorageService.shared.loadActiveRoadmap()
        if let currentIndex = activeRoadmap.firstIndex(where: { $0.concept.lowercased() == current }) {
            let nextIndex = currentIndex + 1
            if nextIndex < activeRoadmap.count {
                return activeRoadmap[nextIndex].concept
            }
        }
        
        // 2. Si es el último o no está en el roadmap, seleccionar aleatoriamente del pool
        let pool = defaultConcepts.filter { $0.caseInsensitiveCompare(current) != .orderedSame }
        return pool.randomElement() ?? "Reloj"
    }
    
    // MARK: - Scoring & Meritocratic Grade Calibration
    
    /// Perfil de exigencia progresiva según el Mundo (ciclo) actual
    public struct WorldDifficultyProfile: Sendable, Equatable {
        public let worldCycle: Int
        public let minQualifyingWordsCount: Int
        public let minQualifyingWordScore: Int
        public let scoreDemandOffset: Int
        public let titleBadge: String
        public let requirementHint: String
        
        public func passesGate(scores: [Int]) -> Bool {
            let count3Plus = scores.filter { $0 >= minQualifyingWordScore }.count
            if worldCycle >= 5 {
                let count4Plus = scores.filter { $0 >= 4 }.count
                // Mundo Élite: se acepta una palabra de alto impacto (4+) o dos palabras sólidas (3+).
                // Antes exigía 3 palabras de 3+ o 2 de 4+, lo que bloqueaba rondas con un acierto brillante.
                return count3Plus >= minQualifyingWordsCount || count4Plus >= 1
            }
            return count3Plus >= minQualifyingWordsCount
        }
    }
    
    public static func difficultyProfile(forWorld cycle: Int) -> WorldDifficultyProfile {
        switch cycle {
        case ...1:
            return WorldDifficultyProfile(
                worldCycle: 1,
                minQualifyingWordsCount: 1,
                minQualifyingWordScore: 3,
                scoreDemandOffset: 0,
                titleBadge: "Mundo 1 · Iniciación",
                requirementHint: "Requiere al menos 1 palabra de +3 pts para Nota 4.0+"
            )
        case 2:
            return WorldDifficultyProfile(
                worldCycle: 2,
                minQualifyingWordsCount: 1,
                minQualifyingWordScore: 3,
                scoreDemandOffset: 1,
                titleBadge: "Mundo 2 · Despegue",
                requirementHint: "Requiere 1+ palabra de +3 pts y 9+ pts totales para Nota 4.0+"
            )
        case 3:
            return WorldDifficultyProfile(
                worldCycle: 3,
                minQualifyingWordsCount: 2,
                minQualifyingWordScore: 3,
                scoreDemandOffset: 2,
                titleBadge: "Mundo 3 · Exigente",
                requirementHint: "Requiere al menos 2 palabras de +3 pts para Nota 4.0+"
            )
        case 4:
            return WorldDifficultyProfile(
                worldCycle: 4,
                minQualifyingWordsCount: 2,
                minQualifyingWordScore: 3,
                scoreDemandOffset: 3,
                titleBadge: "Mundo 4 · Avanzado",
                requirementHint: "Requiere al menos 2 palabras de +3 pts y 11+ pts para Nota 4.0+"
            )
        default:
            return WorldDifficultyProfile(
                worldCycle: cycle,
                minQualifyingWordsCount: 2,
                minQualifyingWordScore: 3,
                scoreDemandOffset: 2,
                titleBadge: "Mundo \(cycle) · Élite",
                requirementHint: "Requiere 2 palabras de +3 pts (o 1 de +4 pts) y 10+ pts para Nota 4.0+"
            )
        }
    }
    
    /// Calcula la nota (1.0 a 10.0) aplicando dificultad progresiva por Mundo y requisito mínimo de palabras de +3 pts.
    public static func calculateMeritocraticGrade(
        totalScore: Int,
        associationScores: [Int],
        worldCycle: Int = 1
    ) -> Double {
        let profile = difficultyProfile(forWorld: worldCycle)
        let passesGate = profile.passesGate(scores: associationScores)
        
        // Gate meritocrático: sin cumplir el mínimo de palabras creativas del mundo, la nota queda estrictamente bajo 4.0 (tope 3.9)
        if !passesGate {
            let cappedGrade: Double
            if totalScore <= 4 {
                cappedGrade = max(1.0, Double(totalScore) * 0.45)
            } else {
                cappedGrade = min(3.9, 2.0 + (Double(totalScore - 4) / 7.0) * 1.9)
            }
            return Double(round(cappedGrade * 10) / 10)
        }
        
        let adjustedScore = max(0, totalScore - profile.scoreDemandOffset)
        let rawGrade: Double
        switch adjustedScore {
        case ...4:
            rawGrade = max(1.0, Double(adjustedScore) * 0.45)
        case 5...7:
            rawGrade = 2.6 + (Double(adjustedScore - 5) / 2.0) * 1.1
        case 8...11:
            rawGrade = 4.0 + (Double(adjustedScore - 8) / 3.0) * 1.6
        case 12...15:
            rawGrade = 6.2 + (Double(adjustedScore - 12) / 3.0) * 1.2
        case 16...19:
            rawGrade = 7.8 + (Double(adjustedScore - 16) / 3.0) * 1.0
        case 20...24:
            rawGrade = 9.0 + (Double(adjustedScore - 20) / 4.0) * 0.7
        default:
            rawGrade = 10.0
        }
        return Double(round(rawGrade * 10) / 10)
    }
    
    /// Sobrecarga de compatibilidad para llamadas heredadas
    public static func calculateMeritocraticGrade(totalScore: Int, maxAssociationScore: Int = 5) -> Double {
        return calculateMeritocraticGrade(totalScore: totalScore, associationScores: [maxAssociationScore], worldCycle: 1)
    }
    
    /// Calcula la experiencia (XP) obtenida combinando el puntaje base con bonificaciones de maestría
    public static func calculateEarnedXP(totalScore: Int, grade: Double) -> Int {
        var xp = totalScore * 10
        if grade >= 8.5 {
            xp += 60 // Bonificación de maestría sobresaliente
        } else if grade >= 7.0 {
            xp += 30 // Bonificación de desempeño notable
        }
        return xp
    }

    /// Evalúa la lista de palabras entregadas para un concepto considerando la dificultad del mundo actual
    public func evaluateRound(
        concept: String,
        rawInputs: [String],
        durationSeconds: Double = 15,
        mode: GameMode = .normal,
        worldCycle: Int = 1
    ) -> RoundResult {
        // Limpieza y deduplicación descartando conectores y muletillas
        let cleaned = rawInputs
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { word in
                let w = word.lowercased()
                return !w.isEmpty && !AssociationSpeechParser.stopWords.contains(w) && (w.count > 1 || w == "ex")
            }
        
        var uniqueWords: [String] = []
        var duplicateCount = 0
        for w in cleaned {
            if uniqueWords.contains(where: { $0.caseInsensitiveCompare(w) == .orderedSame }) {
                duplicateCount += 1
            } else {
                uniqueWords.append(w)
            }
        }
        
        // Puntuamos cada asociación usando la matriz calibrada
        var evaluatedItems = uniqueWords.map { word -> AssociationItem in
            let score = scoreAssociation(word: word, concept: concept, mode: mode)
            let reason = reasonForScore(score: score, word: word)
            return AssociationItem(word: word, score: score, reason: reason)
        }
        
        // Regla: Si hay más de 5, se quedan las 5 de mayor puntuación
        if evaluatedItems.count > 5 {
            evaluatedItems.sort { $0.score > $1.score }
            evaluatedItems = Array(evaluatedItems.prefix(5))
        }
        
        // Penalizaciones
        var penalties = 0
        if evaluatedItems.count < 5 {
            let missing = 5 - evaluatedItems.count
            penalties += missing * 1
        }
        if duplicateCount > 0 {
            penalties += duplicateCount * 1
        }
        
        // Bonuses
        var bonuses = 0
        let hasSocialAmbiguityOrDoubleSense = evaluatedItems.contains { $0.score >= 4 }
        if hasSocialAmbiguityOrDoubleSense {
            bonuses += 2
        }
        if durationSeconds > 0 && durationSeconds <= 60 {
            bonuses += 1
        }
        
        // Puntaje y nota según la exigencia progresiva del mundo
        let itemScores = evaluatedItems.map(\.score)
        let baseScore = evaluatedItems.reduce(0) { $0 + $1.score }
        let totalScore = max(0, min(30, baseScore + bonuses - penalties))
        let difficultyProfile = LateralGameEngine.difficultyProfile(forWorld: worldCycle)
        let passesGate = difficultyProfile.passesGate(scores: itemScores)
        let grade = LateralGameEngine.calculateMeritocraticGrade(
            totalScore: totalScore,
            associationScores: itemScores,
            worldCycle: worldCycle
        )
        let xp = LateralGameEngine.calculateEarnedXP(totalScore: totalScore, grade: grade)
        
        let lowerConcept = concept.lowercased().trimmingCharacters(in: .whitespaces)
        let alternatives = calibratedAlternatives[lowerConcept] ?? generateContextualAlternatives(for: concept)
        let nextConcept = pickNextConcept(excluding: concept)
        
        var feedback = buildDirectFeedback(
            concept: concept,
            score: totalScore,
            grade: grade,
            items: evaluatedItems,
            penalties: penalties,
            bonuses: bonuses
        )
        if !passesGate || grade < 4.0 {
            feedback += " En \(difficultyProfile.titleBadge): \(difficultyProfile.requirementHint)."
        }
        
        let richExplanations = alternatives.map { alt in
            getExplanation(for: alt, concept: concept)
        }
        
        return RoundResult(
            concept: concept,
            associations: evaluatedItems,
            bonusPoints: bonuses,
            penaltyPoints: penalties,
            totalScore: totalScore,
            gradeOutOf10: grade,
            feedbackSummary: feedback,
            strongAlternatives: alternatives,
            explanations: richExplanations,
            nextConcept: nextConcept,
            xpEarned: xp,
            durationSeconds: durationSeconds,
            mode: mode
        )
    }
    
    // MARK: - Generador Dinámico de Alternativas Contextuales
    public func generateContextualAlternatives(for concept: String) -> [String] {
        let c = concept.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if let calibrated = calibratedAlternatives[c] {
            return calibrated
        }
        let hash = abs(c.hashValue)
        let pools: [[String]] = [
            ["límite", "secreto", "control", "estrategia"],
            ["espejo", "máscara", "doble cara", "apariencia"],
            ["deuda", "conveniencia", "precio", "interés"],
            ["presión", "dilema", "salida", "desafío"],
            ["poder", "jugada", "ventaja", "jaque"],
            ["coartada", "pacto", "marca", "tregua"],
            ["respiro", "calma", "pausa", "silencio"]
        ]
        return pools[hash % pools.count]
    }
    
    // MARK: - Normalización Lingüística y Semántica en Español (Lematización, Raíces y Sinónimos)
    public static func removeAccents(_ word: String) -> String {
        let accentMap: [Character: Character] = [
            "á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u",
            "Á": "a", "É": "e", "Í": "i", "Ó": "o", "Ú": "u", "Ü": "u"
        ]
        return String(word.map { accentMap[$0] ?? $0 })
    }
    
    public static func normalizeStem(_ word: String) -> String {
        var s = removeAccents(word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines))
        s = s.filter { $0.isLetter }
        guard s.count >= 4 else { return s }
        
        // Quitar sufijos reflexivos/enclíticos (-se, -me, -te, -nos, -les, -lo, -la)
        let enclitics = ["rselo", "rsela", "rselos", "rselas", "rme", "rte", "rse", "rnos", "rles", "rlo", "rla", "se"]
        for enc in enclitics {
            if s.hasSuffix(enc) && s.count > enc.count + 2 {
                s = String(s.dropLast(enc.count))
                break
            }
        }
        
        // Quitar sufijos de participio y gerundio
        let participles = ["iendose", "andose", "iendo", "ando", "adas", "ados", "idas", "idos", "ada", "ado", "ida", "ido"]
        for p in participles {
            if s.hasSuffix(p) && s.count > p.count + 2 {
                s = String(s.dropLast(p.count))
                break
            }
        }
        
        // Quitar sufijos de infinitivo: -ar, -er, -ir
        let infinitives = ["ar", "er", "ir"]
        for inf in infinitives {
            if s.hasSuffix(inf) && s.count > inf.count + 2 {
                s = String(s.dropLast(inf.count))
                break
            }
        }
        
        // Quitar sufijos derivativos comunes
        let derivatives = ["cion", "sion", "mento", "anza", "idad", "eria", "ero", "era", "oso", "osa", "ura"]
        for d in derivatives {
            if s.hasSuffix(d) && s.count > d.count + 2 {
                s = String(s.dropLast(d.count))
                break
            }
        }
        
        // Quitar plurales: -es, -s
        if s.hasSuffix("es") && s.count > 4 {
            s = String(s.dropLast(2))
        } else if s.hasSuffix("s") && s.count > 3 {
            s = String(s.dropLast(1))
        }
        
        // Quitar vocal final de conjugación (-a, -e, -o) si queda radical de al menos 3 letras
        if s.count >= 4, let last = s.last, last == "a" || last == "e" || last == "o" {
            s = String(s.dropLast())
        }
        
        return s
    }
    
    // Grupos de sinónimos y lemas para equivalencia semántica de alto puntaje
    public static let synonymClusters: [Set<String>] = [
        ["escape", "escapar", "escaparse", "fuga", "fugarse", "huida", "huir", "evasion", "evadir", "evadirse", "zafarse"],
        ["salto", "saltar", "saltarse", "brinco", "brincar", "vuelo", "volar"],
        ["suerte", "azar", "fortuna", "destino", "casualidad", "albur", "ruleta"],
        ["soborno", "sobornar", "coima", "mordida", "cohecho", "corrupcion"],
        ["traicion", "traicionar", "traidor", "deslealtad", "infidelidad", "judas"],
        ["fisgon", "fisgonear", "curioso", "chismoso", "chisme", "miron", "espia", "espiar", "vigilar"],
        ["oportunidad", "chance", "ocasion", "salida", "brecha", "resquicio", "rendija"],
        ["dos caras", "falsa", "falso", "careta", "hipocresia", "hipocrita", "doble cara"],
        ["deuda", "deudas", "deber", "endeudarse", "morosidad"],
        ["vacio", "vacia", "desierto", "nada", "ausencia", "hueco"],
        ["boda", "matrimonio", "casamiento", "casarse", "nupcias"],
        ["divorcio", "divorciarse", "separacion", "separarse", "ruptura"],
        ["muerte", "morir", "fallecimiento", "defuncion"],
        ["juicio", "juzgar", "litigio", "demanda", "pleito"],
        ["poder", "autoridad", "mando", "dominio", "control", "jerarquia"],
        ["silencio", "callar", "callarse", "mudez", "mutismo"],
        ["mentira", "mentir", "engano", "enganar", "falsedad", "embuste"],
        ["secreto", "confidencial", "oculto", "sigilo", "discrecion"],
        ["prision", "carcel", "jaula", "calabozo", "encierro", "celda", "enjaulado"]
    ]
    
    public static func areSemanticallyRelated(_ word1: String, _ word2: String) -> Bool {
        let w1 = word1.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let w2 = word2.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if w1 == w2 { return true }
        
        let clean1 = removeAccents(w1)
        let clean2 = removeAccents(w2)
        if clean1 == clean2 { return true }
        
        let stem1 = normalizeStem(w1)
        let stem2 = normalizeStem(w2)
        if stem1.count >= 3 && stem2.count >= 3 && stem1 == stem2 { return true }
        
        for cluster in synonymClusters {
            let matches1 = cluster.contains(w1) || cluster.contains(clean1) || cluster.contains(stem1)
            let matches2 = cluster.contains(w2) || cluster.contains(clean2) || cluster.contains(stem2)
            if matches1 && matches2 {
                return true
            }
        }
        return false
    }

    // MARK: - Algoritmo de Puntuación Semántica Dinámica y Calibrada
    private func scoreAssociation(word: String, concept: String, mode: GameMode) -> Int {
        let w = word.lowercased().trimmingCharacters(in: .whitespaces)
        let c = concept.lowercased().trimmingCharacters(in: .whitespaces)
        
        // 1. Verificación directa exacta en la matriz de calibración semántica
        if let conceptMatrix = semanticCalibrationMatrix[c] {
            for level in [5, 4, 3, 2, 1] {
                if let wordsSet = conceptMatrix[level] {
                    if wordsSet.contains(w) {
                        return level
                    }
                    if w.hasSuffix("s") {
                        let singular = String(w.dropLast())
                        if wordsSet.contains(singular) {
                            return level
                        }
                    } else {
                        let plural = w + "s"
                        if wordsSet.contains(plural) {
                            return level
                        }
                    }
                }
            }
            
            // 2. Verificación por lematización / raíz morfológica / sinónimos dentro de la matriz
            for level in [5, 4, 3, 2, 1] {
                if let wordsSet = conceptMatrix[level] {
                    for target in wordsSet {
                        if Self.areSemanticallyRelated(w, target) {
                            return level
                        }
                    }
                }
            }
        }
        
        // 3. Verificación contra las Alternativas Recomendadas de alto puntaje (+4 / +5 pts)
        let alternatives = calibratedAlternatives[c] ?? generateContextualAlternatives(for: c)
        for alt in alternatives {
            if Self.areSemanticallyRelated(w, alt) {
                // Si la alternativa recomendada es de nivel 5 en la calibración, dar 5, si no 4
                if let matrix = semanticCalibrationMatrix[c], let set5 = matrix[5], set5.contains(where: { Self.areSemanticallyRelated($0, alt) }) {
                    return 5
                }
                return 4
            }
        }
        
        // 4. Si la palabra es idéntica al concepto o muy obvia
        if w == c {
            return 1
        }
        
        // 5. Palabras genéricas o de conversación fuera de lugar reciben 1 punto (Irrelevantes/Literales)
        let genericOrIrrelevantWords: Set<String> = [
            "ejercicio", "hizo", "hice", "mucho", "mejor", "peor", "bueno", "malo",
            "cosa", "cosas", "gente", "persona", "personas", "lugar", "lugares",
            "tiempo", "día", "noche", "forma", "manera", "parte", "caso", "momento",
            "lado", "mundo", "vida", "mano", "ojo", "cabeza", "alto", "bajo"
        ]
        if genericOrIrrelevantWords.contains(w) {
            return 1
        }
        
        // 6. Modos especiales
        if mode == .alpha && w.split(separator: " ").count == 1 && w.count >= 4 {
            return 3
        }
        
        // 7. Por defecto para palabras con carga no catalogada: nivel 2 si es término físico, 3 si es abstracto
        let abstractSuffixes = ["ción", "sión", "dad", "tad", "ismo", "ez", "ura", "or", "ncia"]
        for suffix in abstractSuffixes {
            if w.hasSuffix(suffix) {
                return 3
            }
        }
        
        return 2
    }
    
    private func reasonForScore(score: Int, word: String) -> String {
        switch score {
        case 1: return "Directa, funcional o palabra de charla"
        case 2: return "Lógica secundaria predecible"
        case 3: return "Creativa con giro o contraste"
        case 4: return "Lateral con doble sentido usable"
        case 5: return "Inesperada con peso social, humor o alfa"
        default: return ""
        }
    }
    
    private func buildDirectFeedback(
        concept: String,
        score: Int,
        grade: Double,
        items: [AssociationItem],
        penalties: Int,
        bonuses: Int
    ) -> String {
        let highScores = items.filter { $0.score >= 4 }.sorted { $0.score > $1.score }
        let creativeScores = items.filter { $0.score == 3 }
        let lowScores = items.filter { $0.score <= 2 }.sorted { $0.score < $1.score }
        
        var parts: [String] = []
        
        if !highScores.isEmpty {
            let highlighted = highScores.prefix(2).map { "'\($0.word)'" }.joined(separator: " y ")
            parts.append("¡Excelente acierto con \(highlighted)! Lograste sacar '\(concept)' de lo obvio exponiendo un giro lateral con verdadero filo.")
        } else if !creativeScores.isEmpty {
            let highlighted = creativeScores.prefix(2).map { "'\($0.word)'" }.joined(separator: " y ")
            parts.append("¡Buen destello creativo con \(highlighted)! Te apartaste de lo más literal de '\(concept)' con una imagen original.")
        } else {
            parts.append("Buen intento con '\(concept)', aunque esta vez te quedaste en respuestas directas y esperadas.")
        }
        
        if let weakest = lowScores.first {
            parts.append("Para subir tu nota, cambia enfoques cercanos como '\(weakest.word)' por segundas intenciones, ironía o costos ocultos.")
        } else {
            parts.append("Sostén este nivel afinando aún más la sorpresa y el doble sentido en cada jugada.")
        }
        
        return parts.joined(separator: " ")
    }
    
    // MARK: - Explicación Dinámica de Palabras de Alto Puntaje (+4 / +5 PTS)
    public func getExplanation(for word: String, concept: String) -> AlternativeExplanation {
        return buildTailoredAlternativeExplanation(word: word, concept: concept, score: 4)
    }
    
    // MARK: - Generador Dinámico de Explicaciones y Diálogos Conversacionales Personalizados
    private func buildTailoredAlternativeExplanation(word: String, concept: String, score: Int) -> AlternativeExplanation {
        let w = word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let c = concept.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        
        let category: String
        let explanationText: String
        let scenarioDialogue: String
        
        let isTactic = ["trampa", "emboscada", "jugada", "ventaja", "coartada", "rehén", "estrategia", "arma", "cebo", "anzuelo", "filtro", "jaque"].contains(where: { w.contains($0) })
        let isEmotion = ["miedo", "culpa", "ego", "silencio", "duda", "ansiedad", "orgullo", "dolor", "soledad", "rencor", "respeto"].contains(where: { w.contains($0) })
        let isPower = ["poder", "jefe", "control", "mando", "dinero", "estatus", "corona", "trono", "precio", "soborno", "conveniencia"].contains(where: { w.contains($0) })
        let isEnding = ["cenizas", "deudas", "despido", "quiebra", "ruina", "divorcio", "muerte", "vacío", "caída", "portazo"].contains(where: { w.contains($0) })
        let isHypocrisy = ["máscara", "mentira", "sonrisa", "apariencia", "disfraz", "teatro", "ilusión", "engaño"].contains(where: { w.contains($0) })
        
        if isTactic || score >= 5 {
            category = "Táctica Dialéctica / Subversión Social"
            explanationText = "Asociar '\(word)' con '\(concept)' rompe de golpe el marco utilitario convencional. En lugar de describir qué es '\(concept)', expone la maniobra encubierta, el riesgo o la jugada estratégica que se oculta detrás de la situación."
            scenarioDialogue = "Contexto: Negociación o discusión de estrategia.\n— '—¿Por qué te detienes tanto en \(concept)?'\n— '—Porque mientras tú lo ves como un simple \(concept), yo estoy calculando la \(word) que otros intentan armar con él.'\nAplicación: Usar '\(word)' desarma la mirada ingenua del rival y te otorga el control del marco."
        } else if isEmotion {
            category = "Tensión Psicológica / Subtexto Emocional"
            explanationText = "Traslada '\(concept)' desde su aspecto material al plano de la psicología humana: expone la vulnerabilidad, el costo anímico o la presión invisible que genera en quienes participan de la interacción."
            scenarioDialogue = "Contexto: Conversación sincera o momento de quiebre.\n— '—Todo el mundo piensa que \(concept) es algo fácil de sobrellevar.'\n— '—Solo quien no conoce el peso de \(word) puede creer que \(concept) no deja secuelas.'\nAplicación: Profundiza el vínculo y desarma defensas al verbalizar lo que los demás callan."
        } else if isPower {
            category = "Dinámica de Poder / Dominio de Marco"
            explanationText = "Enfoca '\(concept)' como una herramienta de jerarquía e influencia social, señalando quién tiene la ventaja y cómo se distribuye la autoridad en el intercambio."
            scenarioDialogue = "Contexto: Intercambio profesional o corporativo de alto nivel.\n— '—Las reglas sobre \(concept) están muy claras para todos.'\n— '—Las reglas siempre parecen claras hasta que alguien con \(word) decide cambiar el juego.'\nAplicación: Demuestra liderazgo dialéctico y visión panorámica."
        } else if isEnding {
            category = "Consecuencia Realista / Desenmascaramiento"
            explanationText = "Aporta un giro cínico y pragmático: conecta '\(concept)' con el precio a pagar o el colapso que sobreviene cuando las cosas se salen de control."
            scenarioDialogue = "Contexto: Evaluación de un proyecto o acuerdo riesgoso.\n— '—Todos están fascinados con las promesas de este \(concept).'\n— '—La promesa brilla al inicio, pero si no cuidamos los detalles terminaremos pagándolo con \(word).'\nAplicación: Plantea realismo crudo que despierta respeto y cautela en el grupo."
        } else if isHypocrisy {
            category = "Contraste Social / Verdad Oculta"
            explanationText = "Expone el doble estándar o la fachada social asociada a '\(concept)', mostrando la discrepancia entre lo que se aparenta en público y lo que ocurre en privado."
            scenarioDialogue = "Contexto: Conversación sobre acuerdos o relaciones de conveniencia.\n— '—Dicen que este \(concept) es totalmente transparente.'\n— '—La transparencia es solo la \(word) que usan para que nadie mire lo que pasa bajo la mesa.'\nAplicación: Corta la hipocresía ajena con una observación punzante."
        } else {
            // Generador de variación dinámica semántica: evita repetir el mismo texto entre palabras recomendadas
            let seed = abs(w.hashValue ^ (c.hashValue &* 31)) % 4
            switch seed {
            case 0:
                category = "Antítesis Dialéctica / Tensión Opuesta"
                explanationText = "Toma la función predecible de '\(concept)' y la enfrenta a la tensión de '\(word)'. En vez de un objeto pasivo, convierte la interacción en un punto de fricción psicológica donde quien habla demuestra que no se conforma con lo obvio."
                scenarioDialogue = "Contexto: Diálogo social con intercambio de opiniones.\n— '—¿No crees que estás complicando algo tan simple como \(concept)?'\n— '—Lo simple es quedarse en la superficie; entender el filo de \(word) es lo que te salva de cometer un error.'\nAplicación: Rompe las respuestas automáticas e impone profundidad."
            case 1:
                category = "Límite Táctico / Protección de Marco"
                explanationText = "Establece una barrera estratégica: usa '\(concept)' no por su utilidad física, sino como el catalizador de '\(word)', marcando quién pone las condiciones en la mesa."
                scenarioDialogue = "Contexto: Negociación o conversación donde marcan territorio.\n— '—Pareces muy inflexible cuando se trata de este asunto.'\n— '—No es inflexibilidad; cuando combinas \(concept) con \(word), descubres exactamente a quién le falta carácter para sostener su palabra.'\nAplicación: Demuestra templanza y límites innegociables."
            case 2:
                category = "Ironía Desmitificadora / Verdad Incómoda"
                explanationText = "Aplica un filtro desmitificador: expone que detrás de la fachada normal de '\(concept)' siempre hay una cuota de '\(word)' que la mayoría finge ignorar por cortesía social."
                scenarioDialogue = "Contexto: Debate donde todos sostienen una postura complaciente.\n— '—Todo el mundo acepta \(concept) sin hacerse tantas preguntas.'\n— '—Aceptar sin preguntar es cómodo; pero quien mira con atención sabe que \(word) es el verdadero precio de no estar atento.'\nAplicación: Desarrolla presencia crítica que genera respeto inmediato."
            default:
                category = "Agudeza Lateral / Perspectiva Subversiva"
                explanationText = "Inversión de perspectiva: demuestra agilidad mental instantánea conectando '\(concept)' con '\(word)' en una sola analogía elocuente que capta la atención del grupo."
                scenarioDialogue = "Contexto: Diálogo informal donde elevas la conversación.\n— '—Tienes una forma muy particular de mirar las cosas.'\n— '—La forma común es predecible; ver el reflejo de \(word) en \(concept) es lo que vuelve interesante cualquier momento.'\nAplicación: Inyecta carisma e intriga intelectual en la charla."
            }
        }
        
        let shitTest = generateShitTestExample(concept: concept, word: word)
        
        return AlternativeExplanation(
            word: word,
            concept: concept,
            score: max(score, 4),
            category: category,
            explanation: explanationText,
            usageExample: scenarioDialogue,
            shitTestQuestion: shitTest.question,
            shitTestResponse: shitTest.response,
            definition: getBriefDefinition(for: word, concept: concept)
        )
    }
    
    // MARK: - Generador Dinámico de Desafíos Sociales / Test de Congruencia (Shit Tests)
    public func generateShitTestExample(concept: String, word: String) -> (question: String, response: String) {
        let c = concept.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let w = word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        
        switch c {
        case "cinta":
            let seed = abs(w.hashValue) % 3
            if seed == 0 {
                return (
                    "¿Siempre intentas tener la última palabra o vas a necesitar cinta para quedarte callado un rato?",
                    "La cinta no es para callarme; es para que no se te escape la oportunidad de escuchar algo que valga la pena."
                )
            } else if seed == 1 {
                return (
                    "¿Siempre pones tanta cinta y tantas barreras con la gente o solo conmigo eres tan difícil de leer?",
                    "La cinta solo marca el perímetro; cruzarlo depende de si vienes con respeto o solo con intenciones de curiosear."
                )
            } else {
                return (
                    "¿Analizas cada palabra que digo como si estuvieras revisando una cinta de seguridad?",
                    "No necesito revisar ninguna cinta; los detalles que importan los capto al primer segundo."
                )
            }
            
        case "diario":
            return (
                "¿Anotarías lo que piensas de mí en tu diario personal o no te atreves?",
                "Mi diario solo registra victorias importantes; todavía te falta demostrar si eres digna de una página."
            )
            
        case "cortapapel":
            if w.contains("trampa") {
                return (
                    "¿Crees que con esa pose vas a cortar el hielo tan fácil, o necesitas un cortapapel para romper tu timidez?",
                    "Cortar el hielo de golpe es una trampa de principiantes; prefiero ver si puedes sostener la intriga."
                )
            } else if w.contains("ventaja") {
                return (
                    "¿Por qué me miras tan serio? Parece que necesitas un cortapapel para abrirte en una conversación.",
                    "No tengo prisa por hablar; dejar que hables primero siempre me da la ventaja."
                )
            } else if w.contains("rehén") {
                return (
                    "¿Siempre eres tan cortante con tus palabras, o te compraste un cortapapel para responder?",
                    "No soy cortante; solo evito que la conversación sea un rehén de cumplidos predecibles."
                )
            } else {
                return (
                    "¿Crees que con esa actitud vas a cortar el hielo tan fácil, o necesitas un cortapapel para romper el hielo?",
                    "No busco cortar el hielo; prefiero usar mi \(w) para ver si tienes la audacia de seguirme el ritmo."
                )
            }
            
        case "pausa":
            if w.contains("silencio") {
                return (
                    "¿Siempre haces una pausa tan larga para mirarme, o es que te cuesta pensar qué decirme?",
                    "El silencio no es duda; es el espacio necesario para que aprecies lo que voy a decir."
                )
            } else if w.contains("trampa") {
                return (
                    "¿Por qué hiciste esa pausa recién? Seguro estás inventando alguna mentira ingeniosa.",
                    "Cada pausa mía es una trampa deliberada para ver quién tiene la paciencia de esperar."
                )
            } else {
                return (
                    "¿Haces una pausa a cada rato para hacerte el interesante, o te intimido?",
                    "La pausa es para darte tiempo a asimilar que mi \(w) no encaja con tus prejuicios."
                )
            }
            
        case "filtro":
            if w.contains("disfraz") {
                return (
                    "¿Siempre hablas con tanto filtro con todas, o solo conmigo te cuidas tanto?",
                    "El filtro no es para cuidarme; es para ver cuánto tardas en quitarte el disfraz."
                )
            } else {
                return (
                    "¿Crees que por hablar sin filtro me vas a impresionar?",
                    "No me interesa impresionar con o sin filtro; prefiero ver cómo reaccionas ante mi \(w)."
                )
            }
            
        case "puerta":
            return (
                "¿Siempre dejas la puerta abierta para salir corriendo si una mujer tiene carácter?",
                "La puerta no es para escapar; es para invitarte a salir si no sabes jugar con mi \(w)."
            )
            
        case "nudo":
            return (
                "¿Se te hizo un nudo en la garganta al verme o siempre hablas con tanta calma?",
                "No hay ningún nudo; mi calma es la \(w) que uso cuando sé exactamente hacia dónde va la noche."
            )
            
        case "espejo":
            return (
                "¿Te miras tanto al espejo antes de salir para creerte el centro de atención?",
                "El espejo solo confirma lo que tú estás notando, pero mi verdadera fuerza está en mi \(w)."
            )
            
        case "candado":
            return (
                "¿Le pones un candado a tus intenciones para no revelar lo que buscas?",
                "El candado no es por desconfianza; simplemente el acceso a mi \(w) es exclusivo."
            )
            
        case "reloj":
            return (
                "¿Por qué miras tanto el reloj, tienes alguna cita más interesante o te aburro?",
                "El reloj me recuerda que mi tiempo es valioso, así que aprovecha bien mi \(w) mientras estoy aquí."
            )
            
        case "puente":
            return (
                "¿Crees que lanzarme esa mirada sirve de puente para que yo me acerque a ti?",
                "El puente está puesto, pero cruzarlo exige que demuestres algo más que \(w) superficial."
            )
            
        case "máscara":
            return (
                "¿Esa seguridad que muestras es tu máscara para ocultar que eres tímido?",
                "No uso ninguna máscara; lo que ves es la seguridad de quien domina su \(w) sin dar explicaciones."
            )
            
        case "veneno":
            return (
                "¿Siempre hablas con ese toque de veneno sutil para no mostrarte vulnerable?",
                "No es veneno; es la \(w) necesaria para filtrar a las personas que no aguantan una conversación real."
            )
            
        default:
            let variant = abs(w.hashValue ^ (c.hashValue &* 19)) % 6
            switch variant {
            case 0:
                return (
                    "¿Siempre intentas hacerte el profundo hablando de '\(concept)' o es solo una pose para llamar mi atención?",
                    "Llamar tu atención es secundario; prefiero ver si tienes la agilidad para entender cómo entra en juego mi \(w)."
                )
            case 1:
                return (
                    "¿Me estás analizando con tanta calma o necesitas hablar de '\(concept)' para no ponerte nervioso conmigo?",
                    "No me pongo nervioso; simplemente sé que mi \(w) no necesita apresurarse cuando la conversación promete."
                )
            case 2:
                return (
                    "¿Por qué relacionas algo como '\(concept)' con tanta seguridad? Seguro usas esa misma táctica con todas.",
                    "No uso tácticas con nadie; la seguridad no se ensaya, y mi \(w) solo la comparto con quien sabe apreciarla."
                )
            case 3:
                return (
                    "¿Crees que con esa respuesta sobre '\(concept)' ya te ganaste que te tome en serio?",
                    "Tomarme en serio depende de ti; lo único seguro es que mi \(w) no compite por validación ajena."
                )
            case 4:
                return (
                    "¿Siempre eres así de enigmático con temas como '\(concept)' o te cuesta hablar de cosas normales?",
                    "De cosas normales habla cualquiera; prefiero ver si eres capaz de sostener el peso de una buena conversación sobre \(w)."
                )
            default:
                return (
                    "¿Me estás poniendo a prueba con eso de '\(concept)' para ver si caigo en tu juego?",
                    "No pongo a prueba a nadie; simplemente dejo que mi \(w) separe la curiosidad genuina de las charlas vacías."
                )
            }
        }
    }
    
    // MARK: - Explicación Cognitiva y Pedagógica de las Respuestas Entregadas por el Usuario (1 a 5 PTS)
    public func getExplanationForEvaluatedAssociation(
        item: AssociationItem,
        concept: String,
        fallbackAlternatives: [String] = []
    ) -> AlternativeExplanation {
        let tierJustification: String
        var tierAdvice: String
        
        // Determinar palabra recomendada superior para respuestas de 1, 2 o 3 pts
        var resolvedSuggestedWord: String? = item.suggestedAlternative?.trimmingCharacters(in: .whitespacesAndNewlines)
        var resolvedSuggestedExplanation: String? = item.suggestedAlternativeExplanation?.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if item.score < 4 {
            if resolvedSuggestedWord == nil || resolvedSuggestedWord!.isEmpty {
                let userClean = item.word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                let candidates = fallbackAlternatives.filter {
                    let c = $0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                    return !c.isEmpty && c != userClean
                }
                if !candidates.isEmpty {
                    let idx = abs(userClean.hashValue) % candidates.count
                    resolvedSuggestedWord = candidates[idx]
                } else {
                    let generated = generateContextualAlternatives(for: concept).filter {
                        $0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) != userClean
                    }
                    resolvedSuggestedWord = generated.first
                }
            }
            
            if (resolvedSuggestedExplanation == nil || resolvedSuggestedExplanation!.isEmpty),
               let alt = resolvedSuggestedWord, !alt.isEmpty {
                resolvedSuggestedExplanation = "En lugar de '\(item.word)', usar \"\(alt.uppercased())\" te da +4/+5 pts porque sale de lo obvio y revela una intención oculta o giro inesperado alrededor de '\(concept)'."
            }
        } else {
            resolvedSuggestedWord = nil
            resolvedSuggestedExplanation = nil
        }
        
        switch item.score {
        case 5:
            tierJustification = "Puntaje Máximo (+5 PTS) — ¿Por qué es tan buena?: Rompe por completo el marco utilitario y predecible de '\(concept)'. Destaca porque no describe el concepto, sino que ejecuta una maniobra de estatus, ironía dialéctica o subversión de poder que descoloca de inmediato al interlocutor y toma el control de la conversación."
            if let customExample = item.usageExample, customExample.contains("—") && customExample.count > 30 {
                tierAdvice = customExample
            } else {
                tierAdvice = "Contexto: Negociación o intercambio social tenso.\n— '—¿Por qué te enfocas tanto en \(concept)?'\n— '—Porque mientras los demás se quedan en la superficie de \(concept), los que entienden el juego saben que la clave está en \(item.word).'\nAplicación: Usar '\(item.word)' ante '\(concept)' desarma el cliché del rival y te otorga el dominio inmediato del marco conversacional."
            }
            
        case 4:
            tierJustification = "Giro Lateral de Alto Valor (+4 PTS) — ¿Por qué destaca?: Es una respuesta muy buena porque introduce una metáfora táctica, antítesis o segunda acepción inesperada. Desarma la obviedad de '\(concept)' y aporta gran agilidad persuasiva para reencuadrar la situación a tu favor."
            if let customExample = item.usageExample, customExample.contains("—") && customExample.count > 30 {
                tierAdvice = customExample
            } else {
                tierAdvice = "Contexto: Reunión de toma de decisiones o debate.\n— '—Tenemos que resolver este asunto de \(concept) de la forma habitual.'\n— '—Si lo abordamos como un simple \(concept) caeremos en lo predecible; mirémoslo a través de \(item.word) para cambiar las reglas a nuestro favor.'\nAplicación: Reencuadra la conversación mostrando visión estratégica y agilidad mental."
            }
            
        case 3:
            tierJustification = "Giro Creativo Válido (+3 PTS) — Acierto y límite: Tiene de bueno que sale de la función física o utilitaria directa de '\(concept)' aportando una asociación visual o emocional interesante. Sin embargo, no es tan potente porque se apoya en un contraste poético predecible y no llega a quebrar el marco social ni a descolocar dialécticamente."
            if let customExample = item.usageExample, !customExample.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                tierAdvice = customExample
            } else if let alt = resolvedSuggestedWord {
                tierAdvice = "En lugar de '\(item.word)', prueba con \"\(alt.uppercased())\" (+4/+5 pts): conecta '\(concept)' con una tensión humana o giro inesperado que supere la asociación creativa habitual."
            } else {
                tierAdvice = "Para el concepto '\(concept)', conecta con tensiones humanas, paradojas o consecuencias inesperadas que superen la asociación de '\(item.word)'."
            }
            
        case 2:
            tierJustification = "Lógica Secundaria (+2 PTS) — ¿Por qué no es tan buena?: Aunque tiene relación con el entorno, partes o uso cotidiano de '\(concept)', se queda corta porque es una respuesta secundaria refleja que cualquier persona daría sin esfuerzo mental. Le falta distancia cognitiva, sorpresa y tensión lateral para ser una respuesta de impacto."
            if let customExample = item.usageExample, !customExample.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                tierAdvice = customExample
            } else if let alt = resolvedSuggestedWord {
                tierAdvice = "En lugar de '\(item.word)', prueba con \"\(alt.uppercased())\" (+4/+5 pts): rompe la respuesta refleja y expone qué intención oculta o dilema real esconde '\(concept)'."
            } else {
                tierAdvice = "Para romper el marco descriptivo de '\(concept)', explora qué dilemas o acuerdos tácitos esconde '\(concept)'."
            }
            
        default:
            tierJustification = "Literal / Obvia (+1 PT) — ¿Por qué no es tan buena?: Se limita a la definición de diccionario, sinónimo evidente o rasgo físico inmediato de '\(concept)'. Es una respuesta refleja de piloto automático sin ningún salto mental ni valor conversacional, manteniéndose en lo predecible."
            if let customExample = item.usageExample, !customExample.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                tierAdvice = customExample
            } else if let alt = resolvedSuggestedWord {
                tierAdvice = "En lugar de '\(item.word)', prueba con \"\(alt.uppercased())\" (+4/+5 pts): sal de la definición obvia de '\(concept)' y apunta al subtexto humano o al giro que sorprende en la conversación."
            } else {
                tierAdvice = "Sal de la definición literal de '\(concept)' y conecta con la psicología humana y el subtexto real que rodea a '\(concept)'."
            }
        }
        
        // Si es respuesta de puntaje bajo (< 4) y el texto de consejo aún no menciona la palabra recomendada, añadirla textualmente
        if item.score < 4, let alt = resolvedSuggestedWord, !alt.isEmpty {
            let lowerAdvice = tierAdvice.lowercased()
            if !lowerAdvice.contains(alt.lowercased()) {
                tierAdvice += "\n\nPrueba mejor con \"\(alt.uppercased())\" (+4/+5 pts) en lugar de '\(item.word)'."
            }
        }
        
        // Construir la explicación analítica limpia y única (sin duplicar párrafos ni sugerencias en la justificación)
        let explanationText: String
        let isGeneric = item.reason.isEmpty ||
            item.reason == "Lógica secundaria" ||
            item.reason == "Lógica secundaria predecible" ||
            item.reason == "Literal / Obvia" ||
            item.reason == "Creativa" ||
            item.reason == "Creativa con giro" ||
            item.reason == "Doble sentido"
        
        if !isGeneric {
            explanationText = item.reason.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            explanationText = tierJustification
        }
        
        let shitTest: (String, String)? = {
            if let q = item.shitTestQuestion, let r = item.shitTestResponse, !q.isEmpty, !r.isEmpty {
                return (q, r)
            }
            if item.score >= 4 {
                let st = generateShitTestExample(concept: concept, word: item.word)
                return (st.question, st.response)
            }
            return nil
        }()
        
        return AlternativeExplanation(
            word: item.word,
            concept: concept,
            score: item.score,
            category: item.scoreDescription,
            explanation: explanationText,
            usageExample: tierAdvice,
            shitTestQuestion: shitTest?.0,
            shitTestResponse: shitTest?.1,
            definition: item.definition ?? getBriefDefinition(for: item.word, concept: concept),
            suggestedAlternative: resolvedSuggestedWord,
            suggestedAlternativeExplanation: resolvedSuggestedExplanation
        )
    }
    
    // MARK: - Definición Breve y Contextualizada de Palabras
    private static let briefDefinitionDictionary: [String: String] = [
        "chispa": "Partícula encendida que salta de un cuerpo en combustión, o destello de ingenio y vivacidad en una persona.",
        "chisguete": "Chorro pequeño, repentino y delgado de algún líquido que sale con violencia.",
        "incendio": "Fuego descontrolado de grandes proporciones que abrasa y destruye lo que no está destinado a quemarse.",
        "ideas": "Representaciones mentales fruto del razonamiento, la imaginación o la concepción de planes.",
        "personalidad": "Conjunto distintivo de rasgos psicológicos, actitudes y hábitos que definen la identidad de un individuo.",
        "carisma": "Cualidad magnética natural para atraer, influir y despertar admiración o devoción en los demás.",
        "furia": "Ira desatada o agitación violenta de las emociones con pérdida temporal de moderación.",
        "detonante": "Factor, elemento o suceso desencadenante que provoca de inmediato un acontecimiento mayor o crisis.",
        "polvorín": "Lugar donde se guardan explosivos, o situación de alta tensión latente a punto de estallar ante el menor estímulo.",
        "fricción": "Roce continuo entre dos cuerpos, o choque y desacuerdo entre voluntades o intereses opuestos.",
        "combustión": "Reacción química violenta de oxidación acompañada de liberación de calor, luz y energía irreversible.",
        "apagón": "Interrupción repentina y total del suministro eléctrico o de la luz, generando indefensión o ceguera temporal.",
        "sello": "Marca de autenticidad, cierre de garantía o rasgo distintivo que identifica y valida algo.",
        "clausura": "Acto formal y legal de cierre, veto o prohibición de acceso o funcionamiento de un recinto o actividad.",
        "farsa": "Obra teatral breve de tono cómico y grotesco, o situación fingida montada para engañar y mantener las apariencias.",
        "máscara": "Pieza o fachada que cubre el rostro para no ser reconocido, o fingimiento que oculta las verdaderas intenciones.",
        "condena": "Sentencia que impone una pena por un delito, o reprobación social severa y pública hacia una conducta.",
        "cortocircuito": "Fallo de conexión eléctrica por contacto indebido, o interrupción brusca y caótica en la comunicación humana.",
        "precinto": "Ligadura sellada o banda de seguridad que clausura un espacio o mercancía para evitar su apertura.",
        "censura": "Intervención o supresión impuesta por una autoridad sobre contenidos, opiniones o información crítica.",
        "herencia": "Conjunto de bienes, derechos o rasgos biológicos y culturales transmitidos de una generación a otra.",
        "avalancha": "Gran masa de nieve, tierra o sucesos que se precipita ladera abajo de forma incontenible arrasando lo que encuentra.",
        "jaula": "Recinto cerrado con barrotes o rejas destinado a encerrar animales, o situación que priva de libertad a una persona.",
        "angustia": "Aflicción intensa, opresión emocional o temor difuso ante un peligro, pérdida o incertidumbre.",
        "naufragio": "Pérdida o hundimiento de una embarcación en el agua, o fracaso estrepitoso de un proyecto o plan vital.",
        "soberano": "Persona o entidad que ejerce autoridad suprema e independiente sin subordinación a otro poder.",
        "disculpa": "Expresión o razón con la que alguien pide perdón por una falta o intenta justificar un error cometido.",
        "limosna": "Dinero o ayuda material que se da por caridad a alguien necesitado, o concesión mínima otorgada con condescendencia.",
        "silencio": "Ausencia total de ruido o palabras, o negativa voluntaria a opinar o revelar algo.",
        "espejo": "Superficie pulida que refleja imágenes con fidelidad, o aquello que sirve como modelo o reflejo de la propia realidad.",
        "reloj": "Instrumento diseñado para medir y señalar el paso del tiempo en horas, minutos y segundos.",
        "promesa": "Compromiso expreso de hacer o cumplir algo en el futuro que genera expectativa y confianza en otro.",
        "secreto": "Información reservada que se mantiene oculta del conocimiento de los demás.",
        "traición": "Falta grave que quebranta la lealtad, confianza o fidelidad debida a una persona, grupo o causa.",
        "deuda": "Obligación económica o moral que alguien tiene de pagar, devolver o compensar algo recibido."
    ]
    
    public func getExactDictionaryDefinition(for word: String) -> String? {
        let w = word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return Self.briefDefinitionDictionary[w]
    }
    
    public func getBriefDefinition(for word: String, concept: String) -> String {
        let w = word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        
        if let direct = Self.briefDefinitionDictionary[w] {
            return direct
        }
        
        return "Término que denota un estado, acción o elemento con implicación directa en las dinámicas y consecuencias de '\(concept)'."
    }
}
