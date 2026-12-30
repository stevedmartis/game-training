import Foundation

// MARK: - Origen del avatar

/// De dónde sale cada avatar y qué ciclo de vida tiene.
/// - `builtIn`: los personajes de serie (Ariane, Nayeli, Xiomara, Zenaida).
/// - `custom`: creados por el usuario o generados al azar desde el lobby.
/// - `locationEncounter`: cast efímero de un lugar; vive en memoria durante la visita.
/// - `contact`: encuentro de lugar promocionado a contacto persistente tras conseguir su Instagram.
public enum AvatarOrigin: String, Codable, Sendable, Hashable {
    case builtIn
    case custom
    case locationEncounter
    case contact
}

// MARK: - Definición de un lugar

/// Una subescena concreta dentro de un lugar (zona de pesas, barra, sala de lectura...).
public struct LocationSubScene: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: String
    public let title: String
    /// Descripción del lugar que se inyecta en el perfil del avatar.
    public let location: String
    /// Frase de situación compartida por todo el cast de esa subescena.
    public let situation: String

    public init(id: String, title: String, location: String, situation: String) {
        self.id = id
        self.title = title
        self.location = location
        self.situation = situation
    }
}

/// Arquetipo de persona que se puede encontrar en un lugar: ocupación, carácter,
/// actividades, saludos y abridores propios.
public struct LocationArchetype: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: String
    public let title: String
    public let personality: String
    public let activities: [String]
    public let situationTail: String
    public let greetingLines: [String]
    public let openers: [String]

    public init(
        id: String,
        title: String,
        personality: String,
        activities: [String],
        situationTail: String,
        greetingLines: [String],
        openers: [String]
    ) {
        self.id = id
        self.title = title
        self.personality = personality
        self.activities = activities
        self.situationTail = situationTail
        self.greetingLines = greetingLines
        self.openers = openers
    }
}

/// Catálogo completo de un lugar: subescenas, arquetipos, nombres, ropa,
/// accesorios, paletas y número de personas por visita.
public struct LocationDefinition: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: String
    public let name: String
    public let tagline: String
    public let iconName: String
    public let minCast: Int
    public let maxCast: Int
    public let accent: AvatarColor
    public let accentSecondary: AvatarColor
    public let subScenes: [LocationSubScene]
    public let archetypes: [LocationArchetype]
    public let names: [String]
    public let outfits: [String]
    public let accessories: [AvatarAccessory]
    public let palettes: [AvatarPalette]
    public let ages: [Int]
    /// `true` para lugares creados por el usuario (sin cast efímero generado).
    public let isCustom: Bool

    public init(
        id: String,
        name: String,
        tagline: String,
        iconName: String,
        minCast: Int,
        maxCast: Int,
        accent: AvatarColor,
        accentSecondary: AvatarColor,
        subScenes: [LocationSubScene],
        archetypes: [LocationArchetype],
        names: [String],
        outfits: [String],
        accessories: [AvatarAccessory],
        palettes: [AvatarPalette],
        ages: [Int] = [18, 19, 20, 21, 22, 23, 24, 25],
        isCustom: Bool = false
    ) {
        self.id = id
        self.name = name
        self.tagline = tagline
        self.iconName = iconName
        self.minCast = min(minCast, maxCast)
        self.maxCast = maxCast
        self.accent = accent
        self.accentSecondary = accentSecondary
        self.subScenes = subScenes
        self.archetypes = archetypes
        self.names = names
        self.outfits = outfits
        self.accessories = accessories
        self.palettes = palettes
        self.ages = ages
        self.isCustom = isCustom
    }

    /// Texto breve para la tarjeta del lobby, por ejemplo «3–4 personas».
    public var castHint: String {
        if isCustom { return "Lugar propio" }
        return minCast == maxCast ? "\(minCast) personas" : "\(minCast)–\(maxCast) personas"
    }
}

// MARK: - Cast de una visita

/// Conjunto efímero de avatares generados al entrar en un lugar. Vive en memoria
/// durante la visita; solo los que se guardan como contacto sobreviven al cierre.
public struct LocationCast: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let locationID: String
    public let createdAt: Date
    public let members: [AvatarProfile]

    public init(
        id: UUID = UUID(),
        locationID: String,
        createdAt: Date = Date(),
        members: [AvatarProfile]
    ) {
        self.id = id
        self.locationID = locationID
        self.createdAt = createdAt
        self.members = members
    }

    public var location: LocationDefinition? {
        LocationCatalog.location(id: locationID)
    }
}

// MARK: - Contacto persistente

/// Contacto guardado: un avatar de lugar que consiguió su Instagram y se
/// promocionó al terminar y guardar la sesión. Guarda su perfil completo para
/// seguir disponible en texto/voz aunque se cierre la app.
public struct ContactRecord: Identifiable, Codable, Sendable, Equatable {
    public let avatar: AvatarProfile
    public let locationID: String?
    public let savedAt: Date
    public let instagramHandle: String

    public var id: String { avatar.id }
    public var avatarID: String { avatar.id }

    public init(
        avatar: AvatarProfile,
        locationID: String? = nil,
        savedAt: Date = Date()
    ) {
        let promoted = avatar.origin == .contact ? avatar : avatar.promotedToContact()
        self.avatar = promoted
        self.locationID = locationID ?? promoted.locationID
        self.savedAt = savedAt
        self.instagramHandle = promoted.instagramHandle
    }

    private enum CodingKeys: String, CodingKey {
        case avatar, locationID, savedAt, instagramHandle
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let avatar = try container.decode(AvatarProfile.self, forKey: .avatar)
        self.avatar = avatar.origin == .contact ? avatar : avatar.promotedToContact()
        self.locationID = try container.decodeIfPresent(String.self, forKey: .locationID) ?? avatar.locationID
        self.savedAt = try container.decodeIfPresent(Date.self, forKey: .savedAt) ?? Date()
        self.instagramHandle = try container.decodeIfPresent(String.self, forKey: .instagramHandle) ?? avatar.instagramHandle
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(avatar, forKey: .avatar)
        try container.encodeIfPresent(locationID, forKey: .locationID)
        try container.encode(savedAt, forKey: .savedAt)
        try container.encode(instagramHandle, forKey: .instagramHandle)
    }
}
