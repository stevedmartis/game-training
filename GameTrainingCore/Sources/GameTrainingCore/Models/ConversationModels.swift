import Foundation

// MARK: - Modos de conversación con Arriane

public enum ConversationMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case libre
    case retos
    case presion

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .libre: return "Fractal"
        case .retos: return "Retos"
        case .presion: return "Presión"
        }
    }

    public var badge: String {
        switch self {
        case .libre: return "CHARLA IMPREVISTA"
        case .retos: return "TEST DE CONGRUENCIA"
        case .presion: return "MARCO BAJO DEMANDA"
        }
    }

    public var subtitle: String {
        switch self {
        case .libre:
            return "Conversación abierta y saltos de tema. Arriane abre hilos, hace callbacks y suelta retos suaves."
        case .retos:
            return "Sparring juguetón: evasivas, preguntas con doble fondo y pequeños tests para entrenar tu soltura."
        case .presion:
            return "Arriane se muestra más seca y exigente. Menos halagos, más calma y dirección por tu parte."
        }
    }

    public var iconName: String {
        switch self {
        case .libre: return "arrow.triangle.branch"
        case .retos: return "theatermasks.fill"
        case .presion: return "flame.fill"
        }
    }

    public var recommendedDifficulty: ConversationDifficulty {
        switch self {
        case .libre: return .desafiante
        case .retos: return .desafiante
        case .presion: return .exigente
        }
    }
}

// MARK: - Nivel de dificultad

public enum ConversationDifficulty: Int, CaseIterable, Identifiable, Codable, Sendable {
    case calida = 1
    case desafiante = 2
    case exigente = 3

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .calida: return "Cálida"
        case .desafiante: return "Desafiante"
        case .exigente: return "Exigente"
        }
    }

    public var shortTitle: String {
        "Nivel \(rawValue) · \(title)"
    }

    public var subtitle: String {
        switch self {
        case .calida:
            return "Complicidad alta y retos ocasionales. Ideal para calentar."
        case .desafiante:
            return "Retos frecuentes, humor seco y cambios de tema. El equilibrio recomendado."
        case .exigente:
            return "Poca validación, respuestas ambiguas y presión elegante."
        }
    }

    public var iconName: String {
        switch self {
        case .calida: return "sun.max.fill"
        case .desafiante: return "bolt.fill"
        case .exigente: return "snowflake"
        }
    }
}

// MARK: - Personalización de la sesión (energía, escenario y registro)

public enum ArrianeEnergy: String, CaseIterable, Identifiable, Codable, Sendable {
    case calidaJuguetona
    case ironicaEsceptica
    case friaSelectiva
    case caoticaCreativa

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .calidaJuguetona: return "Cálida juguetona"
        case .ironicaEsceptica: return "Irónica escéptica"
        case .friaSelectiva: return "Fría selectiva"
        case .caoticaCreativa: return "Caótica creativa"
        }
    }

    public var shortTitle: String {
        switch self {
        case .calidaJuguetona: return "Cálida"
        case .ironicaEsceptica: return "Irónica"
        case .friaSelectiva: return "Fría"
        case .caoticaCreativa: return "Caótica"
        }
    }

    public var subtitle: String {
        switch self {
        case .calidaJuguetona:
            return "Cómplice, sonriente y juguetona. Reta con cariño y celebra los aciertos con guasa."
        case .ironicaEsceptica:
            return "Ingeniosa y directa. Humor seco, ceja levantada y poca paciencia con respuestas de manual."
        case .friaSelectiva:
            return "Serena y selectiva. Habla poco, elige mucho y no regala validación."
        case .caoticaCreativa:
            return "Imprevisible y creativa. Saltos de tema, asociaciones raras y ocurrencias con gancho."
        }
    }

    public var iconName: String {
        switch self {
        case .calidaJuguetona: return "sun.max.fill"
        case .ironicaEsceptica: return "theatermasks.fill"
        case .friaSelectiva: return "moon.stars.fill"
        case .caoticaCreativa: return "sparkles"
        }
    }

    public var promptRules: String {
        switch self {
        case .calidaJuguetona:
            return "Energía cálida y juguetona: complicidad alta, sonrisa en la voz, retos con cariño y reconocimiento breve cuando el usuario lo hace bien. Sin volverte complaciente."
        case .ironicaEsceptica:
            return "Energía irónica y escéptica: humor seco, ceja levantada, respuestas con retranca y poca paciencia con lo que suene a manual o a intento de impresionar. Siempre juguetón y respetuoso, nunca cortante ni humillante; cuando algo te convence, lo admites con claridad y calidez."
        case .friaSelectiva:
            return "Energía fría y selectiva: hablas poco, eliges mucho, no regalas validación ni risas fáciles. Tu sequedad es elegancia y criterio, nunca desprecio, grosería ni maltrato; si algo te gusta de verdad, lo dejas ver con calma."
        case .caoticaCreativa:
            return "Energía caótica y creativa: asociaciones inesperadas, cambios de tema divertidos, exageraciones y ocurrencias. Mantén la conversación impredecible sin volverte incoherente."
        }
    }
}

