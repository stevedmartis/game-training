import Foundation

/// Etapas de la historia con Arriane. La historia empieza siempre en persona
/// (`primerEncuentro`), luego sigue por Instagram y WhatsApp, y termina al
/// concretar una cita (`encuentro`). La etapa se guarda entre sesiones.
public enum RelationshipStage: String, Codable, CaseIterable, Sendable {
    case primerEncuentro
    case instagram
    case whatsapp
    case encuentro

    public var title: String {
        switch self {
        case .primerEncuentro: return "Primer encuentro · en persona"
        case .instagram: return "Instagram · primer chat"
        case .whatsapp: return "WhatsApp · confianza y flirteo"
        case .encuentro: return "Encuentro · cita presencial"
        }
    }

    public var shortTitle: String {
        switch self {
        case .primerEncuentro: return "Encuentro"
        case .instagram: return "Instagram"
        case .whatsapp: return "WhatsApp"
        case .encuentro: return "Cita"
        }
    }

    public var icon: String {
        switch self {
        case .primerEncuentro: return "figure.wave.circle.fill"
        case .instagram: return "camera.circle.fill"
        case .whatsapp: return "message.circle.fill"
        case .encuentro: return "cup.and.saucer.fill"
        }
    }

    public var next: RelationshipStage? {
        switch self {
        case .primerEncuentro: return .instagram
        case .instagram: return .whatsapp
        case .whatsapp: return .encuentro
        case .encuentro: return nil
        }
    }

    /// Objetivo narrativo de la etapa, en positivo y sin lenguaje de videojuego.
    public var goal: String {
        switch self {
        case .primerEncuentro: return "Conseguir su Instagram"
        case .instagram: return "Pasar a WhatsApp"
        case .whatsapp: return "Concretar una cita"
        case .encuentro: return "Historia completada: seguir charlando en modo libre"
        }
    }

    /// Objetivo en minúscula inicial salvo nombres propios (para frases).
    public var goalInline: String {
        switch self {
        case .primerEncuentro: return "conseguir su Instagram"
        case .instagram: return "pasar a WhatsApp"
        case .whatsapp: return "concretar una cita"
        case .encuentro: return "seguir charlando en modo libre"
        }
    }

    public var stepName: String {
        switch self {
        case .primerEncuentro: return "su Instagram"
        case .instagram: return "su WhatsApp"
        case .whatsapp: return "una cita concreta"
        case .encuentro: return "seguir charlando"
        }
    }

    public var isCompleted: Bool { self == .encuentro }

    /// Umbrales orientativos de Arriane por nivel. Se calibran con sesiones reales.
    public var minSpark: Int {
        switch self {
        case .primerEncuentro: return 55
        case .instagram: return 60
        case .whatsapp: return 65
        case .encuentro: return 0
        }
    }

    public var minConnection: Int {
        switch self {
        case .primerEncuentro: return 45
        case .instagram: return 55
        case .whatsapp: return 60
        case .encuentro: return 0
        }
    }

    public var minUserTurns: Int {
        switch self {
        case .primerEncuentro: return 5
        case .instagram: return 5
        case .whatsapp: return 6
        case .encuentro: return 0
        }
    }
}

/// Dos barras ocultas que explican por qué Arriane acepta o frena un avance:
/// Chispa (calma, humor, juego lateral) y Conexión (temas reales, anécdotas, escucha).
public struct RelationshipMeters: Codable, Sendable, Equatable {
    public var spark: Int
    public var connection: Int
    public var stage: RelationshipStage

    public init(spark: Int, connection: Int, stage: RelationshipStage = .primerEncuentro) {
        self.spark = min(max(spark, 0), 100)
        self.connection = min(max(connection, 0), 100)
        self.stage = stage
    }

    public var canEscalate: Bool {
        stage.next != nil && spark >= stage.minSpark && connection >= stage.minConnection
    }

    public var lacksComfort: Bool {
        stage.next != nil && spark >= stage.minSpark && connection < stage.minConnection
    }

    public var lacksSpark: Bool {
        stage.next != nil && connection >= stage.minConnection && spark < stage.minSpark
    }

    public var statusTitle: String {
        if stage.isCompleted {
            return "Cita confirmada"
        }
        if canEscalate {
            switch stage {
            case .primerEncuentro: return "Listo para pedir su Instagram"
            case .instagram: return "Listo para WhatsApp"
            case .whatsapp: return "Listo para el encuentro"
            case .encuentro: return "Cita confirmada"
            }
        }
        if lacksComfort {
            return "Hay chispa, falta confianza"
        }
        if lacksSpark {
            return "Conexión real, falta chispa"
        }
        if spark == 0 && connection == 0 {
            return stage == .primerEncuentro ? "Sin empezar" : "Conociéndose"
        }
        if spark < 35 && connection < 35 {
            return stage == .primerEncuentro ? "Recién conociéndose" : "Conociéndose"
        }
        return "Conociéndose"
    }

    /// Texto orientativo del estado. Usa un sujeto neutro para no fijar el
    /// nombre de Arriane cuando el avatar activo es otro.
    public var statusSummary: String {
        statusSummary(avatarName: nil)
    }

    public func statusSummary(avatarName: String?) -> String {
        if stage.isCompleted {
            return "La historia ya llegó al encuentro. Practica fluidez larga, humor presencial y silencios cómodos."
        }
        let goal = stage.goalInline
        let spark = "\(self.spark)/100"
        let connection = "\(self.connection)/100"
        let subject = avatarName?.isEmpty == false ? (avatarName ?? "Ella") : "Ella"
        if self.spark == 0 && self.connection == 0 {
            return "Todavía no han hablado: todo en 0. Abre tú la conversación en la escena actual y proponle \(goal) cuando haya confianza."
        }
        if canEscalate {
            switch stage {
            case .whatsapp:
                return "Tienes chispa y conexión suficientes: si propones una cita concreta (día, lugar o plan) y un detalle claro, \(subject) puede aceptar."
            default:
                return "Tienes chispa y conexión suficientes: si propones \(goal) con naturalidad y un detalle concreto, \(subject) puede aceptar."
            }
        }
        if lacksComfort {
            return "Le gusta tu juego (chispa \(spark)), pero la conexión aún es baja (\(connection)). Cuenta algo real de ti y pregunta por lo suyo antes de proponer \(goal)."
        }
        if lacksSpark {
            return "Ya hay temas y confianza (conexión \(connection)), pero falta chispa y juego (\(spark)). Añade una suposición juguetona o devuélvele la pregunta con picardía antes de proponer \(goal)."
        }
        return "Aún se están conociendo (chispa \(spark), conexión \(connection)). Alterna juego con temas reales y anécdotas propias antes de proponer \(goal)."
    }
}

/// Lectura experta de si la interacción ya justifica aceptar la propuesta de
/// avance. Combina los medidores (Chispa y Conexión), la puntuación turno a
/// turno del usuario y la inversión del avatar.
public struct ProposalReadiness: Sendable, Equatable {
    /// Índice de interés 0...100: 40 % Chispa, 35 % Conexión, 25 % calidad de
    /// los turnos del usuario, con un pequeño bonus por inversión del avatar.
    public let interestScore: Int
    /// Proporción de turnos del usuario con veredicto positivo (sólida/correcta).
    public let positiveTurnRatio: Double
    public let positiveTurns: Int
    public let totalTurns: Int
    /// Inversión del avatar 0...100: pregunta, comparte datos propios o se implica.
    public let avatarInvestment: Int
    /// El avatar ya dio un sí o un compromiso claro en esta charla.
    public let avatarAlreadyAcceptedPlan: Bool
    /// Regla de la primera propuesta coherente: con interacción positiva e
    /// interés suficiente se acepta sin fricción añadida.
    public let canAccept: Bool

    public init(
        interestScore: Int,
        positiveTurnRatio: Double,
        positiveTurns: Int,
        totalTurns: Int,
        avatarInvestment: Int,
        avatarAlreadyAcceptedPlan: Bool,
        canAccept: Bool
    ) {
        self.interestScore = interestScore
        self.positiveTurnRatio = positiveTurnRatio
        self.positiveTurns = positiveTurns
        self.totalTurns = totalTurns
        self.avatarInvestment = avatarInvestment
        self.avatarAlreadyAcceptedPlan = avatarAlreadyAcceptedPlan
        self.canAccept = canAccept
    }
}

/// Resultado legible de una sesión frente al nivel de historia: si se superó,
/// por qué no, y cuál es el siguiente objetivo.
public struct StoryOutcome: Codable, Sendable, Equatable {
    public let stageBefore: RelationshipStage
    public let stageAfter: RelationshipStage
    public let advanced: Bool
    public let title: String
    public let message: String
    public let nextGoal: String?

    public init(
        stageBefore: RelationshipStage,
        stageAfter: RelationshipStage,
        advanced: Bool,
        title: String,
        message: String,
        nextGoal: String?
    ) {
        self.stageBefore = stageBefore
        self.stageAfter = stageAfter
        self.advanced = advanced
        self.title = title
        self.message = message
        self.nextGoal = nextGoal
    }

