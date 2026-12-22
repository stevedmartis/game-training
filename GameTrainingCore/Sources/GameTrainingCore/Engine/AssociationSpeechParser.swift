import Foundation

/// Parser inteligente que filtra charla conversacional, conectores y muletillas,
/// extrayendo con precisión las asociaciones reales palabra por palabra o frases compuestas.
public struct AssociationSpeechParser: Sendable {
    
    // Frases y prefijos conversacionales de introducción a descartar
    private static let introductoryPatterns: [String] = [
        "a ver", "vamos a ver", "déjame ver", "déjame pensar", "espera",
        "la primera es", "la primera que se me ocurre es", "la primera sería", "la primera",
        "la segunda es", "la segunda sería", "la segunda",
        "la tercera es", "la tercera sería", "la tercera",
        "la cuarta es", "la cuarta sería", "la cuarta",
        "la quinta es", "la quinta sería", "la última es", "la última sería",
        "número uno", "número dos", "número tres", "número cuatro", "número cinco",
        "yo diría", "se me ocurre", "pienso en", "creo que", "yo creo que",
        "diría que", "yo elijo", "pongo", "sería", "como por ejemplo",
        "para mí es", "en mi opinión", "por ejemplo", "después diría",
        "otra sería", "y por último", "finalmente", "qué más", "que más",
        "ya voy", "ya van", "de las cinco", "qué pasó", "que paso",
        "no sé", "no se", "a ver qué", "a ver que",
        "la palabra es", "las palabras son", "mi palabra es", "mis palabras son",
        "una palabra", "unas palabras", "otra palabra", "otra palabra es",
        "la palabra que", "las palabras que"
    ]
    
    // Conectores, pronombres, artículos, verbos auxiliares y muletillas que NUNCA deben contarse como asociaciones
    public static let stopWords: Set<String> = [
        "el", "la", "los", "las", "un", "una", "unos", "unas", "de", "del", "al", "a",
        "en", "con", "por", "para", "es", "son", "fue", "era", "sería", "como", "que", "qué",
        "y", "o", "u", "e", "pero", "si", "sí", "no", "yo", "tú", "él", "ella", "nosotros",
        "ellos", "ellas", "me", "te", "se", "mi", "mis", "tu", "tus", "su", "sus",
        "este", "esta", "estos", "estas", "ese", "esa", "esos", "esas", "aquel", "aquella",
        "esto", "eso", "aquello", "también", "luego", "después", "entonces", "así",
        "bueno", "vale", "pues", "ya", "ahí", "aquí", "hola", "buenas", "ok", "okay",
        "primero", "segundo", "tercero",
        "cuarto", "quinto", "primera", "segunda", "tercera", "cuarta", "quinta",
        "última", "último", "asociación", "asociaciones", "concepto", "conceptos",
        "tal", "vez", "veces", "quizás", "quizá", "igual", "más", "menos",
        "escuché", "escuche", "escuchas", "escucho", "escuchó", "oyes", "oigo",
        "voy", "vas", "va", "vamos", "van", "pasó", "paso", "pasa", "pasaron",
        "digo", "dices", "dice", "dije", "dijiste", "decir", "hablar", "hablé", "hablo",
        "uno", "dos", "tres", "cuatro", "cinco", "seis", "siete", "ocho", "nueve", "diez",
        "ver", "veo", "mira", "tan", "tanto", "cuál", "cuáles", "cuanto", "cuánto",
        "donde", "dónde", "cuando", "cuándo", "porque", "porqué", "ronda", "turno",
        "ejercicio", "hizo", "hice", "hacen", "hace", "mucho", "mucha", "muchos", "muchas",
        "mejor", "mejores", "peor", "peores", "caso", "obtuve", "obtuvo", "dio", "da",
        "go", "to", "so"
    ]
    
    // Frases compuestas válidas que no deben romperse en palabras sueltas
    private static let knownCompoundPhrases: [String] = [
        "alter ego", "visita conyugal", "mis hijos", "doble sentido", "ojo por ojo",
        "fuego cruzado", "cuenta bancaria", "mala leche", "sin salida",
        "tiempo muerto", "puñalada trasera", "boca cerrada", "caja negra",
        "caja de pandora", "talón de aquiles", "talon de aquiles", "caballo de troya",
        "alma gemela", "deja vu", "déjà vu", "eslabón perdido", "eslabon perdido",
        "dos caras", "doble cara", "cara o cruz", "cara y cruz",
        "salida de emergencia", "cuenta regresiva", "jaque mate", "doble filo",
        "arma de doble filo", "humor negro", "punto ciego", "zona de confort",
        "chivo expiatorio", "sentido común", "sentido comun", "círculo vicioso",
        "circulo vicioso", "media naranja", "pez gordo", "pantalla de humo",
        "segundo plano", "séptimo arte", "septimo arte", "quinta rueda", "ruleta rusa",
        "espejo magico", "espejo mágico", "agujero negro", "lobo feroz"
    ]
    