public enum ConversationScenario: String, CaseIterable, Identifiable, Codable, Sendable {
    case temaLibre
    case cafeteria
    case evento
    case barra
    case llamada

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .temaLibre: return "Tema libre"
        case .cafeteria: return "Cafetería"
        case .evento: return "Evento"
        case .barra: return "Barra"
        case .llamada: return "Llamada"
        }
    }

    public var iconName: String {
        switch self {
        case .temaLibre: return "bubble.left.and.bubble.right.fill"
        case .cafeteria: return "cup.and.saucer.fill"
        case .evento: return "party.popper.fill"
        case .barra: return "wineglass.fill"
        case .llamada: return "phone.fill"
        }
    }

    public var promptContext: String {
        switch self {
        case .temaLibre:
            return "Conversación libre, sin escenario físico concreto. Tú y el usuario estáis charlando sin prisa."
        case .cafeteria:
            return "Escenario imaginario: estáis en una cafetería, sentados frente a frente, con un café de por medio. Es una charla relajada pero con chispa."
        case .evento:
            return "Escenario imaginario: estáis en un evento o fiesta donde apenas conocéis a nadie. Hay música de fondo y conversación social; tú eres selectiva con la gente."
        case .barra:
            return "Escenario imaginario: coincidís en la barra de un bar esperando vuestra bebida. Es una conversación breve, espontánea y con chispa."
        case .llamada:
            return "Escenario imaginario: es una llamada espontánea. No os veis; el tono es cercano, directo y un poco inesperado."
        }
    }

    public var openingLine: String? {
        switch self {
        case .temaLibre: return nil
        case .cafeteria:
            return "Vale, estoy delante de ti con un café y sin mucha paciencia para charla de ascensor. ¿Qué me cuentas?"
        case .evento:
            return "No conozco a casi nadie de este evento y tú pareces menos aburrido que el resto. ¿A qué te dedicas cuando no estás aquí?"
        case .barra:
            return "Estoy esperando mi bebida y tú has llegado justo a tiempo para hacerme la espera más entretenida. ¿Qué te trae por aquí?"
        case .llamada:
            return "Me alegra que hayas cogido el teléfono. ¿Estás en un buen momento o te pillo a mitad de algo?"
        }
    }
}