    public var isStoryCompleted: Bool { stageAfter == .encuentro }
}

/// Escena de apertura de un nivel. El usuario habla primero: la app muestra el
/// contexto y la carnada, y Arriane espera sin lanzar saludo inicial.
public struct StoryScene: Sendable, Equatable {
    public let stage: RelationshipStage
    public let title: String
    public let context: String
    public let objective: String
    public let bait: String?
    public let instruction: String
    public let placeholder: String

    public init(
        stage: RelationshipStage,
        title: String,
        context: String,
        objective: String,
        bait: String?,
        instruction: String,
        placeholder: String
    ) {
        self.stage = stage
        self.title = title
        self.context = context
        self.objective = objective
        self.bait = bait
        self.instruction = instruction
        self.placeholder = placeholder
    }
}

/// Perfil persistente de la historia con Arriane: etapa, medidores, hechos,
/// bromas internas, resúmenes de sesiones, pendientes y acuerdos.
/// Se inyecta compacto en el prompt de la siguiente sesión.
public struct RelationshipProfile: Codable, Sendable, Equatable {
    public var avatarID: String
    public var arcID: UUID
    public var stage: RelationshipStage
    public var spark: Int
    public var connection: Int
    public var userFacts: [String]
    public var arrianeFacts: [String]
    public var insideJokes: [String]
    public var lastClosureReason: String?
    public var updatedAt: Date?
    public var sessionRecaps: [String]
    public var openThreads: [String]
    public var agreedNextStep: String?
    public var attemptsPerStage: [String: Int]
    public var completedAt: Date?

    public init(
        avatarID: String = "arriane",
        arcID: UUID = UUID(),
        stage: RelationshipStage = .primerEncuentro,
        spark: Int = 0,
        connection: Int = 0,
        userFacts: [String] = [],
        arrianeFacts: [String] = [],
        insideJokes: [String] = [],
        lastClosureReason: String? = nil,
        updatedAt: Date? = nil,
        sessionRecaps: [String] = [],
        openThreads: [String] = [],
        agreedNextStep: String? = nil,
        attemptsPerStage: [String: Int] = [:],
        completedAt: Date? = nil
    ) {
        self.avatarID = avatarID
        self.arcID = arcID
        self.stage = stage
        self.spark = min(max(spark, 0), 100)
        self.connection = min(max(connection, 0), 100)
        self.userFacts = userFacts
        self.arrianeFacts = arrianeFacts
        self.insideJokes = insideJokes
        self.lastClosureReason = lastClosureReason
        self.updatedAt = updatedAt
        self.sessionRecaps = sessionRecaps
        self.openThreads = openThreads
        self.agreedNextStep = agreedNextStep
        self.attemptsPerStage = attemptsPerStage
        self.completedAt = completedAt
    }

    private enum CodingKeys: String, CodingKey {
        case avatarID, arcID, stage, spark, connection, userFacts, arrianeFacts
        case insideJokes, lastClosureReason, updatedAt, sessionRecaps, openThreads
        case agreedNextStep, attemptsPerStage, completedAt
    }

    /// Decodificación tolerante para perfiles guardados antes de existir
    /// `arcID`, resúmenes, pendientes, intentos o `completedAt`.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        avatarID = try container.decodeIfPresent(String.self, forKey: .avatarID) ?? "arriane"
        arcID = try container.decodeIfPresent(UUID.self, forKey: .arcID) ?? UUID()
        stage = try container.decodeIfPresent(RelationshipStage.self, forKey: .stage) ?? .primerEncuentro
        spark = min(max(try container.decodeIfPresent(Int.self, forKey: .spark) ?? 0, 0), 100)
        connection = min(max(try container.decodeIfPresent(Int.self, forKey: .connection) ?? 0, 0), 100)
        userFacts = try container.decodeIfPresent([String].self, forKey: .userFacts) ?? []
        arrianeFacts = try container.decodeIfPresent([String].self, forKey: .arrianeFacts) ?? []
        insideJokes = try container.decodeIfPresent([String].self, forKey: .insideJokes) ?? []
        lastClosureReason = try container.decodeIfPresent(String.self, forKey: .lastClosureReason)
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
        sessionRecaps = try container.decodeIfPresent([String].self, forKey: .sessionRecaps) ?? []
        openThreads = try container.decodeIfPresent([String].self, forKey: .openThreads) ?? []
        agreedNextStep = try container.decodeIfPresent(String.self, forKey: .agreedNextStep)
        attemptsPerStage = try container.decodeIfPresent([String: Int].self, forKey: .attemptsPerStage) ?? [:]
        completedAt = try container.decodeIfPresent(Date.self, forKey: .completedAt)
    }

    public var meters: RelationshipMeters {
        RelationshipMeters(spark: spark, connection: connection, stage: stage)
    }

    public var isStoryCompleted: Bool { stage.isCompleted }

    /// Historia recién creada (primer encuentro o reinicio): Arriane no sabe nada del usuario.
    public var isFreshStart: Bool {
        stage == .primerEncuentro
            && sessionRecaps.isEmpty
            && userFacts.isEmpty
            && arrianeFacts.isEmpty
            && insideJokes.isEmpty
            && agreedNextStep == nil
            && (lastClosureReason ?? "").isEmpty
    }

    /// Líneas compactas para inyectar en el prompt sin pegar toda la transcripción.
    public var promptLines: [String] {
        var lines: [String] = []
        lines.append("etapa actual: \(stage.title)")
        lines.append("objetivo de esta etapa: \(stage.goal)")
        lines.append("chispa \(spark)/100, conexión \(connection)/100")
        if !sessionRecaps.isEmpty {
            lines.append("resumen de charlas anteriores: \(sessionRecaps.joined(separator: " | "))")
        }
        if let agreedNextStep, !agreedNextStep.isEmpty {
            lines.append("lo que quedaron: \(agreedNextStep)")
        }
        if !openThreads.isEmpty {
            lines.append("hilos abiertos o pendientes: \(openThreads.joined(separator: "; "))")
        }
        if !userFacts.isEmpty {
            lines.append("hechos que sabes del usuario: \(userFacts.joined(separator: "; "))")
        }
        if !arrianeFacts.isEmpty {
            lines.append("cosas que tú has contado: \(arrianeFacts.joined(separator: "; "))")
        }
        if !insideJokes.isEmpty {
            lines.append("bromas internas y callbacks activos: \(insideJokes.joined(separator: "; "))")
        }
        if let lastClosureReason, !lastClosureReason.isEmpty {
            lines.append("último cierre: \(lastClosureReason)")
        }
        return lines
    }
}

/// Evaluación interna de la última propuesta de avance de una sesión.
public struct StoryProposalEvaluation: Sendable, Equatable {
    public let stageBefore: RelationshipStage
    public let stageAfter: RelationshipStage
    public let proposalText: String?
    public let isCorrectStep: Bool
    public let isConcrete: Bool
    public let enoughTurns: Bool
    public let replyText: String?
    public let replyInterrupted: Bool
    public let accepted: Bool
    public let rejected: Bool
    public let proposalIndex: Int?
    public let replyIndex: Int?

    public init(
        stageBefore: RelationshipStage,
        stageAfter: RelationshipStage,
        proposalText: String?,
        isCorrectStep: Bool,
        isConcrete: Bool,
        enoughTurns: Bool,
        replyText: String?,
        replyInterrupted: Bool,
        accepted: Bool,
        rejected: Bool,
        proposalIndex: Int? = nil,
        replyIndex: Int? = nil
    ) {
        self.stageBefore = stageBefore
        self.stageAfter = stageAfter
        self.proposalText = proposalText
        self.isCorrectStep = isCorrectStep
        self.isConcrete = isConcrete
        self.enoughTurns = enoughTurns
        self.replyText = replyText
        self.replyInterrupted = replyInterrupted
        self.accepted = accepted
        self.rejected = rejected
        self.proposalIndex = proposalIndex
        self.replyIndex = replyIndex
    }
}

/// Calcula Chispa, Conexión, la etapa y la memoria narrativa a partir de la
/// transcripción y del perfil previo. Es la autoridad local de la historia:
/// la IA del debrief no puede contradecir el avance calculado aquí.
public enum RelationshipMeterEngine {

    private static let anecdoteMarkers: [String] = [
        "ayer", "el otro dia", "una vez", "me paso", "recuerdo", "cuando era",
        "hace poco", "la semana pasada", "resulta que", "me acuerdo", "hace anos",
        "el finde", "este verano", "salte", "hice", "estuve", "fui ", "viaje"
    ]

    private static let disclosureMarkers: [String] = [
        "me gusta", "me encanta", "me fascina", "prefiero", "soy ", "trabajo",
        "estudio", "vivo", "mi ", "mis ", "tengo ", "hago ", "proyecto", "sueno",
        "paracaid", "moto", "wheelie", "cafe", "viaje", "musica"
    ]

