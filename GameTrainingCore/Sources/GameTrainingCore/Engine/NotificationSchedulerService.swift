import Foundation
#if canImport(UserNotifications)
import UserNotifications
#endif

/// Servicio centralizado de Notificaciones Locales Inteligentes:
/// 1. Práctica en caliente con palabras reales (máximo 3 por día, adaptativo según si jugó y si aprobó o no).
/// 2. Alertas preventivas (2h antes del corte) y notificaciones exactas de pérdida de XP / bajada de rango.
/// 3. Deep-linking directo al ejercicio al tocar la notificación.
public final class NotificationSchedulerService: NSObject, ObservableObject, @unchecked Sendable {
    public static let shared = NotificationSchedulerService()
    
    @Published public var pendingConceptToTrain: String? = nil
    
    public static let hotPracticeCategoryId = "GAMETRAIN_HOT_PRACTICE"
    public static let trainNowActionId = "GAMETRAIN_TRAIN_NOW"
    public static let snooze2HoursActionId = "GAMETRAIN_SNOOZE_2H"
    
    private let hotPrefix = "gametrain_hot_"
    private let decayPrefix = "gametrain_decay_"
    
    private override init() {
        super.init()
    }
    
    /// Configura el delegado y las acciones rápidas de notificación al iniciar la app
    public func configure() {
        #if canImport(UserNotifications) && os(iOS)
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        
        let trainAction = UNNotificationAction(
            identifier: Self.trainNowActionId,
            title: "Entrenar ahora",
            options: [.foreground]
        )
        let snoozeAction = UNNotificationAction(
            identifier: Self.snooze2HoursActionId,
            title: "Recordar en 2 horas",
            options: []
        )
        let category = UNNotificationCategory(
            identifier: Self.hotPracticeCategoryId,
            actions: [trainAction, snoozeAction],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
        #endif
    }
    
    /// Solicita permisos de notificación si aún no se han pedido y reprograma la agenda diaria
    public func requestAuthorizationAndSchedule() {
        #if canImport(UserNotifications) && os(iOS)
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { [weak self] settings in
            switch settings.authorizationStatus {
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                    if granted {
                        self?.rescheduleAllNotifications()
                    }
                }
            case .authorized, .provisional, .ephemeral:
                self?.rescheduleAllNotifications()
            default:
                break
            }
        }
        #endif
    }
    