public enum ConversationRegister: String, CaseIterable, Identifiable, Codable, Sendable {
    case espana
    case neutroLatino
    case coloquialJoven

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .espana: return "España"
        case .neutroLatino: return "Neutro latino"
        case .coloquialJoven: return "Coloquial joven"
        }
    }

    public var iconName: String {
        switch self {
        case .espana: return "globe.europe.africa.fill"
        case .neutroLatino: return "globe.americas.fill"
        case .coloquialJoven: return "text.bubble.fill"
        }
    }

    public var promptRules: String {
        switch self {
        case .espana:
            return "Registro español de España neutro y actual (tuteo, expresiones naturales como 'vale', 'vaya', 'a ver'). Sin exagerar modismos ni acento caricaturesco."
        case .neutroLatino:
            return """
            Registro español neutro latinoamericano con matiz chileno muy sutil, sin caricatura ni estereotipos. Usa tuteo (nunca vosotros, os, vuestro ni voseo), vocabulario amplio y comprensible en todo Latinoamérica. Deja como mucho algún rasgo chileno suave y ocasional ('acá', 'más bien', 'qué bueno', entonación tranquila), sin jerga cerrada ni muletillas como 'po', 'cachai' o 'weón'. PROHIBIDO el léxico de España: 'vale', 'vaya', 'tío/tía', 'guay', 'mola', 'flipar', 'en plan', 'chaval', 'menudo/menuda/menudos/menudas', 'a ver' como muletilla, 'coger', 'ordenador', 'móvil', 'vosotros', 'vuestro'. Suena cercana, natural y neutra, nunca como un chileno estereotipado.
            """
        case .coloquialJoven:
            return "Registro coloquial juvenil: tuteo, expresiones actuales y desenfadadas, alguna muletilla natural ('en plan', 'tío/tía' con moderación, 'flipas'), sin abusar de jerga ni sonar forzada."
        }
    }

    /// Código BCP-47 con el que se condiciona el acento de la voz de Gemini Live.
    /// Gemini Live no ofrece un código regional de Chile; `es-US` es el código oficial
    /// de español latinoamericano/estadounidense y evita el acento de España.
    public var liveLanguageCode: String {
        switch self {
        case .espana, .coloquialJoven: return "es-ES"
        case .neutroLatino: return "es-US"
        }
    }

    /// Texto breve para la UI que explica el acento de la voz asociado al registro.
    public var voiceAccentHint: String {
        switch self {
        case .espana:
            return "Voz con acento de España (es-ES)."
        case .neutroLatino:
            return "Voz latinoamericana (es-US), léxico neutro con matiz chileno sutil."
        case .coloquialJoven:
            return "Voz con acento de España (es-ES) y registro juvenil."
        }
    }

    /// True si el registro debe sonar latinoamericano y no de España.
    public var isLatinAmerican: Bool {
        self == .neutroLatino
    }

    /// Locales candidatos para el reconocimiento de voz local (se elige el primero
    /// disponible en el dispositivo). Neutro latino prioriza variantes latinoamericanas.
    public var speechLocaleIdentifiers: [String] {
        switch self {
        case .neutroLatino:
            return ["es-US", "es-MX", "es-419", "es-CL", "es-ES"]
        case .espana, .coloquialJoven:
            return ["es-ES", "es-US", "es-MX"]
        }
    }
}

// MARK: - Entrada de la sesión

public enum ConversationInputMode: String, Codable, Sendable {
    case voz
    case texto

    public var title: String {
        switch self {
        case .voz: return "Voz en vivo"
        case .texto: return "Texto con voz"
        }
    }

    public var subtitle: String {
        switch self {
        case .voz: return "Habla con Arriane en tiempo real con Gemini Live. Puedes interrumpirla."
        case .texto: return "Escribe y Arriane te responde con voz. Ideal si no hay micrófono o conexión Live."
        }
    }

    public var iconName: String {
        switch self {
        case .voz: return "waveform.and.mic"
        case .texto: return "keyboard.fill"
        }
    }
}

// MARK: - Mensajes

public enum ConversationSpeaker: String, Codable, Sendable {
    case user
    case arriane
}

public struct ConversationMessage: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let speaker: ConversationSpeaker
    public let text: String
    public let date: Date
    public let isInterrupted: Bool

    public init(
        id: UUID = UUID(),
        speaker: ConversationSpeaker,
        text: String,
        date: Date = Date(),
        isInterrupted: Bool = false
    ) {
        self.id = id
        self.speaker = speaker
        self.text = text
        self.date = date
        self.isInterrupted = isInterrupted
    }
}

// MARK: - Debrief de la sesión

