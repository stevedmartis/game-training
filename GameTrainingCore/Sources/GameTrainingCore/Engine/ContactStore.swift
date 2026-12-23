import Foundation

/// Persistencia local de los contactos guardados: avatares de lugar que se
/// promocionaron al conseguir su Instagram y guardar la sesión.
public final class ContactStore: @unchecked Sendable {
    public static let shared = ContactStore()

    private let defaults: UserDefaults
    private let contactsKey = "game_training_contacts_v1"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func loadContacts() -> [ContactRecord] {
        guard let data = defaults.data(forKey: contactsKey),
              let decoded = try? JSONDecoder().decode([ContactRecord].self, from: data) else {
            return []
        }
        let sanitized = decoded.map { record -> ContactRecord in
            let fixed = record.avatar.sanitizedVoice().sanitizedLocationAge()
            guard fixed != record.avatar else { return record }
            return ContactRecord(avatar: fixed, locationID: record.locationID, savedAt: record.savedAt)
        }
        if sanitized != decoded, let encoded = try? JSONEncoder().encode(sanitized) {
            defaults.set(encoded, forKey: contactsKey)
        }
        return sanitized.sorted { $0.savedAt > $1.savedAt }
    }

    public func saveContacts(_ contacts: [ContactRecord]) {
        if let data = try? JSONEncoder().encode(contacts) {
            defaults.set(data, forKey: contactsKey)
        }
    }

    /// Guarda o actualiza un contacto. Devuelve el contacto resultante.
    @discardableResult
    public func save(avatar: AvatarProfile, locationID: String? = nil, savedAt: Date = Date()) -> ContactRecord {
        var contacts = loadContacts()
        let sanitized = avatar.sanitizedVoice().sanitizedLocationAge()
        let record = ContactRecord(avatar: sanitized, locationID: locationID ?? sanitized.locationID, savedAt: savedAt)
        contacts.removeAll { $0.avatarID == record.avatarID }
        contacts.insert(record, at: 0)
        saveContacts(contacts)
        GameLogger.state("📸 Contacto guardado: \(record.avatar.name) · \(record.instagramHandle)")
        return record
    }

    @discardableResult
    public func delete(id: String) -> [ContactRecord] {
        var contacts = loadContacts()
        contacts.removeAll { $0.avatarID == id }
        saveContacts(contacts)
        GameLogger.state("🗑️ Contacto eliminado: \(id)")
        return contacts
    }

    public func clear() {
        defaults.removeObject(forKey: contactsKey)
        GameLogger.state("🧹 Contactos guardados eliminados.")
    }

    public func contact(id: String) -> ContactRecord? {
        loadContacts().first { $0.avatarID == id }
    }
}

/// Resolución centralizada de perfiles: de serie, custom, contactos guardados
/// y snapshots embebidos en sesiones. Evita que un avatar de lugar desaparezca
/// cuando su cast efímero ya no está en memoria.
public enum AvatarDirectory {
    /// Resuelve un perfil por id. Si `custom` o `contacts` son nil, carga los
    /// stores compartidos; `snapshots` permite recuperar avatares de sesiones
    /// antiguas o efímeras que ya no existen en ningún store.
    public static func profile(
        id: String,
        custom: [AvatarProfile]? = nil,
        contacts: [ContactRecord]? = nil,
        snapshots: [AvatarProfile] = []
    ) -> AvatarProfile? {
        if let builtIn = AvatarCatalog.builtInAvatars.first(where: { $0.id == id }) {
            return builtIn
        }
        let customList = custom ?? AvatarStore.shared.loadCustomAvatars()
        if let found = customList.first(where: { $0.id == id }) {
            return found
        }
        let contactList = contacts ?? ContactStore.shared.loadContacts()
        if let found = contactList.first(where: { $0.avatarID == id }) {
            return found.avatar
        }
        if let found = snapshots.first(where: { $0.id == id }) {
            return found
        }
        return nil
    }

    /// Todos los contactos guardados como perfiles (para catálogos y UI).
    public static func contactProfiles(_ contacts: [ContactRecord]) -> [AvatarProfile] {
        contacts.map(\.avatar)
    }
}
