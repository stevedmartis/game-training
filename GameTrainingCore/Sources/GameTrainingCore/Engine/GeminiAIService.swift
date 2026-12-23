import Foundation

/// Estructura completa de la evaluación, recomendaciones y teoría devuelta por Gemini
public struct AIFullTurnEvaluation: Codable, Sendable {
    public struct ScoredAssociation: Codable, Sendable {
        public let word: String
        public let score: Int // 1 a 5
        public let reason: String
        public let usageExample: String?
        public let suggestedAlternative: String?
        public let suggestedAlternativeExplanation: String?
        public let shitTestQuestion: String?
        public let shitTestResponse: String?
        public let definition: String?
        
        public init(word: String, score: Int, reason: String, usageExample: String? = nil, suggestedAlternative: String? = nil, suggestedAlternativeExplanation: String? = nil, shitTestQuestion: String? = nil, shitTestResponse: String? = nil, definition: String? = nil) {
            self.word = word
            self.score = score
            self.reason = reason
            self.usageExample = usageExample
            self.suggestedAlternative = suggestedAlternative
            self.suggestedAlternativeExplanation = suggestedAlternativeExplanation
            self.shitTestQuestion = shitTestQuestion
            self.shitTestResponse = shitTestResponse
            self.definition = definition
        }
        
        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.word = try container.decodeIfPresent(String.self, forKey: .word) ?? ""
            self.score = try container.decodeIfPresent(Int.self, forKey: .score) ?? 3
            self.reason = try container.decodeIfPresent(String.self, forKey: .reason) ?? ""
            self.usageExample = try container.decodeIfPresent(String.self, forKey: .usageExample)
            self.suggestedAlternative = try container.decodeIfPresent(String.self, forKey: .suggestedAlternative)
            self.suggestedAlternativeExplanation = try container.decodeIfPresent(String.self, forKey: .suggestedAlternativeExplanation)
            self.shitTestQuestion = try container.decodeIfPresent(String.self, forKey: .shitTestQuestion)
            self.shitTestResponse = try container.decodeIfPresent(String.self, forKey: .shitTestResponse)
            self.definition = try container.decodeIfPresent(String.self, forKey: .definition)
        }
    }
    
    public struct RecommendedAlternative: Codable, Sendable {
        public let word: String
        public let score: Int // 4 o 5
        public let category: String
        public let explanation: String
        public let usageExample: String
        public let shitTestQuestion: String?
        public let shitTestResponse: String?
        public let definition: String?
        
        public init(word: String, score: Int = 5, category: String = "Giro Lateral Creativo", explanation: String = "", usageExample: String = "", shitTestQuestion: String? = nil, shitTestResponse: String? = nil, definition: String? = nil) {
            self.word = word
            self.score = score
            self.category = category
            self.explanation = explanation
            self.usageExample = usageExample
            self.shitTestQuestion = shitTestQuestion
            self.shitTestResponse = shitTestResponse
            self.definition = definition
        }
        
        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.word = try container.decodeIfPresent(String.self, forKey: .word) ?? ""
            self.score = try container.decodeIfPresent(Int.self, forKey: .score) ?? 5
            self.category = try container.decodeIfPresent(String.self, forKey: .category) ?? "Giro Lateral Creativo"
            self.explanation = try container.decodeIfPresent(String.self, forKey: .explanation) ?? ""
            self.usageExample = try container.decodeIfPresent(String.self, forKey: .usageExample) ?? ""
            self.shitTestQuestion = try container.decodeIfPresent(String.self, forKey: .shitTestQuestion)
            self.shitTestResponse = try container.decodeIfPresent(String.self, forKey: .shitTestResponse)
            self.definition = try container.decodeIfPresent(String.self, forKey: .definition)
        }
    }
    
    public let scores: [ScoredAssociation]
    public let feedback: String
    public let recommendedAlternatives: [RecommendedAlternative]
    public let observedMentalPattern: String?
    public let userCognitiveTitle: String?
    public let titleReason: String?
    
    public init(scores: [ScoredAssociation], feedback: String, recommendedAlternatives: [RecommendedAlternative], observedMentalPattern: String? = nil, userCognitiveTitle: String? = nil, titleReason: String? = nil) {
        self.scores = scores
        self.feedback = feedback
        self.recommendedAlternatives = recommendedAlternatives
        self.observedMentalPattern = observedMentalPattern
        self.userCognitiveTitle = userCognitiveTitle
        self.titleReason = titleReason
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.scores = try container.decodeIfPresent([ScoredAssociation].self, forKey: .scores) ?? []
        self.feedback = try container.decodeIfPresent(String.self, forKey: .feedback) ?? ""
        self.recommendedAlternatives = try container.decodeIfPresent([RecommendedAlternative].self, forKey: .recommendedAlternatives) ?? []
        self.observedMentalPattern = try container.decodeIfPresent(String.self, forKey: .observedMentalPattern)
        self.userCognitiveTitle = try container.decodeIfPresent(String.self, forKey: .userCognitiveTitle)
        self.titleReason = try container.decodeIfPresent(String.self, forKey: .titleReason)
    }
}

/// Servicio de Inteligencia Artificial Neuronal conectando directamente con Gemini 2.0 Flash
public final class GeminiAIService: @unchecked Sendable {
    
    public static let shared = GeminiAIService()
    
    private let apiKeyDefaultsKey = "com.gametraining.geminiApiKey"
    
    public var apiKey: String {
        get {
            // 1. Variable de Entorno del Sistema
            if let envKey = ProcessInfo.processInfo.environment["GEMINI_API_KEY"], !envKey.isEmpty {
                return envKey
            }
            // 2. UserDefaults de la App
            if let saved = UserDefaults.standard.string(forKey: apiKeyDefaultsKey), !saved.isEmpty {
                return saved
            }
            // 3. Búsqueda en archivos .env locales (desarrollo y raíz del proyecto)
            let candidatePaths = [
                ".env",
                "../.env",
                "/Users/danmartis/develop/game-training-app/.env",
                "/Users/danmartis/develop/Live-Director-AI/.env"
            ]
            for path in candidatePaths {
                if let content = try? String(contentsOfFile: path, encoding: .utf8) {
                    for line in content.components(separatedBy: .newlines) {
                        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                        if trimmed.hasPrefix("GEMINI_API_KEY=") {
                            let key = trimmed
                                .replacingOccurrences(of: "GEMINI_API_KEY=", with: "")
                                .trimmingCharacters(in: .whitespacesAndNewlines)
                                .replacingOccurrences(of: "\"", with: "")
                                .replacingOccurrences(of: "'", with: "")
                            if !key.isEmpty { return key }
                        }
                    }
                }
            }
            
            // 4. Clave incorporada para entornos sandboxed de iOS / Simulador
            let embeddedKey = Self.bundledAPIKey()
            if !embeddedKey.isEmpty { return embeddedKey }
            
            return ""
        }
        set {
            UserDefaults.standard.set(newValue, forKey: apiKeyDefaultsKey)
        }
    }
    