public struct ConversationSkillScore: Identifiable, Codable, Sendable, Equatable {
    public let key: String
    public let title: String
    public let iconName: String
    /// Puntuación de 0.0 a 5.0
    public let score: Double
    public let note: String

    public var id: String { key }

    public init(key: String, title: String, iconName: String, score: Double, note: String) {
        self.key = key
        self.title = title
        self.iconName = iconName
        self.score = min(max(score, 0), 5)
        self.note = note
    }

    public var normalized: Double {
        min(max(score / 5.0, 0), 1)
    }
}

public enum ConversationTestVerdict: String, Codable, Sendable {
    case superado
    case aceptable
    case titubeo
    case sinRespuesta

    public var title: String {
        switch self {
        case .superado: return "Superado"
        case .aceptable: return "Aceptable"
        case .titubeo: return "Titubeo"
        case .sinRespuesta: return "Sin respuesta"
        }
    }

    public var iconName: String {
        switch self {
        case .superado: return "checkmark.seal.fill"
        case .aceptable: return "checkmark.circle.fill"
        case .titubeo: return "exclamationmark.triangle.fill"
        case .sinRespuesta: return "minus.circle.fill"
        }
    }

    public var isPositive: Bool {
        self == .superado || self == .aceptable
    }
}

public struct ConversationTestEvent: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let question: String
    public let response: String?
    public let verdict: ConversationTestVerdict
    public let note: String
    /// Ejemplo de respuesta asertiva y juguetona que habría funcionado mejor.
    public let suggestedResponse: String?

    public init(
        id: UUID = UUID(),
        question: String,
        response: String?,
        verdict: ConversationTestVerdict,
        note: String,
        suggestedResponse: String? = nil
    ) {
        self.id = id
        self.question = question
        self.response = response
        self.verdict = verdict
        self.note = note
        self.suggestedResponse = suggestedResponse
    }
}

// MARK: - Evaluación turno a turno

public enum ConversationTurnVerdict: String, Codable, Sendable {
    case solida
    case correcta
    case mejorable
    case sinRespuesta

    public var title: String {
        switch self {
        case .solida: return "Sólida"
        case .correcta: return "Correcta"
        case .mejorable: return "Mejorable"
        case .sinRespuesta: return "Sin respuesta"
        }
    }

    public var iconName: String {
        switch self {
        case .solida: return "star.circle.fill"
        case .correcta: return "checkmark.circle.fill"
        case .mejorable: return "arrow.up.right.circle.fill"
        case .sinRespuesta: return "minus.circle.fill"
        }
    }

    public var isPositive: Bool {
        self == .solida || self == .correcta
    }
}

public struct ConversationTurnEvaluation: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    /// Número de intervención del usuario dentro de la sesión (1-based).
    public let index: Int
    /// Lo último que dijo Arriane antes de esta intervención.
    public let prompt: String?
    public let response: String
    public let verdict: ConversationTurnVerdict
    public let note: String
    public let suggestedResponse: String?

    public init(
        id: UUID = UUID(),
        index: Int,
        prompt: String?,
        response: String,
        verdict: ConversationTurnVerdict,
        note: String,
        suggestedResponse: String? = nil
    ) {
        self.id = id
        self.index = index
        self.prompt = prompt
        self.response = response
        self.verdict = verdict
        self.note = note
        self.suggestedResponse = suggestedResponse
    }
}

// MARK: - Evaluación de apertura (primer y segundo abridor)

/// Evalúa específicamente cómo abrió el usuario la conversación: el primer mensaje
/// (idealmente situacional, absurdo o juguetón, con humor y gancho) y el segundo
/// abridor (que quite validación, sea algo ambiguo o devuelva juego y mantenga viva
/// la conversación en vez de convertirla en interrogatorio).
public struct ConversationOpenerEvaluation: Codable, Sendable, Equatable {
    public let opener: String
    public let openerVerdict: ConversationTurnVerdict
    public let openerNote: String
    public let openerSuggestion: String?
    public let secondOpener: String?
    public let secondOpenerVerdict: ConversationTurnVerdict?
    public let secondOpenerNote: String?
    public let secondOpenerSuggestion: String?