    private static let jokeMarkers: [String] = [
        "cafe doble", "leche de avena", "solo si te lo ganas", "te lo ganas",
        "wheelie", "paracaidas", "paracaid", "tik profesional", "agendar", "martes",
        "secuestro", "outfit", "testigo", "zona de confort"
    ]

    private static let instagramMarkers: [String] = [
        "instagram", "insta", "ig", "te sigo", "seguirte", "sigueme", "nos seguimos",
        "mi ig", "tu ig", "te agrego a insta", "pasame tu insta", "pasame tu instagram",
        "tu insta"
    ]

    private static let whatsAppMarkers: [String] = [
        "whatsapp", "wsp", "wasap", "wasapp", "tu numero", "pasame tu numero",
        "te paso mi numero", "te doy mi numero", "mi numero", "telefono", "tu tel",
        "te paso mi wsp", "pasame tu wsp", "te mando mi numero"
    ]

    private static let dateMarkers: [String] = [
        "cita", "salir", "salimos", "vernos", "nos vemos", "encontrarnos", "encontranos",
        "quedamos", "te invito", "invitarte", "te paso a buscar", "pasar a buscar",
        "te recojo", "te busco", "tomar algo", "tomamos algo", "tomarnos algo",
        "vemos hoy", "verte hoy", "verte manana", "un cafe", "cafe juntos", "cenar", "ir al cine"
    ]

    // Frases que por sí solas son una invitación concreta. Se comparan por
    // palabras completas y por cláusula: "un café" dicho como ejemplo o
    // cumplido no es una propuesta de cita.
    private static let strongDateProposalPhrases: [String] = [
        "salimos", "salgamos",
        "salir contigo", "salir conmigo", "salir juntos", "salir juntas", "salir los dos",
        "quieres salir", "te gustaria salir", "te parece salir", "podemos salir",
        "vamos a salir", "te animas a salir", "te sumas a salir",
        "salir un dia", "salir algun dia", "salir esta semana", "salir el finde",
        "salir el fin de semana", "salir manana", "salir hoy",
        "nos vemos", "vernos", "encontrarnos", "nos encontramos", "encontranos",
        "quedamos",
        "te invito", "invitarte", "te paso a buscar", "pasar a buscar",
        "te recojo", "te busco", "te voy a buscar", "paso por ti",
        "tomamos un cafe", "tomar un cafe", "cafe juntos", "un cafe juntos",
        "vamos por un cafe", "vamos a tomar un cafe",
        "tomamos algo", "tomar algo", "tomarnos algo", "vamos a tomar algo",
        "vamos por algo",
        "cenamos", "vamos a cenar", "comemos", "vamos a comer",
        "cenar contigo", "cenar juntos", "comer juntos",
        "vamos al cine", "vamos a ir al cine",
        "cita contigo", "cita conmigo", "nuestra cita", "una cita juntos",
        "una cita los dos", "tenemos una cita", "tengamos una cita",
        "agendar una cita", "agendamos una cita", "concertar una cita",
        "concretar una cita", "me das una cita", "te propongo una cita",
        "te invito a una cita"
    ]

    /// Actividades que solo cuentan como propuesta de cita si la cláusula trae
    /// una marca de invitación ("¿vamos...?", "te parece...", "contigo"...).
    /// Así "me gusta salir a caminar" o "café negro" no disparan una cita.
    private static let genericDateActivities: [String] = [
        "cita", "un cafe", "tomar cafe", "tomamos cafe", "tomar algo", "tomamos algo",
        "tomarnos algo", "salir", "salir a caminar", "caminar", "pasear",
        "cenar", "comer", "ir al cine", "al cine", "cine", "helado", "cerveza",
        "concierto", "bar", "restaurante", "feria", "tomar una cerveza",
        "tomamos una cerveza", "ir por un cafe", "vamos por un cafe",
        "hacer algo", "hacemos algo"
    ]

    private static let dateInvitationCues: [String] = [
        "vamos", "podemos", "quieres", "te parece", "te gustaria", "te animas",
        "te sumas", "te apetece", "aceptas", "me invitas", "me das", "hacemos",
        "tomamos", "cenamos", "comemos", "salgamos", "salimos", "te invito",
        "invitarte", "quiero invitarte", "me gustaria invitarte", "te espero",
        "contigo", "conmigo", "juntos", "juntas", "los dos", "las dos",
        "te propongo", "y si", "que tal si", "por que no", "te animas a"
    ]

    private static let pastNarrativeMarkers: [String] = [
        "ayer", "anoche", "anteayer", "la semana pasada", "el otro dia", "hace",
        "una vez", "solia", "soliamos", "el finde pasado", "el mes pasado",
        "el ano pasado", "cuando era"
    ]

    private static let vaguePlanMarkers: [String] = [
        "algun dia", "algun momento", "cuando quieras", "cuando puedas",
        "un dia de estos", "ya veremos", "si se da", "en algun momento", "alguna vez"
    ]

    private static let dayOrPlaceMarkers: [String] = [
        "lunes", "martes", "miercoles", "jueves", "viernes", "sabado", "domingo",
        "hoy", "manana", "pasado manana", "este finde", "el finde", "fin de semana",
        "a las ", "a la una", "a las dos", "a las tres", "a las cuatro", "a las cinco",
        "a las seis", "a las siete", "a las ocho", "a las nueve", "mediodia", "esta noche",
        "esta tarde", "cafeteria", "cafe ", " bar ", "plaza", "cine", "restaurante",
        "helado", "cerveza", "parque", "feria", "mi casa", "tu casa"
    ]

    /// Afirmaciones o entregas explícitas que cuentan como aceptación del avance.
    /// Se comparan por palabras/frases completas (nunca por subcadenas: "va " dentro
    /// de "te va a costar" no es un sí). No incluye "cita" ni "va" sueltos.
    private static let acceptanceMarkers: [String] = [
        "dale", "de una", "me parece", "te paso", "te mando", "te doy",
        "te espero", "nos vemos", "quedamos", "acepto", "trato", "trato hecho",
        "hecho", "anotado", "ahi estare", "te veo", "me apunto", "me animo",
        "claro", "obvio", "listo", "perfecto", "sale", "de acuerdo",
        "por supuesto", "encantada", "con gusto", "me sumo", "me late",
        "cuenta conmigo", "sip", "sii", "ok", "okay",
        "claro que si", "obvio que si", "por supuesto que si", "si dale",
        "te sigo", "sigueme", "te sigo en instagram", "te paso mi instagram",
        "te doy mi instagram", "mi instagram es", "mi insta es",
        "te paso mi whatsapp", "te doy mi whatsapp", "te mando mi whatsapp",
        "mi whatsapp es", "te paso mi numero", "te doy mi numero",
        "te mando mi numero", "mi numero es", "agregame", "escribeme",
        "te escribo", "nos vemos ahi", "te espero ahi", "ahi nos vemos",
        "quedamos el", "quedamos a las", "hecho entonces",
        "buscame", "mi usuario es", "mi usuario", "te comparto", "te dejo mi"
    ]

    /// Frases que frenan, condicionan o evaden el avance. Si aparece cualquiera,
    /// la respuesta NO cuenta como aceptación aunque incluya un "dale" o un "va".
    private static let rejectionMarkers: [String] = [
        "todavia", "todavia no", "aun no", "primero", "antes de",
        "conocerte", "sin conocerte", "conocernos", "no tan rapido", "muy rapido",
        "mejor otro", "otro dia", "mejor despues", "no puedo",
        "prefiero", "mas adelante", "despacio", "sin prisa",
        "ni loca", "ni ahi", "ni de lejos", "ni en suenos", "no me des ese",
        "falta", "te falta", "falta mucho", "todavia falta", "con calma",
        "te va a costar", "va a costar", "cuesta bastante", "te lo ganas",
        "te lo tienes que ganar", "te lo tienes que currar", "para ganartelo",
        "te daria", "te daria el premio", "si mostraras", "si te lo ganas",
        "si me lo ganas", "por ahora", "sin atajos", "seguir intentandolo",
        "sigue intentandolo", "depende", "quizas", "a lo mejor", "espera",
        "no es tan facil", "no tan facil", "tampoco", "no gracias",
        "me lo pensaria", "me lo pensare", "me lo tengo que pensar",
        "me lo voy a pensar", "dejame pensarlo", "lo dudo", "dudo", "no creo",
        "no me convence", "no me parece", "no estoy listo", "no estoy lista",
        "no estoy seguro", "no estoy segura", "no me interesa", "no estoy interesada",
        "no me animo", "no me apunto", "no me sumo", "no me late", "no acepto",
        "no quiero", "no esta hecho", "claro que no", "para nada", "ni hablar",
        "no sale", "no va", "solo si", "si me prometes", "si prometes",
        "con la condicion", "a condicion de", "por ahora no", "por ahora te toca",
        "ni lo suenes", "te costara", "ganartelo", "ganartela",
        "cuando quieras", "cuando pueda", "algun dia",
        "alguna vez", "un dia de estos", "ya veremos", "si se da"
    ]

