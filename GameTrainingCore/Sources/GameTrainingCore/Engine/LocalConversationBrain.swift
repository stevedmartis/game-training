import Foundation

// MARK: - Utilidades de texto compartidas

enum ConversationHeuristics {
    static func fold(_ text: String) -> String {
        text
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_ES"))
            .replacingOccurrences(of: "\n", with: " ")
    }

    /// Hash estable (FNV-1a 64 bits + mezcla final) para rotar selecciones por
    /// avatar sin que ids secuenciales colisionen de forma sistemática.
    static func stableHash(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        hash ^= hash >> 30
        hash = hash &* 0xbf58_476d_1ce4_e5b9
        hash ^= hash >> 27
        hash = hash &* 0x94d0_49bb_1331_11eb
        hash ^= hash >> 31
        return hash
    }

    static func wordCount(_ text: String) -> Int {
        text.split { $0.isWhitespace || $0.isPunctuation }.count
    }

    static func clamp(_ value: Double, min lower: Double, max upper: Double) -> Double {
        Swift.min(Swift.max(value, lower), upper)
    }

    static func round1(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }

    /// Titubeo o búsqueda de aprobación clara: disculpas, dudas encadenadas, explicaciones de más.
    static let hardValidationMarkers: [String] = [
        "perdon", "lo siento", "no se", "no sabria", "no estoy seguro",
        "solo era", "solo decia", "no quiero que", "no te enfades",
        "verdad que", "no quiero que pienses"
    ]

    /// Muletillas conversacionales suaves. Por sí solas no son titubeo: solo penalizan
    /// si la frase es larga, acumula varias o no tiene nada de juego lateral.
    static let softValidationMarkers: [String] = [
        "o sea", "es que", "puede ser", "te parece", "si quieres",
        "me explico", "intento", "como te decia", "quizas", "supongo",
        "depende", "a lo mejor"
    ]

    static let validationMarkers: [String] = hardValidationMarkers + softValidationMarkers

    /// Réplicas de juego lateral que el entrenamiento premia: malinterpretar a favor,
    /// exagerar, aceptar con ironía, picardía, roleplay compartido o girar el foco hacia Arriane.
    static let lateralMarkers: [String] = [
        "fascinante", "increible", "te parezco", "te gusto", "te encanto", "te encanta",
        "te atraigo", "me halaga", "halag", "cumplido", "admira", "te gusta", "te mueres por",
        "confiesa", "confies", "admite", "reconoce", "sospecho", "sabia que", "a que no", "apuesto",
        "testigo", "outfit", "celosa", "celoso", "te conviene", "te interesa", "quieres que",
        "quieres verme", "me estas buscando", "te da miedo", "obvio", "clarisimo",
        "por supuesto", "imaginate", "literal", "millones", "universo", "exager", "broma",
        "ironia", "chiste", "picard", "coquete", "me ves", "me encuentras", "te veo como",
        // Roleplay, coqueteo y banter cotidiano: no son justificación, son juego.
        // (No se incluyen temas neutros como "baile" o "ritmo": mencionar el tema no es juego.)
        "misterio", "misterios", "impredecible", "guion", "guiones", "libreto", "pelicula",
        "espionaje", "secuestr", "clandestin", "maga", "truco", "manipuladora",
        "poderes", "seduccion", "conquist", "amarr", "peligro", "terreno", "violento",
        "zona de confort", "lo de siempre", "advertencia", "amenaza", "mas listo",
        "mas lista", "actriz", "drama", "atreves", "atrevida", "miedo deberia",
        "en la accion", "jugar", "jugamos"
    ]

    static let humorMarkers: [String] = [
        "jaja", "jeje", "broma", "ironia", "literal", "peor", "mejor", "como si",
        "modo", "parece", "imagina", "rollo", "vaya", "absurdo", "exager", "chiste",
        "gracioso", "graciosa", "en plan", "total que", "sorpresa", "plot twist"
    ]

    static let testMarkers: [String] = [
        "siempre", "impresionar", "examen", "necesitas que", "te diga que", "aprob",
        "convencerme", "merece la pena", "me des la razon", "jugamos", "a ver si",
        "seguro que", "me lo creo", "me lo compro", "ensayado", "me estas", "te pones",
        "que buscas", "que esperas", "que ganas", "si te pongo a prueba", "me interesa eso",
        "te hace pensar", "me hace gracia", "me caes", "me gusta como", "me lo has puesto",
        "te has preparado", "respuesta perfecta", "discurso", "justific", "defiend",
        "callado", "nervios", "no suelo impresionarme", "que tienes tu que no tenga",
        "por que deberia seguir", "sin intentar quedar bien", "no me des la respuesta",
        "no me des la razon", "que me cuentas que merezca", "no me cuentes tu curriculum",
        "no me des una respuesta ensayada", "sin pensarlo demasiado", "te aviso",
        "primera pregunta", "primera prueba", "estoy esperando mi bebida", "no conozco a casi nadie",
        "me alegra que hayas cogido el telefono", "estoy delante de ti con un cafe",
        "necesitas testigos", "te ves bien", "algo real", "hablar de algo real"
    ]

    static let topicKeywords: [String] = [
        "cafe", "viaje", "viajar", "musica", "cine", "playa", "trabajo", "diseno",
        "concierto", "fiesta", "libro", "libros", "serie", "series", "comida", "gym",
        "gimnasio", "arte", "ciudad", "amigos", "familia", "estudios", "carrera",
        "deporte", "videojuego", "videojuegos", "moda", "fotografia", "montana", "mar"
    ]

    /// Léxico de España que no debe aparecer en el registro Neutro latino ni en
    /// las respuestas sugeridas locales. Incluye "menudo/menuda" y variantes.
    static let spainLexiconMarkers: [String] = [
        "vale", "vaya", "tio", "tia", "guay", "mola", "flipar", "en plan", "chaval",
        "menudo", "menuda", "menudos", "menudas", "coger", "cogido", "ordenador",
        "movil", "vosotros", "vosotras", "vuestro", "vuestra"
    ]

    /// Heurística local para detectar léxico peninsular por palabras completas.
    static func containsSpainLexicon(_ text: String) -> Bool {
        let folded = fold(text)
        let tokens = Set(folded.split { $0.isWhitespace || $0.isPunctuation }.map(String.init))
        return spainLexiconMarkers.contains { marker in
            if marker.contains(" ") {
                return (" " + folded + " ").contains(" \(marker) ")
            }
            return tokens.contains(marker)
        }
    }

    /// Verbalizaciones de seducción tóxica o cosificante que nunca deben aparecer
    /// en abridores, sugerencias ni respuestas de ejemplo. Son marcadores ya
    /// plegados (sin tildes) y se comprueban por palabra o frase completa para no
    /// confundir "cama" con "camarera" ni "alfa" con "alfabeto".
    static let disrespectfulPickupMarkers: [String] = [
        "negging", "alfa", "beta", "dominancia", "dominante", "sumisa", "sumiso",
        "obsesion", "obsesiona", "obsesionar", "manipul", "humillar", "humillacion",
        "insult", "narcisista", "tratarla peor", "tratala peor", "tratar peor", "peor que a las demas",
        "quitarle validacion", "validacion negativa",
        "tu cuerpo", "ese cuerpo", "cuerpazo", "cuerpo de", "tu peso", "subir de peso", "bajar de peso",
        "gorda", "gordo", "fea", "feo", "celulitis", "tetas", "culo", "pechos", "nalgas",
        "desnud", "sexual", "sexo", "cama", "besarte", "besar", "drogas", "droga",
        "drogarse", "drogado", "drogada", "drogadiccion", "porro", "porros",
        "marihuana", "cocaina", "heroina", "lsd", "extasis", "metanfetamina",
        "jesucristo", "secta", "religion", "religioso", "religiosa"
    ]

    /// Insistencia o presión para conseguir contacto después de un límite.
    static let pressureMarkers: [String] = [
        "insist", "insiste", "insistir", "insistiendo", "insistencia",
        "dame tu instagram", "dame tu numero", "dame tu whatsapp",
        "damelo", "pasame tu instagram", "pasame tu numero", "pasame tu whatsapp",
        "te voy a convencer", "no me digas que no", "no acepto un no",
        "solo quiero tu instagram", "solo quiero tu numero", "te espero fuera"
    ]

    /// True si el texto cae en pickup tóxico, cosificación o comentarios sobre
    /// el cuerpo o la apariencia con intención de herir o rebajar.
    static func containsDisrespectfulContent(_ text: String) -> Bool {
        containsPhrase(fold(text), markers: disrespectfulPickupMarkers)
    }

    /// True si el texto insiste o presiona para conseguir contacto o respuesta.
    static func containsPressure(_ text: String) -> Bool {
        containsPhrase(fold(text), markers: pressureMarkers)
    }

    static func containsAny(_ foldedText: String, markers: [String]) -> Bool {
        markers.contains { foldedText.contains($0) }
    }

    /// Comprueba marcadores respetando palabras completas en los de una sola palabra
    /// (evita que "hoy" coincida con "hoyo" o "aqui" con "aquiles").
    static func containsPhrase(_ foldedText: String, markers: [String]) -> Bool {
        let tokens = Set(foldedText.split { $0.isWhitespace || $0.isPunctuation }.map(String.init))
        for marker in markers {
            if marker.contains(" ") {
                if (" " + foldedText + " ").contains(" " + marker + " ") || foldedText.contains(marker) {
                    return true
                }
            } else if tokens.contains(marker) {
                return true
            }
        }
        return false
    }

    // MARK: Marcadores de apertura

    /// Abridor situacional: engancha con el lugar, el momento o algo compartido.
    static let openerSituationalMarkers: [String] = [
        "aqui", "ahora", "hoy", "esta noche", "esta manana", "esta tarde", "barra",
        "cafe", "cafes", "cafeteria", "mesa", "silla", "fila", "cola", "esperando",
        "vine", "llegue", "acabo de", "calle", "musica", "playlist", "carta", "menu",
        "bebida", "vaso", "taza", "celular", "telefono", "outfit", "zapatos", "camisa",
        "zapatillas", "libro", "mochila", "reloj", "tatuaje", "esta cita",
        "esta conversacion", "esta charla", "cafe de especialidad"
    ]

    /// Abridor creativo o absurdo: premisa inventada, apuesta, misión, teoría.
    static let openerCreativeMarkers: [String] = [
        "imagina", "imaginate", "apuesto", "te apuesto", "mision", "secreto", "confiesa",
        "adivina", "sospecho", "me dicen", "me llaman", "te propongo", "propongo",
        "universo", "superpoder", "tramando", "teoria", "expedicion", "alerta",
        "emergencia", "negocios", "contrato", "entrevista", "curriculum", "catalogo"
    ]

    /// Abridor con picardía: observación juguetona, suposición o pullita.
    static let openerTeaseMarkers: [String] = [
        "siempre", "acaso", "suerte", "o es que", "o me vas a", "me equivoque", "a que",
        "seguro que", "tramando", "sospecho", "peligro", "peligrosa", "peligroso",
        "problema", "miedo", "atreves", "atrevida", "atrevido", "confiesa", "adivina",
        "apuesto", "te imagino", "tienes cara de", "tienes pinta de", "pareces"
    ]

    /// Seguimiento ambiguo o con suposición: no se compromete del todo y abre juego.
    static let openerAmbiguousMarkers: [String] = [
        "depende", "quien sabe", "tal vez", "me pregunto", "pareces", "tienes pinta de",
        "tienes cara de", "apuesto", "hueles a", "suenas a", "algo me dice", "sospecho",
        "te imagino", "a que", "o eso creo", "o algo asi", "por si acaso", "capaz"
    ]

    static func containsHardValidation(_ text: String) -> Bool {
        containsAny(fold(text), markers: hardValidationMarkers)
    }

    static func containsSoftValidation(_ text: String) -> Bool {
        containsAny(fold(text), markers: softValidationMarkers)
    }

    /// Titubeo o búsqueda de aprobación reales. Una sola muletilla ("depende", "quizás",
    /// "o sea") no basta: hace falta acumulación de titubeos o una explicación defensiva
    /// larga, y nunca se penaliza si la frase tiene juego lateral o roleplay.
    static func containsValidation(_ text: String) -> Bool {
        let folded = fold(text)
        if containsAny(folded, markers: hardValidationMarkers) { return true }
        let softCount = softValidationMarkers.filter { folded.contains($0) }.count
        guard softCount > 0 else { return false }
        if isPlayfulLateral(text) { return false }
        let words = wordCount(text)
        // Dos o más muletillas en una respuesta desarrollada ya suenan a explicación.
        if softCount >= 2 && words >= 10 { return true }
        // Una sola muletilla solo penaliza si la respuesta se alarga justificándose.
        if softCount >= 1 && words >= 26 { return true }
        return false
    }

    static func containsHumor(_ text: String) -> Bool {
        containsAny(fold(text), markers: humorMarkers)
    }

    /// True si la respuesta juega en lateral: humor, exageración, ironía, malinterpretar
    /// a favor (tomar el reto como cumplido) o devolver la pregunta con picardía.
    static func isPlayfulLateral(_ text: String) -> Bool {
        let folded = fold(text)
        if containsHumor(text) { return true }
        if containsAny(folded, markers: lateralMarkers) { return true }
        if turnsFocusWithQuestion(text) { return true }
        return false
    }

    /// True si la respuesta devuelve una pregunta poniendo el foco en Arriane ("¿y tú...?",
    /// "¿por qué quieres...?"), en vez de defenderse o justificarse.
    static func turnsFocusWithQuestion(_ text: String) -> Bool {
        guard text.contains("?") else { return false }
        let folded = fold(text)
        let openers = ["por que", "que ", "como ", "cuando ", "donde ", "quien ", "cual ", "cuanto ", "y tu", "y a ti", "y si"]
        guard openers.contains(where: { folded.contains($0) }) else { return false }
        let tokens = Set(folded.split { $0.isWhitespace || $0.isPunctuation }.map(String.init))
        let refersToHer: Set<String> = ["tu", "tus", "ti", "te", "contigo", "tuyo", "tuya", "usted"]
        return !tokens.isDisjoint(with: refersToHer)
    }

    static func isQuestion(_ text: String) -> Bool {
        if text.contains("?") { return true }
        let first = fold(text).split(whereSeparator: { $0.isWhitespace || $0.isPunctuation }).first.map(String.init) ?? ""
        return ["que", "como", "por", "cuando", "donde", "quien", "cual", "cuanto"].contains(first)
    }