    public init(
        opener: String,
        openerVerdict: ConversationTurnVerdict,
        openerNote: String,
        openerSuggestion: String? = nil,
        secondOpener: String? = nil,
        secondOpenerVerdict: ConversationTurnVerdict? = nil,
        secondOpenerNote: String? = nil,
        secondOpenerSuggestion: String? = nil
    ) {
        self.opener = opener
        self.openerVerdict = openerVerdict
        self.openerNote = openerNote
        self.openerSuggestion = openerSuggestion
        self.secondOpener = secondOpener
        self.secondOpenerVerdict = secondOpenerVerdict
        self.secondOpenerNote = secondOpenerNote
        self.secondOpenerSuggestion = secondOpenerSuggestion
    }
}

public struct ConversationDebrief: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let headline: String
    public let summary: String
    /// Nota global de 0 a 100
    public let scoreOutOf100: Int
    public let skills: [ConversationSkillScore]
    public let tests: [ConversationTestEvent]
    /// Evaluación de cada intervención del usuario, no solo de los retos destacados.
    public let turnEvaluations: [ConversationTurnEvaluation]
    public let strengths: [String]
    public let improvements: [String]
    public let exercise: String
    public let strongestLine: String?
    public let generatedByAI: Bool
    /// Chispa, conexión y etapa de la relación al cerrar la sesión.
    public let relationship: RelationshipMeters?
    /// Resultado del nivel de historia: si avanzó, por qué no y siguiente objetivo.
    public let storyOutcome: StoryOutcome?
    /// Evaluación específica del primer y segundo abridor (humor, gancho, validación).
    public let openerEvaluation: ConversationOpenerEvaluation?
    /// Motivo breve cuando el informe se generó con el respaldo local (sin clave,
    /// cuota agotada, timeout, JSON inválido...). Se muestra en el debrief y se copia.
    public let analysisNotice: String?
    /// 2 o 3 abridores cortos, graciosos y situacionales recomendados para el avatar
    /// y su contexto, pensados para provocar risa sin resultar hirientes.
    public let suggestedOpeners: [String]

    public init(
        id: UUID = UUID(),
        headline: String,
        summary: String,
        scoreOutOf100: Int,
        skills: [ConversationSkillScore],
        tests: [ConversationTestEvent],
        turnEvaluations: [ConversationTurnEvaluation] = [],
        strengths: [String],
        improvements: [String],
        exercise: String,
        strongestLine: String? = nil,
        generatedByAI: Bool = false,
        relationship: RelationshipMeters? = nil,
        storyOutcome: StoryOutcome? = nil,
        openerEvaluation: ConversationOpenerEvaluation? = nil,
        analysisNotice: String? = nil,
        suggestedOpeners: [String] = []
    ) {
        self.id = id
        self.headline = headline
        self.summary = summary
        self.scoreOutOf100 = min(max(scoreOutOf100, 0), 100)
        self.skills = skills
        self.tests = tests
        self.turnEvaluations = turnEvaluations
        self.strengths = strengths
        self.improvements = improvements
        self.exercise = exercise
        self.strongestLine = strongestLine
        self.generatedByAI = generatedByAI
        self.relationship = relationship
        self.storyOutcome = storyOutcome
        self.openerEvaluation = openerEvaluation
        self.analysisNotice = analysisNotice
        self.suggestedOpeners = Array(suggestedOpeners.prefix(3))
    }

    /// Copia el debrief cambiando solo el aviso de respaldo local (por ejemplo,
    /// al reintentar el análisis con IA y volver a caer al evaluador local).
    public func withAnalysisNotice(_ notice: String?) -> ConversationDebrief {
        ConversationDebrief(
            id: id,
            headline: headline,
            summary: summary,
            scoreOutOf100: scoreOutOf100,
            skills: skills,
            tests: tests,
            turnEvaluations: turnEvaluations,
            strengths: strengths,
            improvements: improvements,
            exercise: exercise,
            strongestLine: strongestLine,
            generatedByAI: generatedByAI,
            relationship: relationship,
            storyOutcome: storyOutcome,
            openerEvaluation: openerEvaluation,
            analysisNotice: notice,
            suggestedOpeners: suggestedOpeners
        )
    }

    private enum CodingKeys: String, CodingKey {
        case id, headline, summary, scoreOutOf100, skills, tests, turnEvaluations
        case strengths, improvements, exercise, strongestLine, generatedByAI, relationship
        case storyOutcome, openerEvaluation, analysisNotice, suggestedOpeners
    }

    /// Decodificación tolerante: las sesiones guardadas antes de existir la lectura
    /// turno a turno siguen cargando sin perder datos.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        headline = try container.decode(String.self, forKey: .headline)
        summary = try container.decode(String.self, forKey: .summary)
        scoreOutOf100 = min(max(try container.decode(Int.self, forKey: .scoreOutOf100), 0), 100)
        skills = try container.decode([ConversationSkillScore].self, forKey: .skills)
        tests = try container.decode([ConversationTestEvent].self, forKey: .tests)
        turnEvaluations = try container.decodeIfPresent([ConversationTurnEvaluation].self, forKey: .turnEvaluations) ?? []
        strengths = try container.decode([String].self, forKey: .strengths)
        improvements = try container.decode([String].self, forKey: .improvements)
        exercise = try container.decode(String.self, forKey: .exercise)
        strongestLine = try container.decodeIfPresent(String.self, forKey: .strongestLine)
        generatedByAI = try container.decode(Bool.self, forKey: .generatedByAI)
        relationship = try container.decodeIfPresent(RelationshipMeters.self, forKey: .relationship)
        storyOutcome = try container.decodeIfPresent(StoryOutcome.self, forKey: .storyOutcome)
        openerEvaluation = try container.decodeIfPresent(ConversationOpenerEvaluation.self, forKey: .openerEvaluation)
        analysisNotice = try container.decodeIfPresent(String.self, forKey: .analysisNotice)
        suggestedOpeners = Array((try container.decodeIfPresent([String].self, forKey: .suggestedOpeners) ?? []).prefix(3))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(headline, forKey: .headline)
        try container.encode(summary, forKey: .summary)
        try container.encode(scoreOutOf100, forKey: .scoreOutOf100)
        try container.encode(skills, forKey: .skills)
        try container.encode(tests, forKey: .tests)
        try container.encode(turnEvaluations, forKey: .turnEvaluations)
        try container.encode(strengths, forKey: .strengths)
        try container.encode(improvements, forKey: .improvements)
        try container.encode(exercise, forKey: .exercise)
        try container.encodeIfPresent(strongestLine, forKey: .strongestLine)
        try container.encode(generatedByAI, forKey: .generatedByAI)
        try container.encodeIfPresent(relationship, forKey: .relationship)
        try container.encodeIfPresent(storyOutcome, forKey: .storyOutcome)
        try container.encodeIfPresent(openerEvaluation, forKey: .openerEvaluation)
        try container.encodeIfPresent(analysisNotice, forKey: .analysisNotice)
        try container.encode(suggestedOpeners, forKey: .suggestedOpeners)
    }

    /// Nota sobre 10 con un decimal
    public var gradeOutOf10: Double {
        (Double(scoreOutOf100) / 10.0 * 10).rounded() / 10
    }

    public var gradeText: String {
        String(format: "%.1f", gradeOutOf10)
    }

    public var passedTestsCount: Int {
        tests.filter { $0.verdict == .superado || $0.verdict == .aceptable }.count
    }

    public var unansweredTestsCount: Int {
        tests.filter { $0.verdict == .sinRespuesta }.count
    }

    public var turnVerdictCounts: [ConversationTurnVerdict: Int] {
        Dictionary(grouping: turnEvaluations, by: \.verdict).mapValues(\.count)
    }
}

