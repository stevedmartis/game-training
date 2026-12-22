import Foundation

/// Persistencia de los avatares creados por el usuario y del avatar seleccionado.
/// Los avatares de serie viven en `AvatarCatalog`; aquí solo se guardan los custom.
public final class AvatarStore: @unchecked Sendable {
    public static let shared = AvatarStore()

    private let defaults: UserDefaults
    private let customKey = "game_training_custom_avatars_v1"
    private let selectedKey = "game_training_selected_avatar_v1"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func loadCustomAvatars() -> [AvatarProfile] {
        guard let data = defaults.data(forKey: customKey),
              let decoded = try? JSONDecoder().decode([AvatarProfile].self, from: data) else {
            return []
        }
        // Los avatares creados antes con voces masculinas (Puck, Charon, Fenrir, Orus)
        // se migran a una voz femenina determinista y se guardan corregidos.
        let sanitized = decoded.map { $0.sanitizedVoice() }
        if sanitized != decoded, let fixed = try? JSONEncoder().encode(sanitized) {
            defaults.set(fixed, forKey: customKey)
            GameLogger.state("🔊 Voces de avatares migradas a voces femeninas válidas.")
        }
        return sanitized
    }

    public func saveCustomAvatars(_ avatars: [AvatarProfile]) {
        if let data = try? JSONEncoder().encode(avatars) {
            defaults.set(data, forKey: customKey)
        }
    }

    @discardableResult
    public func add(_ avatar: AvatarProfile) -> [AvatarProfile] {
        var avatars = loadCustomAvatars()
        avatars.removeAll { $0.id == avatar.id }
        avatars.append(avatar.sanitizedVoice())
        saveCustomAvatars(avatars)
        GameLogger.state("🧑‍🎤 Avatar añadido: \(avatar.name) · \(avatar.contextTitle)")
        return avatars
    }

    @discardableResult
    public func delete(id: String) -> [AvatarProfile] {
        var avatars = loadCustomAvatars()
        avatars.removeAll { $0.id == id }
        saveCustomAvatars(avatars)
        if selectedAvatarID == id {
            selectedAvatarID = AvatarCatalog.arrianeID
        }
        GameLogger.state("🗑️ Avatar eliminado: \(id)")
        return avatars
    }

    public var selectedAvatarID: String {
        get {
            let stored = defaults.string(forKey: selectedKey)?.trimmingCharacters(in: .whitespacesAndNewlines)
            if let stored, !stored.isEmpty {
                return stored
            }
            return AvatarCatalog.arrianeID
        }
        set {
            defaults.set(newValue, forKey: selectedKey)
        }
    }

    /// Todos los avatares disponibles: primero los de serie (Ariane siempre primero)
    /// y después los creados por el usuario.
    public func allAvatars(custom: [AvatarProfile]? = nil) -> [AvatarProfile] {
        AvatarCatalog.builtInAvatars + (custom ?? loadCustomAvatars())
    }

    public func avatar(id: String, custom: [AvatarProfile]? = nil) -> AvatarProfile? {
        allAvatars(custom: custom).first { $0.id == id }
    }
}
