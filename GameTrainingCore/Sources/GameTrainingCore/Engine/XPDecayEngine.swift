import Foundation

/// Reporte resultante tras evaluar y aplicar un descuento de XP por inactividad
public struct XPDecayReport: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let oldXP: Int
    public let newXP: Int
    public let xpLost: Int
    public let daysMissed: Int
    public let oldRank: UserRank
    public let newRank: UserRank
    
    public var didDemote: Bool {
        return newRank.tier != oldRank.tier || newRank.division != oldRank.division
    }
}

/// Motor encargado de calcular y aplicar el decaimiento progresivo de XP
/// y la degradación automática de rango/división por inactividad diaria.
public final class XPDecayEngine: @unchecked Sendable {
    public static let shared = XPDecayEngine()
    
    /// Tope máximo de descuento acumulado en una sola ausencia prolongada
    public static let maxSingleAbsenceLoss = 350
    
    private init() {}
    
    /// Descuento correspondiente al N-ésimo día consecutivo sin jugar (1 = primer día perdido)
    public static func xpLoss(forConsecutiveMissedDay dayIndex: Int) -> Int {
        switch dayIndex {
        case ...0:
            return 0
        case 1:
            return 25   // Primer día sin jugar tras haber jugado: toque suave de disciplina
        case 2:
            return 60   // Segundo día consecutivo: presión moderada
        default:
            return 120  // Tercer día en adelante: pérdida fuerte por abandono
        }
    }
    
    /// Evalúa si corresponde descontar XP por días vencidos tras la hora de corte (por defecto 21:00)
    /// y aplica el descuento de forma determinista (una sola vez por día vencido).
    @discardableResult
    public func evaluateAndApplyDecayIfNeeded(now: Date = Date()) -> XPDecayReport? {
        let storage = GameStorageService.shared
        let oldXP = storage.loadTotalXP()
        guard oldXP > 0 else { return nil }
        
        // Migración justa: si el usuario ya tenía partidas antes de esta versión pero sin lastPlayedDate,
        // iniciamos el conteo desde hoy para no aplicar penalizaciones retroactivas sorpresa.
        guard let lastPlayedDate = storage.loadLastPlayedDate() else {
            if !storage.loadRoundHistory().isEmpty {
                storage.saveLastPlayedDate(now)
                storage.saveLastDecayEvaluatedDay(now)
            }
            return nil
        }
        
        let calendar = Calendar.current
        let lastPlayedDay = calendar.startOfDay(for: lastPlayedDate)
        let todayStart = calendar.startOfDay(for: now)
        let cutoffHour = storage.loadXPDecayCutoffHour()
        
        let lastEvaluatedDay = storage.loadLastDecayEvaluatedDay().map { calendar.startOfDay(for: $0) }
        let baselineDay = max(lastPlayedDay, lastEvaluatedDay ?? lastPlayedDay)
        
        guard let firstCandidateDay = calendar.date(byAdding: .day, value: 1, to: baselineDay),
              firstCandidateDay <= todayStart else {
            return nil
        }
        
        var totalLoss = 0
        var daysMissed = 0
        var cursorDay = firstCandidateDay
        var latestAppliedDay: Date? = nil
        
        while cursorDay <= todayStart {
            // Un día cuenta como vencido únicamente si ya pasó su hora de corte (ej. 21:00)
            guard let cutoffDateForDay = calendar.date(bySettingHour: cutoffHour, minute: 0, second: 0, of: cursorDay) else {
                break
            }
            
            if now >= cutoffDateForDay {
                let consecutiveIndex = calendar.dateComponents([.day], from: lastPlayedDay, to: cursorDay).day ?? 1
                let loss = Self.xpLoss(forConsecutiveMissedDay: consecutiveIndex)
                totalLoss += loss
                daysMissed += 1
                latestAppliedDay = cursorDay
            }
            
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: cursorDay) else { break }
            cursorDay = nextDay
        }
        
        guard let appliedDay = latestAppliedDay, totalLoss > 0 else {
            return nil
        }
        
        let cappedLoss = min(totalLoss, min(Self.maxSingleAbsenceLoss, oldXP))
        let newXP = max(0, oldXP - cappedLoss)
        let actualLoss = oldXP - newXP
        
        storage.saveLastDecayEvaluatedDay(appliedDay)
        guard actualLoss > 0 else { return nil }
        
        storage.saveTotalXP(newXP)
        
        let oldRank = UserRank.calculate(from: oldXP)
        let newRank = UserRank.calculate(from: newXP)
        
        GameLogger.state("📉 Decaimiento por inactividad aplicado: -\(actualLoss) XP (\(daysMissed) día(s) vencido(s)). \(oldXP) → \(newXP) XP. Rango: \(oldRank.title) → \(newRank.title)")
        
        return XPDecayReport(
            oldXP: oldXP,
            newXP: newXP,
            xpLost: actualLoss,
            daysMissed: daysMissed,
            oldRank: oldRank,
            newRank: newRank
        )
    }
}
