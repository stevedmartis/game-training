import Foundation

// MARK: - Modos de Juego
public enum GameMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case normal = "Normal"
    case speed = "Velocidad"
    case socialAmbiguity = "Ambigüedad Social"
    case alpha = "Alfa"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .normal: return "brain.head.profile"
        case .speed: return "bolt.fill"
        case .socialAmbiguity: return "theatermasks.fill"
        case .alpha: return "shield.lefthalf.filled"
        }
    }
    
    public var subtitle: String {
        switch self {
        case .normal: return "5 asociaciones libres. Evaluación estándar."
        case .speed: return "Menos de 60s. Premia ritmo y fluidez."
        case .socialAmbiguity: return "Asociaciones usables como respuesta social con giro."
        case .alpha: return "Cortas, firmes, sin justificar ni titubear."
        }
    }
}

// MARK: - Asociación Individual
public struct AssociationItem: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let word: String
    public let score: Int // 1 a 5
    public let reason: String
    public let usageExample: String?
    public let shitTestQuestion: String?
    public let shitTestResponse: String?
    public let definition: String?
    public let suggestedAlternative: String?
    public let suggestedAlternativeExplanation: String?
    
    public init(
        id: UUID = UUID(),
        word: String,
        score: Int,
        reason: String,
        usageExample: String? = nil,
        shitTestQuestion: String? = nil,
        shitTestResponse: String? = nil,
        definition: String? = nil,
        suggestedAlternative: String? = nil,
        suggestedAlternativeExplanation: String? = nil
    ) {
        self.id = id
        self.word = word
        self.score = min(max(score, 1), 5)
        self.reason = reason
        self.usageExample = usageExample
        self.shitTestQuestion = shitTestQuestion
        self.shitTestResponse = shitTestResponse
        self.definition = definition
        self.suggestedAlternative = suggestedAlternative
        self.suggestedAlternativeExplanation = suggestedAlternativeExplanation
    }
    
    enum CodingKeys: String, CodingKey {
        case id, word, score, reason, usageExample, shitTestQuestion, shitTestResponse, definition, suggestedAlternative, suggestedAlternativeExplanation
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.word = try container.decode(String.self, forKey: .word)
        let s = try container.decode(Int.self, forKey: .score)
        self.score = min(max(s, 1), 5)
        self.reason = try container.decodeIfPresent(String.self, forKey: .reason) ?? ""
        self.usageExample = try container.decodeIfPresent(String.self, forKey: .usageExample)
        self.shitTestQuestion = try container.decodeIfPresent(String.self, forKey: .shitTestQuestion)
        self.shitTestResponse = try container.decodeIfPresent(String.self, forKey: .shitTestResponse)
        self.definition = try container.decodeIfPresent(String.self, forKey: .definition)
        self.suggestedAlternative = try container.decodeIfPresent(String.self, forKey: .suggestedAlternative)
        self.suggestedAlternativeExplanation = try container.decodeIfPresent(String.self, forKey: .suggestedAlternativeExplanation)
    }
    
    public var scoreDescription: String {
        switch score {
        case 1: return "Obvia / Diccionario"
        case 2: return "Lógica secundaria"
        case 3: return "Creativa con giro"
        case 4: return "Lateral / Doble sentido"
        case 5: return "Humor / Respuesta Alfa"
        default: return ""
        }
    }
}

// MARK: - Consejo Práctico / Ejemplo para Mejorar el Estilo Asociativo
public struct PracticalTip: Codable, Sendable, Equatable {
    public let title: String
    public let detail: String
    public let example: String
    
    public init(title: String, detail: String, example: String) {
        self.title = title
        self.detail = detail
        self.example = example
    }
}

// MARK: - Perfil y Diagnóstico Cognitivo Global (Generado por IA)
public struct GlobalCognitiveProfile: Codable, Sendable, Equatable {
    public let title: String
    public let summary: String
    public let detailedAnalysis: String
    public let realWorldImpact: String
    public let nextStep: String
    public let practicalTips: [PracticalTip]
    