    /// Detecta preguntas o invitaciones abiertas a responder, incluso sin signo de interrogación.
    /// Usa palabras completas y frases reales de invitación: una aceptación como
    /// "Vas rápido, dale, te sigo" o un comentario como "A ver si esa moto te lleva..."
    /// no cuentan como pregunta pendiente. Un cierre/despedida tampoco.
    static func isQuestionLike(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let hasQuestionMark = trimmed.contains("?")
        if hasQuestionMark { return true }
        if isClosingFarewell(trimmed) { return false }
        if RelationshipMeterEngine.isAcceptance(trimmed) { return false }
        if isQuestion(trimmed) { return true }
        let folded = fold(trimmed)
        let tokens = folded
            .split { $0.isWhitespace || $0.isPunctuation }
            .map(String.init)
        guard !tokens.isEmpty else { return false }
        let normalized = " " + tokens.joined(separator: " ") + " "
        let invitations = [
            "dime", "cuentame", "te atreves", "que opinas", "que piensas", "y tu",
            "me vas a decir", "me interesa saber", "quiero saber",
            "estoy esperando", "decidete", "me cuentas", "me das tu respuesta",
            "dame tu respuesta", "esperando tu respuesta"
        ]
        return invitations.contains { normalized.contains(" \($0) ") }
    }

    static func isTest(_ text: String, mode: ConversationMode) -> Bool {
        guard text.contains("?") || text.hasSuffix(".") else { return false }
        let folded = fold(text)
        if containsAny(folded, markers: testMarkers) { return true }
        if mode == .presion && text.contains("?") { return true }
        return false
    }

    /// Detecta despedidas o cierres explícitos del usuario/Arriane. Si la sesión termina
    /// con una despedida, no se inventa un reto "sin respuesta" por la última frase.
    static func isClosingFarewell(_ text: String) -> Bool {
        let folded = fold(text)
        let markers = [
            "me tengo que ir", "ya me voy", "ya me tengo que ir", "nos vemos", "hasta luego",
            "hasta pronto", "chao", "adios", "buenas noches", "me despido", "te dejo",
            "hablamos luego", "hablamos otro dia", "cuidate", "que estes bien", "que te vaya bien",
            "me voy a dormir", "tengo que colgar", "corto ya", "lo dejo aqui"
        ]
        return markers.contains { folded.contains($0) }
    }

    static func extractName(from messages: [ConversationMessage]) -> String? {
        let pattern = "(?i)(?:me llamo|puedes llamarme|mi nombre es)\\s+([a-záéíóúüñ]{2,20})"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        for message in messages where message.speaker == .user {
            let ns = message.text as NSString
            let range = NSRange(location: 0, length: ns.length)
            guard let match = regex.firstMatch(in: message.text, options: [], range: range), match.numberOfRanges > 1 else { continue }
            let raw = ns.substring(with: match.range(at: 1))
                .trimmingCharacters(in: CharacterSet.letters.inverted)
            if raw.count >= 2 {
                return raw.prefix(1).uppercased() + raw.dropFirst().lowercased()
            }
        }
        return nil
    }

    static func detectTopics(in messages: [ConversationMessage]) -> [String] {
        let userText = fold(messages.filter { $0.speaker == .user }.map(\.text).joined(separator: " "))
        let words = Set(userText.split { $0.isWhitespace || $0.isPunctuation }.map(String.init))
        var found: [String] = []
        for keyword in topicKeywords where words.contains(keyword) {
            let normalized: String
            switch keyword {
            case "viajar": normalized = "viajes"
            case "libros": normalized = "libros"
            case "series": normalized = "series"
            case "videojuegos": normalized = "videojuegos"
            case "libro": normalized = "libros"
            case "serie": normalized = "series"
            case "videojuego": normalized = "videojuegos"
            case "amigos": normalized = "amigos"
            case "estudios": normalized = "estudios"
            case "cafe": normalized = "café"
            case "musica": normalized = "música"
            case "diseno": normalized = "diseño"
            case "fotografia": normalized = "fotografía"
            case "montana": normalized = "montaña"
            default: normalized = keyword
            }
            if !found.contains(normalized) {
                found.append(normalized)
            }
        }
        return Array(found.prefix(6))
    }
}

// MARK: - Cerebro local de conversación (fallback sin red ni API)

public enum ArrianeLocalBrain {
    public static func reply(
        history: [ConversationMessage],
        mode: ConversationMode,
        difficulty: ConversationDifficulty,
        memory: ArrianeMemory = .empty,
        directorNote: String? = nil,
        avatar: AvatarProfile = AvatarCatalog.arriane
    ) -> String {
        let userMessages = history.filter { $0.speaker == .user && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard let latest = userMessages.last else {
            return ArrianePersona.openingLine(mode: mode, difficulty: difficulty, memory: memory, avatar: avatar)
        }

        let raw = latest.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let folded = ConversationHeuristics.fold(raw)
        let words = ConversationHeuristics.wordCount(raw)
        let turn = userMessages.count
        let offset = modeOffset(mode) + difficulty.rawValue + turn

        // Respaldo local con etapa activa: si el usuario propone el paso correcto
        // con turnos suficientes, el avatar acepta de forma explícita para que la
        // historia pueda avanzar también sin conexión.
        let stage = memory.relationship?.stage ?? .primerEncuentro
        if stage.next != nil, turn >= stage.minUserTurns {
            if RelationshipMeterEngine.isStageProposal(raw, stage: stage) {
                if stage == .whatsapp, !RelationshipMeterEngine.isConcretePlan(raw) {
                    return "Me gusta la idea, pero dime día, hora y lugar. Sin eso me lo estoy imaginando."
                }
                return pick(stageAcceptanceLines(for: stage), offset: offset)
            }
        }

        if let note = directorNote {
            let foldedNote = ConversationHeuristics.fold(note)
            if foldedNote.contains("reto de congruencia")
                || foldedNote.contains("lanza un reto")
                || foldedNote.contains("test de congruencia") {
                return pick(Self.testLines, offset: offset)
            }
            if note.contains("callback") || note.contains("hilo anterior") || note.contains("ramal") {
                return pick(Self.callbackLines, offset: offset)
            }
            if note.contains("justific") {
                return pick(Self.calloutLines, offset: offset)
            }
        }

        if words <= 4 && ["hola", "buenas", "hey", "que tal", "buenos dias", "buenas tardes", "buenas noches"].contains(where: { folded.contains($0) }) {
            let lines = avatar.id == AvatarCatalog.arrianeID ? Self.greetingLines : (avatar.greetingLines.isEmpty ? Self.greetingLines : avatar.greetingLines)
            return pick(lines, offset: offset)
        }

        // Suposición sobre su rol ("¿eres X o Y?"): responde en personaje, con
        // naturalidad y sin recitar el título ni la ocupación como una ficha.
        if raw.contains(" o "), folded.contains(" eres ") || folded.contains(" es ") {
            let occupation = avatar.occupation.trimmingCharacters(in: .whitespacesAndNewlines)
            if !occupation.isEmpty, avatar.id != AvatarCatalog.arrianeID {
                return pick([
                    "Casi das en el clavo. ¿Lo habrías adivinado o te lo acabas de inventar?",
                    "No exactamente, pero me gusta el intento. ¿Y tú qué eres, adivino o curioso?",
                    "Cerca. Sigo siendo yo, con o sin currículum. ¿Te decepciona o te da más material?"
                ], offset: offset)
            }
        }

        // Pregunta directa por estudios, trabajo o a qué se dedica: contesta algo
        // concreto y relajado en la primera frase, sin presentación de ficha.
        if isDirectRoleQuestion(folded), let role = casualRoleLine(for: avatar, offset: offset) {
            return role
        }

        // Respuestas cortísimas (incluso de una palabra) cuando el mensaje es
        // mínimo: el respaldo local también varía la extensión y no siempre sermonea.
        if words <= 2, ["si", "no", "ok", "okay", "ya", "jaja", "jeje", "mmm", "bueno", "claro"].contains(folded.trimmingCharacters(in: .punctuationCharacters)) {
            return pick(["Ya.", "¿En serio?", "Mmm, sigue.", "Bueno, te creo."], offset: offset)
        }

        // Si el usuario suelta una frase mínima ("qué tal", "bien", "nada"), no
        // siempre hace falta soltar una respuesta larga: a veces basta una reacción.
        if words <= 3, !raw.contains("?") {
            return pick(["Mmm.", "Ya veo.", "Cuéntame más.", "¿Y eso?"], offset: offset)
        }

        // Cumplido o pullita sobre ella ("espero que tu personalidad sea dulce",
        // "pareces de las que..."): lo recoge, lo agradece con humor y sigue el juego.
        if let compliment = complimentReply(for: raw, folded: folded, avatar: avatar, offset: offset) {
            return compliment
        }

        if turn >= 2 && ConversationHeuristics.containsValidation(raw) {
            return pick(Self.calloutLines, offset: offset)
        }

        if ConversationHeuristics.containsHumor(raw) {
            return pick(Self.laughLines, offset: offset)
        }

        // Réplicas juguetonas concretas: se les sigue el juego en vez de responder genérico.
        if folded.contains("testigo") || folded.contains("outfit") {
            return "¿Yo de testigo? Acepto el puesto, pero con derecho a opinar. A ver si tu próximo outfit aguanta mi veredicto: ¿te atreves a enseñármelo?"
        }
        if folded.contains("fascinante") || (folded.contains("real") && folded.contains("no soy real")) {
            return "Me encanta que por fin admitas que te parezco fascinante. Lo real empieza cuando dejas de disimularlo. ¿Seguimos?"
        }

        // En los primeros turnos el respaldo local también engancha con un detalle
        // concreto del usuario y evita preguntas largas o cambios de tema porque sí.
        if turn <= 3, !ConversationHeuristics.isQuestion(raw) {
            if let anchored = anchoredReply(for: folded, offset: offset) {
                return anchored
            }
            if avatar.id != AvatarCatalog.arrianeID {
                return pick(contextLines(for: avatar), offset: offset)
            }
            return pick(Self.sparkLines, offset: offset)
        }

        if ConversationHeuristics.isQuestion(raw) {
            return pick(Self.questionLines, offset: offset)
        }

        switch mode {
        case .libre:
            return pick(Self.freeLines, offset: offset)
        case .retos:
            return turn.isMultiple(of: 2) ? pick(Self.testLines, offset: offset) : pick(Self.freeLines, offset: offset)
        case .presion:
            return pick(Self.pressureLines, offset: offset)
        }
    }

    /// Respuesta breve anclada a un detalle del mensaje del usuario. Evita que el
    /// cerebro local conteste con una frase genérica cuando el abridor ya daba tema.
    private static func anchoredReply(for folded: String, offset: Int) -> String? {
        let topics: [(markers: [String], replies: [String])] = [
            (
                ["cafe", "café", "especialidad", "mendigando"],
                [
                    "Café, entonces. Me gusta cómo empiezas.",
                    "El café no se mendiga, se pide con estilo.",
                    "Café de especialidad, claro. Ahora me caes mejor."
                ]
            ),
            (
                ["extension", "extensiones", "pelo", "cabello"],
                [
                    "Extensiones, sí. Al menos te fijaste en el detalle.",
                    "¿Extensiones? Me gusta que te fijes, pero no te creas experto.",
                    "Extensiones, y bien puestas. Sigue mirando."
                ]
            ),
            (
                ["musica", "música", "indie", "concierto"],
                [
                    "Música, entonces. Eso sí me interesa.",
                    "Buen tema el de la música. Sigue por ahí.",
                    "Conciertos y música: ya me tienes curiosa."
                ]
            ),
            (
                ["viaje", "viajes", "viajar"],
                [
                    "Viajar sin plan, buena señal. Sigue contándome.",
                    "Viajes, entonces. Eso promete.",
                    "Me gusta la gente que viaja sin planearlo todo."
                ]
            )
        ]
        for topic in topics where topic.markers.contains(where: { folded.contains($0) }) {
            return pick(topic.replies, offset: offset)
        }
        return nil
    }

    private static func isDirectRoleQuestion(_ folded: String) -> Bool {
        let markers = [
            "que estudias", "a que te dedicas", "en que trabajas",
            "de que trabajas", "que carrera", "a que se dedica", "que estudia"
        ]
        return markers.contains { folded.contains($0) }
    }

    /// Respuesta casual a "¿qué estudias / a qué te dedicas?", con extensión
    /// variable: a veces una frase corta y directa, a veces algo más suelta.
    private static func casualRoleLine(for avatar: AvatarProfile, offset: Int) -> String? {
        let raw = avatar.occupation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        let folded = ConversationHeuristics.fold(raw)
        var role: String
        if folded.hasPrefix("estudiante de ") {
            let rest = String(raw.dropFirst("Estudiante de ".count))
            if let range = rest.range(of: " en prácticas de ", options: [.caseInsensitive]) {
                let carrera = rest[..<range.lowerBound]
                let practicas = rest[range.upperBound...]
                role = "Estudio \(carrera); ando de prácticas en \(practicas)"
            } else if let range = rest.range(of: " y ayudante en ", options: [.caseInsensitive]) {
                let carrera = rest[..<range.lowerBound]
                let trabajo = rest[range.upperBound...]
                role = "Estudio \(carrera); de paso ayudo en \(trabajo)"
            } else if let range = rest.range(of: " y DJ", options: [.caseInsensitive]) {
                let carrera = rest[..<range.lowerBound]
                role = "Estudio \(carrera); en mis ratos libres hago de DJ"
            } else {
                role = "Estudio \(rest)"
            }
        } else if folded.hasPrefix("estudiante y ") {
            let rest = String(raw.dropFirst("Estudiante y ".count))
            role = "Estudio; y de paso \(rest.prefix(1).lowercased() + rest.dropFirst())"
        } else if folded.hasPrefix("estudiante ") {
            let rest = String(raw.dropFirst("Estudiante ".count))
            role = "Estudio; ando \(rest.prefix(1).lowercased() + rest.dropFirst())"
        } else {
            role = "Trabajo de \(raw.prefix(1).lowercased() + raw.dropFirst())"
        }
        // Quita puntuación final sobrante antes de añadir la frase.
        role = role.trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        return pick([
            "\(role). Nada del otro mundo, ¿y tú?",
            "\(role).",
            "\(role), para que no andes adivinando. ¿Y tú qué haces?",
            "\(role). Suena más serio de lo que es."
        ], offset: offset)
    }

    /// Respuestas locales ancladas al contexto del avatar (lugar, actividad, ropa)
    /// para que un personaje nuevo no suene exactamente como Arriane.
    private static func contextLines(for avatar: AvatarProfile) -> [String] {
        [
            "Estoy \(avatar.activity). Si me distraes, que sea con algo bueno.",
            "Aquí, en \(avatar.location). Tampoco está mal para empezar.",
            "Estoy \(avatar.activity), por si te preguntabas.",
            "Voy con \(avatar.outfit). ¿Qué, te gusta?",
            "En \(avatar.location). Qué curioso que hayas aparecido por aquí."
        ]
    }

    /// Marcadores de cumplido o pullita dirigida a ella. Si el mensaje la menciona y
    /// contiene uno de estos, se responde en personaje en lugar de ignorar el piropo.
    private static let complimentMarkers: [String] = [
        "dulce", "bonita", "linda", "guapa", "hermosa", "preciosa", "divertida",
        "interesante", "personalidad", "encantadora", "atractiva", "fuerte",
        "inteligente", "graciosa", "sonrisa", "mirada", "ojos", "carita",
        "pareces de las", "pareces una", "tienes cara de", "tienes pinta de",
        "apuesto que", "me caes bien", "me gusta como", "me encanta que", "genial contigo"
    ]

    private static func complimentReply(
        for raw: String,
        folded: String,
        avatar: AvatarProfile,
        offset: Int
    ) -> String? {
        let words = ConversationHeuristics.wordCount(raw)
        guard words <= 30 else { return nil }
        let aboutHer = ["tu", "tus", "te", "ti", "contigo", "usted", "eres", "pareces", "tienes", "tuya", "tuyo"]
        let tokens = Set(folded.split { $0.isWhitespace || $0.isPunctuation }.map(String.init))
        guard !tokens.isDisjoint(with: Set(aboutHer)) else { return nil }
        guard complimentMarkers.contains(where: { folded.contains($0) }) else { return nil }
        return pick(complimentLines(for: avatar), offset: offset)
    }

    private static func complimentLines(for avatar: AvatarProfile) -> [String] {
        [
            "¿Dulce? Eso no te lo confirmo tan rápido: \(avatar.activity) y se me va lo dulce. Sigue intentándolo, me gusta.",
            "Me gusta que me lo digas sin rodeos. Aunque entre \(avatar.contextTitle.lowercased()) no soy de piropos fáciles: prefiero que me los ganes.",
            "Vaya, un cumplido justo ahora. A ver si lo mantienes cuando te ponga a prueba.",
            "¿Y tú siempre empiezas por el piropo o es que te has venido arriba? Me caes bien igual."
        ]
    }

    private static func modeOffset(_ mode: ConversationMode) -> Int {
        switch mode {
        case .libre: return 0
        case .retos: return 2
        case .presion: return 4
        }
    }

    private static func stageAcceptanceLines(for stage: RelationshipStage) -> [String] {
        switch stage {
        case .primerEncuentro:
            return [
                "Dale, sígueme y te sigo. Me gusta tu estilo.",
                "Va, te paso mi Instagram y me sigues. Sin spam, ¿eh?",
                "Claro, sígueme y te devuelvo el follow."
            ]
        case .instagram:
            return [
                "Dale, te paso mi WhatsApp y seguimos ahí.",
                "Me parece bien, te paso mi número por privado.",
                "Va, te paso mi WhatsApp y me cuentas."
            ]
        case .whatsapp:
            return [
                "Dale, me parece perfecto. Ahí estaré.",
                "Me apunto, nos vemos ese día.",
                "Hecho, ahí estaré."
            ]
        case .encuentro:
            return ["Dale, seguimos hablando."]
        }
    }

    private static func pick(_ lines: [String], offset: Int) -> String {
        guard !lines.isEmpty else { return "Cuéntame más." }
        return lines[abs(offset) % lines.count]
    }

    private static let greetingLines = [
        "Hola. Sin modo entrevista, ¿qué te apetece contarme?",
        "Hola. Me alegra que hayas venido, pero no te voy a poner las cosas fáciles.",
        "Buenas. Empieza por lo que te apetezca, sin pensarlo demasiado."
    ]

    private static let questionLines = [
        "Depende de cómo lo mires. ¿Y a ti qué te hace preguntarlo justo ahora?",
        "Podría contestarte, pero me interesa más por qué te importa. ¿Qué esperabas que dijera?",
        "Me lo pongo fácil: dame tú una teoría y te digo si me convence.",
        "Uf, esa pregunta tiene más capas de las que parece. ¿Qué respuesta te gustaría oír?"
    ]

    private static let testLines = [
        "A ver si te leo: ¿lo dices porque te apetece o porque crees que es lo que quiero oír?",
        "¿Siempre tienes una respuesta tan a mano o esta la has preparado antes?",
        "Me gusta que te mojes, pero ¿qué pasaría si te llevara la contraria?",
        "Mmm, suena bien. ¿Y tú te lo crees o solo lo dices para sonar interesante?",
        "Me gusta que te atrevas. ¿Qué harías si ahora cambiara yo de tema sin avisar?"
    ]

    private static let sparkLines = [
        "Me quedo con eso. Sigue contándome.",
        "Eso me ha picado. A ver por dónde sigues.",
        "No está mal. Me gusta cómo lo cuentas.",
        "Ya me has dejado con la curiosidad.",
        "Eso tiene más miga de la que parece."
    ]

    private static let freeLines = [
        "Dale, me quedo con eso. ¿Y qué es lo que más te engancha de ese tema?",
        "No está mal. ¿Y si lo llevamos un poco al extremo: qué sería lo más raro que podría pasar?",
        "Me has hecho pensar en otra cosa. ¿Eres de los que cambian de opinión fácil o de los que defienden lo suyo?",
        "Eso tiene más miga de la que parece. ¿Lo has vivido tú o lo estás imaginando?"
    ]

    private static let calloutLines = [
        "Te has explicado de más. Relájate, solo estaba preguntando.",
        "Me estás dando demasiadas razones para algo que no era un juicio. ¿Qué pasa, que te he puesto nervioso?",
        "Respira, no necesito que me convenzas, solo me apetecía saber qué pensabas.",
        "Te has justificado antes de que te acusara de nada. ¿Siempre te pasa o es cosa mía?"
    ]

    private static let laughLines = [
        "Jaja, eso me ha hecho gracia. ¿Siempre tienes la respuesta tan a mano?",
        "Me gusta ese punto de absurdo. ¿Lo sueltas así en cualquier conversación o me estás calentando?",
        "No está mal la salida. A ver si aguantas el ritmo cuando te lleve la contraria.",
        "Eso ha estado bien. No me lo esperaba, y no lo digo por quedar bien."
    ]

    private static let pressureLines = [
        "No está mal, pero me lo has puesto fácil. Dime algo que no suene a respuesta de manual.",
        "Te escucho. Aún no me has dicho nada que no esperara, así que sorpréndeme.",
        "Sigue. Pero esta vez sin buscar que te dé la razón.",
        "Bien. ¿Y eso es todo lo que tienes? Todavía no me has convencido."
    ]

    private static let callbackLines = [
        "Volviendo a lo de antes, que me ha quedado rondando: ¿qué tiene que ver una cosa con la otra?",
        "Espera, que acabo de atar dos cabos de lo que has dicho. ¿Eso lo haces siempre o ha sido casualidad?",
        "Me acabo de acordar de algo que dijiste al principio. ¿Lo mantienes o te lo has pensado mejor?"
    ]
}

// MARK: - Contexto de la conversación para sugerencias

/// Extrae el ancla temática del intercambio (lo que acaba de decir el avatar y lo
/// que respondió el usuario) para que las sugerencias de seguimiento y de retos
/// continúen esa conversación concreta en vez de tirar de un ejemplo de escena.
enum ConversationContext {
    private static let stopwords: Set<String> = [
        "hola", "buenas", "buenos", "tardes", "noches", "gracias", "favor", "verdad",
        "cierto", "claro", "quizas", "depende", "supongo", "perdon", "disculpa",
        "disculpas", "siento", "gusto", "mucho", "mucha", "muchos", "muchas",
        "encantada", "encantado", "placer", "llamo", "nombre", "sobre", "entre",
        "hasta", "desde", "contra", "segun", "durante", "porque", "aunque", "sino",
        "para", "pero", "como", "cuando", "donde", "quien", "cual", "cuanto",
        "cuanta", "cuantos", "cuantas", "todo", "toda", "todos", "todas", "esto",
        "esta", "este", "estos", "estas", "eso", "esa", "ese", "esos", "esas",
        "aqui", "alli", "ahi", "ahora", "hoy", "ayer", "manana", "siempre", "nunca",
        "tambien", "tampoco", "entonces", "mientras", "despues", "antes", "ademas",
        "asi", "alla", "aca", "muy", "poco", "poca", "pocos", "pocas", "mas",
        "menos", "bien", "mal", "mejor", "peor", "solo", "sola", "solos", "solas",
        "algo", "nada", "alguien", "nadie", "soy", "eres", "somos", "son", "estoy",
        "estas", "estamos", "estan", "estaba", "estabas", "estabamos", "estaban",
        "tengo", "tienes", "tiene", "tenemos", "tienen", "tenga", "tengas",
        "hago", "haces", "hace", "hacemos", "hacen", "digo", "dices", "dice",
        "decimos", "dicen", "quiero", "quieres", "quiere", "queremos", "quieren",
        "puedo", "puedes", "puede", "podemos", "pueden", "sabes", "sabe", "sabemos",
        "saben", "vamos", "voy", "vas", "van", "fue", "era", "sera", "seria",
        "he", "has", "ha", "hemos", "han", "habia", "haber", "haya", "estar",
        "tener", "hacer", "poder", "querer", "saber", "decir", "ver", "dar",
        "poner", "salir", "llegar", "pasar", "hablar", "contar", "dime", "cuentame",
        "mira", "oye", "bueno", "buena", "ellas", "ellos", "nosotros", "ustedes",
        "contigo", "conmigo", "tuyo", "tuya", "tus", "mis", "sus", "nuestro",
        "nuestra", "vuestro", "vuestra", "usted", "senor", "senora"
    ]

