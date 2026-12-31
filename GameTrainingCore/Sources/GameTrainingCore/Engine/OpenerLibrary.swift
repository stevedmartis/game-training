import Foundation

/// Abridor del usuario que salió bien valorado en una sesión y que se guarda
/// como ejemplo reutilizable para futuros avisos y sugerencias de apertura.
public struct SavedGoodOpener: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public let text: String
    /// Nota del abridor sobre 10: "sólida" = 9.0, "correcta" = 7.0.
    public let scoreOutOfTen: Double
    public let avatarName: String?
    public let contextTitle: String?
    public let savedAt: Date

    public init(
        id: UUID = UUID(),
        text: String,
        scoreOutOfTen: Double,
        avatarName: String? = nil,
        contextTitle: String? = nil,
        savedAt: Date = Date()
    ) {
        self.id = id
        self.text = text
        self.scoreOutOfTen = scoreOutOfTen
        self.avatarName = avatarName
        self.contextTitle = contextTitle
        self.savedAt = savedAt
    }
}

/// Base local de abridores bien valorados por el usuario. Se alimenta al guardar
/// sesiones cuyo primer o segundo abridor tiene veredicto positivo (nota ≥ 6/10)
/// y se usa como ejemplo de estilo en la generación de abridores sugeridos y en
/// las sugerencias contextuales de apertura.
public final class OpenerLibrary: @unchecked Sendable {
    public static let shared = OpenerLibrary()
    public static let storageKey = "game_training_good_openers_v1"
    public static let maxOpeners = 60
    public static let minimumScore: Double = 6.0
    public static let maxWords = 20

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Nota sobre 10 que se asigna a un abridor según su veredicto. Los veredictos
    /// negativos no se guardan.
    public static func score(for verdict: ConversationTurnVerdict?) -> Double? {
        switch verdict {
        case .solida: return 9.0
        case .correcta: return 7.0
        default: return nil
        }
    }

    /// Un abridor solo se guarda o reutiliza si es breve, respetuoso y no usa
    /// léxico de España. Así la biblioteca no arrastra ejemplos indeseados.
    public static func isReusable(_ text: String) -> Bool {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count >= 3,
              ConversationHeuristics.wordCount(clean) <= maxWords,
              !ConversationHeuristics.containsSpainLexicon(clean),
              !ConversationHeuristics.containsDisrespectfulContent(clean),
              !ConversationHeuristics.containsPressure(clean) else {
            return false
        }
        return true
    }

    /// Clave de deduplicación: sin mayúsculas, tildes ni puntuación, para no
    /// guardar dos veces la misma frase con distinto signo o acento.
    static func dedupeKey(_ text: String) -> String {
        ConversationHeuristics.fold(text)
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
            .joined(separator: " ")
    }

    public func load() -> [SavedGoodOpener] {
        guard let data = defaults.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode([SavedGoodOpener].self, from: data) else {
            return []
        }
        return decoded.sorted { $0.savedAt > $1.savedAt }
    }

    /// Guarda los abridores positivos de una sesión (primer y segundo abridor).
    @discardableResult
    public func record(record: ConversationSessionRecord) -> [SavedGoodOpener] {
        guard let evaluation = record.debrief.openerEvaluation else { return [] }
        var candidates: [(text: String, verdict: ConversationTurnVerdict?)] = [
            (evaluation.opener, evaluation.openerVerdict)
        ]
        if let second = evaluation.secondOpener {
            candidates.append((second, evaluation.secondOpenerVerdict))
        }
        return store(
            candidates: candidates,
            avatarName: record.avatarSnapshot?.name,
            contextTitle: record.avatarSnapshot?.contextTitle,
            date: record.date
        )
    }