    public init(
        title: String,
        summary: String,
        detailedAnalysis: String,
        realWorldImpact: String = "",
        nextStep: String = "",
        practicalTips: [PracticalTip] = []
    ) {
        self.title = title
        self.summary = summary
        self.detailedAnalysis = detailedAnalysis
        self.realWorldImpact = realWorldImpact
        self.nextStep = nextStep
        self.practicalTips = practicalTips
    }
    
    private enum CodingKeys: String, CodingKey {
        case title, summary, detailedAnalysis, realWorldImpact, nextStep, practicalTips
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        title = try container.decode(String.self, forKey: .title)
        summary = try container.decode(String.self, forKey: .summary)
        detailedAnalysis = try container.decode(String.self, forKey: .detailedAnalysis)
        realWorldImpact = try container.decodeIfPresent(String.self, forKey: .realWorldImpact) ?? ""
        nextStep = try container.decodeIfPresent(String.self, forKey: .nextStep) ?? ""
        practicalTips = try container.decodeIfPresent([PracticalTip].self, forKey: .practicalTips) ?? []
    }
}

// MARK: - Resultado de la Ronda
public struct RoundResult: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let concept: String
    public let associations: [AssociationItem]
    public let bonusPoints: Int
    public let penaltyPoints: Int
    public let totalScore: Int // Techo ~30
    public let gradeOutOf10: Double
    public let feedbackSummary: String
    public let strongAlternatives: [String]
    public let explanations: [AlternativeExplanation]
    public let nextConcept: String
    public let xpEarned: Int
    public let durationSeconds: Double
    public let date: Date
    public let mode: GameMode
    public let isEvaluatedByAI: Bool
    public let userCognitiveTitle: String?
    public let titleReason: String?
    
    public init(
        id: UUID = UUID(),
        concept: String,
        associations: [AssociationItem],
        bonusPoints: Int = 0,
        penaltyPoints: Int = 0,
        totalScore: Int,
        gradeOutOf10: Double,
        feedbackSummary: String,
        strongAlternatives: [String],
        explanations: [AlternativeExplanation] = [],
        nextConcept: String,
        xpEarned: Int,
        durationSeconds: Double = 0,
        date: Date = Date(),
        mode: GameMode = .normal,
        isEvaluatedByAI: Bool = false,
        userCognitiveTitle: String? = nil,
        titleReason: String? = nil
    ) {
        self.id = id
        self.concept = concept
        self.associations = associations
        self.bonusPoints = bonusPoints
        self.penaltyPoints = penaltyPoints
        self.totalScore = totalScore
        self.gradeOutOf10 = gradeOutOf10
        self.feedbackSummary = feedbackSummary
        self.strongAlternatives = strongAlternatives
        self.explanations = explanations
        self.nextConcept = nextConcept
        self.xpEarned = xpEarned
        self.durationSeconds = durationSeconds
        self.date = date
        self.mode = mode
        self.isEvaluatedByAI = isEvaluatedByAI
        self.userCognitiveTitle = userCognitiveTitle
        self.titleReason = titleReason
    }
    
    public func explanation(for word: String) -> AlternativeExplanation? {
        if let found = explanations.first(where: {
            $0.word.caseInsensitiveCompare(word) == .orderedSame ||
            $0.word.lowercased().trimmingCharacters(in: .whitespaces) == word.lowercased().trimmingCharacters(in: .whitespaces)
        }) {
            return found
        }
        return LateralGameEngine.shared.getExplanation(for: word, concept: concept)
    }
}