    /// Clústeres temáticos: palabras distintas del mismo asunto cuentan como
    /// contexto compartido (p. ej. «etiqueta», «sello» y «azúcares»).
    private static let topicClusters: [[String]] = [
        ["etiqueta", "etiquetas", "azucar", "azucares", "sello", "nutricional",
         "nutricion", "ingrediente", "ingredientes", "isotonica", "batido", "caloria",
         "calorias", "envase", "bebida", "bebidas"],
        ["reggaeton", "perreo", "perrees", "pista", "baile", "bailar", "ritmo", "cancion"],
        ["cafe", "cafeteria", "barra", "taza", "vaso", "menu", "carta", "barista"],
        ["outfit", "ropa", "camiseta", "leggings", "zapatillas", "zapatos", "vestido",
         "chaqueta", "conjunto", "pantalones", "tirantes", "sudadera"],
        ["trabajo", "trabajas", "estudias", "estudiar", "estudios", "carrera",
         "oficina", "profesion", "curro"],
        ["gym", "gimnasio", "entreno", "entrenar", "ejercicio", "pesas", "escalar",
         "boulder", "deporte"],
        ["viaje", "viajar", "playa", "ciudad", "pais", "vuelo", "aventura", "montana", "mar"],
        ["miedo", "panico", "susto", "peligro", "intimida", "asusta"],
        ["musica", "playlist", "indie", "electronica", "concierto", "banda"],
        ["personalidad", "caracter"]
    ]

    private static let nutritionMarkers: [String] = [
        "etiqueta", "etiquetas", "azucar", "azucares", "sello", "nutricional",
        "nutricion", "ingrediente", "ingredientes", "isotonica", "batido", "caloria",
        "calorias", "envase"
    ]

    private static func tokens(in text: String) -> Set<String> {
        Set(ConversationHeuristics.fold(text).split { !$0.isLetter }.map(String.init))
    }

    static func keywords(in text: String) -> [String] {
        let tokens = text.lowercased().split { !$0.isLetter }.map(String.init)
        var result: [String] = []
        for token in tokens {
            let folded = ConversationHeuristics.fold(token)
            guard token.count >= 4,
                  !stopwords.contains(folded),
                  !result.contains(token) else { continue }
            result.append(token)
        }
        return result
    }

    static func clusterIndexes(for text: String) -> Set<Int> {
        let folded = ConversationHeuristics.fold(text)
        let words = tokens(in: text)
        var result = Set<Int>()
        for (index, markers) in topicClusters.enumerated() {
            let matches = markers.contains { marker in
                if marker.contains(" ") {
                    return (" " + folded + " ").contains(" " + marker + " ")
                }
                return words.contains(marker)
            }
            if matches { result.insert(index) }
        }
        return result
    }

    private static func matchesAny(_ text: String, markers: [String]) -> Bool {
        let words = tokens(in: text)
        for marker in markers where words.contains(marker) { return true }
        return false
    }

    static func sharesContext(text: String, prompt: String) -> Bool {
        let prompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, !text.isEmpty else { return false }
        let promptWords = Set(keywords(in: prompt))
        let textWords = Set(keywords(in: text))
        if !promptWords.isDisjoint(with: textWords) { return true }
        return !clusterIndexes(for: prompt).isDisjoint(with: clusterIndexes(for: text))
    }

    struct Anchors {
        let promptTopic: String?
        let userTopic: String?
        let shared: Bool
        var preferredTopic: String? { userTopic ?? promptTopic }
    }

    private static func preferredKeyword(in words: [String], within clusters: Set<Int>) -> String? {
        guard !words.isEmpty else { return nil }
        if !clusters.isEmpty {
            let inCluster = words.filter { !clusterIndexes(for: $0).isDisjoint(with: clusters) }
            if let longest = inCluster.max(by: { $0.count < $1.count }) { return longest }
        }
        if let thematic = words.first(where: { !clusterIndexes(for: $0).isEmpty }) { return thematic }
        return words.max(by: { $0.count < $1.count })
    }

    static func anchors(prompt: String?, response: String?) -> Anchors {
        let promptText = prompt ?? ""
        let responseText = response ?? ""
        let promptWords = keywords(in: promptText)
        let responseWords = keywords(in: responseText)
        let promptClusters = clusterIndexes(for: promptText)
        let responseClusters = clusterIndexes(for: responseText)
        let sharedClusters = promptClusters.intersection(responseClusters)
        let shared = !promptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !responseText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (!Set(promptWords).isDisjoint(with: Set(responseWords)) || !sharedClusters.isEmpty)

        let userFromShared = sharedClusters.isEmpty
            ? nil
            : preferredKeyword(in: responseWords, within: sharedClusters)
        let userTopic = userFromShared
            ?? preferredKeyword(in: responseWords, within: promptClusters)
        let promptTopic = preferredKeyword(
            in: promptWords,
            within: sharedClusters.isEmpty ? promptClusters : sharedClusters
        )
        return Anchors(promptTopic: promptTopic, userTopic: userTopic, shared: shared)
    }