    /// Clave local opcional incluida como recurso del paquete (`Resources/LocalSecrets.json`,
    /// ignorado por git). Si el archivo no existe (por ejemplo en un clon limpio), devuelve "".
    private static func bundledAPIKey() -> String {
        guard let url = Bundle.module.url(forResource: "LocalSecrets", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let key = object["geminiAPIKey"] as? String else {
            return ""
        }
        return key.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var isConfigured: Bool {
        return !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    // Modelos activos ultra-rápidos de Google (< 2s de respuesta y alta disponibilidad)
    private let primaryModel = "gemini-flash-lite-latest"
    // Respaldos de evaluación: priorizamos modelos lite rápidos y verificados
    private let fallbackModels = [
        "gemini-3.5-flash-lite",
        "gemini-3.1-flash-lite",
        "gemini-3-flash-preview"
    ]
    
    // Cadena creativa para generar mundos/roadmap: Gemini 4 primero y fallback a modelos rápidos
    private let creativeModels = [
        "gemini-4-neon",
        "gemini-4-hydrogen",
        "gemini-4-carbon",
        "gemini-3-flash-preview",
        "gemini-flash-lite-latest"
    ]
    
    private func buildEndpoint(model: String) -> String {
        return "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent"
    }
    
    public init() {}
    
    /// Evalúa el turno completo: califica asociaciones con semántica humana, genera alternativas des-ancladas y bautiza el título cognitivo
    public func evaluateTurnFull(
        concept: String,
        associations: [String],
        mode: GameMode = .normal,
        userDivision: String? = nil,
        userXP: Int? = nil,
        userAvgGrade: Double? = nil,
        recentlyRecommendedWords: [String] = [],
        worldCycle: Int = 1
    ) async throws -> AIFullTurnEvaluation {
        guard isConfigured else {
            throw URLError(.userAuthenticationRequired)
        }
        
        let divisionStr = userDivision ?? "Hierro 1"
        let xpStr = "\(userXP ?? 0) XP"
        let avgGradeStr = String(format: "%.1f", userAvgGrade ?? 5.0)
        let difficulty = LateralGameEngine.difficultyProfile(forWorld: worldCycle)
        
        let cleanRecent = Array(
            Set(
                recentlyRecommendedWords
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                    .filter { !$0.isEmpty }
            )
        ).sorted()
        let recentBlocklistText = cleanRecent.isEmpty
            ? "Ninguna aún, pero evita repetir muletillas genéricas o jerga burocrática fuera de lugar."
            : cleanRecent.joined(separator: ", ")
        
        let systemPrompt = """
        Eres el evaluador cognitivo y mentor de pensamiento lateral de 'Game Train'.
        El concepto evaluado es '\(concept)'. Modo: '\(mode.rawValue)'.
        Nivel actual: '\(difficulty.titleBadge)' (\(difficulty.requirementHint)).
        Contexto del jugador: División '\(divisionStr)', acumulado \(xpStr), promedio histórico \(avgGradeStr)/10.
        Nota importante: La exigencia del mundo ya la calcula automáticamente el sistema de notas. Tú debes calificar CADA palabra individual con la MISMA justicia meritocrática y generosidad creativa en todos los mundos, premiando las metáforas cotidianas, escenas sociales e ironías del jugador.
        
        El usuario ha pronunciado las siguientes palabras en su turno:
        \(associations.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n"))
        
        Criterios de Calificación Cognitiva (1 a 5 puntos):
        - 5 pts (Giro Brillante / Doble Sentido / Ironía): Una palabra normal y cotidiana que da vuelta por completo la idea habitual de '\(concept)' con humor inteligente, ironía, doble sentido o una verdad humana sorprendente.
        - 4 pts (Giro Lateral con Filo): Una palabra común y natural que sorprende porque conecta '\(concept)' con una segunda acepción, una emoción escondida, un riesgo real o una escena humana inesperada.
        - 3 pts (Contraste Creativo): Asociación metafórica, emocional o de atmósfera interesante que sale de lo básico sin llegar a dar el giro completo.
        - 2 pts (Lógica Secundaria Predecible): Elemento cercano, consecuencia evidente o contexto cotidiano esperado de '\(concept)'.
        - 1 pt (Literal / Obvia / Verdaderamente Inconexa):
          * Sinónimo directo, misma raíz léxica, definición de diccionario o respuesta refleja.
          * Palabras que NO tienen ningún puente metafórico ni escena social plausible con '\(concept)'.
        
        Principios Operativos de Evaluación e Invención Autónoma:
        1. PRINCIPIO DE CARIDAD COGNITIVA Y JUSTICIA MERITOCRÁTICA (REGLA DE ORO):
           - ANTES de calificar una palabra como 1 punto ("inconexa"), pregúntate obligatoriamente: "¿Existe una escena cotidiana, metáfora social, ironía o doble sentido donde esta palabra conecte con '\(concept)'?"
           - EJEMPLO CRÍTICO: Si ante 'EMBOSCADA' el jugador responde 'cumpleaños' (fiesta sorpresa donde todos esperan escondidos), 'reunión' (junta trampa), 'descuento' o 'foto', NO es inconexa (1 pt): ES UN GIRO LATERAL DE 4 O 5 PUNTOS.
           - Mide las respuestas del jugador CON LA MISMA VARA EXACTA que usas para elegir las 'recommendedAlternatives'.
           - ESTÁ TERMINANTEMENTE PROHIBIDO dar 1 o 2 puntos a una palabra que tú mismo recomendarías o que funciona como metáfora cotidiana real.
        
        2. TONO CERCANO, DIRECTO, HUMANO Y EDUCATIVO (CERO PEDANTERÍA):
           - Habla como un mentor conversacional astuto, claro y motivador, explicándole a un amigo inteligente cómo afilar su agilidad verbal.
           - PROHIBIDO el lenguaje académico, corporativo, financiero o jurídico. Nada de frases frías ni rebuscadas.
           - CADA EXPLICACIÓN DEBE ESTAR VINCULADA DE FORMA TANGIBLE AL CONCEPTO '\(concept)':
             * Si el puntaje es bajo (1 o 2 pts): Explica con cercanía qué parte obvia del concepto tomó y por qué se queda corta para sorprender en una charla real.
             * Si el puntaje es medio (3 pts): Explica qué tuvo de bueno su giro y qué le faltó para rematarlo con más fuerza.
             * Si el puntaje es alto (4 o 5 pts): Explica con entusiasmo qué jugada perspicaz logró frente a '\(concept)'.
        
        3. REGLA DE ORO DE LAS RECOMENDACIONES ('recommendedAlternatives') — PALABRAS NORMALES, COTIDIANAS Y CON CHISPA:
           - EXACTAMENTE 5 PALABRAS RECOMENDADAS (+4 o +5 PTS), TODAS DIFERENTES Y 100% A MEDIDA DE '\(concept)'.
           - TEST DEL CAFÉ CON AMIGOS (CRÍTICO — NO NEGOCIABLE):
             * Cada palabra recomendada DEBE ser una palabra NORMAL, SENCILLA Y UTILIZABLE en una charla cotidiana con amigos (vocabulario del día a día).
             * El ingenio NO consiste en usar palabras raras, cultas o difíciles, sino en conectar palabras simples y conocidas desde un ángulo inesperado e inteligente.
             * PROHIBICIÓN ABSOLUTA de palabras técnicas, bancarias, contables, jurídicas o administrativas (NUNCA propongas términos de economía, contratos o leyes salvo que '\(concept)' sea explícitamente un término legal o financiero).
             * CONEXIÓN EN 1 SOLO SALTO: Cualquier persona debe entender AL INSTANTE por qué esa palabra se conecta con '\(concept)' sin hacer cadenas forzadas de 3 saltos rebuscados.
             * PROHIBICIÓN TOTAL de palabras por rima sonora, diminutivos, vulgarismos o derivados de la misma raíz de '\(concept)'.
           - LISTA DE PALABRAS RECIENTES PROHIBIDAS EN ESTA RONDA (NO LAS USES NI SUS VARIANTES):
             [\(recentBlocklistText)]
           - Busca variedad real usando 5 ángulos humanos y cotidianos distintos para '\(concept)':
             * Ángulo 1 (Segunda Acepción / Doble Sentido): Un significado figurado o expresión popular ligada a '\(concept)'.
             * Ángulo 2 (Emoción o Secreto Humano): Qué sentimiento escondido o escena íntima despierta '\(concept)'.
             * Ángulo 3 (Ironía o Giro Inesperado): Qué paradoja, engaño o vuelta de tuerca divertida/aguda esconde '\(concept)'.
             * Ángulo 4 (Contraste Vívido): Un opuesto cotidiano y claro que haga brillar '\(concept)' por contraste.
             * Ángulo 5 (Escena Social / Consecuencia Real): Qué pasa entre personas o qué riesgo cotidiano aparece alrededor de '\(concept)'.
        
        4. Explicaciones y Definiciones de las Recomendadas ('explanation' y 'definition' en 'recommendedAlternatives'):
           - 'explanation': Redacta en 2 oraciones cercanas y directas qué hace esa palabra frente a '\(concept)' y por qué funciona tan bien en la vida real.
           - 'definition': Define la palabra EXACTAMENTE en el mismo sentido o acepción que usaste en 'explanation' frente a '\(concept)' (1 sola oración clara, máximo 15 palabras). Si la palabra tiene varios significados, elige únicamente la acepción que coincide con tu explicación para que ambas secciones hablen de lo mismo.
        
        5. Aplicación Conversacional Orgánica ('usageExample' en 'recommendedAlternatives'):
           - Redacta una interacción conversacional breve: contexto situacional y réplica dialéctica usando comillas simples ('...'). Lenguaje humano, vivo y natural.
        
        6. Diagnóstico de Cada Respuesta del Jugador ('scores'):
           - 'reason': EXPLICACIÓN CERCANA, EDUCATIVA Y CONCRETA (2 oraciones directas) de por qué la palabra obtuvo esa calificación exacta en relación con '\(concept)':
             * Si obtuvo 1 o 2 pts: Explica con claridad por qué no es tan buena y qué límite tuvo frente a '\(concept)'.
             * Si obtuvo 3 pts: Explica qué tuvo de bueno y qué le faltó para el nivel superior.
             * Si obtuvo 4 o 5 pts: Explica con claridad por qué es tan buena y qué giro inteligente logró ante '\(concept)'.
             REGLA ESTRICTA: Prohibido incluir aquí palabras de sugerencia o reemplazo (van en 'suggestedAlternative' y 'usageExample').
           - 'definition': Define la palabra evaluada EXACTAMENTE en el mismo sentido o acepción que usaste en 'reason' para calificarla frente a '\(concept)' (1 sola oración clara, máximo 15 palabras). Si la palabra tiene varios significados (ej. 'suspendido' ante 'Balanza'), usa la acepción exacta que refleja el análisis de 'reason' (ej. 'colgado en el aire o en vilo', no 'pausado temporalmente') para que el significado y el análisis hablen exactamente de lo mismo.
           - 'suggestedAlternative': Si la palabra obtuvo 1, 2 o 3 pts, OBLIGATORIO indicar 1 sustantivo singular concreto de alto valor (+4 o +5 pts) específico para '\(concept)' que mejore o evolucione el ángulo que intentó el usuario (y que NO esté en la lista de prohibidas). Si obtuvo 4 o 5 pts, pon null.
           - 'suggestedAlternativeExplanation': Si la palabra obtuvo 1, 2 o 3 pts, OBLIGATORIO explicar en 1 o 2 oraciones cercanas por qué esa palabra recomendada supera a la respuesta del usuario frente a '\(concept)'. Si obtuvo 4 o 5 pts, pon null.
           - 'usageExample':
             * Para 1, 2 o 3 pts: OBLIGATORIO redactar un consejo cognitivo concreto que mencione TEXTUALMENTE la palabra recomendada en mayúsculas entre comillas simples (ejemplo de estructura: En vez de quedarte en '<palabra_usuario>', prueba con '<PALABRA_RECOMENDADA>': explica en 1 frase práctica cómo hacer ese salto mental frente a '\(concept)').
             * Para 4 o 5 pts: Diálogo realista breve demostrando el uso de esa palabra del jugador ante '\(concept)' usando comillas simples ('...').
        
        7. Test de Congruencia Social ('shitTestQuestion' y 'shitTestResponse'):
           - Obligatorio para las 5 palabras de 'recommendedAlternatives' y las respuestas de 4 o 5 pts del jugador en 'scores'.
           - 'shitTestQuestion': Pregunta desafiante o picante en dinámica social que contenga obligatoriamente la palabra del concepto ('\(concept)').
           - 'shitTestResponse': Réplica descolocadora con templanza y estatus que contenga obligatoriamente el término recomendado o evaluado.
           - Si la respuesta del jugador es de 1, 2 o 3 pts, pon null en ambos campos.
        
        8. Síntesis Evaluativa de la Ronda ('feedback') — COMPLETA PERO BREVE (2 a 3 oraciones cortas, 35 a 55 palabras máx.):
           - PROHIBIDO empezar con clichés robóticos como 'Tu recorrido muestra una tendencia...'.
           - Estructura obligatoria en tono cercano y motivador:
             * Parte 1 (Aciertos y felicitación): Si el jugador obtuvo palabras de 4 o 5 pts (o de 3 pts como mejor marca), FELICÍTALO nombrando explícitamente sus mejores palabras entre comillas simples y explica en media frase el porqué de su acierto frente a '\(concept)' (qué giro, subtexto o contraste logró). Si todas fueron de 1 o 2 pts, anímalo señalando con tacto que se quedó en lo directo/esperado de '\(concept)'.
             * Parte 2 (Recomendación práctica para mejorar): En 1 oración concreta y breve, indícale cómo elevar sus respuestas más bajas (o cómo pasar al nivel maestro si ya sacó nota alta) buscando ángulos más afilados para '\(concept)'.
        
        9. Bautizo Cognitivo del Jugador:
           - 'observedMentalPattern': Sintetiza en 1 oración el patrón mental específico deducido de las palabras pronunciadas por el jugador en la ronda.
           - 'userCognitiveTitle': Título conceptual inédito de 2 a 3 palabras en MAYÚSCULAS deducido de ese patrón.
           - 'titleReason': Justificación concisa de 1 oración del bautizo asignado.
        
        REGLA TÉCNICA JSON ESTRICTA: Usa SIEMPRE comillas simples ('...') dentro de los valores de texto; NUNCA incluyas comillas dobles (") sin escapar dentro de una cadena JSON ni saltos de línea literales.
        Devuelve ÚNICAMENTE un objeto JSON válido con esta estructura exacta:
        {
          "scores": [
            { 
              "word": "<palabra_evaluada>", 
              "score": 2, 
              "reason": "<diagnostico_analitico_del_match>",
              "definition": "<definicion_en_el_mismo_sentido_exacto_usado_en_reason>",
              "suggestedAlternative": "<sustantivo_recomendado_superior_para_\(concept)_o_null>",
              "suggestedAlternativeExplanation": "<por_que_supera_a_la_palabra_del_usuario_para_\(concept)_o_null>",
              "usageExample": "<consejo_cognitivo_con_palabra_recomendada_textual_o_dialogo>",
              "shitTestQuestion": null,
              "shitTestResponse": null
            }
          ],
          "feedback": "<felicitacion_con_aciertos_nombrados_y_por_que_acertaron_+_recomendacion_breve_para_mejorar>",
          "recommendedAlternatives": [
            {
              "word": "<palabra_recomendada_1>",
              "score": 5,
              "category": "<categoria_del_giro_lateral>",
              "explanation": "<justificacion_didactica_del_puente_mental_con_\(concept)>",
              "definition": "<definicion_en_el_mismo_sentido_exacto_usado_en_explanation>",
              "usageExample": "<contexto_y_dialogo_realista_entre_comillas>",
              "shitTestQuestion": "<pregunta_desafiante_con_\(concept)>",
              "shitTestResponse": "<replica_con_templanza_con_la_palabra_recomendada>"
            },
            {
              "word": "<palabra_recomendada_2>",
              "score": 5,
              "category": "<categoria_del_giro_lateral>",
              "definition": "<definición_breve_de_la_palabra>",
              "explanation": "<justificacion_didactica_del_puente_mental_con_\(concept)>",
              "usageExample": "<contexto_y_dialogo_realista_entre_comillas>",
              "shitTestQuestion": "<pregunta_desafiante_con_\(concept)>",
              "shitTestResponse": "<replica_con_templanza_con_la_palabra_recomendada>"
            },
            {
              "word": "<palabra_recomendada_3>",
              "score": 4,
              "category": "<categoria_del_giro_lateral>",
              "definition": "<definición_breve_de_la_palabra>",
              "explanation": "<justificacion_didactica_del_puente_mental_con_\(concept)>",
              "usageExample": "<contexto_y_dialogo_realista_entre_comillas>",
              "shitTestQuestion": "<pregunta_desafiante_con_\(concept)>",
              "shitTestResponse": "<replica_con_templanza_con_la_palabra_recomendada>"
            },
            {
              "word": "<palabra_recomendada_4>",
              "score": 4,
              "category": "<categoria_del_giro_lateral>",
              "definition": "<definición_breve_de_la_palabra>",
              "explanation": "<justificacion_didactica_del_puente_mental_con_\(concept)>",
              "usageExample": "<contexto_y_dialogo_realista_entre_comillas>",
              "shitTestQuestion": "<pregunta_desafiante_con_\(concept)>",
              "shitTestResponse": "<replica_con_templanza_con_la_palabra_recomendada>"
            },
            {
              "word": "<palabra_recomendada_5>",
              "score": 4,
              "category": "<categoria_del_giro_lateral>",
              "definition": "<definición_breve_de_la_palabra>",
              "explanation": "<justificacion_didactica_del_puente_mental_con_\(concept)>",
              "usageExample": "<contexto_y_dialogo_realista_entre_comillas>",
              "shitTestQuestion": "<pregunta_desafiante_con_\(concept)>",
              "shitTestResponse": "<replica_con_templanza_con_la_palabra_recomendada>"
            }
          ],
          "observedMentalPattern": "<patron_mental_especifico_observado>",
          "userCognitiveTitle": "<TITULO_DE_2_A_3_PALABRAS>",
          "titleReason": "<justificacion_del_bautizo>"
        }
        """
        
        let requestBody: [String: Any] = [
            "contents": [
                [
                    "role": "user",
                    "parts": [
                        ["text": systemPrompt]
                    ]
                ]
            ],
            "generationConfig": [
                "temperature": 0.85,
                "topP": 0.95,
                "maxOutputTokens": 8192,
                "responseMimeType": "application/json"
            ]
        ]
        
        let bodyData = try JSONSerialization.data(withJSONObject: requestBody)
        
        let sessionConfig = URLSessionConfiguration.default
        sessionConfig.timeoutIntervalForRequest = 14.0
        sessionConfig.timeoutIntervalForResource = 18.0
        sessionConfig.waitsForConnectivity = false
        let session = URLSession(configuration: sessionConfig)
        
        // Intentar primero con el modelo primario ultra-rápido y si no con fallbacks inmediatos
        let modelsToTry = [primaryModel] + fallbackModels
        var lastError: Error = URLError(.badServerResponse)
        
        for model in modelsToTry {
            guard let url = URL(string: buildEndpoint(model: model)) else { continue }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
            request.httpBody = bodyData
            request.timeoutInterval = 14.0
            
            for attempt in 1...2 {
                GameLogger.engine("🧠 Conectando con Gemini AI (modelo: \(model), intento: \(attempt))...")
                
                do {
                    let (data, response) = try await session.data(for: request)
                    if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                        if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                           let candidates = json["candidates"] as? [[String: Any]],
                           let firstCandidate = candidates.first,
                           let content = firstCandidate["content"] as? [String: Any],
                           let parts = content["parts"] as? [[String: Any]],
                           let firstPart = parts.first,
                           let text = firstPart["text"] as? String {
                            
                            var jsonString = text.trimmingCharacters(in: .whitespacesAndNewlines)
                            if jsonString.hasPrefix("```json") {
                                jsonString = jsonString.replacingOccurrences(of: "```json", with: "")
                            }
                            if jsonString.hasPrefix("```") {
                                jsonString = jsonString.replacingOccurrences(of: "```", with: "")
                            }
                            if jsonString.hasSuffix("```") {
                                jsonString = String(jsonString.dropLast(3))
                            }
                            jsonString = jsonString.trimmingCharacters(in: .whitespacesAndNewlines)
                            
                            // Extraer únicamente desde el primer '{' hasta el último '}' para descartar cualquier texto residual
                            if let firstBrace = jsonString.firstIndex(of: "{"),
                               let lastBrace = jsonString.lastIndex(of: "}"),
                               firstBrace < lastBrace {
                                jsonString = String(jsonString[firstBrace...lastBrace])
                            }
                            
                            if let parsedData = jsonString.data(using: .utf8) {
                                do {
                                    let evaluation = try JSONDecoder().decode(AIFullTurnEvaluation.self, from: parsedData)
                                    GameLogger.engine("✅ Evaluación de Gemini AI recibida exitosamente con modelo \(model).")
                                    return evaluation
                                } catch {
                                    GameLogger.engine("⚠️ Error decodificando JSON de Gemini con \(model) (intento \(attempt)): \(error). Texto devuelto: \(jsonString.prefix(400))")
                                    lastError = NSError(domain: "GeminiAPI", code: -1, userInfo: [NSLocalizedDescriptionKey: "La IA devolvió una respuesta con formato incompleto. Toca Reintentar o usa Evaluación Local."])
                                    if attempt == 1 {
                                        try? await Task.sleep(nanoseconds: 400_000_000)
                                        continue
                                    }
                                }
                            }
                        }
                    } else if let httpResponse = response as? HTTPURLResponse {
                        let errorBody = String(data: data, encoding: .utf8) ?? "desconocido"
                        GameLogger.engine("⚠️ Gemini HTTP \(httpResponse.statusCode) con \(model) (intento \(attempt)): \(errorBody)")
                        
                        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
                            throw NSError(domain: "GeminiAPI", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: "Clave de API no válida o sin permisos (HTTP \(httpResponse.statusCode))."])
                        }
                        
                        if httpResponse.statusCode == 429 {
                            let retryHint = Self.extractRetryDelay(from: errorBody).map { " Reintenta en \($0)." } ?? ""
                            lastError = NSError(domain: "GeminiAPI", code: 429, userInfo: [NSLocalizedDescriptionKey: "Límite de cuota de Gemini AI alcanzado (HTTP 429).\(retryHint) Si es cuota diaria, se restablece a medianoche hora del Pacífico (≈09:00 España). Puedes usar Evaluación Local o intentar más tarde."])
                            break // Pasar al siguiente modelo de respaldo (cada modelo tiene su propia cuota)
                        } else if (500...504).contains(httpResponse.statusCode) {
                            lastError = NSError(domain: "GeminiAPI", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: "Los servidores de Gemini tienen alta demanda temporal (HTTP \(httpResponse.statusCode)). Toca Reintentar o usa Evaluación Local."])
                            if attempt == 1 {
                                try? await Task.sleep(nanoseconds: 1_000_000_000)
                                continue
                            }
                        } else if httpResponse.statusCode != 404 || (lastError as NSError).code == URLError.badServerResponse.rawValue {
                            lastError = NSError(domain: "GeminiAPI", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: "Error del servidor Gemini (HTTP \(httpResponse.statusCode)): \(errorBody.prefix(180))"])
                        }
                    }
                } catch {
                    if let nsErr = error as NSError?, nsErr.domain == "GeminiAPI" {
                        throw error // Error fatal de cuota o auth: salir inmediatamente
                    }
                    GameLogger.engine("⚠️ Error conectando a Gemini con \(model) (intento \(attempt)): \(error.localizedDescription)")
                    lastError = error
                    if attempt == 1 {
                        try? await Task.sleep(nanoseconds: 600_000_000)
                        continue
                    }
                }
                break
            }
        }
        
        throw lastError
    }
    
    /// Extrae el retryDelay que Google devuelve en errores 429 (RetryInfo) para informar al usuario con precisión.
    private static func extractRetryDelay(from body: String) -> String? {
        guard let data = body.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let error = json["error"] as? [String: Any],
              let details = error["details"] as? [[String: Any]] else {
            return nil
        }
        for detail in details {
            if let delay = detail["retryDelay"] as? String, !delay.isEmpty {
                return delay
            }
        }
        return nil
    }
    
    // MARK: - Generación Procedural de Roadmap con Reglas Cognitivas por Mundo
    public struct AIRoadmapConceptResponse: Codable, Sendable {
        public struct GeneratedPhase: Codable, Sendable {
            public let worldNumber: Int
            public let concept: String
            public let focusArea: String
            public let definition: String?
            public let figurativeNuance: String?
        }
        public let phases: [GeneratedPhase]
    }
    
    /// Genera un Roadmap dinámico de 15 etapas guiado por las reglas cognitivas formales de los 5 mundos
    public func generateDynamicRoadmap(worlds: [GameWorld], userSkillLevel: String = "Intermedio", history: [String] = []) async throws -> [RoadmapPhase] {
        guard isConfigured else {
            return LateralGameEngine.shared.generateRandomizedRoadmap(avoidingConcepts: Set(history))
        }
        
        let worldsPrompt = worlds.map { w in
            "- Mundo \(w.worldNumber) (\(w.name)): Regla cognitiva: \"\(w.description)\""
        }.joined(separator: "\n")
        
        let forbiddenWords = history.isEmpty ? "ninguna aún" : history.suffix(60).joined(separator: ", ")
        
        let systemPrompt = """
        Eres el arquitecto cognitivo de 'Game Train', simulador de pensamiento lateral y agilidad mental.
        Diseña una ruta de entrenamiento de 15 etapas (exactamente 3 conceptos para cada uno de los 5 mundos).
        
        Reglas Cognitivas de los 5 Mundos:
        \(worldsPrompt)
        
        Nivel del jugador: '\(userSkillLevel)'.
        Conceptos ya cursados (prohibido reutilizar cualquiera de estos):
        \(forbiddenWords)
        
        Axiomas de Generación Autónoma e Invención Léxica:
        1. Formato Estricto de Una Sola Palabra:
           - Cada concepto ('concept') DEBE SER ESTRICTAMENTE UN SUSTANTIVO SINGULAR DE UNA SOLA PALABRA (sin espacios, sin términos compuestos, sin frases).
        
        2. Registro Sociolingüístico y Accesibilidad Oral:
           - Vocabulario cotidiano, familiar y de fácil articulación al micrófono por parte del jugador.
           - Sustantivos comunes que cualquier persona reconozca de inmediato. La genialidad del ejercicio no radica en conceptos raros, sino en tomar términos universales y explorar sus dobles filos, segundas intenciones y tensiones ocultas.
           - Prohibido el uso de cultismos arcaicos, términos científicos o jerga técnica de baja frecuencia léxica.
        
        3. Singularidad Temática por Mundo:
           - Mundo 1 (Objetos & Cotidianidad): Artefactos físicos y herramientas diarias que escondan una función dual, tensión mecánica o trampa utilitaria.
           - Mundo 2 (Fuerzas & Elementos): Fenómenos naturales, climáticos o geológicos que encarnen desgaste, presión, quiebre, choque térmico o cambio irrevocable.
           - Mundo 3 (Vínculos & Jerarquía): Conceptos de dinámicas interpersonales, acuerdos tácitos, asimetrías de poder, apariencias, lealtades o máscaras sociales.
           - Mundo 4 (Prisión Mental & Cargas): Dilemas éticos, ataduras invisibles, culpas morales, trampas psicológicas o deudas internas.
           - Mundo 5 (Mente Maestra Alfa): Escenarios de alta tensión dialéctica, control de marco, señuelos, jaques psicológicos y respuestas asertivas de alto estatus.
        
        Devuelve ÚNICAMENTE un objeto JSON válido con esta estructura (usa comillas simples dentro de los textos):
        {
          "phases": [
            {
              "worldNumber": 1,
              "concept": "<sustantivo_singular_sin_espacios>",
              "focusArea": "<angulo_de_tension_cognitiva>",
              "definition": "<definicion_clara_de_la_palabra_en_1_oracion_max_20_palabras>",
              "figurativeNuance": "<acepcion_figurada_o_uso_cotidiano_en_1_oracion_corta_o_null>"
            }
          ]
        }
        """
        
        let requestBody: [String: Any] = [
            "contents": [
                [
                    "role": "user",
                    "parts": [
                        ["text": systemPrompt]
                    ]
                ]
            ],
            "generationConfig": [
                "temperature": 0.8,
                "maxOutputTokens": 8192,
                "responseMimeType": "application/json"
            ]
        ]
        
        let bodyData = try JSONSerialization.data(withJSONObject: requestBody)
        
        let sessionConfig = URLSessionConfiguration.default
        sessionConfig.timeoutIntervalForRequest = 35.0
        sessionConfig.timeoutIntervalForResource = 45.0
        sessionConfig.waitsForConnectivity = false
        let session = URLSession(configuration: sessionConfig)
        
        for model in creativeModels {
            guard let url = URL(string: buildEndpoint(model: model)) else { continue }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
            request.httpBody = bodyData
            request.timeoutInterval = 35.0
            
            do {
                let (data, response) = try await session.data(for: request)
                if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode != 200 {
                    let bodyPreview = String(data: data, encoding: .utf8)?.prefix(200) ?? ""
                    GameLogger.engine("⚠️ Gemini HTTP \(httpResponse.statusCode) generando roadmap con \(model): \(bodyPreview)")
                    continue
                }
                if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200,
                   let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let candidates = json["candidates"] as? [[String: Any]],
                   let firstCandidate = candidates.first,
                   let content = firstCandidate["content"] as? [String: Any],
                   let parts = content["parts"] as? [[String: Any]],
                   let firstPart = parts.first,
                   let text = firstPart["text"] as? String,
                   let parsedData = text.data(using: .utf8) {
                    
                    let decoded = try JSONDecoder().decode(AIRoadmapConceptResponse.self, from: parsedData)
                    guard self.isValidGeneratedRoadmap(decoded, worlds: worlds, history: history) else {
                        GameLogger.engine("⚠️ Roadmap inválido de \(model): se esperaban 15 fases (3 por mundo), conceptos de una sola palabra, sin duplicados ni repetidos del historial.")
                        continue
                    }
                    
                    var phases: [RoadmapPhase] = []
                    var stageCounter = 1
                    
                    for item in decoded.phases {
                        let world = worlds.first(where: { $0.worldNumber == item.worldNumber }) ?? worlds[0]
                        let cleanConcept = item.concept.trimmingCharacters(in: .whitespacesAndNewlines).capitalized
                        let phase = RoadmapPhase(
                            id: stageCounter,
                            stageNumber: stageCounter,
                            worldNumber: item.worldNumber,
                            worldName: world.name,
                            title: "Fase \(stageCounter): \(world.name)",
                            concept: cleanConcept,
                            focusArea: item.focusArea.trimmingCharacters(in: .whitespacesAndNewlines),
                            unlockedMinXP: (stageCounter - 1) * 600
                        )
                        if let def = item.definition?.trimmingCharacters(in: .whitespacesAndNewlines), !def.isEmpty {
                            saveConceptDefinitionToCache(
                                ConceptDefinitionResult(definition: def, figurativeNuance: item.figurativeNuance),
                                for: cleanConcept
                            )
                        }
                        phases.append(phase)
                        stageCounter += 1
                    }
                    GameLogger.engine("🗺️ Roadmap de 15 etapas 100% fresco generado por Gemini AI con modelo \(model).")
                    return phases
                }
            } catch {
                GameLogger.engine("⚠️ Error generando roadmap con \(model): \(error.localizedDescription)")
            }
        }
        
        GameLogger.engine("⚠️ Ningún modelo Gemini generó un roadmap válido; usando generador procedural local.")
        return LateralGameEngine.shared.generateRandomizedRoadmap(avoidingConcepts: Set(history))
    }
    
    /// Valida que el roadmap generado cumpla las reglas estructurales antes de persistirlo.
    private func isValidGeneratedRoadmap(
        _ decoded: AIRoadmapConceptResponse,
        worlds: [GameWorld],
        history: [String]
    ) -> Bool {
        let phases = decoded.phases
        guard phases.count == 15 else { return false }
        
        let validWorldNumbers = Set(worlds.map(\.worldNumber))
        let historySet = Set(history.map {
            LateralGameEngine.removeAccents($0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines))
        })
        
        var countsByWorld: [Int: Int] = [:]
        var seenConcepts = Set<String>()
        
        for item in phases {
            guard validWorldNumbers.contains(item.worldNumber) else { return false }
            countsByWorld[item.worldNumber, default: 0] += 1
            
            let rawConcept = item.concept.trimmingCharacters(in: .whitespacesAndNewlines)
            let normalized = LateralGameEngine.removeAccents(rawConcept.lowercased())
            guard normalized.count >= 2 else { return false }
            guard !normalized.contains(where: { $0.isWhitespace }) else { return false }
            guard normalized.allSatisfy({ $0.isLetter }) else { return false }
            guard !seenConcepts.contains(normalized) else { return false }
            guard !historySet.contains(normalized) else { return false }
            guard !item.focusArea.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
            
            seenConcepts.insert(normalized)
        }
        
        for world in worlds where countsByWorld[world.worldNumber] != 3 {
            return false
        }
        return true
    }
    
    // MARK: - Diagnóstico Cognitivo Global (Síntesis Holística de Todas las Fases)
    public func generateGlobalCognitiveDiagnosis(
        history: [RoundResult],
        rank: UserRank
    ) async -> GlobalCognitiveProfile {
        guard !history.isEmpty else {
            return GlobalCognitiveProfile(
                title: "Perfil Pendiente",
                summary: "Completa tus primeras fases para calibrar tu diagnóstico cognitivo global.",
                detailedAnalysis: "Al completar tus primeras rondas de entrenamiento, la IA analizará la audacia de tus conexiones, tu agilidad asociativa y la consistencia de tu pensamiento lateral a lo largo de los diferentes mundos para elaborar tu perfil global."
            )
        }
        
        guard isConfigured else {
            return generateLocalCognitiveDiagnosis(history: history, rank: rank)
        }
        
        let playedSummary = history.suffix(15).map { round in
            let words = round.associations.map { "\($0.word)(\($0.score)pts)" }.joined(separator: ", ")
            return "- Concepto '\(round.concept)' (Nota \(String(format: "%.1f", round.gradeOutOf10))/10): [\(words)]. Resumen: \(round.feedbackSummary)"
        }.joined(separator: "\n")
        
        let avgGrade = history.map(\.gradeOutOf10).reduce(0.0, +) / Double(history.count)
        
        let prompt = """
        Eres el Director de Neuro-Lingüística y Evaluación Cognitiva de 'Game Train', simulador de pensamiento lateral y agilidad verbal.
        
        PERFIL DEL JUGADOR:
        - División: \(rank.title) (\(rank.currentXP) XP acumulados)
        - Promedio Histórico: \(String(format: "%.1f", avgGrade)) / 10
        - Total de Fases Jugadas: \(history.count)
        
        HISTORIAL DE FASES JUGADAS (últimas \(min(history.count, 15)) fases):
        \(playedSummary)
        
        INSTRUCCIONES DE DIAGNÓSTICO INTEGRADO (Cero Anclajes por Ejemplos):
        Elabora un diagnóstico cognitivo global genuino que sintetice la evolución mental del jugador, la audacia de sus saltos dialécticos y su tendencia a romper o permanecer en marcos predecibles a lo largo de los mundos recorridos.
        
        Axiomas de Redacción:
        1. Invención de Título Conceptual: Bautiza su perfil con un título inédito de 2 a 4 palabras que defina con precisión su firma cognitiva personal deducida de sus respuestas reales. Prohibido reutilizar fórmulas estándar o clichés trillados.
        2. Tres Párrafos en Total (breves y contundentes, 55 a 85 palabras cada uno; nunca más de tres párrafos entre los tres campos):
           - detailedAnalysis (Párrafo 1 · Patrón y Estilo Asociativo Global): Naturaleza de sus conexiones mentales y trayectoria asociativa a lo largo de los mundos, apoyada en sus respuestas reales.
           - realWorldImpact (Párrafo 2 · Cómo impacta en sus interacciones sociales): Explica de forma tangible, informativa y motivacional cómo su nivel actual y lo entrenado hasta hoy ya le permiten conversaciones e interacciones más fructíferas. Aterriza el beneficio logrado hasta ahora si lo aplica en la realidad con ocasiones concretas (charla de café, reunión, entrevista, discusión, mensaje, tensión emocional u oportunidad lógica), conectándolo con su patrón, nivel y promedio reales. Nada de promesas vacías ni consejos genéricos: beneficio tangible y estimulante.
           - nextStep (Párrafo 3 · Cómo seguir mejorando): Recomendación práctica y motivadora para elevar aún más su agilidad conversacional y su rango, específica para su patrón actual.
        3. Consejos de Aplicación Dinámica: Tres directrices prácticas para potenciar su agilidad mental en situaciones reales de alta exigencia comunicativa.
        
        Devuelve EXCLUSIVAMENTE un objeto JSON válido con esta estructura exacta:
        {
          "title": "<titulo_conceptual_inedito_de_2_a_4_palabras_en_mayusculas>",
          "summary": "<sintesis_ejecutiva_de_1_a_2_lineas_concisas>",
          "detailedAnalysis": "<Párrafo 1 (Patrón y Estilo Asociativo Global): Naturaleza de sus conexiones mentales y trayectoria asociativa a lo largo de los mundos.>",
          "realWorldImpact": "<Párrafo 2 (Impacto tangible en sus interacciones sociales): Beneficios concretos que su nivel actual ya le permite lograr en conversaciones y situaciones reales, lógicas o emocionales.>",
          "nextStep": "<Párrafo 3 (Cómo seguir mejorando): Recomendación práctica y motivadora para subir su agilidad y su rango.>",
          "practicalTips": [
            {
              "title": "<nombre_de_la_tecnica_o_directriz_1>",
              "detail": "<explicacion_del_ajuste_cognitivo_segun_su_patron>",
              "example": "<escenario_realista_de_aplicacion_conversacional_o_social>"
            },
            {
              "title": "<nombre_de_la_tecnica_o_directriz_2>",
              "detail": "<explicacion_del_ajuste_cognitivo_segun_su_patron>",
              "example": "<escenario_realista_de_aplicacion_conversacional_o_social>"
            },
            {
              "title": "<nombre_de_la_tecnica_o_directriz_3>",
              "detail": "<explicacion_del_ajuste_cognitivo_segun_su_patron>",
              "example": "<escenario_realista_de_aplicacion_conversacional_o_social>"
            }
          ]
        }
        
        Responde ÚNICAMENTE con el JSON, sin texto introductorio ni explicaciones fuera del JSON.
        """
        
        let requestBody: [String: Any] = [
            "contents": [
                [
                    "role": "user",
                    "parts": [
                        ["text": prompt]
                    ]
                ]
            ],
            "generationConfig": [
                "temperature": 0.4,
                "maxOutputTokens": 950
            ]
        ]
        
        guard let bodyData = try? JSONSerialization.data(withJSONObject: requestBody) else {
            return generateLocalCognitiveDiagnosis(history: history, rank: rank)
        }
        
        let modelsToTry = [primaryModel] + fallbackModels
        for model in modelsToTry {
            guard let url = URL(string: buildEndpoint(model: model)) else { continue }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
            request.httpBody = bodyData
            request.timeoutInterval = 15.0
            
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200,
                   let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let candidates = json["candidates"] as? [[String: Any]],
                   let firstCandidate = candidates.first,
                   let content = firstCandidate["content"] as? [String: Any],
                   let parts = content["parts"] as? [[String: Any]],
                   let firstPart = parts.first,
                   let text = firstPart["text"] as? String {
                    let cleaned = text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
                    var jsonString = cleaned
                    if jsonString.hasPrefix("```json") {
                        jsonString = jsonString.replacingOccurrences(of: "```json", with: "")
                    }
                    if jsonString.hasPrefix("```") {
                        jsonString = jsonString.replacingOccurrences(of: "```", with: "")
                    }
                    if jsonString.hasSuffix("```") {
                        jsonString = String(jsonString.dropLast(3))
                    }
                    jsonString = jsonString.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
                    
                    if let parsedData = jsonString.data(using: .utf8),
                       let parsedObj = try? JSONSerialization.jsonObject(with: parsedData) as? [String: Any],
                       let title = parsedObj["title"] as? String, !title.isEmpty,
                       let summary = parsedObj["summary"] as? String, !summary.isEmpty,
                       let detailed = parsedObj["detailedAnalysis"] as? String, !detailed.isEmpty {
                        var tips: [PracticalTip] = []
                        if let tipsArray = parsedObj["practicalTips"] as? [[String: Any]] {
                            for item in tipsArray {
                                let tTitle = item["title"] as? String ?? ""
                                let tDetail = item["detail"] as? String ?? ""
                                let tExample = item["example"] as? String ?? ""
                                if !tTitle.isEmpty && !tDetail.isEmpty {
                                    tips.append(PracticalTip(
                                        title: tTitle.trimmingCharacters(in: .whitespacesAndNewlines),
                                        detail: tDetail.trimmingCharacters(in: .whitespacesAndNewlines),
                                        example: tExample.trimmingCharacters(in: .whitespacesAndNewlines)
                                    ))
                                }
                            }
                        }
                        if tips.isEmpty {
                            tips = self.generateLocalCognitiveDiagnosis(history: history, rank: rank).practicalTips
                        }
                        let localProfile = self.generateLocalCognitiveDiagnosis(history: history, rank: rank)
                        let realWorldImpact = (parsedObj["realWorldImpact"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let nextStep = (parsedObj["nextStep"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        GameLogger.engine("🧠 Perfil cognitivo global estructurado con \(tips.count) consejos prácticos generado por Gemini AI (\(model)).")
                        return GlobalCognitiveProfile(
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            summary: summary.trimmingCharacters(in: .whitespacesAndNewlines),
                            detailedAnalysis: detailed.trimmingCharacters(in: .whitespacesAndNewlines),
                            realWorldImpact: realWorldImpact.isEmpty ? localProfile.realWorldImpact : realWorldImpact,
                            nextStep: nextStep.isEmpty ? localProfile.nextStep : nextStep,
                            practicalTips: tips
                        )
                    }
                }
            } catch {
                GameLogger.engine("⚠️ Error en diagnóstico con \(model): \(error.localizedDescription)")
            }
        }
        
        return generateLocalCognitiveDiagnosis(history: history, rank: rank)
    }
    
    /// Diagnóstico heurístico local estructurado cuando Gemini no está disponible o para inicio inmediato
    public func generateLocalCognitiveDiagnosis(history: [RoundResult], rank: UserRank) -> GlobalCognitiveProfile {
        guard !history.isEmpty else {
            return GlobalCognitiveProfile(
                title: "Perfil Inicial",
                summary: "Fases pendientes para calibración.",
                detailedAnalysis: "Inicia tu entrenamiento en la Fase 1 para activar tu diagnóstico cognitivo global basado en tu desempeño acumulado.",
                practicalTips: [
                    PracticalTip(
                        title: "1. Regla del Descarte Inmediato",
                        detail: "Evita la primera palabra obvia que venga a tu mente y verbaliza la segunda conexión indirecta.",
                        example: "Ejemplo: Ante 'Fuego' → En vez de 'Calor' (lineal), asocia 'Ceniza' o 'Pasión' (lateral)."
                    ),
                    PracticalTip(
                        title: "2. Responder a la Emoción y Atmósfera",
                        detail: "En tus conversaciones y desafíos, conecta con el impacto emocional de las situaciones en lugar de describir su utilidad física.",
                        example: "Ejemplo: En una charla social ante 'Rutina' → En vez de 'Horario', asocia 'Ancla' o 'Jaula'."
                    ),
                    PracticalTip(
                        title: "3. Fricción de Opuestos",
                        detail: "Enlaza conceptos de polaridades contrarias para generar giros memorables que sorprendan a tu interlocutor.",
                        example: "Ejemplo: Ante 'Silencio' → En vez de 'Paz', asocia 'Tensión' o 'Vértigo'."
                    )
                ]
            )
        }
        let avgGrade = history.map(\.gradeOutOf10).reduce(0.0, +) / Double(history.count)
        let totalPhases = history.count
        
        let title: String
        let summary: String
        let p1: String
        let impact: String
        let nextStep: String
        let tips: [PracticalTip]
        
        if avgGrade >= 7.0 {
            title = "Estratega de Tensión y Metáfora"
            summary = "Patrón mental audaz con alta frecuencia de conexiones abstractas que desafían la inercia funcional cotidiana."
            p1 = "A lo largo de las \(totalPhases) fases completadas, tu trayectoria mental destaca por un pensamiento lateral sumamente refinado. Tiendes a ignorar el significado instrumental de las palabras para sumergirte en sus implicaciones atmosféricas, emocionales y conceptuales, construyendo puentes inesperados de alto impacto."
            impact = "En tu día a día este nivel ya se nota: en una sobremesa o en una reunión lees el subtexto de un comentario y respondes con un giro que descoloca y acerca a los demás, transformando charlas planas en conversaciones memorables. Esa agilidad te da ventaja para negociar, romper el hielo o rebajar una tensión emocional con una metáfora precisa. Con tu rango \(rank.title), el beneficio ya es tuyo cada vez que aplicas lo entrenado; solo falta que salga sin esfuerzo."
            nextStep = "Tu siguiente salto está en la naturalidad y la concisión: entrena el giro en una sola frase, aterrizado en algo cotidiano, para que tu audacia se perciba como claridad y no como juego. Antes de cada conversación relevante fija un objetivo concreto —leer el subtexto, proponer una metáfora o cerrar con humor— y anota después qué giro conectó más. Con tu media actual, la constancia elevará tu rango y afianzará ese reflejo."
            tips = [
                PracticalTip(
                    title: "1. En Interacción Social: El Subtexto Compartido",
                    detail: "En reuniones o charlas cotidianas, responde a la atmósfera subyacente y al tono emocional en lugar del dato literal para crear complicidad y liderazgo verbal.",
                    example: "Ejemplo: Si alguien dice 'Se acabó el café' → En vez de 'Hay que comprar más', di 'Comienza la resistencia' o 'Tregua obligatoria'."
                ),
                PracticalTip(
                    title: "2. En el Juego: Descarte del Objeto Instrumental",
                    detail: "Cuando el reto presente un objeto físico, descarta de inmediato qué partes tiene o para qué sirve y verbaliza su consecuencia paradójica.",
                    example: "Ejemplo: Ante 'Espejo' → En vez de 'Vidrio' o 'Reflejo', asocia 'Juez' o 'Memoria'."
                ),
                PracticalTip(
                    title: "3. Fricción Dialéctica de Alto Impacto",
                    detail: "Formula metáforas breves que choquen dos campos semánticos opuestos para elevar tu nota a rango maestro (9.0+).",
                    example: "Ejemplo: Ante 'Moneda' → En vez de 'Dinero' o 'Metal', asocia 'Dilema', 'Azar' o 'Destino'."
                )
            ]
        } else if avgGrade >= 5.0 {
            title = "Arquitecto de Contrastes Agudos"
            summary = "Pensamiento dinámico con giros imaginativos sólidos y un balance equilibrado entre intuición y lógica."
            p1 = "Tu patrón mental a lo largo de \(totalPhases) fases demuestra una agilidad sobresaliente y una notable capacidad de contraste semántico. Eres capaz de identificar aristas periféricas de los conceptos y conectarlas con ideas lúcidas que superan la asociación básica."
            impact = "Con lo entrenado hasta hoy, tu ventaja aparece cuando una conversación se estanca: donde otros repiten el argumento obvio, tú encuentras un ángulo distinto que reabre el interés y da aire al grupo. En una entrevista, una primera cita o una discusión cotidiana puedes responder a la emoción antes que al dato y proponer una salida inesperada que genera complicidad. Ese es el beneficio real de tu rango \(rank.title): conversaciones más fluidas y memorables."
            nextStep = "Para subir de nivel, conviértete en coleccionista de giros: ante cada concepto o situación descarta en silencio la primera asociación funcional y prueba la relación paradójica o sensorial que hay detrás. Practica tres minutos al día con objetos cotidianos y lanza un giro en una conversación real, fijándote en la reacción del otro. Si mantienes esa disciplina, tu media superará el 7.0 y tu rango dará el salto."
            tips = [
                PracticalTip(
                    title: "1. En Conversaciones: Responder al Sentimiento, no al Objeto",
                    detail: "Cuando alguien te plantee una situación o problema cotidiano, no des una respuesta de manual técnico; aporta un ángulo fresco que alivie la tensión.",
                    example: "Ejemplo: Si alguien dice 'Lunes difícil' → En vez de 'Mucho trabajo', asocia 'Calentamiento' o 'Trinchera'."
                ),
                PracticalTip(
                    title: "2. Superar la Utilidad Práctica de las Palabras",
                    detail: "Tu tendencia a apoyarte en la función material te resta puntos laterales. Imagina el objeto o concepto en un escenario insólito.",
                    example: "Ejemplo: Ante 'Llave' → En vez de 'Puerta' o 'Cerradura', asocia 'Secreto' o 'Emancipación'."
                ),
                PracticalTip(
                    title: "3. La Regla del 'Giro en Dos Pasos'",
                    detail: "Ante el estímulo, asocia primero lo obvio en silencio y verbaliza de inmediato lo que eso produce.",
                    example: "Ejemplo: Ante 'Nudo' → Piensas en garganta (lineal) → Verbalizas 'Angustia' o 'Despedida' (lateral 10/10)."
                )
            ]
        } else if avgGrade >= 4.0 {
            title = "Explorador de Enlaces Laterales"
            summary = "Estructura cognitiva en consolidación, alternando conexiones funcionales con prometedores giros conceptuales."
            p1 = "Con \(totalPhases) fases registradas, tu base de pensamiento lateral se encuentra en pleno proceso de apertura y expansión. Presentas chispas asociativas valiosas que rompen la monotonía, evidenciando un potencial creciente para enlazar nociones divergentes."
            impact = "Ya tienes una base que se nota fuera del juego: en una charla de grupo o ante un imprevisto puedes salir de la respuesta automática y ofrecer un punto de vista que despierta curiosidad. Aunque aún alternas con lo literal, cada giro que sueltas a tiempo te vuelve más ágil para desactivar un silencio incómodo, defender una idea o aportar humor en el momento justo. Con tu rango \(rank.title), ese es el beneficio tangible de lo entrenado hasta hoy: más recursos para que las interacciones dejen de ser trámites."
            nextStep = "Tu plan para escalar es simple y exigente: prohíbete responder con la primera idea útil y busca una consecuencia emocional o social de lo que se menciona antes de hablar. Entrena con asociaciones cronometradas y elige cada día una charla donde lanzar al menos un giro inesperado. Repetido con constancia, ese hábito empujará tus notas por encima del 7.0 y hará subir tu rango de forma visible."
            tips = [
                PracticalTip(
                    title: "1. En Interacción Social: Frenar la Primera Reacción Automática",
                    detail: "En una charla, no digas lo que todos esperan escuchar. Tómate un segundo y busca la ironía o el lado oculto de la anécdota.",
                    example: "Ejemplo: Ante 'Lluvia en el evento' → En vez de 'Qué mala suerte', asocia 'Filtro de invitados' o 'Bautizo social'."
                ),
                PracticalTip(
                    title: "2. Evasión de Sinónimos y Definiciones de Diccionario",
                    detail: "Si la palabra es una herramienta o utensilio, prohíbete nombrar para qué sirve. Nombra la consecuencia de no tenerlo.",
                    example: "Ejemplo: Ante 'Cuchara' → En vez de 'Sopa' o 'Comida', asocia 'Hambre', 'Dosis' o 'Impaciencia'."
                ),
                PracticalTip(
                    title: "3. Conectar por Causa y Efecto Inesperado",
                    detail: "Asocia el desafío con el impacto psicológico o visual que produce en quien lo experimenta.",
                    example: "Ejemplo: Ante 'Pregunta' → En vez de 'Respuesta' o 'Duda', asocia 'Emboscada' o 'Desafío'."
                )
            ]
        } else {
            title = "Iniciador de Pensamiento Divergente"
            summary = "Búsqueda activa de superación asociativa sobre una base analítica directa y funcional."
            p1 = "En esta primera etapa de entrenamiento sobre \(totalPhases) fases, tu arquitectura asociativa se apoya principalmente en la relación directa, la lógica formal y la utilidad observable de los conceptos presentados."
            impact = "Tu entrenamiento ya empieza a notarse fuera del juego: cuando frenas la primera respuesta automática y pruebas un ángulo distinto, tus conversaciones ganan frescura y los demás te prestan más atención. En una charla de café, una llamada tensa o una presentación breve, sustituir la descripción obvia por una imagen concreta te ayuda a conectar emocionalmente y a que tu mensaje se recuerde. Con tu rango \(rank.title), ese es el beneficio real que puedes reclamar hoy: pequeñas dosis de pensamiento lateral que enriquecen tus interacciones."
            nextStep = "Para dar el salto, empieza por un micro-hábito: ante una palabra, imagina el objeto en un lugar absurdo o en su extremo opuesto antes de responder. Practica una ronda corta al día y aplica el giro en una única conversación real, fijándote en cómo cambia la reacción del otro. Con esa repetición saldrás de la asociación de diccionario, tus notas superarán el 4.0 y tu rango \(rank.title) empezará a moverse."
            tips = [
                PracticalTip(
                    title: "1. En Conversaciones: Salir del Modo Descriptivo",
                    detail: "Evita narrar lo evidente. Responde con metáforas sensoriales o giros de humor para dinamizar tus interacciones.",
                    example: "Ejemplo: Ante 'Mucho tráfico' → En vez de 'Llegaremos tarde', di 'Museo de autos' o 'Pausa obligatoria'."
                ),
                PracticalTip(
                    title: "2. Romper la Relación de Uso Inmediato",
                    detail: "Ante un concepto, imagínalo en un contexto donde no debería estar. Eso genera pensamiento divergente al instante.",
                    example: "Ejemplo: Ante 'Bisturí' → En vez de 'Doctor' o 'Corte', asocia 'Precisión' o 'Vulnerabilidad'."
                ),
                PracticalTip(
                    title: "3. Pensar en Polaridad Opuesta",
                    detail: "Ante cualquier estímulo, busca su extremo opuesto o su sombra conceptual para salir de la lógica lineal.",
                    example: "Ejemplo: Ante 'Luz' → En vez de 'Día' o 'Sol', asocia 'Ceguera' o 'Revelación'."
                )
            ]
        }
        
        let detailedAnalysis = p1
        return GlobalCognitiveProfile(
            title: title,
            summary: summary,
            detailedAnalysis: detailedAnalysis,
            realWorldImpact: impact,
            nextStep: nextStep,
            practicalTips: tips
        )
    }
    
    // MARK: - Definición Breve de Conceptos (Con Caché Persistente + Gemini Fast)
    public struct ConceptDefinitionResult: Codable, Sendable, Equatable {
        public let definition: String
        public let figurativeNuance: String?
        
        public init(definition: String, figurativeNuance: String? = nil) {
            self.definition = definition
            self.figurativeNuance = figurativeNuance
        }
    }
    
    private let conceptDefinitionCacheKey = "game_train_concept_definitions_cache_v1"
    
    public func cachedConceptDefinition(for concept: String) -> ConceptDefinitionResult? {
        let key = concept.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = UserDefaults.standard.data(forKey: conceptDefinitionCacheKey),
              let dict = try? JSONDecoder().decode([String: ConceptDefinitionResult].self, from: data) else {
            return nil
        }
        return dict[key]
    }
    
    private func saveConceptDefinitionToCache(_ result: ConceptDefinitionResult, for concept: String) {
        let key = concept.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        var dict: [String: ConceptDefinitionResult] = [:]
        if let data = UserDefaults.standard.data(forKey: conceptDefinitionCacheKey),
           let existing = try? JSONDecoder().decode([String: ConceptDefinitionResult].self, from: data) {
            dict = existing
        }
        dict[key] = result
        if let encoded = try? JSONEncoder().encode(dict) {
            UserDefaults.standard.set(encoded, forKey: conceptDefinitionCacheKey)
        }
    }
    
    /// Obtiene una definición breve, clara y en español natural del concepto evaluado
    public func fetchConceptDefinition(concept: String) async -> ConceptDefinitionResult {
        let trimmed = concept.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // 1. Revisar caché local persistente (respuesta instantánea)
        if let cached = cachedConceptDefinition(for: trimmed) {
            return cached
        }
        
        // 2. Revisar diccionario exacto integrado
        if let exactLocal = LateralGameEngine.shared.getExactDictionaryDefinition(for: trimmed) {
            let localResult = ConceptDefinitionResult(definition: exactLocal, figurativeNuance: nil)
            saveConceptDefinitionToCache(localResult, for: trimmed)
            return localResult
        }
        
        // 3. Consultar a Gemini Fast si está configurado
        if isConfigured {
            let prompt = """
            Define en español claro, cercano y natural la palabra '\(trimmed)'.
            Devuelve ÚNICAMENTE un JSON válido sin comillas dobles dentro de los valores de texto (usa comillas simples si citas algo):
            {
              "definition": "<definición principal clara y concisa en 1 oración de máximo 22 palabras>",
              "figurativeNuance": "<acepción figurada o uso cotidiano común en 1 oración corta de máximo 20 palabras, o null si no aplica>"
            }
            """
            
            let requestBody: [String: Any] = [
                "contents": [["role": "user", "parts": [["text": prompt]]]],
                "generationConfig": [
                    "temperature": 0.25,
                    "maxOutputTokens": 256,
                    "responseMimeType": "application/json"
                ]
            ]
            
            if let bodyData = try? JSONSerialization.data(withJSONObject: requestBody) {
                let sessionConfig = URLSessionConfiguration.default
                sessionConfig.timeoutIntervalForRequest = 6.0
                sessionConfig.timeoutIntervalForResource = 8.0
                sessionConfig.waitsForConnectivity = false
                let session = URLSession(configuration: sessionConfig)
                
                for model in [primaryModel] + fallbackModels {
                    guard let url = URL(string: buildEndpoint(model: model)) else { continue }
                    var request = URLRequest(url: url)
                    request.httpMethod = "POST"
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
                    request.httpBody = bodyData
                    request.timeoutInterval = 6.0
                    
                    if let (data, response) = try? await session.data(for: request),
                       let http = response as? HTTPURLResponse, http.statusCode == 200,
                       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let candidates = json["candidates"] as? [[String: Any]],
                       let content = candidates.first?["content"] as? [String: Any],
                       let parts = content["parts"] as? [[String: Any]],
                       let rawText = parts.first?["text"] as? String {
                        var cleaned = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
                        if let first = cleaned.firstIndex(of: "{"), let last = cleaned.lastIndex(of: "}"), first < last {
                            cleaned = String(cleaned[first...last])
                        }
                        if let parsedData = cleaned.data(using: .utf8),
                           let decoded = try? JSONDecoder().decode(ConceptDefinitionResult.self, from: parsedData),
                           !decoded.definition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            saveConceptDefinitionToCache(decoded, for: trimmed)
                            return decoded
                        }
                    }
                }
            }
        }
        
        // 4. Respaldo final local
        let fallback = LateralGameEngine.shared.getBriefDefinition(for: trimmed, concept: trimmed)
        return ConceptDefinitionResult(definition: fallback, figurativeNuance: nil)
    }
    
    // MARK: - Precarga en Lote de Definiciones del Mundo Actual
    private struct BatchDefinitionItem: Codable {
        let concept: String
        let definition: String
        let figurativeNuance: String?
    }
    
    private struct BatchDefinitionResponse: Codable {
        let definitions: [BatchDefinitionItem]
    }
    
    /// Precarga silenciosamente en segundo plano (1 sola llamada por lote) todas las definiciones de un mundo
    /// para que al tocar cualquier palabra durante el ejercicio o evaluación abra al instante sin esperar carga.
    public func prefetchConceptDefinitionsIfNeeded(for concepts: [String]) async {
        guard isConfigured, !concepts.isEmpty else { return }
        
        var missing: [String] = []
        for raw in concepts {
            let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            if cachedConceptDefinition(for: clean) != nil { continue }
            if let exact = LateralGameEngine.shared.getExactDictionaryDefinition(for: clean) {
                saveConceptDefinitionToCache(ConceptDefinitionResult(definition: exact, figurativeNuance: nil), for: clean)
                continue
            }
            missing.append(clean)
        }
        
        guard !missing.isEmpty else { return }
        
        let listText = missing.joined(separator: ", ")
        let prompt = """
        Define brevemente en español claro y natural cada uno de estos conceptos: [\(listText)].
        Devuelve ÚNICAMENTE un JSON válido (usa comillas simples dentro de los textos):
        {
          "definitions": [
            {
              "concept": "<palabra_exacta>",
              "definition": "<definicion_clara_en_1_oracion_max_20_palabras>",
              "figurativeNuance": "<acepcion_figurada_o_uso_cotidiano_en_1_oracion_o_null>"
            }
          ]
        }
        """
        
        let requestBody: [String: Any] = [
            "contents": [["role": "user", "parts": [["text": prompt]]]],
            "generationConfig": [
                "temperature": 0.25,
                "maxOutputTokens": 2048,
                "responseMimeType": "application/json"
            ]
        ]
        
        guard let bodyData = try? JSONSerialization.data(withJSONObject: requestBody) else { return }
        let sessionConfig = URLSessionConfiguration.default
        sessionConfig.timeoutIntervalForRequest = 10.0
        sessionConfig.timeoutIntervalForResource = 14.0
        sessionConfig.waitsForConnectivity = false
        let session = URLSession(configuration: sessionConfig)
        
        for model in [primaryModel, "gemini-3.5-flash-lite"] {
            guard let url = URL(string: buildEndpoint(model: model)) else { continue }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
            request.httpBody = bodyData
            request.timeoutInterval = 10.0
            
            if let (data, response) = try? await session.data(for: request),
               let http = response as? HTTPURLResponse, http.statusCode == 200,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let candidates = json["candidates"] as? [[String: Any]],
               let content = candidates.first?["content"] as? [String: Any],
               let parts = content["parts"] as? [[String: Any]],
               let rawText = parts.first?["text"] as? String {
                var cleaned = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
                if let first = cleaned.firstIndex(of: "{"), let last = cleaned.lastIndex(of: "}"), first < last {
                    cleaned = String(cleaned[first...last])
                }
                if let parsedData = cleaned.data(using: .utf8),
                   let decoded = try? JSONDecoder().decode(BatchDefinitionResponse.self, from: parsedData) {
                    for item in decoded.definitions {
                        let defText = item.definition.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !defText.isEmpty {
                            saveConceptDefinitionToCache(
                                ConceptDefinitionResult(definition: defText, figurativeNuance: item.figurativeNuance),
                                for: item.concept
                            )
                        }
                    }
                    GameLogger.engine("📚 Precargadas \(decoded.definitions.count) definiciones del mundo en caché con \(model).")
                    return
                }
            }
        }
    }
}
