import Foundation

/// Servicio de persistencia local para guardar historial de rondas, XP acumulado,
/// último resultado y la siguiente palabra sugerida del roadmap entre sesiones.
public final class GameStorageService: @unchecked Sendable {
    public static let shared = GameStorageService()
    
    private let defaults = UserDefaults.standard
    private let xpKey = "game_training_total_xp"
    private let historyKey = "game_training_round_history"
    private let lastResultKey = "game_training_last_result"
    private let conceptKey = "game_training_suggested_concept"
    private let modeKey = "game_training_active_mode"
    private let roadmapKey = "game_training_active_roadmap"
    private let voiceMutedKey = "game_training_voice_muted"
    private let cycleKey = "game_training_current_cycle"
    private let seenConceptsKey = "game_training_seen_concepts"
    private let userCognitiveTitleKey = "game_training_user_cognitive_title"
    private let userCognitiveTitleReasonKey = "game_training_user_cognitive_title_reason"
    private let globalCognitiveDiagnosisKey = "game_training_global_cognitive_diagnosis"
    private let globalCognitiveProfileKey = "game_training_global_cognitive_profile_v2"
    private let lastPlayedDateKey = "game_training_last_played_date"
    private let lastDecayEvaluatedDayKey = "game_training_last_decay_evaluated_day"
    private let dailyStatsKey = "game_training_daily_practice_stats"
    private let cutoffHourKey = "game_training_xp_decay_cutoff_hour"
    private let notificationsEnabledKey = "game_training_notifications_enabled"
    
    public init() {}
    
    // MARK: - Registro de Conceptos Vistos (Garantiza variedad y 0 repeticiones)
    public func loadSeenConcepts() -> Set<String> {
        let array = defaults.stringArray(forKey: seenConceptsKey) ?? []
        return Set(array.map { $0.lowercased() })
    }
    
    public func registerSeenConcepts(_ concepts: [String]) {
        var existing = loadSeenConcepts()
        for c in concepts {
            let clean = c.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !clean.isEmpty {
                existing.insert(clean)
            }
        }
        let list = Array(existing.suffix(150))
        defaults.set(list, forKey: seenConceptsKey)
    }
    
    // MARK: - Ciclo de Prestigio / Temporadas
    public func loadCurrentCycle() -> Int {
        let cycle = defaults.integer(forKey: cycleKey)
        return cycle > 0 ? cycle : 1
    }
    
    public func saveCurrentCycle(_ cycle: Int) {
        defaults.set(cycle, forKey: cycleKey)
        GameLogger.state("🏆 Ciclo de Prestigio guardado: Ciclo \(cycle)")
    }
    
    // MARK: - Título Cognitivo del Usuario (Progresión fija por Rango y División)
    public func saveUserCognitiveTitle(_ title: String, reason: String = "") {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !clean.isEmpty else { return }
        defaults.set(clean, forKey: userCognitiveTitleKey)
        if !reason.isEmpty {
            defaults.set(reason, forKey: userCognitiveTitleReasonKey)
        }
    }
    
    public func loadUserCognitiveTitle() -> (title: String, reason: String) {
        let history = loadRoundHistory()
        if history.isEmpty {
            return ("ESTÁNDAR", "Estado inicial previo a tu primera práctica evaluada.")
        }
        let xp = loadTotalXP()
        let rank = UserRank.calculate(from: xp)
        return (rank.fixedCognitiveTitle, rank.rankDescription)
    }
    
    // MARK: - Diagnóstico Cognitivo Global (Síntesis de la IA de todas las fases)
    public func saveGlobalCognitiveDiagnosis(_ diagnosis: String) {
        let clean = diagnosis.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        defaults.set(clean, forKey: globalCognitiveDiagnosisKey)
        GameLogger.state("🧠 Diagnóstico Cognitivo Global guardado (\(clean.count) caracteres)")
    }
    
    public func loadGlobalCognitiveDiagnosis() -> String? {
        return defaults.string(forKey: globalCognitiveDiagnosisKey)
    }
    
