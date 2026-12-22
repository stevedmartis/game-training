import Foundation

/// Une fragmentos de transcripción en tiempo real y evita duplicados cuando el servidor
/// repite prefijos, envía snapshots acumulados o solapa el final de un fragmento con el inicio del siguiente.
public enum TranscriptionMerger {

    /// - Parameter separateWords: si no hay solapamiento, garantiza un espacio entre ambos textos
    ///   (útil al fusionar dos mensajes de usuario ya recortados).
    public static func merge(existing: String, incoming: String, separateWords: Bool = false) -> String {
        guard !incoming.isEmpty else { return existing }
        guard !existing.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return incoming }

        let existingNorm = normalize(existing)
        let incomingNorm = normalize(incoming)

        // Fragmento que solo contiene signos (p. ej. "?"): se añade tal cual.
        guard !incomingNorm.isEmpty else { return existing + incoming }
        guard !existingNorm.isEmpty else { return existing + incoming }

        let existingTokens = tokens(existing)
        let incomingTokens = tokens(incoming)
        let existingFolded = existingTokens.map { foldToken($0.text) }
        let incomingFolded = incomingTokens.map { foldToken($0.text) }

        // Snapshot acumulado a nivel de caracteres (incluye palabra final a medias).
        if existingNorm.count >= 4, incomingNorm.hasPrefix(existingNorm) { return incoming }

        // Snapshot acumulado: el nuevo fragmento ya contiene todo lo anterior (comparando por palabras).
        if !existingFolded.isEmpty, !incomingFolded.isEmpty,
           existingFolded.count <= incomingFolded.count,
           Array(incomingFolded.prefix(existingFolded.count)) == existingFolded {
            return incoming
        }
        // Fragmento repetido por el servidor: ya está al final de lo que teníamos.
        if !existingFolded.isEmpty, !incomingFolded.isEmpty,
           incomingFolded.count <= existingFolded.count,
           Array(existingFolded.suffix(incomingFolded.count)) == incomingFolded {
            return existing
        }

        // Solapamiento por palabras: "...a que pase" + "a que pase algo interesante" → "...a que pase algo interesante".
        let maxOverlap = min(10, existingTokens.count, incomingTokens.count)
        if maxOverlap >= 2 {
            for overlap in stride(from: maxOverlap, through: 2, by: -1) {
                let tail = Array(existingFolded.suffix(overlap))
                let head = Array(incomingFolded.prefix(overlap))
                guard tail == head else { continue }
                guard overlap < incomingTokens.count else { return existing }
                let ns = incoming as NSString
                // Conservar el separador (espacio) que había entre el token solapado y el siguiente.
                let remainderStart = NSMaxRange(incomingTokens[overlap - 1].range)
                guard remainderStart < ns.length else { return existing }
                let remainder = ns.substring(from: remainderStart)
                return appendPiece(existing, remainder, separateWords: separateWords)
            }
        }

        return appendPiece(existing, incoming, separateWords: separateWords)
    }

    private static func appendPiece(_ existing: String, _ piece: String, separateWords: Bool) -> String {
        guard separateWords, !piece.isEmpty else { return existing + piece }
        let existingEnds = existing.last.map { !$0.isWhitespace && !$0.isNewline } ?? false
        let pieceStarts = piece.first.map { !$0.isWhitespace && !$0.isNewline } ?? false
        if existingEnds && pieceStarts {
            return existing + " " + piece
        }
        return existing + piece
    }

    private struct Token {
        let text: String
        let range: NSRange
    }

    private static func tokens(_ text: String) -> [Token] {
        guard let regex = try? NSRegularExpression(pattern: "\\S+") else { return [] }
        let ns = text as NSString
        return regex.matches(in: text, options: [], range: NSRange(location: 0, length: ns.length)).compactMap { match in
            guard match.range.location != NSNotFound else { return nil }
            return Token(text: ns.substring(with: match.range), range: match.range)
        }
    }

    private static func foldToken(_ token: String) -> String {
        ConversationHeuristics.fold(token)
            .trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
    }

    /// Normaliza para comparar: minúsculas, sin diacríticos, espacios colapsados y sin puntuación en los extremos.
    static func normalize(_ text: String) -> String {
        let folded = ConversationHeuristics.fold(text).lowercased()
        let collapsed = folded.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return collapsed.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
    }
}