// MARK: - Registro de sesión

public struct ConversationSessionRecord: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let date: Date
    public let mode: ConversationMode
    public let difficulty: ConversationDifficulty
    public let durationSeconds: Double
    public let messages: [ConversationMessage]
    public let debrief: ConversationDebrief
    public let engineSource: String
    public let xpEarned: Int
    /// Historia a la que pertenece la sesión (nil en sesiones antiguas).
    public let arcID: UUID?
    /// Avatar con el que se mantuvo la sesión. Las sesiones antiguas sin campo se
    /// migran automáticamente a Arriane.
    public let avatarID: String
    /// Snapshot del avatar al cerrar la sesión. Permite recuperar encuentros
    /// efímeros de un lugar aunque su cast ya no exista en memoria.
    public let avatarSnapshot: AvatarProfile?
    /// Lugar donde ocurrió la sesión (solo encuentros de lugar y contactos).
    public let locationID: String?

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        mode: ConversationMode,
        difficulty: ConversationDifficulty,
        durationSeconds: Double,
        messages: [ConversationMessage],
        debrief: ConversationDebrief,
        engineSource: String,
        xpEarned: Int = 0,
        arcID: UUID? = nil,
        avatarID: String = AvatarCatalog.arrianeID,
        avatarSnapshot: AvatarProfile? = nil,
        locationID: String? = nil
    ) {
        self.id = id
        self.date = date
        self.mode = mode
        self.difficulty = difficulty
        self.durationSeconds = durationSeconds
        self.messages = messages
        self.debrief = debrief
        self.engineSource = engineSource
        self.xpEarned = xpEarned
        self.arcID = arcID
        self.avatarID = avatarID
        self.avatarSnapshot = avatarSnapshot
        self.locationID = locationID ?? avatarSnapshot?.locationID
    }

    private enum CodingKeys: String, CodingKey {
        case id, date, mode, difficulty, durationSeconds, messages, debrief
        case engineSource, xpEarned, arcID, avatarID, avatarSnapshot, locationID
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        date = try container.decode(Date.self, forKey: .date)
        mode = try container.decode(ConversationMode.self, forKey: .mode)
        difficulty = try container.decode(ConversationDifficulty.self, forKey: .difficulty)
        durationSeconds = try container.decode(Double.self, forKey: .durationSeconds)
        messages = try container.decode([ConversationMessage].self, forKey: .messages)
        debrief = try container.decode(ConversationDebrief.self, forKey: .debrief)
        engineSource = try container.decode(String.self, forKey: .engineSource)
        xpEarned = try container.decodeIfPresent(Int.self, forKey: .xpEarned) ?? 0
        arcID = try container.decodeIfPresent(UUID.self, forKey: .arcID)
        let storedAvatarID = try container.decodeIfPresent(String.self, forKey: .avatarID)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        avatarID = (storedAvatarID?.isEmpty == false ? storedAvatarID : nil) ?? AvatarCatalog.arrianeID
        let snapshot = try container.decodeIfPresent(AvatarProfile.self, forKey: .avatarSnapshot)
        avatarSnapshot = snapshot
        let storedLocation = try container.decodeIfPresent(String.self, forKey: .locationID)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        locationID = (storedLocation?.isEmpty == false ? storedLocation : nil) ?? snapshot?.locationID
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(date, forKey: .date)
        try container.encode(mode, forKey: .mode)
        try container.encode(difficulty, forKey: .difficulty)
        try container.encode(durationSeconds, forKey: .durationSeconds)
        try container.encode(messages, forKey: .messages)
        try container.encode(debrief, forKey: .debrief)
        try container.encode(engineSource, forKey: .engineSource)
        try container.encode(xpEarned, forKey: .xpEarned)
        try container.encodeIfPresent(arcID, forKey: .arcID)
        try container.encode(avatarID, forKey: .avatarID)
        try container.encodeIfPresent(avatarSnapshot, forKey: .avatarSnapshot)
        try container.encodeIfPresent(locationID, forKey: .locationID)
    }

    public var userTurnCount: Int {
        messages.filter { $0.speaker == .user }.count
    }
}