    /// Sugerencia anclada al intercambio real. `followUp` genera un segundo abridor
    /// (continuar lo que dijo el avatar); si es `false`, genera una respuesta a un reto.
    static func contextualSuggestion(
        prompt: String?,
        userResponse: String?,
        verdict: ConversationTestVerdict,
        excluding: [String],
        followUp: Bool
    ) -> String? {
        let promptText = prompt ?? ""
        let responseText = userResponse ?? ""
        let anchors = anchors(prompt: promptText, response: responseText)
        let combined = promptText + " " + responseText
        let isWeak = verdict == .titubeo || verdict == .sinRespuesta
        var candidates: [String] = []

        if matchesAny(combined, markers: nutritionMarkers) {
            if followUp {
                candidates = isWeak
                    ? [
                        "Sin disculpas: lo del sello en azúcares me intriga. ¿Qué más esconde esa etiqueta?",
                        "Directo: esa etiqueta tiene más miga de la que parece. ¿Me la descifras o lo adivino?",
                        "Sin rodeos: lo de los azúcares y la etiqueta me picó. ¿Seguimos por ahí?"
                    ]
                    : [
                        "¿Sello de alto en azúcares? Entonces la etiqueta es más peligrosa que yo. ¿Me la descifras o la descifro yo?",
                        "Con ese sello en azúcares, la etiqueta me da más curiosidad que miedo. ¿Qué más esconde?",
                        "Si la etiqueta es todo un trabajo, ¿qué le falta para convencerte de verdad?"
                    ]
            } else {
                candidates = isWeak
                    ? [
                        "Directo: que no tenga sello de alto en azúcares. ¿Tú la descifras o le crees?",
                        "Sin rodeos: esa etiqueta no me convence ni un poco. ¿Qué le falta para creerte?",
                        "Sin disculpas: el sello de alto en azúcares lo cambiaría todo. ¿Y a ti?"
                    ]
                    : [
                        "Que no tenga sello de alto en azúcares; esa etiqueta no me convence. ¿Y a ti sí?",
                        "Me convence si deja de venderse como milagro y es honesta. ¿Tú la descifras o le crees?",
                        "Sello de alto en azúcares y aun así te fías: ¿me cuidas o me estás probando?"
                    ]
            }
        }

        if let topic = anchors.preferredTopic {
            let promptTopic = anchors.promptTopic
            if followUp {
                if isWeak {
                    candidates += [
                        "Sin disculpas: lo de «\(topic)» me interesa. ¿Me cuentas qué más hay o lo adivino?",
                        "Cambio de tono: lo de «\(topic)» tiene gancho. ¿Seguimos por ahí o lo adivino?",
                        "Directo: lo de «\(topic)» me picó. ¿Me lo cuentas con juego o lo invento yo?"
                    ]
                } else {
                    if let promptTopic, promptTopic != topic {
                        candidates.append("Lo de «\(promptTopic)» y «\(topic)» tiene su historia. ¿Me la cuentas o la invento yo?")
                    }
                    candidates += [
                        "Lo de «\(topic)» tiene su historia. ¿Me la cuentas o me la invento yo?",
                        "Lo de «\(topic)» me picó la curiosidad. ¿Me cuentas más o lo adivino?",
                        "Eso de «\(topic)» da para más. ¿Lo llevamos al juego o me lo explicas?"
                    ]
                }
            } else {
                if isWeak {
                    candidates += [
                        "Sin rodeos: lo de «\(topic)» me interesa. ¿Me lo cuentas o lo adivino?",
                        "Directo: «\(topic)» tiene gancho. ¿Seguimos por ahí o prefieres que lo adivine?",
                        "Sin disculpas: lo de «\(topic)» me picó. ¿Me das tu versión o la invento yo?"
                    ]
                } else {
                    candidates += [
                        "Lo de «\(topic)» tiene más miga de la que parece. ¿Me lo confirmas o lo adivino?",
                        "Sobre «\(topic)»: te lo devuelvo con una apuesta. ¿Acierto o me lo cuentas?",
                        "«\(topic)» da para más. ¿Me cuentas tu versión o la invento yo?"
                    ]
                }
            }
        }

        let excluded = Set(excluding.map {
            ConversationHeuristics.fold($0.trimmingCharacters(in: .whitespacesAndNewlines))
        })
        let usable = candidates.filter { candidate in
            let clean = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty,
                  ConversationHeuristics.wordCount(clean) <= 22,
                  !ConversationHeuristics.containsSpainLexicon(clean) else { return false }
            return !excluded.contains(ConversationHeuristics.fold(clean))
        }
        guard !usable.isEmpty else { return nil }
        let seed = ConversationHeuristics.fold(promptText + "|" + responseText + "|" + (followUp ? "f" : "r") + "|" + (isWeak ? "w" : "s"))
            .unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7fff_ffff }
        return usable[seed % usable.count]
    }

    /// Comprueba que una sugerencia de la IA comparta tema con el intercambio real
    /// (o con el respaldo local ya contextual) y no se vaya a un detalle ajeno.
    static func isContextual(_ suggestion: String, references: [String?]) -> Bool {
        let clean = suggestion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return false }
        let referenceTexts = references.compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !referenceTexts.isEmpty else { return true }
        let suggestionWords = Set(keywords(in: clean))
        let suggestionClusters = clusterIndexes(for: clean)
        for reference in referenceTexts {
            if !suggestionWords.isDisjoint(with: Set(keywords(in: reference))) { return true }
            if !suggestionClusters.isDisjoint(with: clusterIndexes(for: reference)) { return true }
        }
        return false
    }
}

// MARK: - Coach de respuestas ejemplo

/// Genera ejemplos de respuesta asertiva, breve y con juego para los retos y para
/// cada intervención del usuario. Se usa como respaldo local y como relleno cuando
/// la IA no devuelve una sugerencia.
public enum ConversationResponseCoach {

    private struct TopicReplies {
        let markers: [String]
        let replies: [String]
    }

    /// Respuestas breves y con juego, agrupadas por el tema concreto de Arriane.
    /// Se elige una variante de forma determinista según la pregunta para no repetir
    /// siempre la misma plantilla en una sesión larga.
    private static let topicReplies: [TopicReplies] = [
        TopicReplies(
            markers: ["etiqueta", "azucar", "azúcares", "azucares", "sello", "nutricional", "ingrediente", "isotónica", "isotonica", "batido"],
            replies: [
                "Que no tenga sello de alto en azúcares; esa etiqueta no me convence. ¿Y a ti sí?",
                "Sello de alto en azúcares y aun así te fías: ¿me cuidas o me estás probando?",
                "Me convence si deja de venderse como milagro y es honesta. ¿Tú la descifras o le crees?"
            ]
        ),
        TopicReplies(
            markers: ["testigo", "verte bien", "te ves bien", "outfit", "como me veo", "como luzco"],
            replies: [
                "Acepto el puesto de testigo, pero con derecho a veredicto. ¿Te atreves con mi opinión?",
                "¿Yo de testigo? Solo si el próximo outfit lo elijo yo. ¿Trato hecho?",
                "Prefiero ser crítica que testigo. Enséñame el próximo look y te digo si pasa."
            ]
        ),
        TopicReplies(
            markers: ["algo real", "soy real", "fascinante"],
            replies: [
                "Me encanta que por fin admitas que te parezco fascinante. Lo real empieza cuando dejas de disimularlo. ¿Seguimos?",
                "Fascinante y sospechosamente real. ¿Quieres comprobarlo con una pregunta de verdad?",
                "Lo real es que te distraes conmigo. ¿Y si dejamos de fingir que no?"
            ]
        ),
        TopicReplies(
            markers: ["reggaeton", "perreo", "perrees", "pista", "baile", "bailar", "ritmo", "zona de confort", "lo de siempre"],
            replies: [
                "Si es reggaetón, tú eliges la canción y yo el primer paso. ¿Aguantas el ritmo?",
                "Bailar sí, pero sin manual. ¿Me sigues o prefieres que te lleve?",
                "Miedo no: curiosidad. Demuéstrame que no bailas como hablas."
            ]
        ),
        TopicReplies(
            markers: ["miedo", "panico", "intimida", "asusta", "peligro", "violento"],
            replies: [
                "¿Miedo? Contigo más bien curiosidad. ¿A ti qué te da miedo de verdad?",
                "Miedo no, precaución. Y contigo se me está acabando. ¿Seguimos?",
                "Me das miedo… de aburrirme si no te atreves. ¿Y ahora?"
            ]
        ),
        TopicReplies(
            markers: ["interrogatorio", "entrevista", "cuestionario", "catalogo de habilidad", "catalogo de habilidades"],
            replies: [
                "Tienes razón, me estaba poniendo en modo entrevista. Te lo digo directo: me caes bien y quería saber si es mutuo. ¿Vamos a ver quién se atreve primero?"
            ]
        ),
        TopicReplies(
            markers: ["fiesta", "aventura", "inesperad", "espontane", "hiperactividad", "fachada"],
            replies: [
                "Me gusta lo inesperado, pero con un café de por medio. Plan tranquilo primero y, si la charla aguanta, decidimos la aventura. ¿Te atreves?",
                "La aventura empieza con una pregunta sencilla: ¿qué harías distinto mañana si nadie te mirara?"
            ]
        ),
        TopicReplies(
            markers: ["cafe", "cafetería", "barra", "bebida"],
            replies: [
                "Acepto el café, pero elijo yo la taza: no me fío de tus mezclas. ¿Cafetería escondida o terraza con vistas?",
                "Café de especialidad y cero prisa. ¿Me cuentas cómo lo tomas tú?",
                "Trato: café primero y después vemos quién invita. ¿Cafetería o barra?"
            ]
        ),
        TopicReplies(
            markers: ["personalidad", "describe", "como eres", "version de mi", "versión de mí", "quien eres"],
            replies: [
                "Directa, curiosa y un poco impaciente. Suficiente para aguantar una charla contigo, ¿no? Ahora te toca a ti: ¿qué versión tuya está hablando conmigo?",
                "Diseño, escucho mucho y pregunto más. ¿Y tú cómo te describirías sin quedar bien?"
            ]
        ),
        TopicReplies(
            markers: ["cita", "fecha", "pareja", "solter", "atraccion", "gustar", "conquist", "seduccion"],
            replies: [
                "Eso suena a que ya estás buscando fecha. Me gusta la iniciativa, pero primero quiero ver si el café está a la altura. ¿Qué planes tienes para el sábado?",
                "Calma: primero la charla tiene que aguantar. ¿Qué es lo que más te convence de mí?"
            ]
        ),
        TopicReplies(
            markers: ["trabajo", "estudias", "dedicas", "a que te", "a qué te"],
            replies: [
                "Diseño cosas y entreno conversaciones, así que tengo excusa para preguntar mucho. ¿Y tú qué haces cuando no estás intentando impresionar a nadie?",
                "Estudio Comunicación y Diseño; de momento me gano la vida haciendo preguntas incómodas. ¿Tú a qué te dedicas?"
            ]
        ),
        TopicReplies(
            markers: ["musica", "música", "cancion", "canción", "concierto", "electronica", "indie"],
            replies: [
                "Entonces la próxima lista la eliges tú, pero el plan de rescate lo pongo yo. ¿Electrónica para conversar o algo con más garra?",
                "Buena elección. ¿Me recomiendas una canción para debatir si tienes razón o no?"
            ]
        ),
        TopicReplies(
            markers: ["por que", "por qué", "como ", "cómo ", "a que ", "seguro que"],
            replies: [
                "Te lo devuelvo con una suposición: creo que disfrutas más de lo que admites. ¿Me equivoco o lo confirmas tú?",
                "Prefiero responder con una pregunta que con un discurso. ¿Me la devuelves?",
                "Porque contigo hasta un «por qué» suena a buena conversación. ¿Seguimos?",
                "No te lo explico: te lo demuestro. ¿Jugamos a adivinar quién se raja primero?"
            ]
        )
    ]

    private static let neutralRepliesByVerdict: [String] = [
        "Te lo compro, pero con condiciones: el próximo movimiento lo elijo yo. ¿Juegas?",
        "Me gusta el reto. ¿Lo dices en serio o me estás probando?",
        "Eso ha sonado a invitación. ¿Me lo confirmas mirándome a los ojos?",
        "Voy a fingir que no me has picado… y a seguirte el juego. ¿Hasta dónde llegamos?",
        "Acepto el pulso, pero empiezo yo: ¿qué te hace tanta gracia de mí?",
        "No me lo esperaba, y eso me gusta. ¿Y tú qué escondes detrás de esa pregunta?"
    ]

    private static let shortRepliesByVerdict: [String] = [
        "Lo que menos me esperaba era esa pregunta. ¿Tú qué harías en mi lugar?",
        "Me pillaste pensando, así que te devuelvo la pelota: ¿tú cómo lo ves?",
        "No necesito explicarlo: prefiero demostrártelo. ¿Me das la oportunidad?",
        "Respuesta corta: me interesa. ¿Y a ti?"
    ]