    // MARK: - Perfil Cognitivo Global Estructurado (Título breve, pie de síntesis y análisis extenso)
    public func saveGlobalCognitiveProfile(_ profile: GlobalCognitiveProfile) {
        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: globalCognitiveProfileKey)
            GameLogger.state("🧠 Perfil Cognitivo Global guardado: '\(profile.title)'")
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .globalCognitiveProfileDidUpdate, object: nil)
            }
        }
    }
    
    public func loadGlobalCognitiveProfile() -> GlobalCognitiveProfile? {
        guard let data = defaults.data(forKey: globalCognitiveProfileKey),
              let profile = try? JSONDecoder().decode(GlobalCognitiveProfile.self, from: data) else {
            return nil
        }
        return profile
    }
    
    /// Avanza de ciclo al completar las 15 fases: conserva XP, historial y rango, generando 15 conceptos frescos
    public func advanceToNextCycle() -> (newCycle: Int, newRoadmap: [RoadmapPhase], firstConcept: String) {
        let current = loadCurrentCycle()
        let currentRoadmap = loadActiveRoadmap()
        saveRoadmap(currentRoadmap, forCycle: current)
        
        let nextCycle = current + 1
        saveCurrentCycle(nextCycle)
        
        // Extraer los conceptos ya jugados en el historial para no repetirlos en el nuevo ciclo
        let playedConcepts = Set(loadRoundHistory().map { $0.concept.lowercased() })
        
        let newRoadmap = LateralGameEngine.shared.generateRandomizedRoadmap(avoidingConcepts: playedConcepts)
        saveActiveRoadmap(newRoadmap)
        saveRoadmap(newRoadmap, forCycle: nextCycle)
        
        let firstConcept = newRoadmap.first?.concept ?? "Bisturí"
        saveSuggestedConcept(firstConcept)
        
        GameLogger.state("🚀 ¡Ascenso a Ciclo \(nextCycle)! Nuevo roadmap de 15 fases generado. Primera palabra: '\(firstConcept)'. XP y logros conservados.")
        return (nextCycle, newRoadmap, firstConcept)
    }
    
    // MARK: - Estado de Voz Silenciada
    public func loadIsVoiceMuted() -> Bool {
        return defaults.bool(forKey: voiceMutedKey)
    }
    
    public func saveIsVoiceMuted(_ muted: Bool) {
        defaults.set(muted, forKey: voiceMutedKey)
    }
    
    // MARK: - XP
    public func loadTotalXP() -> Int {
        if defaults.object(forKey: xpKey) == nil {
            return 0 // Comienza desde 0 XP para progresión limpia
        }
        return defaults.integer(forKey: xpKey)
    }
    
    public func saveTotalXP(_ xp: Int) {
        defaults.set(xp, forKey: xpKey)
        GameLogger.state("XP guardado en memoria persistente: \(xp) XP")
    }
    
    // MARK: - Concepto sugerido del Roadmap
    public func loadSuggestedConcept() -> String {
        return defaults.string(forKey: conceptKey) ?? "Herencia"
    }
    
    public func saveSuggestedConcept(_ concept: String) {
        defaults.set(concept, forKey: conceptKey)
        GameLogger.state("Próximo concepto guardado en memoria: '\(concept)'")
    }
    
    // MARK: - Modo de Juego
    public func loadActiveMode() -> GameMode {
        if let raw = defaults.string(forKey: modeKey), let mode = GameMode(rawValue: raw) {
            return mode
        }
        return .normal
    }
    
    public func saveActiveMode(_ mode: GameMode) {
        defaults.set(mode.rawValue, forKey: modeKey)
    }
    
    // MARK: - Historial de Rondas
    public func loadRoundHistory() -> [RoundResult] {
        guard let data = defaults.data(forKey: historyKey) else { return [] }
        do {
            return try JSONDecoder().decode([RoundResult].self, from: data)
        } catch {
            GameLogger.engine("Error decodificando historial: \(error.localizedDescription)")
            return []
        }
    }
    
    public func saveRoundResult(_ result: RoundResult) {
        var history = loadRoundHistory()
        let cleanTarget = result.concept.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        if let existingIdx = history.firstIndex(where: { $0.concept.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == cleanTarget }) {
            // Re-evaluación y re-puntuación de la misma fase: actualizar el registro existente
            history[existingIdx] = result
            // Filtrar cualquier duplicado antiguo accidental
            var seen = false
            history = history.filter { r in
                if r.concept.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == cleanTarget {
                    if !seen {
                        seen = true
                        return true
                    }
                    return false
                }
                return true
            }
            GameLogger.engine("🔄 Fase '\(result.concept)' re-evaluada y re-puntuada con éxito en el historial (Nota: \(String(format: "%.1f", result.gradeOutOf10))).")
        } else {
            history.append(result)
            GameLogger.engine("Ronda de '\(result.concept)' persistida exitosamente en el historial.")
        }
        
        do {
            let data = try JSONEncoder().encode(history)
            defaults.set(data, forKey: historyKey)
            
            let lastData = try JSONEncoder().encode(result)
            defaults.set(lastData, forKey: lastResultKey)
            
            if !result.nextConcept.isEmpty {
                saveSuggestedConcept(result.nextConcept)
            }
        } catch {
            GameLogger.engine("Error guardando ronda en memoria: \(error.localizedDescription)")
        }
    }
    
    public func loadLastResult() -> RoundResult? {
        guard let data = defaults.data(forKey: lastResultKey) else { return nil }
        return try? JSONDecoder().decode(RoundResult.self, from: data)
    }
    
    // MARK: - Roadmap Dinámico / Procedural por Mundos y Ciclos
    private let cycleRoadmapKeyPrefix = "com.gametraining.roadmap.cycle."
    
    public func saveRoadmap(_ roadmap: [RoadmapPhase], forCycle cycle: Int) {
        if let data = try? JSONEncoder().encode(roadmap) {
            defaults.set(data, forKey: "\(cycleRoadmapKeyPrefix)\(cycle)")
        }
    }
    
    public func loadRoadmap(forCycle cycle: Int) -> [RoadmapPhase]? {
        if let data = defaults.data(forKey: "\(cycleRoadmapKeyPrefix)\(cycle)"),
           let list = try? JSONDecoder().decode([RoadmapPhase].self, from: data),
           !list.isEmpty {
            let (sanitized, modified) = sanitizeRoadmapSingleWords(list)
            if modified {
                saveRoadmap(sanitized, forCycle: cycle)
            }
            return sanitized
        }
        return nil
    }
    
    private func sanitizeRoadmapSingleWords(_ roadmap: [RoadmapPhase]) -> ([RoadmapPhase], Bool) {
        var modified = false
        let sanitized = roadmap.map { phase -> RoadmapPhase in
            let trimmed = phase.concept.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.contains(" ") {
                modified = true
                let singleWord: String
                switch trimmed.lowercased() {
                case "faro falso": singleWord = "Faro"
                case "jaque mate": singleWord = "Mate"
                case "caballo de troya": singleWord = "Intruso"
                case "jaula de oro": singleWord = "Calabozo"
                case "cortina de humo": singleWord = "Humo"
                case "falso testigo": singleWord = "Impostor"
                case "caja fuerte": singleWord = "Baúl"
                case "fuego fatuo": singleWord = "Chispa"
                default:
                    singleWord = trimmed.components(separatedBy: " ").first?.capitalized ?? trimmed
                }
                return RoadmapPhase(
                    id: phase.id,
                    stageNumber: phase.stageNumber,
                    worldNumber: phase.worldNumber,
                    worldName: phase.worldName,
                    title: phase.title,
                    concept: singleWord,
                    focusArea: phase.focusArea,
                    unlockedMinXP: phase.unlockedMinXP
                )
            }
            return phase
        }
        return (sanitized, modified)
    }
    
    public func getOrCreateRoadmap(forCycle cycle: Int) -> [RoadmapPhase] {
        if let existing = loadRoadmap(forCycle: cycle) {
            return existing
        }
        if cycle == loadCurrentCycle() {
            let active = loadActiveRoadmap()
            saveRoadmap(active, forCycle: cycle)
            return active
        }
        let generated = LateralGameEngine.shared.generateRandomizedRoadmap()
        saveRoadmap(generated, forCycle: cycle)
        return generated
    }
    
    public func loadActiveRoadmap() -> [RoadmapPhase] {
        let cycle = loadCurrentCycle()
        if let cycleRoadmap = loadRoadmap(forCycle: cycle) {
            return cycleRoadmap
        }
        if let data = defaults.data(forKey: roadmapKey),
           let list = try? JSONDecoder().decode([RoadmapPhase].self, from: data),
           !list.isEmpty {
            let (sanitized, _) = sanitizeRoadmapSingleWords(list)
            saveRoadmap(sanitized, forCycle: cycle)
            return sanitized
        }
        let generated = LateralGameEngine.shared.generateRandomizedRoadmap()
        saveActiveRoadmap(generated)
        saveRoadmap(generated, forCycle: cycle)
        return generated
    }
    
    public func saveActiveRoadmap(_ roadmap: [RoadmapPhase]) {
        let cycle = loadCurrentCycle()
        saveRoadmap(roadmap, forCycle: cycle)
        if let data = try? JSONEncoder().encode(roadmap) {
            defaults.set(data, forKey: roadmapKey)
        }
    }
    
    // MARK: - Reiniciar Todo desde Cero (Reset Total con Semilla Aleatoria o IA Gemini)

    /// Conceptos que ya aparecieron en cualquier mundo/ciclo, en el roadmap activo,
    /// en el historial o en el concepto sugerido, para no repetirlos al generar el nuevo.
    private func conceptsToAvoidBeforeReset(previousConcept: String?) -> Set<String> {
        var concepts = loadSeenConcepts()
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(cycleRoadmapKeyPrefix) {
            if let data = defaults.data(forKey: key),
               let roadmap = try? JSONDecoder().decode([RoadmapPhase].self, from: data) {
                for phase in roadmap {
                    concepts.insert(phase.concept.lowercased())
                }
            }
        }
        if let data = defaults.data(forKey: roadmapKey),
           let currentRoadmap = try? JSONDecoder().decode([RoadmapPhase].self, from: data) {
            for phase in currentRoadmap {
                concepts.insert(phase.concept.lowercased())
            }
        }
        for round in loadRoundHistory() {
            concepts.insert(round.concept.lowercased())
        }
        if let prev = previousConcept?.lowercased().trimmingCharacters(in: .whitespaces), !prev.isEmpty {
            concepts.insert(prev)
        }
        return concepts
    }

    /// Borra todo el progreso de los mundos: XP, historial, roadmap activo,
    /// roadmaps de TODOS los ciclos/mundos, ciclo actual, conceptos vistos,
    /// títulos, diagnósticos y estadísticas diarias. Deja el estado como instalación nueva.
    private func clearAllProgressStorage() {
        let keys = [
            xpKey, historyKey, lastResultKey, conceptKey, modeKey, roadmapKey,
            cycleKey, seenConceptsKey, userCognitiveTitleKey, userCognitiveTitleReasonKey,
            globalCognitiveDiagnosisKey, globalCognitiveProfileKey,
            lastPlayedDateKey, lastDecayEvaluatedDayKey, dailyStatsKey
        ]
        for key in keys {
            defaults.removeObject(forKey: key)
        }
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(cycleRoadmapKeyPrefix) {
            defaults.removeObject(forKey: key)
        }
    }

    /// Limpia también la parte de Conversación: sesiones, memoria, medidores y
    /// relación de todos los avatares, y vuelve a seleccionar a Ariane.
    private func resetConversationProgress() {
        ConversationStore.shared.clearAll()
        ContactStore.shared.clear()
        AvatarStore.shared.selectedAvatarID = AvatarCatalog.arrianeID
        GameLogger.state("🧹 Conversación reiniciada: sesiones, memoria, medidores y contactos de todos los avatares a 0. Avatar activo: Ariane.")
    }

    /// Guarda el roadmap nuevo ya con el ciclo en 1 y deja todo listo como recién instalado.
    private func finishReset(with newRoadmap: [RoadmapPhase]) -> (newRoadmap: [RoadmapPhase], firstConcept: String) {
        saveCurrentCycle(1)
        saveActiveRoadmap(newRoadmap)
        registerSeenConcepts(newRoadmap.map { $0.concept })

        let firstConcept = newRoadmap.first?.concept ?? "Bisturí"
        saveSuggestedConcept(firstConcept)
        saveTotalXP(0) // Reinicio limpio a 0 XP
        resetConversationProgress()

        GameLogger.state("Progreso reiniciado completamente a 0 XP, mundo 1 y todos los ciclos limpios. Nueva primera palabra aleatoria: '\(firstConcept)'")
        return (newRoadmap, firstConcept)
    }

    public func resetAllProgress(avoiding previousConcept: String? = nil) -> (newRoadmap: [RoadmapPhase], firstConcept: String) {
        let allSeen = conceptsToAvoidBeforeReset(previousConcept: previousConcept)
        clearAllProgressStorage()
        let newRoadmap = LateralGameEngine.shared.generateRandomizedRoadmap(avoidingFirstConcept: previousConcept, avoidingConcepts: allSeen)
        return finishReset(with: newRoadmap)
    }

    /// Reinicio cognitivo inteligente usando Gemini AI con las reglas de cada mundo
    public func resetAllProgressWithAI(avoiding previousConcept: String? = nil) async -> (newRoadmap: [RoadmapPhase], firstConcept: String) {
        let allSeen = conceptsToAvoidBeforeReset(previousConcept: previousConcept)

        var generated: [RoadmapPhase]
        if GeminiAIService.shared.isConfigured {
            do {
                generated = try await GeminiAIService.shared.generateDynamicRoadmap(
                    worlds: LateralGameEngine.worldsDefinition,
                    history: Array(allSeen)
                )
            } catch {
                GameLogger.engine("⚠️ Fallback de roadmap local: \(error.localizedDescription)")
                generated = LateralGameEngine.shared.generateRandomizedRoadmap(avoidingFirstConcept: previousConcept, avoidingConcepts: allSeen)
            }
        } else {
            generated = LateralGameEngine.shared.generateRandomizedRoadmap(avoidingFirstConcept: previousConcept, avoidingConcepts: allSeen)
        }

        clearAllProgressStorage()
        return finishReset(with: generated)
    }
    
    // MARK: - Actividad Diaria, Decaimiento de XP y Notificaciones
    public struct DailyPracticeStats: Codable, Sendable, Equatable {
        public let dayKey: String
        public var roundsPlayed: Int
        public var passedCount: Int
        public var failedCount: Int
        public var lastFailedConcept: String?
        
        public init(dayKey: String, roundsPlayed: Int = 0, passedCount: Int = 0, failedCount: Int = 0, lastFailedConcept: String? = nil) {
            self.dayKey = dayKey
            self.roundsPlayed = roundsPlayed
            self.passedCount = passedCount
            self.failedCount = failedCount
            self.lastFailedConcept = lastFailedConcept
        }
    }
    
    private static func calendarDayKey(for date: Date) -> String {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }
    
    public func loadLastPlayedDate() -> Date? {
        return defaults.object(forKey: lastPlayedDateKey) as? Date
    }
    
    public func saveLastPlayedDate(_ date: Date) {
        defaults.set(date, forKey: lastPlayedDateKey)
    }
    
    public func loadLastDecayEvaluatedDay() -> Date? {
        return defaults.object(forKey: lastDecayEvaluatedDayKey) as? Date
    }
    
    public func saveLastDecayEvaluatedDay(_ date: Date) {
        defaults.set(Calendar.current.startOfDay(for: date), forKey: lastDecayEvaluatedDayKey)
    }
    
    public func loadTodayPracticeStats(referenceDate: Date = Date()) -> DailyPracticeStats {
        let todayKey = Self.calendarDayKey(for: referenceDate)
        if let data = defaults.data(forKey: dailyStatsKey),
           let decoded = try? JSONDecoder().decode(DailyPracticeStats.self, from: data),
           decoded.dayKey == todayKey {
            return decoded
        }
        return DailyPracticeStats(dayKey: todayKey)
    }
    
    public func recordCompletedRoundToday(passed: Bool, concept: String, at date: Date = Date()) {
        saveLastPlayedDate(date)
        // Al jugar hoy, el corte de hoy queda protegido (marcamos ayer como último día evaluado si hace falta)
        let todayStart = Calendar.current.startOfDay(for: date)
        if let lastDecay = loadLastDecayEvaluatedDay(), lastDecay < todayStart {
            saveLastDecayEvaluatedDay(todayStart)
        } else if loadLastDecayEvaluatedDay() == nil {
            saveLastDecayEvaluatedDay(todayStart)
        }
        
        var stats = loadTodayPracticeStats(referenceDate: date)
        stats.roundsPlayed += 1
        if passed {
            stats.passedCount += 1
        } else {
            stats.failedCount += 1
            stats.lastFailedConcept = concept
        }
        if let encoded = try? JSONEncoder().encode(stats) {
            defaults.set(encoded, forKey: dailyStatsKey)
        }
        GameLogger.state("📅 Actividad diaria registrada: \(stats.roundsPlayed) rondas hoy (Aprobadas: \(stats.passedCount), Pendientes: \(stats.failedCount))")
    }
    
    public func loadXPDecayCutoffHour() -> Int {
        if defaults.object(forKey: cutoffHourKey) == nil {
            return 21 // 21:00 hrs por defecto
        }
        let hour = defaults.integer(forKey: cutoffHourKey)
        return min(max(hour, 8), 23)
    }
    
    public func saveXPDecayCutoffHour(_ hour: Int) {
        defaults.set(min(max(hour, 8), 23), forKey: cutoffHourKey)
    }
    
    public func loadNotificationsEnabled() -> Bool {
        if defaults.object(forKey: notificationsEnabledKey) == nil {
            return true
        }
        return defaults.bool(forKey: notificationsEnabledKey)
    }
    
    public func saveNotificationsEnabled(_ enabled: Bool) {
        defaults.set(enabled, forKey: notificationsEnabledKey)
    }
}

public extension Notification.Name {
    /// Se emite cuando se guarda un nuevo perfil cognitivo global (por ejemplo,
    /// al terminar una fase de Gaming Training y completarse el diagnóstico IA).
    static let globalCognitiveProfileDidUpdate = Notification.Name("game_training_global_cognitive_profile_did_update")
}