// MARK: - Estadísticas agregadas

public struct ConversationStats: Codable, Sendable, Equatable {
    public let totalSessions: Int
    public let averageScore: Int
    public let bestScore: Int
    public let totalMinutes: Int
    public let testsPassed: Int
    public let testsTotal: Int
    public let lastSessionDate: Date?

    public init(
        totalSessions: Int = 0,
        averageScore: Int = 0,
        bestScore: Int = 0,
        totalMinutes: Int = 0,
        testsPassed: Int = 0,
        testsTotal: Int = 0,
        lastSessionDate: Date? = nil
    ) {
        self.totalSessions = totalSessions
        self.averageScore = averageScore
        self.bestScore = bestScore
        self.totalMinutes = totalMinutes
        self.testsPassed = testsPassed
        self.testsTotal = testsTotal
        self.lastSessionDate = lastSessionDate
    }

    public static let empty = ConversationStats()

    public var averageGradeOutOf10: Double? {
        guard totalSessions > 0 else { return nil }
        return (Double(averageScore) / 10.0 * 10).rounded() / 10
    }
}

// MARK: - Memoria compacta entre sesiones

public struct ArrianeMemory: Codable, Sendable, Equatable {
    public var userName: String?
    public var topics: [String]
    public var totalSessions: Int
    public var lastMode: ConversationMode?
    public var updatedAt: Date?
    /// Historia persistente con Arriane: etapa, medidores, hechos y bromas internas.
    public var relationship: RelationshipProfile?