    /// Reprograma todas las notificaciones inteligentes (Práctica en Caliente + Corte de XP)
    public func rescheduleAllNotifications(now: Date = Date()) {
        #if canImport(UserNotifications) && os(iOS)
        let storage = GameStorageService.shared
        guard storage.loadNotificationsEnabled() else {
            cancelAllScheduled()
            return
        }
        
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { [weak self] settings in
            guard let self = self else { return }
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
                return
            }
            
            center.getPendingNotificationRequests { requests in
                let idsToRemove = requests
                    .map(\.identifier)
                    .filter { $0.hasPrefix(self.hotPrefix) || $0.hasPrefix(self.decayPrefix) }
                center.removePendingNotificationRequests(withIdentifiers: idsToRemove)
                
                self.scheduleAdaptiveHotPractice(center: center, now: now)
                self.scheduleXPDecayAlerts(center: center, now: now)
            }
        }
        #endif
    }
    
    public func cancelAllScheduled() {
        #if canImport(UserNotifications) && os(iOS)
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { [weak self] requests in
            guard let self = self else { return }
            let ids = requests
                .map(\.identifier)
                .filter { $0.hasPrefix(self.hotPrefix) || $0.hasPrefix(self.decayPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
        #endif
    }
    
    #if canImport(UserNotifications) && os(iOS)
    // MARK: - 1. Práctica en Caliente (Regla adaptativa máx. 3/día)
    private func scheduleAdaptiveHotPractice(center: UNUserNotificationCenter, now: Date) {
        let storage = GameStorageService.shared
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: now)
        let todayStats = storage.loadTodayPracticeStats(referenceDate: now)
        
        let cycle = storage.loadCurrentCycle()
        let roadmap = storage.getOrCreateRoadmap(forCycle: cycle)
        let history = storage.loadRoundHistory()
        
        // Palabras candidatas:
        // 1) Siguiente fase pendiente del mundo actual
        let nextActiveConcept: String = roadmap.first(where: { phase in
            !history.contains {
                $0.concept.trimmingCharacters(in: .whitespacesAndNewlines)
                    .caseInsensitiveCompare(phase.concept.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
            }
        })?.concept ?? storage.loadSuggestedConcept()
        
        // 2) Fases reprobadas (< 4.0) que requieren revancha para superar su nota
        let failedConcepts: [(concept: String, grade: Double)] = roadmap.compactMap { phase in
            guard let round = history.last(where: {
                $0.concept.trimmingCharacters(in: .whitespacesAndNewlines)
                    .caseInsensitiveCompare(phase.concept.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
            }), round.gradeOutOf10 < 4.0 else {
                return nil
            }
            return (phase.concept, round.gradeOutOf10)
        }
        
        // Horarios diarios equilibrados (Mañana, Tarde, Noche)
        let dailySlots: [(hour: Int, minute: Int)] = [(10, 30), (15, 30), (19, 30)]
        
        // Programamos para Hoy (dayOffset = 0) y los próximos 2 días (dayOffset = 1...2)
        for dayOffset in 0...2 {
            guard let targetDay = calendar.date(byAdding: .day, value: dayOffset, to: todayStart) else { continue }
            
            let maxCountForDay: Int
            let minLeadSeconds: TimeInterval
            
            if dayOffset == 0 {
                if todayStats.roundsPlayed == 0 {
                    // No ha jugado hoy: hasta 3 avisos
                    maxCountForDay = 3
                    minLeadSeconds = 3600 // al menos 1h desde ahora
                } else if todayStats.failedCount == 0 && todayStats.passedCount >= 1 {
                    // Jugó y aprobó: si jugó 1 vez, solo 1 recordatorio suave más; si jugó 2+, ya cumplió
                    maxCountForDay = todayStats.roundsPlayed == 1 ? 1 : 0
                    minLeadSeconds = 7200 // al menos 2h después de aprobar
                } else {
                    // Jugó y reprobó: recordar las veces que faltan hasta completar 3 toques hoy
                    maxCountForDay = max(0, 3 - todayStats.roundsPlayed)
                    minLeadSeconds = 7200 // esperar al menos 2h para no saturar al salir de la ronda
                }
            } else {
                // Días futuros: programar los 3 recordatorios diarios (si abre y aprueba mañana, se recalcula solo)
                maxCountForDay = 3
                minLeadSeconds = 0
            }
            
            guard maxCountForDay > 0 else { continue }
            
            var scheduledCount = 0
            for (slotIndex, slot) in dailySlots.enumerated() {
                guard scheduledCount < maxCountForDay else { break }
                guard let triggerDate = calendar.date(bySettingHour: slot.hour, minute: slot.minute, second: 0, of: targetDay) else { continue }
                
                if dayOffset == 0 && triggerDate <= now.addingTimeInterval(minLeadSeconds) {
                    continue
                }
                
                // Elegir palabra: si hay palabras reprobadas (< 4.0), alternar revancha y nueva fase (en día futuro prioriza revancha)
                let (wordToTrain, isRematch, gradeText): (String, Bool, String?) = {
                    if let firstFailed = failedConcepts.first {
                        // El mismo día que falló una palabra recién, priorizar primero otra o dar respiro antes de revancha
                        if dayOffset == 0 && todayStats.lastFailedConcept?.caseInsensitiveCompare(firstFailed.concept) == .orderedSame && slotIndex == 0 {
                            return (nextActiveConcept, false, nil)
                        }
                        if slotIndex % 2 == 0 || dayOffset >= 1 {
                            let picked = failedConcepts[slotIndex % failedConcepts.count]
                            return (picked.concept, true, String(format: "%.1f", picked.grade))
                        }
                    }
                    return (nextActiveConcept, false, nil)
                }()
                
                let content = UNMutableNotificationContent()
                content.sound = .default
                content.categoryIdentifier = Self.hotPracticeCategoryId
                content.userInfo = ["concept": wordToTrain]
                
                if isRematch, let grade = gradeText {
                    content.title = "🎯 Revancha en caliente: '\(wordToTrain.uppercased())'"
                    content.body = "Tu nota actual es \(grade)/10. Piensa 1 giro inesperado para '\(wordToTrain)' y supera el 4.0 ahora."
                } else if dayOffset == 0 && todayStats.passedCount >= 1 {
                    content.title = "✨ Consolidación rápida: '\(wordToTrain.uppercased())'"
                    content.body = "Gran ritmo hoy. ¿Qué palabra con doble sentido conectarías con '\(wordToTrain)' antes de cerrar el día?"
                } else {
                    content.title = "🔥 Practica en caliente: '\(wordToTrain.uppercased())'"
                    content.body = "Tienes 60 segundos: piensa una asociación creativa para '\(wordToTrain)' antes de tocar esta alerta."
                }
                
                let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: triggerDate)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                let id = "\(hotPrefix)\(dayOffset)_\(slotIndex)"
                center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
                scheduledCount += 1
            }
        }
    }
    
    // MARK: - 2. Alertas de Pérdida de XP y Bajada de Rango (Preventiva + Hora Exacta)
    private func scheduleXPDecayAlerts(center: UNUserNotificationCenter, now: Date) {
        let storage = GameStorageService.shared
        let totalXP = storage.loadTotalXP()
        guard totalXP > 0 else { return }
        
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: now)
        let todayStats = storage.loadTodayPracticeStats(referenceDate: now)
        let cutoffHour = storage.loadXPDecayCutoffHour()
        let warningHour = max(8, cutoffHour - 2) // 2 horas antes del corte (ej. 19:00 para corte 21:00)
        
        let lastPlayedDay = calendar.startOfDay(for: storage.loadLastPlayedDate() ?? now)
        let nextActiveConcept = storage.loadSuggestedConcept()
        
        var simulatedXP = totalXP
        
        for dayOffset in 0...3 {
            // Si ya jugó hoy, hoy está 100% protegido contra el decaimiento
            if dayOffset == 0 && todayStats.roundsPlayed > 0 {
                continue
            }
            
            guard let targetDay = calendar.date(byAdding: .day, value: dayOffset, to: todayStart) else { continue }
            let consecutiveMissed = calendar.dateComponents([.day], from: lastPlayedDay, to: targetDay).day ?? (dayOffset + 1)
            guard consecutiveMissed >= 1, simulatedXP > 0 else { continue }
            
            let loss = min(XPDecayEngine.xpLoss(forConsecutiveMissedDay: consecutiveMissed), simulatedXP)
            guard loss > 0 else { continue }
            
            let prevRank = UserRank.calculate(from: simulatedXP)
            let projectedXP = max(0, simulatedXP - loss)
            let projectedRank = UserRank.calculate(from: projectedXP)
            let willDemote = projectedRank.tier != prevRank.tier || projectedRank.division != prevRank.division
            
            // A) Notificación Preventiva (2h antes del corte)
            if let warningDate = calendar.date(bySettingHour: warningHour, minute: 0, second: 0, of: targetDay),
               warningDate > now {
                let warnContent = UNMutableNotificationContent()
                warnContent.sound = .default
                warnContent.categoryIdentifier = Self.hotPracticeCategoryId
                warnContent.userInfo = ["concept": nextActiveConcept]
                
                if willDemote {
                    warnContent.title = "🚨 ¡Peligro de descenso en 2 horas!"
                    warnContent.body = "Si no entrenas antes de las \(cutoffHour):00 perderás -\(loss) XP y bajarás de \(prevRank.title) a \(projectedRank.title)."
                } else {
                    warnContent.title = "⏳ Tu XP corre peligro a las \(cutoffHour):00"
                    warnContent.body = "Perderás -\(loss) XP por inactividad si no juegas hoy. Una ronda rápida con '\(nextActiveConcept)' salva tu racha."
                }
                
                let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: warningDate)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                center.add(UNNotificationRequest(identifier: "\(decayPrefix)warn_\(dayOffset)", content: warnContent, trigger: trigger))
            }
            
            // B) Notificación Exacta a la hora de corte (ej. 21:00)
            if let cutoffDate = calendar.date(bySettingHour: cutoffHour, minute: 0, second: 0, of: targetDay),
               cutoffDate > now {
                let cutoffContent = UNMutableNotificationContent()
                cutoffContent.sound = .default
                cutoffContent.categoryIdentifier = Self.hotPracticeCategoryId
                cutoffContent.userInfo = ["concept": nextActiveConcept]
                
                if willDemote {
                    cutoffContent.title = "⬇️ Descendiste a \(projectedRank.title)"
                    cutoffContent.body = "Corte \(cutoffHour):00: se descontaron -\(loss) XP por inactividad y bajaste desde \(prevRank.title). Toca para recuperarlo."
                } else {
                    cutoffContent.title = "📉 Corte \(cutoffHour):00: -\(loss) XP por inactividad"
                    cutoffContent.body = "No registraste práctica hoy. Entrena '\(nextActiveConcept)' en caliente para frenar la pérdida mañana."
                }
                
                let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: cutoffDate)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                center.add(UNNotificationRequest(identifier: "\(decayPrefix)cutoff_\(dayOffset)", content: cutoffContent, trigger: trigger))
            }
            
            simulatedXP = projectedXP
        }
    }
    #endif
}

#if canImport(UserNotifications) && os(iOS)
extension NotificationSchedulerService: UNUserNotificationCenterDelegate {
    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }
    
    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let concept = userInfo["concept"] as? String
        
        if response.actionIdentifier == Self.snooze2HoursActionId, let concept = concept {
            let snoozeContent = UNMutableNotificationContent()
            snoozeContent.title = "⏰ Recordatorio: '\(concept.uppercased())'"
            snoozeContent.body = "Han pasado 2 horas. ¡Listo para entrenar '\(concept)' en caliente?"
            snoozeContent.sound = .default
            snoozeContent.categoryIdentifier = Self.hotPracticeCategoryId
            snoozeContent.userInfo = ["concept": concept]
            
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 7200, repeats: false)
            center.add(UNNotificationRequest(identifier: "\(hotPrefix)snooze_\(UUID().uuidString)", content: snoozeContent, trigger: trigger))
        } else if response.actionIdentifier == UNNotificationDefaultActionIdentifier || response.actionIdentifier == Self.trainNowActionId {
            if let concept = concept, !concept.isEmpty {
                DispatchQueue.main.async {
                    self.pendingConceptToTrain = concept
                }
            }
        }
        
        completionHandler()
    }
}
#endif