    // MARK: - Cálculo de medidores

    public static func meters(
        messages: [ConversationMessage],
        stage: RelationshipStage = .primerEncuentro,
        previous: RelationshipProfile? = nil
    ) -> RelationshipMeters {
        let userMessages = messages.filter {
            $0.speaker == .user && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        guard !userMessages.isEmpty else {
            return RelationshipMeters(spark: 0, connection: 0, stage: stage)
        }

        // Chispa / marco: calma, humor, juego lateral y preguntas que devuelven el foco.
        var spark = 40
        let playful = userMessages.filter {
            ConversationHeuristics.containsHumor($0.text) || ConversationHeuristics.isPlayfulLateral($0.text)
        }.count
        spark += min(28, playful * 7)
        let focusQuestions = userMessages.filter { ConversationHeuristics.turnsFocusWithQuestion($0.text) }.count
        spark += min(18, focusQuestions * 6)
        let hardHits = userMessages.filter { ConversationHeuristics.containsHardValidation($0.text) }.count
        spark -= min(30, hardHits * 12)
        let softHits = userMessages.filter {
            ConversationHeuristics.containsSoftValidation($0.text) && !ConversationHeuristics.isPlayfulLateral($0.text)
        }.count
        spark -= min(12, softHits * 3)
        let longHits = userMessages.filter { ConversationHeuristics.wordCount($0.text) > 35 }.count
        spark -= min(10, longHits * 5)
        if userMessages.count >= 3 { spark += 5 }
        spark = clamp(spark)

        // Conexión / comodidad: temas reales, anécdotas, autorrevelación y escucha.
        let userFolded = userMessages.map { ConversationHeuristics.fold($0.text) }
        let combined = userFolded.joined(separator: " ")
        let tokens = Set(combined.split { $0.isWhitespace || $0.isPunctuation }.map(String.init))
        let topics = ConversationHeuristics.topicKeywords.filter { tokens.contains($0) }
        var connection = 18
        connection += min(30, topics.count * 8)
        let anecdoteHits = userMessages.filter {
            ConversationHeuristics.containsAny(ConversationHeuristics.fold($0.text), markers: anecdoteMarkers)
        }.count
        connection += min(30, anecdoteHits * 14)
        let disclosureHits = userMessages.filter {
            ConversationHeuristics.containsAny(ConversationHeuristics.fold($0.text), markers: disclosureMarkers)
        }.count
        connection += min(20, disclosureHits * 3)
        connection += min(12, focusQuestions * 4)
        connection += min(10, repeatedTopicCount(userMessages: userMessages, topics: topics + ["moto", "paracaid", "proyecto", "cafe"]) * 5)
        if mirrorRatio(userMessages) > 0.5 { connection -= 10 }
        if userMessages.count < 3 { connection = min(connection, 35) }
        connection = clamp(connection)

        // La confianza ganada en sesiones anteriores no se borra de golpe: se
        // conserva un piso del 60 % del perfil previo.
        if let previous {
            spark = max(spark, Int((Double(previous.spark) * 0.6).rounded()))
            connection = max(connection, Int((Double(previous.connection) * 0.6).rounded()))
        }

        return RelationshipMeters(spark: clamp(spark), connection: clamp(connection), stage: stage)
    }

    // MARK: - Índice de interés y regla de la primera propuesta coherente

    /// Calcula si la interacción ya justifica aceptar el avance. La regla
    /// psicológica es acumulativa: cuenta la calidad de cada mensaje del usuario
    /// (sólida/correcta/mejorable), la Chispa, la Conexión y la inversión del
    /// avatar. Con interacción claramente positiva e interés suficiente, la
    /// primera propuesta coherente se acepta; el freno se reserva para propuestas
    /// fuera de etapa, vagas, demasiado pronto o con interés realmente bajo.
    public static func proposalReadiness(
        messages: [ConversationMessage],
        stage: RelationshipStage,
        previous: RelationshipProfile? = nil
    ) -> ProposalReadiness {
        let meters = meters(messages: messages, stage: stage, previous: previous)
        let turns = LocalConversationDebriefer.turnEvaluations(from: messages)
        let totalTurns = turns.count
        let positiveTurns = turns.filter { $0.verdict.isPositive }.count
        let positiveRatio = totalTurns > 0 ? Double(positiveTurns) / Double(totalTurns) : 0
        let quality: Double
        if turns.isEmpty {
            quality = 0
        } else {
            let sum = turns.reduce(0.0) { partial, turn in
                switch turn.verdict {
                case .solida: return partial + 1.0
                case .correcta: return partial + 0.75
                case .mejorable: return partial + 0.25
                case .sinRespuesta: return partial
                }
            }
            quality = sum / Double(turns.count) * 100.0
        }
        let investment = avatarInvestment(messages: messages)
        let acceptedPlan = avatarAlreadyAcceptedPlan(messages: messages)
        let base = Double(meters.spark) * 0.40
            + Double(meters.connection) * 0.35
            + quality * 0.25
        let interestScore = clamp(Int((base + Double(investment) * 0.06).rounded()))

        let softConnection = max(0, stage.minConnection - 10)
        let positiveOverride = interestScore >= 60
            && meters.spark >= stage.minSpark
            && meters.connection >= softConnection
            && positiveRatio >= 0.6
            && (positiveTurns >= min(4, max(1, stage.minUserTurns)) || investment >= 40)
        // Si el avatar ya dio un sí o un compromiso claro en la charla, no se
        // hace la difícil con el siguiente paso coherente.
        let planOverride = acceptedPlan
            && meters.spark >= 45
            && meters.connection >= 25
            && positiveRatio >= 0.6
        let canAccept = stage.next != nil && (meters.canEscalate || positiveOverride || planOverride)

        return ProposalReadiness(
            interestScore: interestScore,
            positiveTurnRatio: positiveRatio,
            positiveTurns: positiveTurns,
            totalTurns: totalTurns,
            avatarInvestment: investment,
            avatarAlreadyAcceptedPlan: acceptedPlan,
            canAccept: canAccept
        )
    }

    /// Inversión del avatar: preguntas, datos propios o compromiso en sus turnos.
    private static func avatarInvestment(messages: [ConversationMessage]) -> Int {
        let replies = messages.filter {
            $0.speaker == .arriane
                && !$0.isInterrupted
                && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        guard !replies.isEmpty else { return 0 }
        let markers: [String] = [
            "me gusta", "me encanta", "me encantaria", "prefiero", "admito", "yo", "mi", "mis",
            "trato", "te espero", "nos vemos", "dale", "claro", "me parece", "suena",
            "conozco", "cuentame", "me imagino", "seguro", "puede ser"
        ]
        var invested = 0
        var questions = 0
        for reply in replies {
            let normalized = normalizedTokens(reply.text)
            let hasQuestion = reply.text.contains("?") || reply.text.contains("¿")
            if hasQuestion { questions += 1 }
            if hasQuestion || containsAnyPhrase(markers, in: normalized) {
                invested += 1
            }
        }
        let ratioScore = Double(invested) / Double(replies.count) * 90.0
        let questionBonus = min(10.0, Double(questions) * 2.0)
        return clamp(Int((ratioScore + questionBonus).rounded()))
    }

    /// ¿El avatar ya aceptó un plan o dio un compromiso claro (por ejemplo
    /// "trato hecho", "te espero", "nos vemos") en esta conversación?
    private static func avatarAlreadyAcceptedPlan(messages: [ConversationMessage]) -> Bool {
        let commitmentMarkers: [String] = [
            "trato", "trato hecho", "te espero", "nos vemos", "te veo", "quedamos",
            "me apunto", "me animo", "cuenta conmigo", "te paso", "te doy", "te mando",
            "te sigo", "agregame", "escribeme", "te escribo", "ahi estare", "de una",
            "dale", "va que va", "sale", "te comparto"
        ]
        return messages.contains { message in
            guard message.speaker == .arriane,
                  !message.isInterrupted,
                  isAcceptance(message.text) else { return false }
            let normalized = normalizedTokens(message.text)
            return containsAnyPhrase(commitmentMarkers, in: normalized)
        }
    }

    // MARK: - Perfil persistente

    public static func profile(
        from messages: [ConversationMessage],
        stage: RelationshipStage = .primerEncuentro,
        previous: RelationshipProfile? = nil,
        avatarID: String = AvatarCatalog.arrianeID,
        avatarName: String? = nil
    ) -> RelationshipProfile {
        let stageBefore = stage
        let evaluation = evaluateProposal(messages: messages, stage: stageBefore)
        let resolvedStage = evaluation.stageAfter
        let meters = RelationshipMeterEngine.meters(messages: messages, stage: resolvedStage, previous: previous)
        let facts = extractFacts(messages: messages)
        let jokes = extractInsideJokes(messages: messages, stage: resolvedStage)
        let recap = sessionRecap(messages: messages, stage: stageBefore)
        let threads = extractOpenThreads(messages: messages)

        var userFacts = previous?.userFacts ?? []
        for fact in facts.user where !userFacts.contains(fact) {
            userFacts.append(fact)
        }
        var arrianeFacts = previous?.arrianeFacts ?? []
        for fact in facts.arriane where !arrianeFacts.contains(fact) {
            arrianeFacts.append(fact)
        }
        var insideJokes = previous?.insideJokes ?? []
        for joke in jokes where !insideJokes.contains(joke) {
            insideJokes.append(joke)
        }

        var recaps = previous?.sessionRecaps ?? []
        // Idempotencia ante reintentos de debrief o re-sincronización: si el último
        // resumen ya corresponde a esta misma charla (mismo cierre del usuario), no se duplica.
        let lastUserSnippet = compactSnippet(
            messages.last(where: { $0.speaker == .user })?.text ?? "",
            maxLength: 40
        )
        let recapAlreadyStored = !lastUserSnippet.isEmpty
            && (recaps.last?.contains(lastUserSnippet) ?? false)
        let isNewSession = !messages.isEmpty && !recapAlreadyStored
        if isNewSession, !recap.isEmpty {
            recaps.append(recap)
        }

        var openThreads = previous?.openThreads ?? []
        for thread in threads where !openThreads.contains(thread) {
            openThreads.append(thread)
        }

        var attempts = previous?.attemptsPerStage ?? [:]
        if isNewSession, evaluation.proposalText != nil, resolvedStage == evaluation.stageBefore {
            // Solo cuenta como intento fallido si de verdad propuso avanzar.
            let key = evaluation.stageBefore.rawValue
            attempts[key, default: 0] += 1
        }

        let agreedNextStep = nextAgreedStep(
            evaluation: evaluation,
            previous: previous,
            messages: messages
        )

        var completedAt = previous?.completedAt
        if resolvedStage == .encuentro, completedAt == nil {
            completedAt = Date()
        }

        return RelationshipProfile(
            avatarID: previous?.avatarID ?? avatarID,
            arcID: previous?.arcID ?? UUID(),
            stage: resolvedStage,
            spark: meters.spark,
            connection: meters.connection,
            userFacts: Array(userFacts.suffix(6)),
            arrianeFacts: Array(arrianeFacts.suffix(5)),
            insideJokes: Array(insideJokes.suffix(5)),
            lastClosureReason: closureReason(
                evaluation: evaluation,
                messages: messages,
                avatarName: avatarName ?? AvatarDirectory.profile(id: previous?.avatarID ?? avatarID)?.name
            ),
            updatedAt: Date(),
            sessionRecaps: Array(recaps.suffix(4)),
            openThreads: Array(openThreads.suffix(3)),
            agreedNextStep: agreedNextStep,
            attemptsPerStage: attempts,
            completedAt: completedAt
        )
    }

    // MARK: - Detección de propuestas

    // MARK: Coincidencia por palabras completas y cláusulas

    /// Texto plegado (sin tildes, minúsculas) y con puntuación convertida en
    /// espacios, acotado por espacios para detectar frases completas.
    private static func normalizedTokens(_ text: String) -> String {
        let folded = ConversationHeuristics.fold(text)
        let tokens = folded.unicodeScalars
            .split(whereSeparator: { !CharacterSet.alphanumerics.contains($0) })
            .map(String.init)
        return " " + tokens.joined(separator: " ") + " "
    }

    private static func containsPhrase(_ phrase: String, in normalized: String) -> Bool {
        let clean = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return false }
        return normalized.contains(" \(clean) ")
    }

    private static func containsAnyPhrase(_ phrases: [String], in normalized: String) -> Bool {
        phrases.contains { containsPhrase($0, in: normalized) }
    }

    /// Divide en cláusulas por signos de cierre para que una pregunta o una
    /// invitación no contagie a una frase vecina que solo menciona "café".
    private static func proposalClauses(_ text: String) -> [(text: String, isQuestion: Bool)] {
        let folded = ConversationHeuristics.fold(text)
        var clauses: [(String, Bool)] = []
        var current = ""
        for ch in folded {
            switch ch {
            case "?":
                current.append(ch)
                if !current.trimmingCharacters(in: .whitespaces).isEmpty {
                    clauses.append((current, true))
                }
                current = ""
            case ".", "!", ";", "\n":
                if !current.trimmingCharacters(in: .whitespaces).isEmpty {
                    clauses.append((current, false))
                }
                current = ""
            default:
                current.append(ch)
            }
        }
        if !current.trimmingCharacters(in: .whitespaces).isEmpty {
            clauses.append((current, false))
        }
        return clauses
    }

    private static func isDateClauseProposal(_ clause: String, isQuestion: Bool) -> Bool {
        let normalized = normalizedTokens(clause)
        let compact = normalized.trimmingCharacters(in: .whitespaces)
        guard !compact.isEmpty else { return false }
        // Anécdotas en pasado ("ayer salimos a tomar algo") no son una propuesta.
        if !isQuestion && containsAnyPhrase(pastNarrativeMarkers, in: normalized) {
            return false
        }
        if containsAnyPhrase(strongDateProposalPhrases, in: normalized) { return true }
        if compact == "un cafe" || compact == "una cita" { return true }
        let hasInvitationCue = containsAnyPhrase(dateInvitationCues, in: normalized)
        guard hasInvitationCue else { return false }
        return containsAnyPhrase(genericDateActivities, in: normalized)
    }

    public static func isInstagramProposal(_ text: String) -> Bool {
        let normalized = normalizedTokens(text)
        return containsAnyPhrase(instagramMarkers, in: normalized)
    }

    public static func isWhatsAppProposal(_ text: String) -> Bool {
        let normalized = normalizedTokens(text)
        return containsAnyPhrase(whatsAppMarkers, in: normalized)
    }

    public static func isDateProposal(_ text: String) -> Bool {
        proposalClauses(text).contains { clause, isQuestion in
            isDateClauseProposal(clause, isQuestion: isQuestion)
        }
    }

    /// Propuesta amplia de avanzar (cualquier paso). Sirve al Director para
    /// detectar que el usuario quiere escalar, aunque sea fuera de etapa.
    public static func isEscalationProposal(_ text: String) -> Bool {
        isInstagramProposal(text) || isWhatsAppProposal(text) || isDateProposal(text)
    }

    /// Una cita solo cuenta si incluye un detalle concreto (día, lugar o plan)
    /// y no se queda en un "algún día" o "cuando quieras".
    public static func isConcretePlan(_ text: String) -> Bool {
        guard isDateProposal(text) else { return false }
        let normalized = normalizedTokens(text)
        let hasVague = containsAnyPhrase(vaguePlanMarkers, in: normalized)
        let hasDayOrPlace = containsAnyPhrase(dayOrPlaceMarkers, in: normalized)
        let hasActivity = containsAnyPhrase(dateMarkers, in: normalized)
        return hasDayOrPlace || (hasActivity && !hasVague)
    }

    /// ¿La propuesta corresponde al paso correcto de la etapa actual?
    public static func isStageProposal(_ text: String, stage: RelationshipStage) -> Bool {
        switch stage {
        case .primerEncuentro:
            return isInstagramProposal(text) && !isWhatsAppProposal(text)
        case .instagram:
            return isWhatsAppProposal(text) && !isInstagramProposal(text)
        case .whatsapp:
            return isDateProposal(text) && !isInstagramProposal(text) && !isWhatsAppProposal(text)
        case .encuentro:
            return false
        }
    }

    /// ¿El avatar acepta de forma explícita el avance? Exige una afirmación o
    /// entrega concreta por palabras completas y descarta condiciones, evasivas
    /// o "hacerse la difícil" ("te va a costar", "primero gánatelo", "por ahora...").
    /// Una entrega negada ("no te paso mi número") no cuenta como aceptación.
    public static func isAcceptance(_ text: String) -> Bool {
        let normalized = normalizedTokens(text)
        let compact = normalized.trimmingCharacters(in: .whitespaces)
        guard !compact.isEmpty else { return false }
        if isRejection(text) { return false }
        if compact == "va" || compact == "va que va" || compact == "si" { return true }
        let words = wordTokens(text)
        if let first = words.first {
            if (first == "si" || first == "sip") { return true }
            if first == "va" && (words.count == 1 || words[1] != "a") { return true }
        }
        return acceptanceMarkers.contains { containsUnnegatedPhrase($0, in: words) }
    }

    /// Detecta frenos, condiciones y evasivas. "No sé" solo cuenta cuando abre
    /// una cláusula como respuesta evasiva; nunca dentro de coletillas como
    /// "para que no se nos pase" o "no se te olvide".
    public static func isRejection(_ text: String) -> Bool {
        let normalized = normalizedTokens(text)
        if containsAnyPhrase(rejectionMarkers, in: normalized) { return true }
        return containsIsolatedNoSeRejection(text)
    }

    private static let negationTokens: Set<String> = ["no", "nunca", "jamas", "tampoco", "ni"]

    private static func wordTokens(_ text: String) -> [String] {
        ConversationHeuristics.fold(text)
            .unicodeScalars
            .split(whereSeparator: { !CharacterSet.alphanumerics.contains($0) })
            .map(String.init)
    }

    private static func containsUnnegatedPhrase(_ phrase: String, in words: [String]) -> Bool {
        let phraseWords = wordTokens(phrase)
        guard !phraseWords.isEmpty, words.count >= phraseWords.count else { return false }
        for start in 0...(words.count - phraseWords.count) {
            guard Array(words[start..<(start + phraseWords.count)]) == phraseWords else { continue }
            if start > 0, negationTokens.contains(words[start - 1]) { continue }
            return true
        }
        return false
    }

    private static func containsIsolatedNoSeRejection(_ text: String) -> Bool {
        let folded = ConversationHeuristics.fold(text)
        let separator = CharacterSet(charactersIn: ".,;:!?¡¿\n")
        let clauses = folded.unicodeScalars
            .split(whereSeparator: { separator.contains($0) })
            .map { String(String.UnicodeScalarView($0)) }
        let cliticPronouns: Set<String> = ["me", "te", "se", "nos", "le", "les", "lo", "la", "los", "las"]
        let fillerPrefixes: [[String]] = [
            ["pues"], ["bueno"], ["oye"], ["mira"], ["la", "verdad"], ["es", "que"], ["o", "sea"]
        ]
        for clause in clauses {
            var words = wordTokens(clause)
            var stripped = true
            while stripped {
                stripped = false
                for prefix in fillerPrefixes where words.count > prefix.count && Array(words.prefix(prefix.count)) == prefix {
                    words.removeFirst(prefix.count)
                    stripped = true
                    break
                }
            }
            guard words.count >= 2, words[0] == "no", words[1] == "se" else { continue }
            // "no se nos pase", "no se te olvide", "no se lo digas": el "se" es
            // pronombre del verbo, no un "no sé" evasivo.
            if words.count >= 3, cliticPronouns.contains(words[2]) { continue }
            return true
        }
        return false
    }

    /// Evalúa la propuesta de avance de la sesión. Reglas:
    /// - Debe ser el paso que toca en la etapa actual (no saltos).
    /// - En WhatsApp, la cita debe ser concreta (día, lugar o plan).
    /// - Debe haber un mínimo de turnos del usuario en la etapa.
    /// - Arriane debe aceptar explícitamente y su turno no puede estar interrumpido.
    /// - Como máximo se sube una etapa por conversación.
    public static func evaluateProposal(
        messages: [ConversationMessage],
        stage: RelationshipStage
    ) -> StoryProposalEvaluation {
        let indexed = Array(messages.enumerated())
        let proposals = indexed.filter { _, message in
            message.speaker == .user && isEscalationProposal(message.text)
        }

        // ¿Existe alguna propuesta correcta, concreta, a tiempo y aceptada?
        if let next = stage.next {
            for (index, proposal) in proposals {
                guard isStageProposal(proposal.text, stage: stage) else { continue }
                if stage == .whatsapp && !isConcretePlan(proposal.text) { continue }
                let turns = indexed.prefix(index + 1).filter { $0.element.speaker == .user }.count
                guard turns >= stage.minUserTurns else { continue }
                guard let reply = indexed.first(where: { $0.offset > index && $0.element.speaker == .arriane })?.element else {
                    continue
                }
                guard !reply.isInterrupted, !reply.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    continue
                }
                if isAcceptance(reply.text) {
                    let replyIndex = indexed.first { $0.offset > index && $0.element.speaker == .arriane }?.offset ?? index
                    return StoryProposalEvaluation(
                        stageBefore: stage,
                        stageAfter: next,
                        proposalText: proposal.text,
                        isCorrectStep: true,
                        isConcrete: stage != .whatsapp || isConcretePlan(proposal.text),
                        enoughTurns: true,
                        replyText: reply.text,
                        replyInterrupted: false,
                        accepted: true,
                        rejected: false,
                        proposalIndex: index,
                        replyIndex: replyIndex
                    )
                }
            }
        }

        // No avanzó: describe la última propuesta para explicar el motivo.
        guard let last = proposals.last else {
            return StoryProposalEvaluation(
                stageBefore: stage, stageAfter: stage, proposalText: nil,
                isCorrectStep: false, isConcrete: false, enoughTurns: false,
                replyText: nil, replyInterrupted: false, accepted: false, rejected: false,
                proposalIndex: nil, replyIndex: nil
            )
        }
        let index = last.offset
        let proposal = last.element
        let turns = indexed.prefix(index + 1).filter { $0.element.speaker == .user }.count
        let replyPair = indexed.first { $0.offset > index && $0.element.speaker == .arriane }
        let reply = replyPair?.element
        let correct = isStageProposal(proposal.text, stage: stage)
        let concrete = stage != .whatsapp || isConcretePlan(proposal.text)
        let enough = turns >= stage.minUserTurns
        let accepted = reply.map { !$0.isInterrupted && isAcceptance($0.text) } ?? false
        let rejected = reply.map { isRejection($0.text) } ?? false
        return StoryProposalEvaluation(
            stageBefore: stage,
            stageAfter: stage,
            proposalText: proposal.text,
            isCorrectStep: correct,
            isConcrete: concrete,
            enoughTurns: enough,
            replyText: reply?.text,
            replyInterrupted: reply?.isInterrupted ?? false,
            accepted: accepted,
            rejected: rejected,
            proposalIndex: index,
            replyIndex: replyPair?.offset
        )
    }