// MARK: - Explicación de Palabras Recomendadas (+4 / +5 PTS) y Desafíos Sociales
public struct AlternativeExplanation: Identifiable, Codable, Sendable, Equatable {
    public var id: String { "\(concept)_\(word)" }
    public let word: String
    public let concept: String
    public let score: Int // 4 o 5 (o nota obtenida por el usuario)
    public let category: String // Ej: "Doble Sentido / Contraste", "Giro Cínico / Subtexto Social", etc.
    public let explanation: String
    public let usageExample: String
    public let shitTestQuestion: String?
    public let shitTestResponse: String?
    public let definition: String?
    public let suggestedAlternative: String?
    public let suggestedAlternativeExplanation: String?
    
    public init(
        word: String,
        concept: String,
        score: Int = 4,
        category: String,
        explanation: String,
        usageExample: String,
        shitTestQuestion: String? = nil,
        shitTestResponse: String? = nil,
        definition: String? = nil,
        suggestedAlternative: String? = nil,
        suggestedAlternativeExplanation: String? = nil
    ) {
        self.word = word
        self.concept = concept
        self.score = score
        self.category = category
        self.explanation = explanation
        self.usageExample = usageExample
        self.shitTestQuestion = shitTestQuestion
        self.shitTestResponse = shitTestResponse
        self.definition = definition
        self.suggestedAlternative = suggestedAlternative
        self.suggestedAlternativeExplanation = suggestedAlternativeExplanation
    }
    
    enum CodingKeys: String, CodingKey {
        case word, concept, score, category, explanation, usageExample, shitTestQuestion, shitTestResponse, definition, suggestedAlternative, suggestedAlternativeExplanation
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.word = try container.decode(String.self, forKey: .word)
        self.concept = try container.decode(String.self, forKey: .concept)
        self.score = try container.decodeIfPresent(Int.self, forKey: .score) ?? 4
        self.category = try container.decodeIfPresent(String.self, forKey: .category) ?? "Giro Lateral"
        self.explanation = try container.decodeIfPresent(String.self, forKey: .explanation) ?? ""
        self.usageExample = try container.decodeIfPresent(String.self, forKey: .usageExample) ?? ""
        self.shitTestQuestion = try container.decodeIfPresent(String.self, forKey: .shitTestQuestion)
        self.shitTestResponse = try container.decodeIfPresent(String.self, forKey: .shitTestResponse)
        self.definition = try container.decodeIfPresent(String.self, forKey: .definition)
        self.suggestedAlternative = try container.decodeIfPresent(String.self, forKey: .suggestedAlternative)
        self.suggestedAlternativeExplanation = try container.decodeIfPresent(String.self, forKey: .suggestedAlternativeExplanation)
    }
    
    /// Definición concisa y directa del término
    public var effectiveDefinition: String {
        if let def = definition?.trimmingCharacters(in: .whitespacesAndNewlines), !def.isEmpty {
            return def
        }
        return LateralGameEngine.shared.getBriefDefinition(for: word, concept: concept)
    }
    
    /// Desafío social y respuesta alfa efectiva (usa valores de IA o generador heurístico si es de alto puntaje)
    public var effectiveShitTest: (question: String, response: String)? {
        if let q = shitTestQuestion, let r = shitTestResponse,
           !q.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           !r.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return (q, r)
        }
        if score >= 4 {
            return LateralGameEngine.shared.generateShitTestExample(concept: concept, word: word)
        }
        return nil
    }
}

// MARK: - Modelo de Mundo de Entrenamiento
public struct GameWorld: Identifiable, Codable, Sendable, Equatable {
    public let id: Int
    public let worldNumber: Int
    public let name: String
    public let iconName: String
    public let themeColorHex: String
    public let description: String
    public let conceptPool: [String]
    
    public init(
        id: Int,
        worldNumber: Int,
        name: String,
        iconName: String,
        themeColorHex: String,
        description: String,
        conceptPool: [String]
    ) {
        self.id = id
        self.worldNumber = worldNumber
        self.name = name
        self.iconName = iconName
        self.themeColorHex = themeColorHex
        self.description = description
        self.conceptPool = conceptPool
    }
}