    /// Analiza el texto hablado natural y extrae únicamente las asociaciones genuinas
    public static func extractAssociations(from rawText: String, currentConcept: String? = nil) -> [String] {
        var text = rawText.lowercased()
        
        // 1. Limpiar auto-referencias al concepto actual (ej: "para cuchillo se me ocurre...")
        if let concept = currentConcept?.lowercased(), !concept.isEmpty {
            text = text.replacingOccurrences(of: "para \(concept)", with: " ")
            text = text.replacingOccurrences(of: "con \(concept)", with: " ")
            text = text.replacingOccurrences(of: "de \(concept)", with: " ")
            text = text.replacingOccurrences(of: concept, with: " ")
        }
        
        // 2. Limpiar patrones introductorios conocidos
        for pattern in introductoryPatterns {
            text = text.replacingOccurrences(of: pattern, with: " ")
        }
        
        // Mapeos fonéticos para "ex" (transcripciones comunes como "mi ex", "la ex", "equis")
        text = text.replacingOccurrences(of: "mi ex", with: " ex ")
        text = text.replacingOccurrences(of: "la ex", with: " ex ")
        text = text.replacingOccurrences(of: " el ex ", with: " ex ")
        text = text.replacingOccurrences(of: " equis ", with: " ex ")
        
        // Mapeos fonéticos para "dos caras" (Apple Speech suele transcribir "2 caras", "2k" o repetir ecos)
        text = text.replacingOccurrences(of: "2 caras", with: " dos caras ")
        text = text.replacingOccurrences(of: "2k", with: " dos caras ")
        text = text.replacingOccurrences(of: "2 k", with: " dos caras ")
        text = text.replacingOccurrences(of: "dos caras dos caras", with: " dos caras ")
        text = text.replacingOccurrences(of: "dos caras dos", with: " dos caras ")
        
        // Mapeos fonéticos para "alter ego" (Apple Speech suele transcribir "altere go", "alterego", "altérego", "alter y go")
        text = text.replacingOccurrences(of: "altere go", with: " alter ego ")
        text = text.replacingOccurrences(of: "alterego", with: " alter ego ")
        text = text.replacingOccurrences(of: "altérego", with: " alter ego ")
        text = text.replacingOccurrences(of: "alter y go", with: " alter ego ")
        text = text.replacingOccurrences(of: "alter y ego", with: " alter ego ")
        text = text.replacingOccurrences(of: "alter e go", with: " alter ego ")
        
        // 3. Proteger frases compuestas conocidas sustituyéndolas por tokens alfanuméricos seguros
        var protectedPhrasesMap: [String: String] = [:]
        for (index, compound) in knownCompoundPhrases.enumerated() {
            let lowerCompound = compound.lowercased()
            if text.contains(lowerCompound) {
                let placeholder = "compoundtoken\(index)"
                protectedPhrasesMap[placeholder] = compound
                text = text.replacingOccurrences(of: lowerCompound, with: placeholder)
            }
        }
        
        // 4. Limpieza de caracteres de puntuación estándar
        let cleanPunctuation = CharacterSet(charactersIn: ".,;:!?¿¡\"'()[]{}")
        let rawTokens = text.components(separatedBy: .whitespacesAndNewlines)
            .map { $0.trimmingCharacters(in: cleanPunctuation) }
            .filter { !$0.isEmpty }
        
        // 5. Filtrar stop words, restaurar frases compuestas y admitir palabras legítimas
        var validAssociations: [String] = []
        for token in rawTokens {
            let candidate = token
            // Si coincide con un token compuesto, restaurar la frase
            if let compound = protectedPhrasesMap[candidate] {
                validAssociations.append(compound)
                continue
            }
            
            // Mapeo fonético para "ex" (si transcribe "x", "equis" o "ex")
            if candidate == "x" || candidate == "equis" || candidate == "ex" {
                validAssociations.append("ex")
                continue
            }
            
            // Si es una stop word o muletilla, descartar
            if stopWords.contains(candidate) {
                continue
            }
            
            // Si tiene menos de 2 letras y no es "ex", descartar
            if candidate.count < 2 {
                continue
            }
            
            validAssociations.append(candidate)
        }
        
        // 6. Deduplicar preservando el orden de aparición
        var unique: [String] = []
        for item in validAssociations {
            if !unique.contains(where: { $0.caseInsensitiveCompare(item) == .orderedSame }) {
                unique.append(item)
            }
        }
        
        return unique
    }
}