    /// Resultado en vivo de la etapa cuando ya está conseguida con la sesión activa.
    /// Un borrador sin confirmar no cuenta: exige al menos un turno del usuario enviado.
    /// La UI lo usa para avisar que el objetivo ya se cumplió y ofrecer evaluar.
    public static func liveAchievedOutcome(
        messages: [ConversationMessage],
        stage: RelationshipStage,
        sessionActive: Bool,
        avatarName: String = AvatarCatalog.arriane.name
    ) -> StoryOutcome? {
        guard sessionActive else { return nil }
        let hasUserTurn = messages.contains {
            $0.speaker == .user && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        guard hasUserTurn else { return nil }
        let outcome = storyOutcome(messages: messages, previousStage: stage, avatarName: avatarName)
        return outcome.advanced ? outcome : nil
    }

    /// Compatibilidad: devuelve la etapa resultante tras evaluar la sesión.
    public static func advanceStageIfPossible(
        messages: [ConversationMessage],
        from stage: RelationshipStage
    ) -> RelationshipStage {
        evaluateProposal(messages: messages, stage: stage).stageAfter
    }

    // MARK: - Resultado narrativo y escena

    public static func storyOutcome(
        messages: [ConversationMessage],
        previousStage: RelationshipStage,
        avatarName: String = AvatarCatalog.arriane.name
    ) -> StoryOutcome {
        let name = avatarName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? AvatarCatalog.arriane.name
            : avatarName
        let evaluation = evaluateProposal(messages: messages, stage: previousStage)
        let after = evaluation.stageAfter
        if after != previousStage {
            switch after {
            case .instagram:
                return StoryOutcome(
                    stageBefore: previousStage, stageAfter: after, advanced: true,
                    title: "Nivel superado: su Instagram",
                    message: "\(name) aceptó seguirte en Instagram. La próxima conversación empieza ahí, con el recuerdo de este primer encuentro.",
                    nextGoal: after.goal
                )
            case .whatsapp:
                return StoryOutcome(
                    stageBefore: previousStage, stageAfter: after, advanced: true,
                    title: "Nivel superado: WhatsApp",
                    message: "\(name) te pasó su WhatsApp. La próxima charla sigue ahí y recuerda todo lo que hablaron en Instagram.",
                    nextGoal: after.goal
                )
            case .encuentro:
                return StoryOutcome(
                    stageBefore: previousStage, stageAfter: after, advanced: true,
                    title: "Cita concertada · Historia completada",
                    message: "Concretaron un plan y la historia con \(name) llega al encuentro. Puedes seguir charlando en modo libre o empezar de cero.",
                    nextGoal: nil
                )
            case .primerEncuentro:
                break
            }
        }

        let goal = previousStage.goalInline
        guard let proposal = evaluation.proposalText else {
            return StoryOutcome(
                stageBefore: previousStage, stageAfter: after, advanced: false,
                title: "Nivel en curso",
                message: "Todavía no propusiste \(goal). Sigue conociéndose: alterna juego con temas reales y busca el momento natural para proponerlo.",
                nextGoal: goal
            )
        }
        if previousStage.next == nil {
            return StoryOutcome(
                stageBefore: previousStage, stageAfter: after, advanced: false,
                title: "Historia completada",
                message: "La cita ya está concertada. Esta sesión fue práctica libre: disfruta la charla sin buscar otro nivel.",
                nextGoal: nil
            )
        }
        if !evaluation.isCorrectStep {
            return StoryOutcome(
                stageBefore: previousStage, stageAfter: after, advanced: false,
                title: "Ese paso no toca todavía",
                message: "En \(previousStage.shortTitle.lowercased()) el objetivo es \(goal). \(name) frenó el salto con juego para que no se salten etapas.",
                nextGoal: goal
            )
        }
        if !evaluation.isConcrete {
            return StoryOutcome(
                stageBefore: previousStage, stageAfter: after, advanced: false,
                title: "Plan todavía vago",
                message: "A \(name) le gustó la idea, pero necesita un plan concreto: día, lugar o plan claro. «Algún día» no cuenta.",
                nextGoal: goal
            )
        }
        if !evaluation.enoughTurns {
            return StoryOutcome(
                stageBefore: previousStage, stageAfter: after, advanced: false,
                title: "Demasiado pronto",
                message: "Propusiste \(goal) antes de que hubiera suficiente conversación. \(name) pidió un poco más de juego y confianza antes de aceptar.",
                nextGoal: goal
            )
        }
        if evaluation.replyText == nil || evaluation.replyInterrupted {
            return StoryOutcome(
                stageBefore: previousStage, stageAfter: after, advanced: false,
                title: "Propuesta sin respuesta",
                message: "Propusiste \(goal), pero la conversación se cortó antes de que \(name) pudiera responder. No cuenta como avance.",
                nextGoal: goal
            )
        }
        let replySnippet = compactSnippet(evaluation.replyText ?? "", maxLength: 140)
        if evaluation.rejected {
            return StoryOutcome(
                stageBefore: previousStage, stageAfter: after, advanced: false,
                title: "Nivel no superado",
                message: "\(name) frenó el avance en este turno: «\(replySnippet)». Retoma la propuesta cuando la interacción vuelva a fluir.",
                nextGoal: goal
            )
        }
        return StoryOutcome(
            stageBefore: previousStage, stageAfter: after, advanced: false,
            title: "Respuesta abierta",
            message: "\(name) no cerró el avance con un sí claro: «\(replySnippet)». Retoma la propuesta cuando haya más confianza y juego.",
            nextGoal: goal
        )
    }

    /// Escena de apertura del nivel. En niveles activos el usuario habla primero.
    public static func scene(
        stage: RelationshipStage,
        scenario: ConversationScenario = .temaLibre,
        memory: ArrianeMemory = .empty,
        avatar: AvatarProfile = AvatarCatalog.arriane
    ) -> StoryScene? {
        guard stage.next != nil else { return nil }
        // Ariane conserva su escena original; el resto de avatares usan su propio
        // lugar, actividad, ropa y situación para que la tarjeta de la llamada sea suya.
        if avatar.id != AvatarCatalog.arrianeID {
            return avatarScene(stage: stage, memory: memory, avatar: avatar)
        }
        let relationship = memory.relationship
        switch stage {
        case .primerEncuentro:
            let place: String
            switch scenario {
            case .cafeteria: place = "la cafetería"
            case .evento: place = "el evento"
            case .barra: place = "la barra del bar"
            case .llamada, .temaLibre: place = "una cafetería"
            }
            let isFresh = relationship?.isFreshStart ?? true
            let context: String
            let instruction: String
            if isFresh {
                context = "Estás en \(place). Arriane espera su pedido mirando el celular, a unos pasos. Todavía no te conoce y no sabe tu nombre."
                instruction = "Tú hablas primero. Abre con un comentario situacional, absurdo o juguetón; nada de presentación formal."
            } else {
                let closure = relationship?.lastClosureReason.map { " Último cierre: \($0)" } ?? ""
                context = "Vuelven a coincidir en \(place). Arriane ya tuvo un primer cruce contigo y te recuerda; sabe que aún no le pediste bien su Instagram.\(closure)"
                instruction = "Tú hablas primero. Retoma con algo de lo que hablaron, un callback o un ángulo nuevo; no empieces de cero como si no se conocieran."
            }
            return StoryScene(
                stage: .primerEncuentro,
                title: "Primer encuentro · en persona",
                context: context,
                objective: "Acércate y abre tú la conversación. Hazla reír o picarla, charla de algo real y consigue su Instagram.",
                bait: nil,
                instruction: instruction,
                placeholder: "Ej.: «Oye, una pregunta: primero que nada, no vengo a robar…»"
            )
        case .instagram:
            let agreed = relationship?.agreedNextStep ?? "Quedaron en seguirse en Instagram."
            return StoryScene(
                stage: .instagram,
                title: "Instagram · historia de Arriane",
                context: "Ya se siguen en Instagram después del primer encuentro. \(agreed) Arriane subió una historia.",
                objective: "Entra por su historia, haz que ella invierta (pregunte o confiese) y consigue su WhatsApp.",
                bait: "«Café doble y cero ganas de estudiar. ¿Adivinas qué estoy haciendo?»",
                instruction: "Tú hablas primero. Responde a la historia o ábrele con juego; no empieces como entrevista.",
                placeholder: "Ej.: «Así que eres de las que mira todo y no escribe…»"
            )
        case .whatsapp:
            let agreed = relationship?.agreedNextStep ?? "Quedaron en hablar por WhatsApp."
            let lastRecap = relationship?.sessionRecaps.last
            let contextTail = lastRecap.map { " Recuerdas lo último: \($0)" } ?? ""
            return StoryScene(
                stage: .whatsapp,
                title: "WhatsApp · chat abierto",
                context: "Ya tienen WhatsApp. \(agreed)\(contextTail) Arriane dejó el chat abierto esperando que escribas.",
                objective: "Retoma el hilo con un callback o juego y propón una cita concreta (día, lugar o plan).",
                bait: "«¿Entonces? ¿Seguimos con lo del café o te dio miedo?»",
                instruction: "Tú hablas primero. Retoma lo hablado con naturalidad y lleva la charla hacia un plan concreto.",
                placeholder: "Ej.: «¿Sigue en pie el café o ya te dio miedo?»"
            )
        case .encuentro:
            return nil
        }
    }

    /// Escena de la etapa para un avatar que no es Ariane. Se construye con su
    /// contexto real (lugar, actividad, ropa y situación) y sus abridores curados.
    private static func avatarScene(
        stage: RelationshipStage,
        memory: ArrianeMemory,
        avatar: AvatarProfile
    ) -> StoryScene? {
        let relationship = memory.relationship
        if avatar.origin == .contact, stage == .primerEncuentro {
            let agreed = relationship?.agreedNextStep ?? "Ya tienen contacto guardado (\(avatar.instagramHandle))."
            let lastRecap = relationship?.sessionRecaps.last
            let contextTail = lastRecap.map { " Recuerdas lo último: \($0)" } ?? ""
            let continuity = LocalConversationDebriefer.continuityOpeners(for: avatar, memory: memory)
            return StoryScene(
                stage: .primerEncuentro,
                title: "Contacto guardado · \(avatar.name)",
                context: "Se conocieron en \(avatar.location) y guardaste su contacto. \(agreed)\(contextTail) \(avatar.name) te escribió y espera que retomes.",
                objective: "Retoma el hilo con un callback o juego y lleva la charla hacia el siguiente paso.",
                bait: nil,
                instruction: "Tú hablas primero. Retoma con algo de lo que hablaron; no empieces de cero como si no se conocieran.",
                placeholder: continuity.first.map { "Ej.: «\($0)»" } ?? "Ej.: «Retoma lo último que hablaron.»"
            )
        }
        switch stage {
        case .primerEncuentro:
            let isFresh = relationship?.isFreshStart ?? true
            let context: String
            if isFresh {
                context = "\(avatar.situation) Ahora está \(avatar.activity), con \(avatar.outfit). Todavía no te conoce y no sabe tu nombre."
            } else {
                let closure = relationship?.lastClosureReason.map { " Último cierre: \($0)" } ?? ""
                context = "Vuelven a coincidir en \(avatar.location). \(avatar.name) ya tuvo un primer cruce contigo y te recuerda; sabe que aún no le pediste bien su Instagram.\(closure)"
            }
            return StoryScene(
                stage: .primerEncuentro,
                title: "Primer encuentro · \(avatar.contextTitle)",
                context: context,
                objective: "Acércate y abre tú la conversación. Hazla reír o picarla, charla de algo real y consigue su Instagram.",
                bait: nil,
                instruction: "Tú hablas primero. Abre con un comentario situacional, absurdo o juguetón; nada de presentación formal.",
                placeholder: avatar.sampleOpeners.first.map { "Ej.: «\($0)»" } ?? "Ej.: «Abre con algo de esta escena.»"
            )
        case .instagram:
            let agreed = relationship?.agreedNextStep ?? "Quedaron en seguirse en Instagram."
            return StoryScene(
                stage: .instagram,
                title: "Instagram · historia de \(avatar.name)",
                context: "Ya se siguen en Instagram después del primer encuentro. \(agreed) \(avatar.name) subió una historia desde \(avatar.location).",
                objective: "Entra por su historia, haz que ella invierta (pregunte o confiese) y consigue su WhatsApp.",
                bait: "«\(avatar.contextTitle). ¿Adivinas qué estoy haciendo?»",
                instruction: "Tú hablas primero. Responde a la historia o ábrele con juego; no empieces como entrevista.",
                placeholder: avatar.sampleOpeners.dropFirst().first.map { "Ej.: «\($0)»" } ?? "Ej.: «Abre con algo de su historia.»"
            )
        case .whatsapp:
            let agreed = relationship?.agreedNextStep ?? "Quedaron en hablar por WhatsApp."
            let lastRecap = relationship?.sessionRecaps.last
            let contextTail = lastRecap.map { " Recuerdas lo último: \($0)" } ?? ""
            return StoryScene(
                stage: .whatsapp,
                title: "WhatsApp · chat con \(avatar.name)",
                context: "Ya tienen WhatsApp. \(agreed)\(contextTail) \(avatar.name) dejó el chat abierto esperando que escribas.",
                objective: "Retoma el hilo con un callback o juego y propón una cita concreta (día, lugar o plan).",
                bait: "«\(avatar.greetingLines.first ?? "¿Entonces? ¿Seguimos o te dio miedo?")»",
                instruction: "Tú hablas primero. Retoma lo hablado con naturalidad y lleva la charla hacia un plan concreto.",
                placeholder: avatar.sampleOpeners.last.map { "Ej.: «\($0)»" } ?? "Ej.: «Retoma lo último que hablaron.»"
            )
        case .encuentro:
            return nil
        }
    }

    // MARK: - Memoria narrativa

    private static func nextAgreedStep(
        evaluation: StoryProposalEvaluation,
        previous: RelationshipProfile?,
        messages: [ConversationMessage]
    ) -> String? {
        guard evaluation.stageAfter != evaluation.stageBefore else {
            return previous?.agreedNextStep
        }
        switch evaluation.stageAfter {
        case .instagram:
            return "Quedaron en seguirse en Instagram."
        case .whatsapp:
            return "Quedaron en hablar por WhatsApp."
        case .encuentro:
            let plan = compactSnippet(evaluation.proposalText ?? "", maxLength: 90)
            return plan.isEmpty ? "Cita concertada." : "Cita concertada: \(plan)"
        case .primerEncuentro:
            return previous?.agreedNextStep
        }
    }

    private static func sessionRecap(messages: [ConversationMessage], stage: RelationshipStage) -> String {
        let nonEmpty = messages.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard let lastUser = nonEmpty.last(where: { $0.speaker == .user }) else { return "" }
        let topics = Array(ConversationHeuristics.detectTopics(in: messages).prefix(3))
        let snippet = compactSnippet(lastUser.text, maxLength: 70)
        if topics.isEmpty {
            return "\(stage.shortTitle): última charla sobre «\(snippet)»."
        }
        return "\(stage.shortTitle): hablaron de \(topics.joined(separator: ", ")). Cerró con «\(snippet)»."
    }

    private static func extractOpenThreads(messages: [ConversationMessage]) -> [String] {
        let markers = [
            "te iba a", "te cuento", "queda pendiente", "quedo pendiente",
            "quedamos en", "te recomiendo", "te mando", "luego te", "despues te",
            "me debes", "te debo", "te aviso", "me avisas", "me cuentas",
            "te paso el dato", "te muestro"
        ]
        var found: [String] = []
        for message in messages where message.speaker == .user || message.speaker == .arriane {
            let folded = ConversationHeuristics.fold(message.text)
            if markers.contains(where: { folded.contains($0) }) {
                let snippet = compactSnippet(message.text, maxLength: 90)
                if !snippet.isEmpty { found.append(snippet) }
            }
        }
        return unique(Array(found.suffix(3)))
    }

    private static func closureReason(
        evaluation: StoryProposalEvaluation,
        messages: [ConversationMessage],
        avatarName: String? = nil
    ) -> String? {
        let stage = evaluation.stageBefore
        let subject = avatarName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = (subject?.isEmpty == false ? subject : nil)
        if evaluation.stageAfter != stage {
            return "\(stage.shortTitle): aceptó avanzar a \(evaluation.stageAfter.shortTitle) (\(stage.goalInline))."
        }
        guard let proposal = evaluation.proposalText else { return nil }
        if stage.next == nil {
            return "\(stage.shortTitle): la historia ya está completada; charla libre."
        }
        if !evaluation.isCorrectStep {
            return "\(stage.shortTitle): propuso \(stepKind(for: proposal)) fuera de etapa; todavía toca \(stage.goalInline)."
        }
        if !evaluation.isConcrete {
            return "\(stage.shortTitle): propuso una cita vaga; \(name ?? "el avatar") pidió día, lugar o plan concreto."
        }
        if !evaluation.enoughTurns {
            return "\(stage.shortTitle): propuso \(stage.goalInline) demasiado pronto; \(name ?? "el avatar") pidió conocerlo un poco más."
        }
        if evaluation.replyText == nil || evaluation.replyInterrupted {
            return "\(stage.shortTitle): propuso \(stage.goalInline) y la conversación se cortó antes de la respuesta."
        }
        if evaluation.rejected {
            return "\(stage.shortTitle): propuso \(stage.goalInline) y \(name ?? "el avatar") lo frenó por ir rápido o faltar confianza; pidió conocerlo un poco más."
        }
        return "\(stage.shortTitle): propuso \(stage.goalInline); la respuesta quedó abierta."
    }

    private static func stepKind(for proposal: String) -> String {
        if isWhatsAppProposal(proposal) { return "WhatsApp o número" }
        if isInstagramProposal(proposal) { return "Instagram" }
        return "una cita"
    }

    // MARK: - Extracción compacta de memoria

    private static func extractFacts(messages: [ConversationMessage]) -> (user: [String], arriane: [String]) {
        let userMarkers = ["tengo ", "soy ", "me gusta", "prefiero", "trabajo", "estudio", "hice ", "salte ", "viaje", "mi ", "mis ", "proyecto"]
        let arrianeMarkers = ["me gusta", "prefiero", "estoy ", "mi ", "trabajo", "estudio", "proyecto", "cafe", "adrenalina"]
        let userFacts = messages
            .filter { $0.speaker == .user }
            .map(\.text)
            .filter { text in
                let folded = ConversationHeuristics.fold(text)
                return userMarkers.contains { folded.contains($0) }
            }
            .map { compactSnippet($0, maxLength: 90) }
            .filter { !$0.isEmpty }
        let arrianeFacts = messages
            .filter { $0.speaker == .arriane }
            .map(\.text)
            .filter { text in
                let folded = ConversationHeuristics.fold(text)
                return arrianeMarkers.contains { folded.contains($0) }
            }
            .map { compactSnippet($0, maxLength: 90) }
            .filter { !$0.isEmpty }
        return (Array(unique(userFacts).suffix(3)), Array(unique(arrianeFacts).suffix(3)))
    }

    private static func extractInsideJokes(
        messages: [ConversationMessage],
        stage: RelationshipStage
    ) -> [String] {
        let all = ConversationHeuristics.fold(messages.map(\.text).joined(separator: " "))
        let found = jokeMarkers.filter { all.contains($0) }
        return unique(found.map { marker in
            marker.split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
        })
    }

    // MARK: - Utilidades

    private static func repeatedTopicCount(userMessages: [ConversationMessage], topics: [String]) -> Int {
        let folded = userMessages.map { ConversationHeuristics.fold($0.text) }
        return unique(topics).filter { topic in
            folded.filter { $0.contains(topic) }.count >= 2
        }.count
    }

    private static func mirrorRatio(_ userMessages: [ConversationMessage]) -> Double {
        guard !userMessages.isEmpty else { return 0 }
        let refersToHer: Set<String> = ["tu", "tus", "ti", "te", "contigo", "tuyo", "tuya", "usted"]
        let selfDisclosure: Set<String> = [
            "yo", "mi", "mis", "me", "soy", "tengo", "tenga", "prefiero", "hago",
            "quiero", "pienso", "siento", "vivo", "trabajo", "estudio", "juego", "vamos"
        ]
        let mirrors = userMessages.filter { message in
            let tokens = Set(ConversationHeuristics.fold(message.text).split { $0.isWhitespace || $0.isPunctuation }.map(String.init))
            return !tokens.isDisjoint(with: refersToHer) && tokens.isDisjoint(with: selfDisclosure)
        }.count
        return Double(mirrors) / Double(userMessages.count)
    }

    private static func compactSnippet(_ text: String, maxLength: Int) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 3 else { return "" }
        let clean = trimmed.replacingOccurrences(of: "\n", with: " ")
        return clean.count > maxLength ? String(clean.prefix(maxLength)) + "…" : clean
    }

    private static func unique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for value in values {
            let key = ConversationHeuristics.fold(value)
            if !seen.contains(key) {
                seen.insert(key)
                result.append(value)
            }
        }
        return result
    }

    private static func clamp(_ value: Int) -> Int {
        min(max(value, 0), 100)
    }
}