    /// Añade un abridor concreto si su veredicto implica nota ≥ 6/10.
    @discardableResult
    public func add(
        text: String,
        verdict: ConversationTurnVerdict,
        avatarName: String? = nil,
        contextTitle: String? = nil,
        date: Date = Date()
    ) -> SavedGoodOpener? {
        store(
            candidates: [(text, verdict)],
            avatarName: avatarName,
            contextTitle: contextTitle,
            date: date
        ).first
    }

    @discardableResult
    private func store(
        candidates: [(text: String, verdict: ConversationTurnVerdict?)],
        avatarName: String?,
        contextTitle: String?,
        date: Date
    ) -> [SavedGoodOpener] {
        var stored = load()
        var added: [SavedGoodOpener] = []

        func register(text: String, verdict: ConversationTurnVerdict?) {
            guard let verdict,
                  let score = Self.score(for: verdict),
                  score >= Self.minimumScore else { return }
            let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard Self.isReusable(clean) else { return }
            let key = Self.dedupeKey(clean)
            if let index = stored.firstIndex(where: { Self.dedupeKey($0.text) == key }) {
                let existing = stored[index]
                guard score >= existing.scoreOutOfTen else { return }
                stored[index] = SavedGoodOpener(
                    id: existing.id,
                    text: clean,
                    scoreOutOfTen: score,
                    avatarName: avatarName ?? existing.avatarName,
                    contextTitle: contextTitle ?? existing.contextTitle,
                    savedAt: max(existing.savedAt, date)
                )
            } else {
                let saved = SavedGoodOpener(
                    text: clean,
                    scoreOutOfTen: score,
                    avatarName: avatarName,
                    contextTitle: contextTitle,
                    savedAt: date
                )
                stored.insert(saved, at: 0)
                added.append(saved)
            }
        }

        for candidate in candidates {
            register(text: candidate.text, verdict: candidate.verdict)
        }

        stored.sort { $0.savedAt > $1.savedAt }
        if stored.count > Self.maxOpeners {
            stored = Array(stored.prefix(Self.maxOpeners))
        }
        persist(stored)
        return added
    }

    public func clear() {
        defaults.removeObject(forKey: Self.storageKey)
    }

    /// Textos de los mejores abridores guardados, listos para inyectar como
    /// ejemplos de estilo en el prompt de la IA.
    public func exampleOpeners(limit: Int = 6) -> [String] {
        guard limit > 0 else { return [] }
        return Array(load().prefix(limit).map(\.text))
    }

    /// Abridores guardados que comparten contexto (lugar, actividad, ropa o
    /// situación) con el avatar, para proponerlos como sugerencia contextual
    /// sin mezclar ejemplos de escenas que no vienen al caso.
    public func contextualOpeners(for avatar: AvatarProfile, limit: Int = 3) -> [String] {
        guard limit > 0 else { return [] }
        let stored = load()
        guard !stored.isEmpty else { return [] }
        let profileText = [
            avatar.name,
            avatar.contextTitle,
            avatar.location,
            avatar.activity,
            avatar.outfit,
            avatar.situation
        ].joined(separator: " ")
        let profileKeywords = Set(
            ConversationContext.keywords(in: profileText).map { ConversationHeuristics.fold($0) }
        )
        guard !profileKeywords.isEmpty else { return [] }

        var seen = Set<String>()
        var result: [String] = []
        for opener in stored {
            let folded = Self.dedupeKey(opener.text)
            guard seen.insert(folded).inserted, Self.isReusable(opener.text) else { continue }
            let sameAvatar = opener.avatarName?.caseInsensitiveCompare(avatar.name) == .orderedSame
            let openerKeywords = Set(
                ConversationContext.keywords(in: opener.text).map { ConversationHeuristics.fold($0) }
            )
            let sharesContext = !openerKeywords.isDisjoint(with: profileKeywords)
            guard sameAvatar || sharesContext else { continue }
            result.append(opener.text)
            if result.count == limit { break }
        }
        return result
    }

    private func persist(_ openers: [SavedGoodOpener]) {
        if let data = try? JSONEncoder().encode(openers) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
