import Foundation

/// Persistencia local de los lugares creados por el usuario para sus propias
/// conversaciones. Los cinco lugares de serie siguen viviendo en `LocationCatalog`.
public final class LocationStore: @unchecked Sendable {
    public static let shared = LocationStore()

    private let defaults: UserDefaults
    private let customKey = "game_training_custom_locations_v1"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func loadCustomLocations() -> [LocationDefinition] {
        guard let data = defaults.data(forKey: customKey),
              let decoded = try? JSONDecoder().decode([LocationDefinition].self, from: data) else {
            return []
        }
        return decoded.filter(\.isCustom)
    }

    public func saveCustomLocations(_ locations: [LocationDefinition]) {
        if let data = try? JSONEncoder().encode(locations) {
            defaults.set(data, forKey: customKey)
        }
    }

    @discardableResult
    public func add(_ location: LocationDefinition) -> [LocationDefinition] {
        var locations = loadCustomLocations()
        locations.removeAll { $0.id == location.id }
        locations.append(location)
        saveCustomLocations(locations)
        GameLogger.state("📍 Lugar propio guardado: \(location.name)")
        return locations
    }

    @discardableResult
    public func delete(id: String) -> [LocationDefinition] {
        var locations = loadCustomLocations()
        locations.removeAll { $0.id == id }
        saveCustomLocations(locations)
        GameLogger.state("🗑️ Lugar propio eliminado: \(id)")
        return locations
    }

    public func clear() {
        defaults.removeObject(forKey: customKey)
        GameLogger.state("🧹 Lugares propios eliminados.")
    }
}