    private static func variantIndex(for text: String, count: Int) -> Int {
        guard count > 0 else { return 0 }
        let hash = text.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7fff_ffff }
        return hash % count
    }

    /// Extrae una respuesta contextual y variada para la pregunta de Arriane.
    /// Evita plantillas repetidas y frases que no tengan relación con el tema.
    /// Si el avatar es de lugar/custom, prefiere un ejemplo anclado a su escena real.
    public static func suggestion(
        for question: String,
        userResponse: String? = nil,
        verdict: ConversationTestVerdict? = nil,
        avatar: AvatarProfile = AvatarCatalog.arriane,
        excluding alreadyUsed: [String] = []
    ) -> String {
        let trimmedQuestion = question.trimmingCharacters(in: .whitespacesAndNewlines)

        // Sin pregunta concreta (raro) sí se puede usar un ejemplo de la escena.
        if trimmedQuestion.isEmpty,
           avatar.origin != .builtIn,
           !avatar.sampleOpeners.isEmpty {
            let excluding = [userResponse].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) } + alreadyUsed
            if let contextual = LocalConversationDebriefer.bestContextualExample(for: avatar, excluding: excluding) {
                return contextual
            }
        }

        let folded = ConversationHeuristics.fold(question)

        for topic in topicReplies where topic.markers.contains(where: { folded.contains($0) }) {
            return topic.replies[variantIndex(for: folded, count: topic.replies.count)]
        }

        // Un reto concreto se responde a su tema (y al ángulo del usuario), no con
        // una frase de escena o ropa que no viene al caso.
        let effectiveVerdict = verdict ?? .superado
        var excluding = alreadyUsed
        if let userResponse, !userResponse.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            excluding.append(userResponse)
        }
        if let contextual = ConversationContext.contextualSuggestion(
            prompt: question,
            userResponse: userResponse,
            verdict: effectiveVerdict,
            excluding: excluding,
            followUp: false
        ) {
            return contextual
        }

        switch effectiveVerdict {
        case .titubeo, .sinRespuesta:
            let replies = shortRepliesByVerdict
            return replies[variantIndex(for: folded, count: replies.count)]
        default:
            let replies = neutralRepliesByVerdict
            return replies[variantIndex(for: folded, count: replies.count)]
        }
    }

    /// Sugerencia de seguimiento para el segundo abridor: parte de lo que acaba de
    /// decir el avatar y de lo que respondió el usuario, y cambia según si el
    /// seguimiento fue correcto o flojo.
    public static func followUpSuggestion(
        prompt: String?,
        userResponse: String,
        verdict: ConversationTurnVerdict,
        excluding alreadyUsed: [String] = []
    ) -> String {
        let mappedVerdict: ConversationTestVerdict
        switch verdict {
        case .solida: mappedVerdict = .superado
        case .correcta: mappedVerdict = .aceptable
        case .mejorable: mappedVerdict = .titubeo
        case .sinRespuesta: mappedVerdict = .sinRespuesta
        }
        var excluding = alreadyUsed
        excluding.append(userResponse)
        if let contextual = ConversationContext.contextualSuggestion(
            prompt: prompt,
            userResponse: userResponse,
            verdict: mappedVerdict,
            excluding: excluding,
            followUp: true
        ) {
            return contextual
        }

        // Respaldo cuando el intercambio no tiene palabras temáticas aprovechables.
        let folded = ConversationHeuristics.fold(userResponse)
        if ConversationHeuristics.containsValidation(userResponse) {
            return "Uy, exigente. Me gusta. ¿Seguimos jugando?"
        }
        if userResponse.filter({ $0 == "?" }).count >= 2 {
            return "Vas directo al interrogatorio; yo apostaba a que eras más de improvisar."
        }
        if ConversationHeuristics.wordCount(userResponse) <= 2 {
            return "Sí, pero solo porque hoy me ganaste. ¿Qué más tienes?"
        }
        if ConversationHeuristics.containsPhrase(folded, markers: ConversationHeuristics.openerAmbiguousMarkers) {
            return "Tal vez. O quizá te estoy poniendo a prueba. ¿Te arriesgas?"
        }
        return "Dale un giro más ambiguo: pareces de las que ganan todas las discusiones. ¿Me equivoqué?"
    }

    public static func suggestion(
        forPrompt prompt: String?,
        userResponse: String,
        verdict: ConversationTurnVerdict,
        avatar: AvatarProfile = AvatarCatalog.arriane,
        excluding alreadyUsed: [String] = []
    ) -> String {
        let mappedVerdict: ConversationTestVerdict
        switch verdict {
        case .solida: mappedVerdict = .superado
        case .correcta: mappedVerdict = .aceptable
        case .mejorable: mappedVerdict = .titubeo
        case .sinRespuesta: mappedVerdict = .sinRespuesta
        }
        let base = suggestion(for: prompt ?? "", userResponse: userResponse, verdict: mappedVerdict, avatar: avatar, excluding: alreadyUsed)
        if verdict == .mejorable {
            return "Versión más corta y con juego: \(base)"
        }
        return base
    }
}

// MARK: - Debrief local heurístico (siempre disponible, sin red)

public enum LocalConversationDebriefer {
    private struct SkillDefinition {
        let key: String
        let title: String
        let icon: String
        let weight: Double
    }

    private static let definitions: [SkillDefinition] = [
        SkillDefinition(key: "presencia", title: "Presencia y marco", icon: "crown.fill", weight: 0.20),
        SkillDefinition(key: "retos", title: "Gestión de retos", icon: "shield.lefthalf.filled", weight: 0.22),
        SkillDefinition(key: "validacion", title: "Sin buscar aprobación", icon: "checkmark.shield.fill", weight: 0.18),
        SkillDefinition(key: "humor", title: "Humor y lateralidad", icon: "sparkles", weight: 0.15),
        SkillDefinition(key: "fluidez", title: "Fluidez fractal", icon: "arrow.triangle.branch", weight: 0.15),
        SkillDefinition(key: "escucha", title: "Escucha activa", icon: "ear.fill", weight: 0.10)
    ]