/// Limpia la transcripción antes de evaluarla: descarta turnos interrumpidos de Arriane,
/// posibles ecos de su voz atribuidos al usuario y fusiona turnos de usuario consecutivos.
public enum ConversationTranscriptSanitizer {

    /// Heurística de eco: el texto "del usuario" reproduce casi literalmente algo que dijo Arriane.
    public static func isLikelyEcho(userText: String, arianeText: String) -> Bool {
        let userNorm = TranscriptionMerger.normalize(userText)
        let arrianeNorm = TranscriptionMerger.normalize(arianeText)
        guard !userNorm.isEmpty, !arrianeNorm.isEmpty else { return false }

        let userWords = words(userText)
        let arrianeWords = words(arianeText)
        guard userWords.count >= 3, !arrianeWords.isEmpty else { return false }

        if userWords.count >= 4, userNorm.count >= 18, arrianeNorm.contains(userNorm) {
            return true
        }

        let arrianeSet = Set(arrianeWords)
        let overlap = userWords.filter { arrianeSet.contains($0) }.count
        return Double(overlap) / Double(userWords.count) >= 0.85
    }

    /// Devuelve una transcripción apta para debrief y detección de retos.
    public static func sanitizedForEvaluation(_ messages: [ConversationMessage]) -> [ConversationMessage] {
        guard !messages.isEmpty else { return [] }
        var result: [ConversationMessage] = []
        result.reserveCapacity(messages.count)

        for (index, message) in messages.enumerated() {
            let clean = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }

            if message.speaker == .arriane {
                // Una pregunta cortada a medias por una interrupción no es un reto evaluable.
                guard !message.isInterrupted else { continue }
                result.append(message)
                continue
            }

            // Turno de usuario: descartar si es eco de algún turno cercano de Arriane.
            let lower = max(0, index - 2)
            let upper = min(messages.count - 1, index + 2)
            let neighborArriane = messages[lower...upper]
                .filter { $0.speaker == .arriane }
                .map(\.text)
            if neighborArriane.contains(where: { isLikelyEcho(userText: clean, arianeText: $0) }) {
                continue
            }

            if let last = result.last, last.speaker == .user {
                let merged = TranscriptionMerger.merge(existing: last.text, incoming: clean, separateWords: true)
                result[result.count - 1] = ConversationMessage(
                    id: last.id,
                    speaker: .user,
                    text: merged,
                    date: last.date,
                    isInterrupted: last.isInterrupted
                )
            } else {
                result.append(message)
            }
        }
        return result
    }

    /// Detecta si un turno de usuario es una repetición casi literal del turno anterior.
    /// Gemini Live puede reenviar una transcripción final tardía o activar el VAD con silencio
    /// residual tras la respuesta de Arriane; sin este filtro se registra dos veces el mismo
    /// mensaje y Arriane contesta dos veces lo mismo.
    public static func isLikelyDuplicateUserTurn(_ text: String, previous: String) -> Bool {
        let currentNorm = TranscriptionMerger.normalize(text)
        let previousNorm = TranscriptionMerger.normalize(previous)
        guard !currentNorm.isEmpty, !previousNorm.isEmpty else { return false }
        guard currentNorm.count >= 18 else { return false }

        let currentWords = words(text)
        let previousWords = words(previous)
        guard currentWords.count >= 4, previousWords.count >= 4 else { return false }
        guard abs(currentWords.count - previousWords.count) <= 2 else { return false }

        if currentNorm == previousNorm { return true }

        let currentSet = Set(currentWords)
        let previousSet = Set(previousWords)
        let overlap = currentSet.intersection(previousSet).count
        let ratio = Double(overlap) / Double(max(currentSet.count, previousSet.count))
        return ratio >= 0.9
    }

    /// Detecta bucles degenerados en la transcripción de salida del avatar:
    /// una misma palabra repetida 4+ veces seguidas, un bigrama de dos palabras
    /// con contenido repetido en una ventana corta o dos preguntas que arrancan
    /// igual. Es la señal típica de que el TTS de Live está degenerando: conviene
    /// cortar y descartar el turno antes de que el usuario oiga la voz rara.
    public static func hasDegenerateRepetition(_ text: String) -> Bool {
        let tokens = words(text)
        guard tokens.count >= 5 else { return false }

        // 1) Misma palabra repetida 4 o más veces seguidas.
        var run = 1
        for index in 1..<tokens.count {
            if tokens[index] == tokens[index - 1] {
                run += 1
                if run >= 4 { return true }
            } else {
                run = 1
            }
        }

        // 2) Bigrama de dos palabras con contenido repetido cerca (p. ej. "tiempo volando" ... "tiempo volando").
        let stopwords: Set<String> = [
            "que", "de", "la", "el", "los", "las", "un", "una", "y", "o", "a", "en",
            "por", "para", "con", "sin", "se", "me", "te", "le", "lo", "su", "sus",
            "del", "al", "es", "son", "como", "pero", "si", "no", "ya", "muy", "mas",
            "este", "esta", "esto", "eso", "ese", "esa", "mi", "tu", "tus", "mis",
            "nos", "les", "hay", "ser", "estar", "tengo", "tiene", "aqui", "ahi"
        ]
        func isContent(_ token: String) -> Bool {
            token.count >= 3 && !stopwords.contains(token)
        }
        if tokens.count >= 4 {
            var lastSeen: [String: Int] = [:]
            for index in 0..<(tokens.count - 1) {
                let first = tokens[index]
                let second = tokens[index + 1]
                guard isContent(first), isContent(second) else { continue }
                let key = first + " " + second
                if let previous = lastSeen[key], index - previous <= 18 { return true }
                lastSeen[key] = index
            }
        }

        // 3) Dos preguntas seguidas que empiezan igual ("¿Tú cómo...? ¿Tú cómo...?").
        // split omite la subcadena vacía anterior al primer "¿", así que no hay que descartar ninguna.
        let questionParts = text.split(separator: "¿")
        var openings: [String] = []
        for part in questionParts {
            let partTokens = words(String(part)).prefix(2)
            guard partTokens.count == 2 else { continue }
            let opening = partTokens.joined(separator: " ")
            if openings.contains(opening) { return true }
            openings.append(opening)
        }

        return false
    }

    /// Detecta una deriva de idioma o audio anómalo en la respuesta de Arriane:
    /// si hay reproducción audible en curso pero el servidor lleva demasiado tiempo sin
    /// enviar `outputTranscription`, es probable que el TTS se haya ido a otro idioma o
    /// a sonidos sin sentido (observado al final de una sesión larga). Conviene cortar el turno.
    public static func shouldAbortUntranscribedAudio(
        now: Double,
        turnStartedAt: Double,
        lastTranscriptionAt: Double,
        lastAudibleAt: Double,
        maxUntranscribedGap: Double = 4.0,
        audibleGrace: Double = 1.5
    ) -> Bool {
        guard turnStartedAt > 0 else { return false }
        let reference = max(turnStartedAt, lastTranscriptionAt)
        guard now - reference >= maxUntranscribedGap else { return false }
        return now - lastAudibleAt <= audibleGrace
    }

    private static func words(_ text: String) -> [String] {
        TranscriptionMerger.normalize(text)
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
    }
}
