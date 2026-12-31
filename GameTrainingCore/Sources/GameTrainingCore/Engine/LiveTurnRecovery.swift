import Foundation

/// Decide cuándo reintentar la respuesta del avatar después de descartar un turno
/// corrupto en voz Live (bucle de repetición o audio sin transcripción).
///
/// El motor descarta el fragmento corrupto y espera a que el servidor cierre el
/// turno; entonces esta máquina indica si toca pedir una respuesta nueva o si ya
/// se agotaron los reintentos del mensaje actual del usuario.
public struct LiveTurnRecovery: Equatable, Sendable {
    public enum Resolution: Equatable, Sendable {
        /// No había ningún turno descartado pendiente de resolver.
        case none
        /// Hay que pedir una respuesta nueva; `attempt` empieza en 1.
        case retry(attempt: Int)
        /// Se alcanzó el máximo de reintentos para este mensaje del usuario.
        case exhausted
    }

    public let maxRetries: Int
    public private(set) var pendingRetry = false
    public private(set) var retriesForCurrentUserTurn = 0

    public init(maxRetries: Int = 2) {
        self.maxRetries = max(0, maxRetries)
    }

    /// Nuevo mensaje del usuario: reinicia el contador de reintentos.
    public mutating func registerUserTurn() {
        pendingRetry = false
        retriesForCurrentUserTurn = 0
    }

    /// El motor descartó el turno en curso; se resolverá al cerrarse el turno.
    public mutating func markOutputDiscarded() {
        pendingRetry = true
    }

    /// El servidor cerró el turno descartado (o venció la supresión del motor).
    public mutating func resolveAfterDiscardedTurn() -> Resolution {
        guard pendingRetry else { return .none }
        pendingRetry = false
        guard retriesForCurrentUserTurn < maxRetries else { return .exhausted }
        retriesForCurrentUserTurn += 1
        return .retry(attempt: retriesForCurrentUserTurn)
    }

    public mutating func reset() {
        pendingRetry = false
        retriesForCurrentUserTurn = 0
    }
}