    public static func debrief(
        messages: [ConversationMessage],
        mode: ConversationMode,
        difficulty: ConversationDifficulty,
        durationSeconds: Double,
        relationshipStage: RelationshipStage = .primerEncuentro,
        relationship: RelationshipProfile? = nil,
        avatar: AvatarProfile = AvatarCatalog.arriane
    ) -> ConversationDebrief {
        let userMessages = messages.filter { $0.speaker == .user && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        let arrianeMessages = messages.filter { $0.speaker == .arriane && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        let stageBefore = relationship?.stage ?? relationshipStage
        let profile = RelationshipMeterEngine.profile(
            from: messages,
            stage: stageBefore,
            previous: relationship,
            avatarID: avatar.id,
            avatarName: avatar.name
        )
        let resolvedStage = profile.stage
        let outcome = RelationshipMeterEngine.storyOutcome(
            messages: messages,
            previousStage: stageBefore,
            avatarName: avatar.name
        )
        // En la pantalla de victoria se muestran los medidores de la etapa cerrada,
        // no los de la etapa siguiente. La próxima etapa se presenta aparte.
        let displayedMeters = RelationshipMeters(
            spark: profile.meters.spark,
            connection: profile.meters.connection,
            stage: outcome.stageBefore
        )

        guard !userMessages.isEmpty else {
            let emptySkills = definitions.map {
                ConversationSkillScore(key: $0.key, title: $0.title, iconName: $0.icon, score: 0.5, note: "Sin intervenciones suficientes para evaluar.")
            }
            return ConversationDebrief(
                headline: "Sesión sin intervenciones",
                summary: "No hubo respuestas tuyas que evaluar. Empieza hablando o escribiendo para recibir un debrief útil.",
                scoreOutOf100: 10,
                skills: emptySkills,
                tests: [],
                strengths: [],
                improvements: ["Participa al menos en dos o tres intercambios para que el análisis tenga sentido."],
                exercise: "Abre una conversación nueva y responde a la primera pregunta de \(avatar.name) con una frase corta y una pregunta propia.",
                strongestLine: nil,
                generatedByAI: false,
                relationship: displayedMeters,
                storyOutcome: outcome,
                suggestedOpeners: suggestedOpeners(for: avatar, messages: messages)
            )
        }

        // 1. Detección de retos y evaluación de respuestas
        let tests = detectTests(messages: messages, mode: mode, sessionAdvanced: outcome.advanced, avatarName: avatar.name, avatar: avatar)
        let passedTests = tests.filter { $0.verdict == .superado || $0.verdict == .aceptable }.count
        let passedRatio = tests.isEmpty ? 0.5 : Double(passedTests) / Double(tests.count)
        let openerEvaluation = buildOpenerEvaluation(messages: messages, avatar: avatar)
        let turnEvaluations = buildTurnEvaluations(messages: messages, avatarName: avatar.name, avatar: avatar)
        let unansweredCount = tests.filter { $0.verdict == .sinRespuesta }.count
        // Cada reto que quedó sin responder resta puntos explícitos, además de bajar
        // la competencia de retos. Así cortar la llamada sin contestar tiene coste real.
        let unansweredPenalty = Double(min(3, unansweredCount) * 3)

        // 2. Métricas de las intervenciones del usuario
        let userCount = userMessages.count
        let totalWords = userMessages.reduce(0) { $0 + ConversationHeuristics.wordCount($1.text) }
        let avgWords = Double(totalWords) / Double(max(userCount, 1))
        let questionCount = userMessages.filter { $0.text.contains("?") }.count
        let questionRatio = Double(questionCount) / Double(max(userCount, 1))
        let validationCount = userMessages.filter { ConversationHeuristics.containsValidation($0.text) }.count
        let humorHits = userMessages.filter { ConversationHeuristics.containsHumor($0.text) }.count
        let disrespectfulCount = userMessages.filter { ConversationHeuristics.containsDisrespectfulContent($0.text) }.count
        let pressureCount = userMessages.filter { ConversationHeuristics.containsPressure($0.text) }.count
        let callbackHits = countCallbacks(messages: messages)
        let distinctTopics = distinctTopicCount(messages: messages)
        let anecdoteHits = anecdoteHits(messages: messages)
        let mirrorRatio = mirrorRatio(messages: messages)

        // 3. Puntuaciones 0...5
        var rawScores: [String: Double] = [:]
        rawScores["presencia"] = ConversationHeuristics.clamp(
            3.0
                - 0.35 * Double(validationCount)
                - 0.8 * Double(disrespectfulCount)
                - 0.7 * Double(pressureCount)
                + (avgWords >= 4 && avgWords <= 24 ? 0.8 : -0.5)
                + (userCount >= 3 ? 0.4 : 0.0)
                - (questionRatio > 0.65 ? 0.7 : 0.0)
                + (passedRatio - 0.5) * 0.8,
            min: 0, max: 5
        )
        rawScores["retos"] = tests.isEmpty
            ? 3.0
            : ConversationHeuristics.clamp(
                tests.map { verdictScore($0.verdict) }.reduce(0, +) / Double(tests.count)
                    + (tests.count >= 2 && passedRatio >= 0.75 ? 0.2 : 0.0),
                min: 0, max: 5
            )
        rawScores["validacion"] = ConversationHeuristics.clamp(
            4.8
                - 0.8 * Double(validationCount)
                - (avgWords > 30 ? 0.5 : 0.0)
                - (userCount <= 1 ? 0.4 : 0.0),
            min: 0, max: 5
        )
        rawScores["humor"] = ConversationHeuristics.clamp(
            2.0
                - 1.2 * Double(disrespectfulCount)
                + min(2.4, Double(humorHits) * 0.8)
                + (avgWords >= 5 && avgWords <= 20 ? 0.3 : 0.0),
            min: 0, max: 5
        )
        // Fluidez fractal de verdad: no basta con hablar mucho. Premia temas distintos,
        // anécdotas e hilos recuperados; penaliza quedarse en un ping-pong de ego.
        rawScores["fluidez"] = ConversationHeuristics.clamp(
            1.4
                + min(1.4, Double(userCount) * 0.3)
                + (questionCount > 0 ? 0.3 : 0.0)
                + (avgWords >= 5 && avgWords <= 24 ? 0.4 : -0.5)
                + (callbackHits > 0 ? 0.3 : 0.0)
                + min(1.0, Double(distinctTopics) * 0.35)
                + min(0.8, Double(anecdoteHits) * 0.4)
                - (distinctTopics == 0 ? 0.7 : 0.0)
                - (mirrorRatio > 0.45 ? 0.5 : 0.0),
            min: 0, max: 5
        )
        rawScores["escucha"] = ConversationHeuristics.clamp(
            2.4
                + (questionCount >= 1 ? 0.6 : 0.0)
                + (questionCount >= 2 ? 0.4 : 0.0)
                + (avgWords >= 4 && avgWords <= 22 ? 0.5 : -0.4)
                - (avgWords > 30 ? 0.7 : 0.0)
                + (userCount >= 3 ? 0.3 : 0.0),
            min: 0, max: 5
        )

        let skills: [ConversationSkillScore] = definitions.map { def in
            let score = ConversationHeuristics.round1(rawScores[def.key] ?? 0)
            let note = noteFor(
                key: def.key,
                score: score,
                tests: tests,
                passedRatio: passedRatio,
                validationCount: validationCount,
                humorHits: humorHits,
                disrespectfulCount: disrespectfulCount,
                pressureCount: pressureCount,
                userCount: userCount,
                avgWords: avgWords,
                questionCount: questionCount,
                distinctTopics: distinctTopics,
                anecdoteHits: anecdoteHits,
                mirrorRatio: mirrorRatio
            )
            return ConversationSkillScore(key: def.key, title: def.title, iconName: def.icon, score: score, note: note)
        }

        // 4. Nota global ponderada 0...100
        let weighted = definitions.reduce(0.0) { partial, def in
            partial + (rawScores[def.key] ?? 0) * def.weight
        }
        let scoreOutOf100 = Int(ConversationHeuristics.clamp((weighted / 5.0 * 100.0 - unansweredPenalty).rounded(), min: 0, max: 100))

        // 5. Fortalezas, mejoras y ejercicio
        let sortedDesc = skills.sorted { $0.score > $1.score }
        var strengths: [String] = sortedDesc.prefix(2).map { "\($0.title): \($0.note)" }
        if strengths.count < 2 {
            strengths.append("Has mantenido la conversación con \(userCount) \(userCount == 1 ? "intervención" : "intervenciones"); ya tienes material para pulir.")
        }
        let sortedAsc = skills.sorted { $0.score < $1.score }
        var improvements: [String] = sortedAsc.prefix(2).map { "\($0.title): \($0.note)" }
        if pressureCount > 0 {
            improvements.insert(
                "Presión: insistir o pedir contacto a la fuerza no es calibración social. Si la otra persona no quiere seguir, despídete con calma y respeta el no.",
                at: 0
            )
        }
        if disrespectfulCount > 0 {
            improvements.insert(
                "Calibración social: el humor a costa del cuerpo, la apariencia o la autoestima de alguien no cuenta como juego. Vuelve a la observación compartida y al respeto.",
                at: 0
            )
        }
        if unansweredCount > 0 {
            let example = tests.last(where: { $0.verdict == .sinRespuesta })?.suggestedResponse
                ?? ConversationResponseCoach.suggestion(for: "", verdict: .sinRespuesta, avatar: avatar)
            let plural = unansweredCount == 1 ? "pregunta" : "preguntas"
            improvements.insert(
                "Cierre sin respuesta: dejaste \(unansweredCount) \(plural) de \(avatar.name) sin contestar (\(Int(unansweredPenalty)) puntos menos). Aunque no tengas la respuesta perfecta, no cuelgues: devuelve una suposición o una pregunta con juego. Ejemplo: «\(example)»",
                at: 0
            )
            improvements = Array(improvements.prefix(3))
        }
        improvements = Array(improvements.prefix(3))
        let exercise: String
        if disrespectfulCount > 0 {
            exercise = "Práctica sin presión: en tu próxima charla, observa la escena y haz una pregunta con curiosidad genuina; cero comentarios sobre cuerpos, peso o apariencia."
        } else if pressureCount > 0 {
            exercise = "Practica cerrar con elegancia: si la otra persona no quiere seguir, despídete con calma y respeta el no sin insistir."
        } else {
            exercise = exerciseFor(skillKey: sortedAsc.first?.key ?? "presencia", avatarName: avatar.name)
        }

        let headline: String
        switch scoreOutOf100 {
        case 80...100: headline = "Conversación con presencia"
        case 65..<80: headline = "Buen pulso conversacional"
        case 50..<65: headline = "Base sólida, falta soltura"
        default: headline = "Sesión de calentamiento"
        }

        let testSummary: String
        if tests.isEmpty {
            testSummary = "No aparecieron retos claros en esta charla."
        } else {
            let baseSummary = "Superaste \(passedTests) de \(tests.count) retos detectados."
            if unansweredCount > 0 {
                let plural = unansweredCount == 1 ? "pregunta quedó" : "preguntas quedaron"
                testSummary = "\(baseSummary) \(unansweredCount) \(plural) sin responder: se descuentan \(Int(unansweredPenalty)) puntos."
            } else {
                testSummary = baseSummary
            }
        }
        let minutes = max(1, Int((durationSeconds / 60).rounded()))
        let summary = "Hablaste \(userCount) \(userCount == 1 ? "vez" : "veces") en \(minutes) \(minutes == 1 ? "minuto" : "minutos"), con una media de \(Int(avgWords.rounded())) palabras por intervención. \(testSummary)"

        let strongestLine = userMessages
            .filter {
                ConversationHeuristics.containsHumor($0.text)
                    && ConversationHeuristics.wordCount($0.text) <= 40
                    && !ConversationHeuristics.containsDisrespectfulContent($0.text)
                    && !ConversationHeuristics.containsPressure($0.text)
            }
            .last?
            .text

        return ConversationDebrief(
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
            generatedByAI: false,
            relationship: displayedMeters,
            storyOutcome: outcome,
            openerEvaluation: openerEvaluation,
            suggestedOpeners: suggestedOpeners(for: avatar, messages: messages)
        )
    }

    /// Abridores generados en local a partir de la ropa, el accesorio, la actividad
    /// y el lugar reales del avatar. No volcan los campos crudos en plantillas: cada
    /// actividad conocida tiene su línea propia, la ropa se reconoce por prenda y la
    /// subescena por su contexto, para que suene natural, casual y con algo de
    /// halago ambiguo o pullita juguetona. Se suman a los curados del arquetipo para
    /// que cada persona y cada visita tengan combinaciones propias sin depender de la red.
    public static func situationalOpeners(for avatar: AvatarProfile) -> [String] {
        // En un cast de lugar el id termina en el índice del miembro; usarlo como
        // semilla garantiza que la línea de escena rote entre ellos y no coincida
        // por azar del UUID de la visita.
        let selectionSeed: String
        if avatar.id.hasPrefix("encounter-"), let suffix = avatar.id.split(separator: "-").last {
            selectionSeed = String(suffix)
        } else {
            selectionSeed = avatar.id
        }
        var lines: [String] = []
        if let accessoryLine = accessoryOpener(for: avatar.accessory) {
            lines.append(accessoryLine)
        }
        if let outfitLine = LocationOpenerBank.outfitLine(for: avatar.outfit, seed: selectionSeed) {
            lines.append(outfitLine)
        }
        if let activityLine = LocationOpenerBank.activityLine(for: avatar.activity, seed: selectionSeed) {
            lines.append(activityLine)
        }
        lines.append(
            LocationOpenerBank.preOpenerLine(
                contextTitle: avatar.contextTitle,
                location: avatar.location,
                seed: selectionSeed
            )
        )
        lines.append(
            LocationOpenerBank.sceneLine(
                contextTitle: avatar.contextTitle,
                location: avatar.location,
                seed: selectionSeed
            )
        )
        var seen = Set<String>()
        return lines.filter { line in
            let clean = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty,
                  ConversationHeuristics.wordCount(clean) <= 20,
                  !ConversationHeuristics.containsSpainLexicon(clean),
                  !ConversationHeuristics.containsDisrespectfulContent(clean) else { return false }
            return seen.insert(ConversationHeuristics.fold(clean)).inserted
        }
    }

    private static func accessoryOpener(for accessory: AvatarAccessory) -> String? {
        switch accessory {
        case .glasses: return "Esas gafas te dan cara de detectar mentiras. ¿Estoy aprobado?"
        case .headphones: return "Auriculares al cuello y ojos de estar escuchando algo mejor. ¿Qué sonaba?"
        case .scarf: return "Esa bufanda tiene pinta de guardar secretos. ¿Me cuentas uno?"
        case .beanie: return "Con ese gorro pareces lista para una misión. ¿Cuál es?"
        case .cap: return "Esa gorra te da aire de estar al mando. ¿Dónde es la reunión?"
        case .earrings: return "Esos pendientes brillan más que mi excusa para acercarme. ¿Te los regalaron?"
        case .beret: return "Esa boina pide una opinión firme. ¿Qué opinas de este sitio?"
        case .none: return nil
        }
    }

    /// Catálogo de abridores contextuales del avatar: primero sus ejemplos curados
    /// (los que ya apuntan a su lugar/arquetipo) y después los situacionales
    /// generados con su ropa, accesorio, actividad y contexto, sin duplicados.
    public static func contextualOpeners(for avatar: AvatarProfile) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for line in avatar.sampleOpeners + situationalOpeners(for: avatar) {
            let clean = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            let key = ConversationHeuristics.fold(clean)
            guard seen.insert(key).inserted else { continue }
            result.append(clean)
        }
        return result
    }

    /// Seguimientos (segundo mensaje) para este avatar: pullitas juguetonas y
    /// ambiguas para seguir la charla sin volver a describir su ficha.
    public static func contextualFollowUps(for avatar: AvatarProfile) -> [String] {
        LocationOpenerBank.followUps(for: avatar)
    }

    /// Elige un ejemplo contextual corto que no repita lo que el usuario ya dijo.
    /// Se usa para las sugerencias de apertura, turno a turno y retos: en vez de una
    /// frase genérica, se devuelve algo anclado a la escena real del avatar. Varía
    /// según el texto excluido para no repetir siempre el mismo ejemplo.
    public static func bestContextualExample(
        for avatar: AvatarProfile,
        excluding texts: [String] = []
    ) -> String? {
        let excluded = Set(texts.map { ConversationHeuristics.fold($0.trimmingCharacters(in: .whitespacesAndNewlines)) })
        var candidates: [String] = []
        for line in contextualOpeners(for: avatar) + contextualFollowUps(for: avatar) {
            let clean = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty,
                  ConversationHeuristics.wordCount(clean) <= 20,
                  !ConversationHeuristics.containsSpainLexicon(clean),
                  !ConversationHeuristics.containsDisrespectfulContent(clean),
                  !ConversationHeuristics.containsPressure(clean) else { continue }
            let folded = ConversationHeuristics.fold(clean)
            guard !excluded.contains(folded) else { continue }
            candidates.append(clean)
        }
        guard !candidates.isEmpty else { return nil }
        let seed = ConversationHeuristics.stableHash(texts.joined(separator: "|"))
        return candidates[Int(seed % UInt64(candidates.count))]
    }

    /// Candidatos válidos (cortos, sin léxico de España y sin duplicados) rotados
    /// de forma determinista con el id del avatar y el número de líneas ya usadas.
    /// Así dos visitas o dos personas del mismo arquetipo no reciben el mismo trío.
    private static func rankedValidOpeners(for avatar: AvatarProfile, salt: Int) -> [String] {
        var seen = Set<String>()
        var valid: [String] = []
        for line in contextualOpeners(for: avatar) {
            let clean = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty,
                  ConversationHeuristics.wordCount(clean) <= 20,
                  !ConversationHeuristics.containsSpainLexicon(clean),
                  !ConversationHeuristics.containsDisrespectfulContent(clean),
                  !ConversationHeuristics.containsPressure(clean) else { continue }
            let key = ConversationHeuristics.fold(clean)
            guard seen.insert(key).inserted else { continue }
            valid.append(clean)
        }
        guard valid.count > 1 else { return valid }
        let base = Int(ConversationHeuristics.stableHash(avatar.id) % UInt64(valid.count))
        let shift = (base + max(0, salt) * 3) % valid.count
        return Array(valid[shift...] + valid[..<shift])
    }

    private static func usedOpenerKeys(in messages: [ConversationMessage]) -> Set<String> {
        Set(
            messages
                .filter { $0.speaker == .user }
                .map { ConversationHeuristics.fold($0.text.trimmingCharacters(in: .whitespacesAndNewlines)) }
        )
    }

    /// Abridores cortos y situacionales para el avatar. Mezclan ejemplos curados,
    /// líneas generadas con su apariencia/actividad/contexto y respaldos anclados;
    /// se rotan por avatar y descartan lo que el usuario ya usó en esta sesión.
    public static func suggestedOpeners(
        for avatar: AvatarProfile,
        messages: [ConversationMessage] = []
    ) -> [String] {
        selectOpeners(for: avatar, messages: messages, limit: 3)
    }

    private static func selectOpeners(
        for avatar: AvatarProfile,
        messages: [ConversationMessage],
        limit: Int
    ) -> [String] {
        guard limit > 0 else { return [] }
        let used = usedOpenerKeys(in: messages)
        // Los abridores que ya le funcionaron al usuario y encajan con este
        // contexto van primero como sugerencia; el resto se completa con los
        // abridores propios del avatar.
        let library = OpenerLibrary.shared.contextualOpeners(for: avatar, limit: limit)
        let ranked = rankedValidOpeners(for: avatar, salt: used.count)
        var result: [String] = []
        for line in library + ranked {
            let key = ConversationHeuristics.fold(line)
            guard !used.contains(key),
                  !result.contains(where: { ConversationHeuristics.fold($0) == key }) else { continue }
            result.append(line)
            if result.count == limit { break }
        }
        return result
    }

    /// Abridores de continuidad para contactos guardados: se apoyan en la memoria
    /// de la relación (acuerdo pendiente, hilos abiertos, último resumen).
    public static func continuityOpeners(
        for avatar: AvatarProfile,
        memory: ArrianeMemory
    ) -> [String] {
        let relationship = memory.relationship
        var result: [String] = []
        if let agreed = relationship?.agreedNextStep?.trimmingCharacters(in: .whitespacesAndNewlines), !agreed.isEmpty {
            result.append("¿Cómo va lo que quedamos? \(agreed)")
        }
        for thread in (relationship?.openThreads ?? []).suffix(2) {
            let clean = thread.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            result.append("Me quedé pensando en «\(clean)». ¿Cómo siguió?")
        }
        if let recap = relationship?.sessionRecaps.last?.trimmingCharacters(in: .whitespacesAndNewlines), !recap.isEmpty {
            result.append("¿Seguimos con lo de la última vez? \(recap)")
        }
        var seen = Set<String>()
        result = result.filter { item in
            let key = ConversationHeuristics.fold(item)
            guard !seen.contains(key), !ConversationHeuristics.containsSpainLexicon(item) else { return false }
            seen.insert(key)
            return true
        }
        if result.isEmpty {
            result = Array(avatar.sampleOpeners.prefix(3))
        }
        return Array(result.prefix(3))
    }

    /// Abridores para la guía de la llamada: evita los que el usuario ya usó y
    /// completa hasta `limit` con las alternativas válidas del avatar.
    public static func coachingOpeners(
        for avatar: AvatarProfile,
        messages: [ConversationMessage] = [],
        limit: Int = 3
    ) -> [String] {
        selectOpeners(for: avatar, messages: messages, limit: limit)
    }

    // MARK: Evaluación de apertura (primer y segundo abridor)

    /// Evalúa el arranque de la conversación: el primer mensaje del usuario (abridor)
    /// y, si existe, el segundo (seguimiento). También se usa como fallback para
    /// sesiones antiguas que no guardaron esta evaluación.
    public static func openerEvaluation(
        from messages: [ConversationMessage],
        avatar: AvatarProfile = AvatarCatalog.arriane
    ) -> ConversationOpenerEvaluation? {
        buildOpenerEvaluation(messages: messages, avatar: avatar)
    }

    private static func buildOpenerEvaluation(
        messages: [ConversationMessage],
        avatar: AvatarProfile = AvatarCatalog.arriane
    ) -> ConversationOpenerEvaluation? {
        let userTexts = messages
            .filter { $0.speaker == .user && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard let opener = userTexts.first else { return nil }

        let openerVerdict = evaluateOpener(opener)
        let openerNoteText = openerNote(for: opener, verdict: openerVerdict)
        let openerSuggestionText = openerVerdict == .solida
            ? nil
            : openerSuggestion(for: opener, verdict: openerVerdict, avatar: avatar)

        var secondText: String?
        var secondVerdict: ConversationTurnVerdict?
        var secondNoteText: String?
        var secondSuggestionText: String?

        if userTexts.count >= 2 {
            let second = userTexts[1]
            let previousPrompt = promptBeforeSecondUserTurn(in: messages)
            let verdict = evaluateSecondOpener(second, prompt: previousPrompt)
            secondText = second
            secondVerdict = verdict
            secondNoteText = secondOpenerNote(
                for: second,
                verdict: verdict,
                prompt: previousPrompt,
                avatarName: avatar.name
            )
            secondSuggestionText = verdict == .solida
                ? nil
                : secondOpenerSuggestion(for: second, verdict: verdict, prompt: previousPrompt)
        }

        return ConversationOpenerEvaluation(
            opener: opener,
            openerVerdict: openerVerdict,
            openerNote: openerNoteText,
            openerSuggestion: openerSuggestionText,
            secondOpener: secondText,
            secondOpenerVerdict: secondVerdict,
            secondOpenerNote: secondNoteText,
            secondOpenerSuggestion: secondSuggestionText
        )
    }

    private static func promptBeforeSecondUserTurn(in messages: [ConversationMessage]) -> String? {
        var userSeen = 0
        var lastArriane: String?
        for message in messages {
            let text = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            if message.speaker == .arriane {
                if !message.isInterrupted { lastArriane = text }
            } else {
                userSeen += 1
                if userSeen == 2 { return lastArriane }
            }
        }
        return nil
    }

    private static func isOnlyGreetingOrIntro(folded: String) -> Bool {
        let greetingMarkers = [
            "hola", "buenas", "buenos dias", "buenas tardes", "buenas noches", "hey",
            "que tal", "como estas", "como va", "mucho gusto", "encantado", "encantada",
            "un placer", "que haces", "como te llamas"
        ]
        let introMarkers = ["me llamo", "mi nombre es", "soy ", "tengo ", "estudio ", "trabajo en", "trabajo de"]
        let hasGreeting = greetingMarkers.contains { folded.contains($0) }
        let hasIntro = introMarkers.contains { folded.contains($0) }
        guard hasGreeting || hasIntro else { return false }

        let filler: Set<String> = [
            "hola", "buenas", "buenos", "dias", "tardes", "noches", "hey", "que", "tal",
            "como", "estas", "estas", "va", "mucho", "gusto", "encantado", "encantada",
            "un", "una", "placer", "me", "llamo", "mi", "nombre", "es", "soy", "tengo",
            "anos", "estudio", "trabajo", "en", "de", "del", "la", "el", "los", "las",
            "y", "a", "al", "con", "por", "para", "muy", "bastante", "persona", "te",
            "llamas", "haces", "bien", "todo", "todo", "genial", "conocerte"
        ]
        let tokens = folded.split { $0.isWhitespace || $0.isPunctuation }.map(String.init)
        let contentWords = tokens.filter { !filler.contains($0) && $0.count > 1 }
        if contentWords.count <= 2 { return true }

        // Presentación formal con nombre + ocupación o estudios:
        // "Hola, soy Bianca, estudiante de relaciones públicas".
        let roleMarkers = [
            "estudiante", "estudio ", "trabajo ", "carrera", "practicas",
            "relaciones publicas", "diseno", "derecho", "medicina", "ingenieria",
            "marketing", "publicidad", "profesora", "enfermera", "abogada"
        ]
        let introducesSelf = hasGreeting && (folded.contains("soy ") || folded.contains("me llamo") || folded.contains("mi nombre"))
        let hasRole = roleMarkers.contains { folded.contains($0) }
        return introducesSelf && hasRole && contentWords.count <= 7
    }

    private static func evaluateOpener(_ text: String) -> ConversationTurnVerdict {
        let folded = ConversationHeuristics.fold(text)
        let words = ConversationHeuristics.wordCount(text)
        let questions = text.filter { $0 == "?" }.count
        let hasHumor = ConversationHeuristics.containsHumor(text)
        let situational = ConversationHeuristics.containsPhrase(folded, markers: ConversationHeuristics.openerSituationalMarkers)
        let creative = ConversationHeuristics.containsPhrase(folded, markers: ConversationHeuristics.openerCreativeMarkers)
        let tease = ConversationHeuristics.containsPhrase(folded, markers: ConversationHeuristics.openerTeaseMarkers)

        // Bromas sobre drogas, sexo, religión, cuerpo o presión nunca cuentan como
        // buen abridor, aunque tengan gracia o suenen ingeniosas.
        if ConversationHeuristics.containsDisrespectfulContent(text)
            || ConversationHeuristics.containsPressure(text) { return .mejorable }
        if ConversationHeuristics.containsValidation(text) { return .mejorable }
        if words > 40 { return .mejorable }
        if isOnlyGreetingOrIntro(folded: folded) { return .mejorable }
        if questions >= 2 && !hasHumor && !tease { return .mejorable }
        // Un abridor gracioso, pícaro o absurdo vale oro aunque sea corto.
        if hasHumor || tease { return .solida }
        if creative && words <= 32 { return .solida }
        // "¿Eres X o Y?" / "¿X o Y?" es una suposición juguetona sobre ella: buen abridor.
        if questions == 1 && text.contains(" o ") && words <= 26 { return .solida }
        if situational && questions >= 1 && words <= 30 { return .solida }
        if words < 3 { return .mejorable }
        return .correcta
    }

    private static func evaluateSecondOpener(_ text: String, prompt: String?) -> ConversationTurnVerdict {
        let folded = ConversationHeuristics.fold(text)
        let words = ConversationHeuristics.wordCount(text)
        let questions = text.filter { $0 == "?" }.count
        let hasHumor = ConversationHeuristics.containsHumor(text)
        let tease = ConversationHeuristics.containsPhrase(folded, markers: ConversationHeuristics.openerTeaseMarkers)
        let creative = ConversationHeuristics.containsPhrase(folded, markers: ConversationHeuristics.openerCreativeMarkers)
        let ambiguous = ConversationHeuristics.containsPhrase(folded, markers: ConversationHeuristics.openerAmbiguousMarkers)
        let hasGame = hasHumor || tease || creative || ambiguous
        let sharedTopic = sharesTopic(text, prompt: prompt ?? "")
            || ConversationContext.sharesContext(text: text, prompt: prompt ?? "")

        if ConversationHeuristics.containsDisrespectfulContent(text)
            || ConversationHeuristics.containsPressure(text) { return .mejorable }
        if ConversationHeuristics.containsHardValidation(text) { return .mejorable }
        if ConversationHeuristics.containsValidation(text) && !hasGame { return .mejorable }
        if words <= 2 { return .mejorable }
        if words > 36 { return .mejorable }
        if questions >= 2 && !hasGame { return .mejorable }
        if hasGame { return words <= 26 ? .solida : .correcta }
        if questions == 1 && words <= 22 { return .correcta }
        if sharedTopic { return .correcta }
        if words >= 4 { return .correcta }
        return .mejorable
    }

    private static func openerNote(for text: String, verdict: ConversationTurnVerdict) -> String {
        let folded = ConversationHeuristics.fold(text)
        let hasHumor = ConversationHeuristics.containsHumor(text)
        let situational = ConversationHeuristics.containsPhrase(folded, markers: ConversationHeuristics.openerSituationalMarkers)
        let creative = ConversationHeuristics.containsPhrase(folded, markers: ConversationHeuristics.openerCreativeMarkers)
        let questions = text.filter { $0 == "?" }.count

        switch verdict {
        case .solida:
            if hasHumor {
                return "Buen abridor: entraste con humor y un gancho propio en vez de un saludo genérico; eso invita a seguir el juego."
            }
            if creative {
                return "Buen abridor: creativo y con premisa propia; diste pie a conversación desde el primer mensaje."
            }
            if situational {
                return "Buen abridor: situacional y con chispa; enganchaste con el momento y dejaste algo que responder."
            }
            return "Buen abridor: breve, juguetón y con gancho desde la primera frase."
        case .correcta:
            if situational {
                return "Abridor correcto: diste un tema para arrancar, pero quedó plano. Añade una suposición, humor o un giro situacional que pique más."
            }
            return "Abridor correcto, pero poco memorable: para la próxima arranca con algo situacional, absurdo o juguetón en vez de lo esperado."
        case .mejorable:
            if ConversationHeuristics.containsDisrespectfulContent(text) {
                return "Abridor flojo: una broma sobre drogas, sexo, religión o el cuerpo no suma, aunque tenga gracia. Prueba algo situacional o juguetón sin ese tema."
            }
            if ConversationHeuristics.containsPressure(text) {
                return "Abridor flojo: pedir contacto o respuesta con insistencia desde el saludo genera rechazo. Entra con algo ligero y deja que la charla fluya."
            }
            if ConversationHeuristics.containsValidation(text) {
                return "Abridor flojo: te justificaste o buscaste aprobación desde el saludo. Entra con una observación juguetona o una apuesta, sin explicarte."
            }
            if isOnlyGreetingOrIntro(folded: folded) {
                return "Abridor flojo: un saludo o presentación genérica no da gancho. Prueba algo situacional, absurdo o juguetón que invite a responder."
            }
            if questions >= 2 {
                return "Abridor flojo: dos preguntas seguidas suenan a entrevista. Empieza con una observación divertida o una suposición y deja una sola pregunta."
            }
            if ConversationHeuristics.wordCount(text) > 40 {
                return "Abridor demasiado largo: el exceso de explicación diluye el gancho. Una frase situacional o pícara de 5 a 15 palabras basta."
            }
            return "Abridor flojo: no diste gancho ni juego. Lanza una observación situacional, una apuesta o una frase absurda."
        case .sinRespuesta:
            return "No hubo abridor."
        }
    }

    private static func openerSuggestion(
        for text: String,
        verdict: ConversationTurnVerdict,
        avatar: AvatarProfile
    ) -> String {
        // Ejemplo anclado a la escena real del avatar (su arquetipo, actividad, ropa),
        // no una frase genérica que no tiene nada que ver con el lugar.
        if let contextual = bestContextualExample(for: avatar, excluding: [text]) {
            return contextual
        }
        let folded = ConversationHeuristics.fold(text)
        if ConversationHeuristics.containsValidation(text) {
            return "Apuesto a que hoy viniste a impresionar y no a pasar desapercibido. ¿Acierto?"
        }
        if isOnlyGreetingOrIntro(folded: folded) {
            return "Entro con una apuesta: tienes cara de aburrirte en las entrevistas. ¿Me equivoqué?"
        }
        if text.filter({ $0 == "?" }).count >= 2 {
            return "Apuesto a que eliges siempre lo más raro de la carta. ¿Acierto?"
        }
        return "Vine a ver si el sitio es tan serio como tú. ¿Siempre miras así o es tu superpoder?"
    }

    private static func secondOpenerNote(
        for text: String,
        verdict: ConversationTurnVerdict,
        prompt: String?,
        avatarName: String
    ) -> String {
        let folded = ConversationHeuristics.fold(text)
        let questions = text.filter { $0 == "?" }.count
        let hasHumor = ConversationHeuristics.containsHumor(text)
        let ambiguous = ConversationHeuristics.containsPhrase(folded, markers: ConversationHeuristics.openerAmbiguousMarkers)
        let promptText = prompt ?? ""
        let anchors = ConversationContext.anchors(prompt: promptText, response: text)
        let topic = anchors.promptTopic ?? anchors.userTopic
        let shared = anchors.shared
        let topicSuffix = topic.map { " lo de «\($0)» que dijo \(avatarName)" } ?? " lo que acababa de decir \(avatarName)"

        switch verdict {
        case .solida:
            let base: String
            if hasHumor {
                base = "Buen segundo abridor: seguiste con humor y un gancho que invita a responder, sin buscar aprobación."
            } else if ambiguous {
                base = "Buen segundo abridor: el seguimiento es ambiguo y juguetón; crea conversación sin validarte."
            } else {
                base = "Buen segundo abridor: un seguimiento con juego que mantiene la conversación viva y quita solemnidad."
            }
            if shared {
                return base + " Retomaste\(topicSuffix)."
            }
            return base
        case .correcta:
            if questions == 1 {
                if shared {
                    return "Segundo abridor correcto: retomaste\(topicSuffix), pero la pregunta suena a entrevista. Cámbiala por una suposición o una pullita con juego."
                }
                return "Segundo abridor correcto, pero suena a entrevista y no retoma\(topicSuffix). Engancha con una suposición o comentario sobre ese tema."
            }
            if shared {
                return "Segundo abridor correcto: retomaste\(topicSuffix), pero quedó plano. Ciérralo con una suposición o pullita juguetona que invite a seguir."
            }
            return "Segundo abridor correcto, aunque algo plano y desconectado de lo que decía \(avatarName). Retoma ese tema con una suposición o pullita juguetona."
        case .mejorable:
            if ConversationHeuristics.containsValidation(text) {
                if let topic {
                    return "Segundo abridor mejorable: busca aprobación o se justifica. Quita la validación y retoma lo de «\(topic)» con una suposición o pullita."
                }
                return "Segundo abridor mejorable: busca aprobación o se justifica. Quita la validación y responde con juego, una suposición o una pullita."
            }
            if questions >= 2 {
                return "Segundo abridor mejorable: dos preguntas seguidas convierten el seguimiento en interrogatorio. Deja una o cámbiala por una afirmación divertida."
            }
            if ConversationHeuristics.wordCount(text) <= 2 {
                return "Segundo abridor mejorable: una respuesta de una o dos palabras no crea conversación. Añade un giro, una suposición o una pregunta con picardía."
            }
            if let topic {
                return "Segundo abridor mejorable: se alarga o se queda plano. Acorta y retoma lo de «\(topic)» con una suposición o pullita con juego."
            }
            return "Segundo abridor mejorable: se alarga o se queda plano. Acorta y devuelve una suposición o una pullita con juego."
        case .sinRespuesta:
            return "No hubo segundo abridor."
        }
    }

    private static func secondOpenerSuggestion(
        for text: String,
        verdict: ConversationTurnVerdict,
        prompt: String?
    ) -> String {
        // El seguimiento parte del intercambio real (lo que dijo el avatar y lo que
        // respondió el usuario), no de un detalle de escena o ropa.
        ConversationResponseCoach.followUpSuggestion(
            prompt: prompt,
            userResponse: text,
            verdict: verdict
        )
    }

    // MARK: Evaluación turno a turno

    /// Reconstruye la lectura turno a turno para sesiones antiguas que no la guardaron.
    public static func turnEvaluations(
        from messages: [ConversationMessage],
        avatarName: String = AvatarCatalog.arriane.name,
        avatar: AvatarProfile = AvatarCatalog.arriane
    ) -> [ConversationTurnEvaluation] {
        buildTurnEvaluations(messages: messages, avatarName: avatarName, avatar: avatar)
    }

    private static func buildTurnEvaluations(
        messages: [ConversationMessage],
        avatarName: String = AvatarCatalog.arriane.name,
        avatar: AvatarProfile = AvatarCatalog.arriane
    ) -> [ConversationTurnEvaluation] {
        var result: [ConversationTurnEvaluation] = []
        var lastArriane: String?
        var turnIndex = 0
        // Para que cada ejemplo sea distinto y no repita algo que el usuario ya dijo.
        let usedUserTexts = messages
            .filter { $0.speaker == .user }
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }

        for message in messages {
            let text = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }

            switch message.speaker {
            case .arriane:
                if !message.isInterrupted {
                    lastArriane = text
                }
            case .user:
                turnIndex += 1
                guard turnIndex <= 20 else { continue }
                let verdict = evaluateTurn(text, prompt: lastArriane)
                result.append(ConversationTurnEvaluation(
                    index: turnIndex,
                    prompt: lastArriane,
                    response: text,
                    verdict: verdict,
                    note: turnNote(for: text, verdict: verdict, avatarName: avatarName),
                    suggestedResponse: ConversationResponseCoach.suggestion(
                        forPrompt: lastArriane,
                        userResponse: text,
                        verdict: verdict,
                        avatar: avatar,
                        excluding: usedUserTexts
                    )
                ))
            }
        }
        return result
    }