    public init(
        userName: String? = nil,
        topics: [String] = [],
        totalSessions: Int = 0,
        lastMode: ConversationMode? = nil,
        updatedAt: Date? = nil,
        relationship: RelationshipProfile? = nil
    ) {
        self.userName = userName
        self.topics = topics
        self.totalSessions = totalSessions
        self.lastMode = lastMode
        self.updatedAt = updatedAt
        self.relationship = relationship
    }

    public static let empty = ArrianeMemory()
}

// MARK: - Presentación del debrief (sesión nueva o historial)

public struct DebriefPresentation: Identifiable, Sendable {
    public let id: UUID
    public let debrief: ConversationDebrief
    public let transcript: [ConversationMessage]
    public let mode: ConversationMode
    public let difficulty: ConversationDifficulty
    public let sourceLabel: String
    public let date: Date
    public let durationSeconds: Double
    public let xpEarned: Int
    public let avatarID: String
    public let avatarSnapshot: AvatarProfile?
    public let locationID: String?

    public init(
        id: UUID = UUID(),
        debrief: ConversationDebrief,
        transcript: [ConversationMessage],
        mode: ConversationMode,
        difficulty: ConversationDifficulty,
        sourceLabel: String,
        date: Date,
        durationSeconds: Double = 0,
        xpEarned: Int = 0,
        avatarID: String = AvatarCatalog.arrianeID,
        avatarSnapshot: AvatarProfile? = nil,
        locationID: String? = nil
    ) {
        self.id = id
        self.debrief = debrief
        self.transcript = transcript
        self.mode = mode
        self.difficulty = difficulty
        self.sourceLabel = sourceLabel
        self.date = date
        self.durationSeconds = durationSeconds
        self.xpEarned = xpEarned
        self.avatarID = avatarID
        self.avatarSnapshot = avatarSnapshot
        self.locationID = locationID ?? avatarSnapshot?.locationID
    }

    public init(record: ConversationSessionRecord) {
        self.init(
            id: record.id,
            debrief: record.debrief,
            transcript: record.messages,
            mode: record.mode,
            difficulty: record.difficulty,
            sourceLabel: record.engineSource,
            date: record.date,
            durationSeconds: record.durationSeconds,
            xpEarned: record.xpEarned,
            avatarID: record.avatarID,
            avatarSnapshot: record.avatarSnapshot,
            locationID: record.locationID
        )
    }
}