// MARK: - Modelo de Etapa del Roadmap
public struct RoadmapPhase: Identifiable, Codable, Sendable, Equatable {
    public let id: Int
    public let stageNumber: Int
    public let worldNumber: Int
    public let worldName: String
    public let title: String
    public let concept: String
    public let focusArea: String
    public let unlockedMinXP: Int
    
    public init(
        id: Int,
        stageNumber: Int,
        worldNumber: Int = 1,
        worldName: String = "Mundo 1",
        title: String,
        concept: String,
        focusArea: String,
        unlockedMinXP: Int = 0
    ) {
        self.id = id
        self.stageNumber = stageNumber
        self.worldNumber = worldNumber
        self.worldName = worldName
        self.title = title
        self.concept = concept
        self.focusArea = focusArea
        self.unlockedMinXP = unlockedMinXP
    }
}

// MARK: - Sistema de Rangos y XP
public enum RankTier: String, CaseIterable, Codable, Sendable {
    case hierro = "Hierro"
    case bronce = "Bronce"
    case plata = "Plata"
    case oro = "Oro"
    case platino = "Platino"
    case diamante = "Diamante"
    case maestro = "Maestro"
    
    public var colorHex: String {
        switch self {
        case .hierro: return "#8E8E93"
        case .bronce: return "#CD7F32"
        case .plata: return "#E5E5EA"
        case .oro: return "#FFD700"
        case .platino: return "#00E5FF"
        case .diamante: return "#7000FF"
        case .maestro: return "#FF3B30"
        }
    }
}

public struct UserRank: Codable, Sendable, Equatable {
    public let tier: RankTier
    public let division: Int // 1, 2, 3 (o 0 para Maestro)
    public let currentXP: Int
    public let nextRankXP: Int
    public let currentDivisionMinXP: Int
    
    public var title: String {
        if tier == .maestro {
            return "Maestro"
        }
        return "\(tier.rawValue) \(division)"
    }
    
    /// Título cognitivo fijo determinado por la división y rango del usuario en su progresión
    public var fixedCognitiveTitle: String {
        switch (tier, division) {
        case (.hierro, 1): return "INICIADO LATERAL"
        case (.hierro, 2): return "EXPLORADOR DE MATICES"
        case (.hierro, 3): return "RASTREADOR DE ASOCIACIONES"
            
        case (.bronce, 1): return "CONECTOR IMPROBABLE"
        case (.bronce, 2): return "TEJEDOR DE VÍNCULOS"
        case (.bronce, 3): return "ARTESANO DE ANALOGÍAS"
            
        case (.plata, 1): return "ARQUITECTO DE SUBTEXTO"
        case (.plata, 2): return "DESCIFRADOR CONCEPTUAL"
        case (.plata, 3): return "ESTILISTA SEMÁNTICO"
            
        case (.oro, 1): return "PENSADOR PARADÓJICO"
        case (.oro, 2): return "CARTÓGRAFO MENTAL"
        case (.oro, 3): return "ESTRATEGA DE AMBIGÜEDAD"
            
        case (.platino, 1): return "DISRUPTOR COGNITIVO"
        case (.platino, 2): return "DIALÉCTICO AVANZADO"
        case (.platino, 3): return "VIRTUOSO DE SÍNTESIS"
            
        case (.diamante, 1): return "ESTRATEGA MENTAL ALFA"
        case (.diamante, 2): return "SINTETIZADOR SUPREMO"
        case (.diamante, 3): return "MAESTRO DE PERSPECTIVAS"
            
        case (.maestro, _): return "MENTE MAESTRA ABSOLUTA"
        default: return "INICIADO LATERAL"
        }
    }
    