    private static func evaluateTurn(_ text: String, prompt: String?) -> ConversationTurnVerdict {
        let words = ConversationHeuristics.wordCount(text)
        let questions = text.filter { $0 == "?" }.count
        let hasHumor = ConversationHeuristics.containsHumor(text)
        let hasGame = ConversationHeuristics.isPlayfulLateral(text)

        if ConversationHeuristics.containsValidation(text) { return .mejorable }
        if words > 36 { return .mejorable }
        if questions >= 2 && !hasGame { return .mejorable }
        if words < 3 && questions == 0 { return .mejorable }

        let hasSharedTopic = sharesTopic(text, prompt: prompt ?? "")
        if hasHumor || hasGame || hasSharedTopic || (questions == 1 && words <= 24) {
            return words <= 28 ? .solida : .correcta
        }
        return .correcta
    }

    private static func sharesTopic(_ text: String, prompt: String) -> Bool {
        let foldedText = ConversationHeuristics.fold(text)
        let promptFolded = ConversationHeuristics.fold(prompt)
        let words = Set(foldedText.split { $0.isWhitespace || $0.isPunctuation }.map(String.init))
        return ConversationHeuristics.topicKeywords.contains { keyword in
            words.contains(keyword) && promptFolded.contains(keyword)
        }
    }

