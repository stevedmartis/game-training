import Foundation

/// Persistencia local de las sesiones con Arriane y de la memoria compacta entre sesiones.
/// Mantiene el historial separado de las rondas de pensamiento lateral.
public final class ConversationStore: @unchecked Sendable {
    public static let shared = ConversationStore()

    private let defaults: UserDefaults
    private let sessionsKey = "game_training_conversation_sessions_v1"
    /// Memoria compacta separada por avatar. La clave v1 se migra a Arriane.
    private let memoryKey = "game_training_conversation_memory_v2"
    private let legacyMemoryKey = "game_training_conversation_memory_v1"
    private let maxStoredSessions = 40
    /// Biblioteca local de abridores del usuario bien valorados (nota ≥ 6/10).
    public let openerLibrary: OpenerLibrary

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.openerLibrary = OpenerLibrary(defaults: defaults)
    }

    // MARK: - Sesiones

    public func loadSessions() -> [ConversationSessionRecord] {
        guard let data = defaults.data(forKey: sessionsKey),
              let decoded = try? JSONDecoder().decode([ConversationSessionRecord].self, from: data) else {
            return []
        }
        return decoded.sorted { $0.date > $1.date }
    }

    public func loadSessions(avatarID: String) -> [ConversationSessionRecord] {
        loadSessions().filter { $0.avatarID == avatarID }
    }

    public func saveSession(_ record: ConversationSessionRecord) {
        var sessions = loadSessions()
        sessions.removeAll { $0.id == record.id }
        sessions.insert(record, at: 0)
        sessions.sort { $0.date > $1.date }
        if sessions.count > maxStoredSessions {
            sessions = Array(sessions.prefix(maxStoredSessions))
        }
        if let data = try? JSONEncoder().encode(sessions) {
            defaults.set(data, forKey: sessionsKey)
            let avatarName = AvatarDirectory.profile(
                id: record.avatarID,
                snapshots: [record.avatarSnapshot].compactMap { $0 }
            )?.name ?? "el avatar"
            GameLogger.state("💬 Sesión con \(avatarName) guardada: \(record.debrief.gradeText)/10 · \(record.mode.title) · \(record.engineSource)")
        }
        // Guarda los abridores positivos de la sesión en la biblioteca local para
        // reutilizarlos como ejemplos al generar nuevos abridores.
        let savedOpeners = openerLibrary.record(record: record)
        if !savedOpeners.isEmpty {
            GameLogger.state("📚 Biblioteca de abridores: +\(savedOpeners.count) (total \(openerLibrary.load().count)).")
        }
    }

    public func deleteSession(id: UUID) {
        var sessions = loadSessions()
        sessions.removeAll { $0.id == id }
        if let data = try? JSONEncoder().encode(sessions) {
            defaults.set(data, forKey: sessionsKey)
        }
    }

    public func clearAll() {
        defaults.removeObject(forKey: sessionsKey)
        defaults.removeObject(forKey: memoryKey)
        defaults.removeObject(forKey: legacyMemoryKey)
        openerLibrary.clear()
        GameLogger.state("🧹 Historial, memoria y biblioteca de abridores eliminados.")
    }

    // MARK: - Estadísticas

    public func stats(from sessions: [ConversationSessionRecord]? = nil) -> ConversationStats {
        let list = sessions ?? loadSessions()
        guard !list.isEmpty else { return .empty }

        let total = list.count
        let average = Int((Double(list.reduce(0) { $0 + $1.debrief.scoreOutOf100 }) / Double(total)).rounded())
        let best = list.map(\.debrief.scoreOutOf100).max() ?? 0
        let totalMinutes = max(1, Int((list.reduce(0.0) { $0 + $1.durationSeconds } / 60.0).rounded()))
        let testsPassed = list.reduce(0) { $0 + $1.debrief.passedTestsCount }
        let testsTotal = list.reduce(0) { $0 + $1.debrief.tests.count }
        let lastDate = list.map(\.date).max()

        return ConversationStats(
            totalSessions: total,
            averageScore: average,
            bestScore: best,
            totalMinutes: totalMinutes,
            testsPassed: testsPassed,
            testsTotal: testsTotal,
            lastSessionDate: lastDate
        )
    }

    // MARK: - Memoria compacta

    public func loadMemory(avatarID: String = AvatarCatalog.arrianeID) -> ArrianeMemory {
        if let memory = loadMemories()[avatarID] {
            return memory
        }
        // Migración desde la memoria única de versiones anteriores: pertenece a Arriane.
        if avatarID == AvatarCatalog.arrianeID,
           let data = defaults.data(forKey: legacyMemoryKey),
           let legacy = try? JSONDecoder().decode(ArrianeMemory.self, from: data) {
            var memories = loadMemories()
            memories[avatarID] = legacy
            persistMemories(memories)
            return legacy
        }
        return .empty
    }

    public func saveMemory(_ memory: ArrianeMemory, avatarID: String = AvatarCatalog.arrianeID) {
        var memories = loadMemories()
        memories[avatarID] = memory
        persistMemories(memories)
    }

    private func loadMemories() -> [String: ArrianeMemory] {
        guard let data = defaults.data(forKey: memoryKey),
              let decoded = try? JSONDecoder().decode([String: ArrianeMemory].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private func persistMemories(_ memories: [String: ArrianeMemory]) {
        if let data = try? JSONEncoder().encode(memories) {
            defaults.set(data, forKey: memoryKey)
        }
    }

    @discardableResult
    public func updateMemory(with record: ConversationSessionRecord) -> ArrianeMemory {
        var memory = loadMemory(avatarID: record.avatarID)
        if let name = ConversationHeuristics.extractName(from: record.messages), !name.isEmpty {
            memory.userName = name
        }
        for topic in ConversationHeuristics.detectTopics(in: record.messages) where !memory.topics.contains(topic) {
            memory.topics.append(topic)
        }
        if memory.topics.count > 8 {
            memory.topics = Array(memory.topics.suffix(8))
        }
        memory.totalSessions += 1
        memory.lastMode = record.mode
        memory.updatedAt = record.date
        memory.relationship = resolvedRelationship(for: record, previous: memory.relationship)
        saveMemory(memory, avatarID: record.avatarID)
        return memory
    }

    /// Actualiza solo la historia de relación cuando una sesión ya guardada se reanaliza
    /// con IA (reintento de debrief), sin volver a contar la sesión ni duplicar temas.
    @discardableResult
    public func syncRelationship(with record: ConversationSessionRecord) -> ArrianeMemory {
        var memory = loadMemory(avatarID: record.avatarID)
        memory.relationship = resolvedRelationship(for: record, previous: memory.relationship)
        memory.updatedAt = record.date
        saveMemory(memory, avatarID: record.avatarID)
        return memory
    }

    /// Reinicia la historia con Arriane desde cero: borra las sesiones guardadas
    /// (y con ellas estadísticas e historial) y deja memoria y medidores a 0, con
    /// nueva historia (`arcID`), etapa Primer encuentro y sin nombre, temas, hechos,
    /// bromas, resúmenes ni acuerdos previos.
    @discardableResult
    public func resetStory(avatarID: String = AvatarCatalog.arrianeID) -> ArrianeMemory {
        var sessions = loadSessions()
        sessions.removeAll { $0.avatarID == avatarID }
        if sessions.isEmpty {
            defaults.removeObject(forKey: sessionsKey)
        } else if let data = try? JSONEncoder().encode(sessions) {
            defaults.set(data, forKey: sessionsKey)
        }

        var memories = loadMemories()
        memories.removeValue(forKey: avatarID)
        persistMemories(memories)
        if avatarID == AvatarCatalog.arrianeID {
            defaults.removeObject(forKey: legacyMemoryKey)
        }

        let fresh = ArrianeMemory(relationship: RelationshipProfile(avatarID: avatarID))
        saveMemory(fresh, avatarID: avatarID)
        GameLogger.state("🔄 Historia con \(avatarID) reiniciada desde cero: sesiones, memoria y medidores a 0 (arcID=\(fresh.relationship?.arcID.uuidString.prefix(8) ?? "?")).")
        return fresh
    }

    /// La etapa y los medidores los decide el motor local. La IA del debrief puede
    /// analizar la conversación, pero no contradecir el avance calculado aquí.
    private func resolvedRelationship(
        for record: ConversationSessionRecord,
        previous: RelationshipProfile?
    ) -> RelationshipProfile {
        // Si el perfil ya refleja el avance de esta misma sesión (reintento de
        // debrief o re-sincronización), se reevalúa desde la etapa previa real a
        // la sesión para no perder el motivo de cierre ni contar el avance dos veces.
        let previousStage = previous?.stage ?? .primerEncuentro
        let stageBefore: RelationshipStage
        if let outcome = record.debrief.storyOutcome,
           outcome.stageBefore != outcome.stageAfter,
           previousStage == outcome.stageAfter {
            stageBefore = outcome.stageBefore
        } else {
            stageBefore = previousStage
        }
        return RelationshipMeterEngine.profile(
            from: record.messages,
            stage: stageBefore,
            previous: previous,
            avatarID: record.avatarID,
            avatarName: record.avatarSnapshot?.name
        )
    }
}