    /// Descripción arquetípica del patrón mental de este rango y división
    public var rankDescription: String {
        switch (tier, division) {
        case (.hierro, 1): return "Entrenando la flexibilidad mental básica y rompiendo la inercia lineal."
        case (.hierro, 2): return "Explorando matices sensoriales y contextuales en conceptos cotidianos."
        case (.hierro, 3): return "Rastreando asociaciones indirectas con mayor agilidad de respuesta."
            
        case (.bronce, 1): return "Conectando ideas lejanas con justificaciones sólidas y sin lugares comunes."
        case (.bronce, 2): return "Tejiendo redes conceptuales ricas que cruzan dominios semánticos opuestos."
        case (.bronce, 3): return "Artesano de analogías inesperadas y metáforas estructurales."
            
        case (.plata, 1): return "Decodificando el subtexto y las capas implícitas de cada estímulo."
        case (.plata, 2): return "Descifrando la esencia abstracta de los conceptos con precisión quirúrgica."
        case (.plata, 3): return "Estilo semántico sofisticado, asociando con elegancia y economía de lenguaje."
            
        case (.oro, 1): return "Dominando la paradoja y las asociaciones que desafían la lógica convencional."
        case (.oro, 2): return "Mapeando ramificaciones complejas a velocidad instantánea."
        case (.oro, 3): return "Operando con soltura en la ambigüedad y la multiplicidad de significados."
            
        case (.platino, 1): return "Pensamiento disruptivo de élite: asociaciones que sorprenden por su originalidad."
        case (.platino, 2): return "Capacidad dialéctica de reconciliar polos conceptuales contrarios."
        case (.platino, 3): return "Virtuoso de la síntesis conceptual de alta densidad semántica."
            
        case (.diamante, 1): return "Estratega mental de primer orden: agilidad extrema y vocabulario implacable."
        case (.diamante, 2): return "Síntesis cognitiva superior en tiempo récord bajo presión."
        case (.diamante, 3): return "Maestría total en la multiplicidad de ángulos y asociaciones profundas."
            
        case (.maestro, _): return "Cúspide de la cognición lateral: agilidad mental, audacia e intuición absoluta."
        default: return "Entrenamiento continuo de agilidad mental y pensamiento lateral."
        }
    }
    
    public var progress: Double {
        guard tier != .maestro else { return 1.0 }
        let range = Double(nextRankXP - currentDivisionMinXP)
        guard range > 0 else { return 1.0 }
        let currentInRange = Double(currentXP - currentDivisionMinXP)
        return min(max(currentInRange / range, 0.0), 1.0)
    }
    
    public static func calculate(from xp: Int) -> UserRank {
        // Tramos de XP exactos del documento de especificación
        let brackets: [(tier: RankTier, div: Int, minXP: Int, maxXP: Int)] = [
            (.hierro, 1, 0, 400),
            (.hierro, 2, 400, 800),
            (.hierro, 3, 800, 1200),
            (.bronce, 1, 1200, 1800),
            (.bronce, 2, 1800, 2400),
            (.bronce, 3, 2400, 3100),
            (.plata, 1, 3100, 3900),
            (.plata, 2, 3900, 4800),
            (.plata, 3, 4800, 5800),
            (.oro, 1, 5800, 7000),
            (.oro, 2, 7000, 8400),
            (.oro, 3, 8400, 10000),
            (.platino, 1, 10000, 12000),
            (.platino, 2, 12000, 14500),
            (.platino, 3, 14500, 17500),
            (.diamante, 1, 17500, 21000),
            (.diamante, 2, 21000, 25000),
            (.diamante, 3, 25000, 30000)
        ]
        
        if xp >= 30000 {
            return UserRank(
                tier: .maestro,
                division: 0,
                currentXP: xp,
                nextRankXP: 30000,
                currentDivisionMinXP: 30000
            )
        }
        
        for bracket in brackets {
            if xp >= bracket.minXP && xp < bracket.maxXP {
                return UserRank(
                    tier: bracket.tier,
                    division: bracket.div,
                    currentXP: xp,
                    nextRankXP: bracket.maxXP,
                    currentDivisionMinXP: bracket.minXP
                )
            }
        }
        
        return UserRank(tier: .hierro, division: 1, currentXP: xp, nextRankXP: 400, currentDivisionMinXP: 0)
    }
}