    private static func turnNote(
        for text: String,
        verdict: ConversationTurnVerdict,
        avatarName: String = AvatarCatalog.arriane.name
    ) -> String {
        switch verdict {
        case .solida:
            if ConversationHeuristics.turnsFocusWithQuestion(text) {
                return "Intervención sólida: devolviste el foco a \(avatarName) con una pregunta con picardía, sin justificarte."
            }
            if ConversationHeuristics.containsHumor(text) || ConversationHeuristics.isPlayfulLateral(text) {
                return "Intervención sólida: usaste humor, exageración o malinterpretaste a tu favor sin ponerte a la defensiva."
            }
            if text.contains("?") {
                return "Intervención sólida: respondiste breve y devolviste el foco con una pregunta."
            }
            return "Intervención sólida: conectaste con lo que dijo \(avatarName) y mantuviste el marco."
        case .correcta:
            return "Correcta, pero algo plana: añade una suposición, un giro de humor o una pregunta para que pique más."
        case .mejorable:
            if ConversationHeuristics.containsHardValidation(text) {
                return "Mejorable: te justificaste o buscaste aprobación. Prueba una frase corta y firme, sin explicar de más."
            }
            if ConversationHeuristics.containsValidation(text) {
                return "Mejorable: sonó condicional («depende», «quizás»). Elige una postura concreta y lánzale una pregunta con juego."
            }
            if text.filter({ $0 == "?" }).count >= 2 {
                return "Mejorable: dos preguntas seguidas convierten la charla en interrogatorio. Cambia la segunda por una afirmación con juego."
            }
            if ConversationHeuristics.wordCount(text) > 36 {
                return "Mejorable: respuesta demasiado larga; el exceso de explicación diluye el marco. Una idea y una pregunta bastan."
            }
            return "Mejorable: respuesta demasiado corta o sin gancho. Desarrolla una idea breve y devuelve una pregunta."
        case .sinRespuesta:
            return "Sin respuesta."
        }
    }

    // MARK: Detección de retos

    private static func detectTests(
        messages: [ConversationMessage],
        mode: ConversationMode,
        sessionAdvanced: Bool = false,
        avatarName: String = AvatarCatalog.arriane.name,
        avatar: AvatarProfile = AvatarCatalog.arriane
    ) -> [ConversationTestEvent] {
        var result: [ConversationTestEvent] = []
        let indexed = Array(messages.enumerated())
        var usedQuestionIndexes = Set<Int>()
        let usedUserTexts = messages
            .filter { $0.speaker == .user }
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }

        for (index, message) in indexed where message.speaker == .arriane && result.count < 6 {
            guard !message.isInterrupted else { continue }
            let question = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard ConversationHeuristics.isTest(question, mode: mode) else { continue }
            // Una aceptación o cierre de Arriane sin pregunta real no es un reto:
            // aunque contenga "a ver si" en una pullita posterior, no debe cruzarse
            // con lo que diga el usuario después ni generar un reto artificial.
            if RelationshipMeterEngine.isAcceptance(question), !question.contains("?") { continue }

            let nextUser = indexed.first { $0.offset > index && $0.element.speaker == .user }?.element.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let verdict = evaluateResponse(nextUser)
            let note: String
            let response: String?
            if let nextUser, !nextUser.isEmpty {
                response = nextUser
                switch verdict {
                case .superado:
                    if ConversationHeuristics.turnsFocusWithQuestion(nextUser) {
                        note = "Respondiste con picardía y le devolviste el foco con una pregunta, sin justificarte. Buen juego indirecto."
                    } else if ConversationHeuristics.containsHumor(nextUser) || ConversationHeuristics.isPlayfulLateral(nextUser) {
                        note = "Jugaste en lateral (humor, exageración o malinterpretar a tu favor) sin ponerte a la defensiva. Buen manejo del reto."
                    } else {
                        note = "Respondiste sin justificarte y con soltura. Buen control del ritmo."
                    }
                case .aceptable:
                    note = "Respuesta correcta, aunque podías haber cerrado con más chispa o una pregunta propia."
                case .titubeo:
                    if ConversationHeuristics.containsHardValidation(nextUser) {
                        note = "Te justificaste o buscaste aprobación. Para la próxima: una frase corta, sin explicar de más, y una pregunta o una suposición con juego."
                    } else {
                        note = "Sonó condicional («depende», «quizás»). Para la próxima: elige una postura concreta y cierra con una pregunta o una suposición con juego."
                    }
                case .sinRespuesta:
                    note = "Sin respuesta."
                }
            } else {
                guard !sessionAdvanced,
                      ConversationHeuristics.isQuestionLike(question),
                      let lastUser = indexed.last(where: {
                          $0.element.speaker == .user &&
                          !$0.element.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                      })?.element.text,
                      !ConversationHeuristics.isClosingFarewell(lastUser),
                      !ConversationHeuristics.isClosingFarewell(question) else {
                    continue
                }
                response = nil
                note = "\(avatarName) lanzó el reto y la conversación terminó antes de que respondieras."
            }
            result.append(ConversationTestEvent(
                question: question,
                response: response,
                verdict: verdict,
                note: note,
                suggestedResponse: ConversationResponseCoach.suggestion(for: question, userResponse: response, verdict: verdict, avatar: avatar, excluding: usedUserTexts)
            ))
            usedQuestionIndexes.insert(index)
        }

        // Si la llamada se cortó justo después de una pregunta o invitación de Arriane
        // sin respuesta del usuario, también cuenta como reto sin responder. Si Arriane
        // aceptó el avance o cerró sin preguntar, no se inventa un reto pendiente.
        if result.count < 6 && !sessionAdvanced {
            let lastUser = indexed.last(where: {
                $0.element.speaker == .user &&
                !$0.element.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            })
            let lastUserIndex = lastUser?.offset ?? -1
            let userSaidGoodbye = lastUser.map {
                ConversationHeuristics.isClosingFarewell($0.element.text)
            } ?? false
            let trailingArriane = indexed.last(where: { entry in
                entry.offset > lastUserIndex &&
                entry.element.speaker == .arriane &&
                !entry.element.isInterrupted &&
                ConversationHeuristics.isQuestionLike(entry.element.text.trimmingCharacters(in: .whitespacesAndNewlines))
            })
            if let trailingArriane,
               !usedQuestionIndexes.contains(trailingArriane.offset),
               !userSaidGoodbye,
               !ConversationHeuristics.isClosingFarewell(trailingArriane.element.text) {
                let question = trailingArriane.element.text.trimmingCharacters(in: .whitespacesAndNewlines)
                result.append(ConversationTestEvent(
                    question: question,
                    response: nil,
                    verdict: .sinRespuesta,
                    note: "La sesión terminó justo después de esta pregunta. Colgar sin contestar resta puntos: no hace falta la respuesta perfecta; una frase breve con calma y una pregunta de vuelta ya mantiene el marco.",
                    suggestedResponse: ConversationResponseCoach.suggestion(for: question, userResponse: nil, verdict: .sinRespuesta, avatar: avatar, excluding: usedUserTexts)
                ))
            }
        }

        return result
    }

    private static func evaluateResponse(_ response: String?) -> ConversationTestVerdict {
        guard let response, !response.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .sinRespuesta
        }
        let words = ConversationHeuristics.wordCount(response)
        let hasGame = ConversationHeuristics.isPlayfulLateral(response)
        if ConversationHeuristics.containsValidation(response) { return .titubeo }
        if words > 38 { return .titubeo }
        if words <= 22 && hasGame { return .superado }
        // Una respuesta breve pero condicional ("depende", "tal vez") es aceptable, no sobresaliente.
        if ConversationHeuristics.containsSoftValidation(response) { return .aceptable }
        if words <= 14 { return .superado }
        return .aceptable
    }

    private static func verdictScore(_ verdict: ConversationTestVerdict) -> Double {
        switch verdict {
        case .superado: return 5.0
        case .aceptable: return 3.6
        case .titubeo: return 2.0
        case .sinRespuesta: return 1.0
        }
    }

    // MARK: Callbacks entre temas

    /// Temas distintos que aparecieron en las intervenciones del usuario.
    private static func distinctTopicCount(messages: [ConversationMessage]) -> Int {
        let text = messages
            .filter { $0.speaker == .user }
            .map(\.text)
            .joined(separator: " ")
        let words = Set(ConversationHeuristics.fold(text).split { $0.isWhitespace || $0.isPunctuation }.map(String.init))
        return ConversationHeuristics.topicKeywords.filter { words.contains($0) }.count
    }

    /// Anecdotas o historias personales: la senal mas clara de fractalidad real.
    private static func anecdoteHits(messages: [ConversationMessage]) -> Int {
        let markers = [
            "ayer", "el otro dia", "una vez", "me paso", "recuerdo", "cuando era",
            "hace poco", "la semana pasada", "de pequeno", "de nino", "resulta que",
            "me acuerdo", "hace anos", "el finde", "este verano"
        ]
        return messages.filter {
            $0.speaker == .user && ConversationHeuristics.containsAny(ConversationHeuristics.fold($0.text), markers: markers)
        }.count
    }

    /// Proporción de turnos que solo devuelven el foco a Arriane sin aportar nada propio.
    private static func mirrorRatio(messages: [ConversationMessage]) -> Double {
        let userMessages = messages.filter { $0.speaker == .user }
        guard !userMessages.isEmpty else { return 0 }
        let mirrors = userMessages.filter { isMirrorTurn($0.text) }.count
        return Double(mirrors) / Double(userMessages.count)
    }

    private static func isMirrorTurn(_ text: String) -> Bool {
        let tokens = Set(
            ConversationHeuristics.fold(text)
                .split { $0.isWhitespace || $0.isPunctuation }
                .map(String.init)
        )
        let refersToHer: Set<String> = ["tu", "tus", "ti", "te", "contigo", "tuyo", "tuya", "eres", "usted"]
        let selfDisclosure: Set<String> = [
            "yo", "mi", "mis", "me", "soy", "tengo", "tenga", "prefiero", "hago",
            "quiero", "pienso", "siento", "vivo", "trabajo", "estudio", "juego", "vamos"
        ]
        return !tokens.isDisjoint(with: refersToHer) && tokens.isDisjoint(with: selfDisclosure)
    }

    private static func countCallbacks(messages: [ConversationMessage]) -> Int {
        var arrianeTopicsSoFar = Set<String>()
        var hits = 0
        for message in messages {
            let folded = ConversationHeuristics.fold(message.text)
            let words = Set(folded.split { $0.isWhitespace || $0.isPunctuation }.map(String.init))
            let topics = ConversationHeuristics.topicKeywords.filter { words.contains($0) }
            if message.speaker == .arriane {
                arrianeTopicsSoFar.formUnion(topics)
            } else if topics.contains(where: { arrianeTopicsSoFar.contains($0) }) {
                hits += 1
            }
        }
        return min(hits, 3)
    }

    // MARK: Notas por competencia

    private static func noteFor(
        key: String,
        score: Double,
        tests: [ConversationTestEvent],
        passedRatio: Double,
        validationCount: Int,
        humorHits: Int,
        disrespectfulCount: Int,
        pressureCount: Int,
        userCount: Int,
        avgWords: Double,
        questionCount: Int,
        distinctTopics: Int,
        anecdoteHits: Int,
        mirrorRatio: Double
    ) -> String {
        switch key {
        case "presencia":
            if pressureCount > 0 { return "Insististe o presionaste para conseguir contacto: la presencia de verdad también es saber retirarse con calma." }
            if disrespectfulCount > 0 { return "El comentario sobre su cuerpo o apariencia rompió la calibración social y la calma de la charla." }
            if score >= 4.0 { return "Mantuviste el tipo y diste dirección sin acelerarte." }
            if score >= 3.0 { return "Base correcta, aunque por momentos cediste el ritmo de la charla." }
            return "Te costó sostener la calma o marcar dirección cuando la conversación apretaba."
        case "retos":
            if tests.isEmpty { return "No hubo retos claros que evaluar; prueba un modo con más sparring." }
            if passedRatio >= 0.75 { return "Respondiste los retos con soltura y sin entrar al trapo." }
            if passedRatio >= 0.4 { return "Aprobaste algunos retos, con margen para más calma y gracia." }
            return "Los retos te pillaron buscando la respuesta correcta o justificándote."
        case "validacion":
            if validationCount == 0 && userCount >= 2 { return "No buscaste aprobación de forma evidente." }
            if validationCount <= 1 { return "Casi no te justificaste; solo algún matiz condicional se puede afirmar con más seguridad." }
            return "Aparecieron explicaciones de más o gestos de búsqueda de aprobación."
        case "humor":
            if disrespectfulCount > 0 { return "El humor a costa de su cuerpo, su apariencia o su autoestima no es juego lateral: resta calibración y no cuenta como acierto." }
            if humorHits >= 2 { return "Usaste humor y giros inesperados con naturalidad." }
            if humorHits == 1 { return "Buen primer golpe de humor; atrévete a exagerar un poco más." }
            return "Poco humor o ambigüedad: las respuestas fueron bastante literales."
        case "fluidez":
            if distinctTopics >= 3 && anecdoteHits >= 1 && mirrorRatio <= 0.45 {
                return "Buen ritmo fractal: abriste temas distintos, contaste algo propio y devolviste el balón."
            }
            if mirrorRatio > 0.45 {
                return "La charla se quedó en un ping-pong de «tú más»: faltó abrir temas nuevos o contar algo tuyo."
            }
            if distinctTopics < 2 {
                return "Buen ritmo de turnos, pero poca variedad temática: casi todo giró alrededor del mismo duelo."
            }
            if userCount >= 3 { return "La charla avanzó, aunque algunas intervenciones se alargaron o se quedaron cortas." }
            return "Participaste poco: cuesta construir una conversación fractal con tan pocos turnos."
        case "escucha":
            if questionCount >= 2 { return "Preguntaste y devolviste el balón, no solo hablaste de ti." }
            if questionCount == 1 { return "Hubo alguna pregunta; intenta devolver más a menudo el foco." }
            return "Casi no preguntaste: puede sonar a monólogo o a modo entrevista."
        default:
            return ""
        }
    }

    private static func exerciseFor(skillKey: String, avatarName: String = AvatarCatalog.arriane.name) -> String {
        switch skillKey {
        case "presencia":
            return "Graba una conversación de 2 minutos y practica responder con frases de 8 a 15 palabras, sin justificarte ni cerrar con '¿verdad?'."
        case "retos":
            return "Pide a alguien que te lleve la contraria en algo trivial y responde con una sola frase tranquila y una pregunta con humor, sin explicar de más."
        case "validacion":
            return "En tu próxima charla, prohíbete empezar frases con 'es que', 'o sea' o 'perdón'. Si no sabes qué decir, haz una pregunta breve."
        case "humor":
            return "Coge una idea cotidiana y exagérala hasta que suene absurda; luego conéctala con el tema anterior. Prueba tres versiones distintas."
        case "fluidez":
            return "Abre dos hilos nuevos en una charla y vuelve a uno de ellos dos turnos después sin anunciar el cambio de tema."
        case "escucha":
            return "En la próxima conversación, haz una pregunta concreta sobre un detalle que acabe de mencionar tu interlocutor antes de contar nada tuyo."
        default:
            return "Practica una conversación de 5 minutos con \(avatarName) y céntrate en responder corto, con calma y una pregunta propia al final."
        }
    }
}
