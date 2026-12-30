import Foundation
import SwiftUI

// MARK: - Paleta visual del avatar

/// Color serializable (0...1) para que cada avatar tenga su propia paleta estable.
public struct AvatarColor: Codable, Sendable, Equatable, Hashable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(_ red: Double, _ green: Double, _ blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public var color: Color { Color(red: red, green: green, blue: blue) }
}

/// Paleta y accesorio del retrato 2D. La de Arriane reproduce exactamente su diseño original;
/// el resto de avatares cambia pelo, ropa, fondo y acento para que se reconozcan de un vistazo.
public struct AvatarPalette: Codable, Sendable, Equatable, Hashable {
    public var skin: AvatarColor
    public var skinShade: AvatarColor
    public var skinShadow: AvatarColor
    public var hair: AvatarColor
    public var hairShade: AvatarColor
    public var hairShine: AvatarColor
    public var top: AvatarColor
    public var topShade: AvatarColor
    public var collar: AvatarColor
    public var lip: AvatarColor
    public var innerMouth: AvatarColor
    public var brow: AvatarColor
    public var iris: AvatarColor
    public var blush: AvatarColor
    public var backdropTop: AvatarColor
    public var backdropBottom: AvatarColor
    public var accent: AvatarColor
    public var accentSecondary: AvatarColor
    public var metal: AvatarColor

    public init(
        skin: AvatarColor,
        skinShade: AvatarColor,
        skinShadow: AvatarColor,
        hair: AvatarColor,
        hairShade: AvatarColor,
        hairShine: AvatarColor,
        top: AvatarColor,
        topShade: AvatarColor,
        collar: AvatarColor,
        lip: AvatarColor,
        innerMouth: AvatarColor,
        brow: AvatarColor,
        iris: AvatarColor,
        blush: AvatarColor,
        backdropTop: AvatarColor,
        backdropBottom: AvatarColor,
        accent: AvatarColor,
        accentSecondary: AvatarColor,
        metal: AvatarColor
    ) {
        self.skin = skin
        self.skinShade = skinShade
        self.skinShadow = skinShadow
        self.hair = hair
        self.hairShade = hairShade
        self.hairShine = hairShine
        self.top = top
        self.topShade = topShade
        self.collar = collar
        self.lip = lip
        self.innerMouth = innerMouth
        self.brow = brow
        self.iris = iris
        self.blush = blush
        self.backdropTop = backdropTop
        self.backdropBottom = backdropBottom
        self.accent = accent
        self.accentSecondary = accentSecondary
        self.metal = metal
    }

    public static let arriane = AvatarPalette(
        skin: AvatarColor(0.95, 0.77, 0.66),
        skinShade: AvatarColor(0.84, 0.62, 0.52),
        skinShadow: AvatarColor(0.72, 0.49, 0.41),
        hair: AvatarColor(0.19, 0.10, 0.14),
        hairShade: AvatarColor(0.13, 0.07, 0.10),
        hairShine: AvatarColor(0.40, 0.22, 0.27),
        top: AvatarColor(0.17, 0.21, 0.36),
        topShade: AvatarColor(0.11, 0.14, 0.26),
        collar: AvatarColor(0.95, 0.91, 0.84),
        lip: AvatarColor(0.80, 0.30, 0.39),
        innerMouth: AvatarColor(0.32, 0.07, 0.12),
        brow: AvatarColor(0.16, 0.08, 0.11),
        iris: AvatarColor(0.30, 0.19, 0.13),
        blush: AvatarColor(1.0, 0.42, 0.46),
        backdropTop: AvatarColor(0.24, 0.16, 0.34),
        backdropBottom: AvatarColor(0.10, 0.09, 0.17),
        accent: AvatarColor(1.0, 0.42, 0.60),
        accentSecondary: AvatarColor(0.60, 0.46, 0.98),
        metal: AvatarColor(1.0, 0.82, 0.46)
    )

    public static let nayeli = AvatarPalette(
        skin: AvatarColor(0.90, 0.69, 0.55),
        skinShade: AvatarColor(0.78, 0.55, 0.43),
        skinShadow: AvatarColor(0.62, 0.42, 0.33),
        hair: AvatarColor(0.33, 0.14, 0.08),
        hairShade: AvatarColor(0.20, 0.08, 0.05),
        hairShine: AvatarColor(0.58, 0.27, 0.15),
        top: AvatarColor(0.62, 0.43, 0.13),
        topShade: AvatarColor(0.42, 0.28, 0.08),
        collar: AvatarColor(0.95, 0.90, 0.80),
        lip: AvatarColor(0.74, 0.32, 0.27),
        innerMouth: AvatarColor(0.30, 0.08, 0.08),
        brow: AvatarColor(0.25, 0.10, 0.07),
        iris: AvatarColor(0.32, 0.40, 0.20),
        blush: AvatarColor(1.0, 0.48, 0.36),
        backdropTop: AvatarColor(0.30, 0.22, 0.10),
        backdropBottom: AvatarColor(0.12, 0.09, 0.06),
        accent: AvatarColor(0.95, 0.66, 0.25),
        accentSecondary: AvatarColor(0.86, 0.40, 0.30),
        metal: AvatarColor(0.95, 0.82, 0.56)
    )

    public static let xiomara = AvatarPalette(
        skin: AvatarColor(0.86, 0.64, 0.50),
        skinShade: AvatarColor(0.72, 0.50, 0.38),
        skinShadow: AvatarColor(0.55, 0.37, 0.28),
        hair: AvatarColor(0.08, 0.10, 0.14),
        hairShade: AvatarColor(0.04, 0.05, 0.08),
        hairShine: AvatarColor(0.22, 0.30, 0.42),
        top: AvatarColor(0.12, 0.13, 0.16),
        topShade: AvatarColor(0.06, 0.07, 0.09),
        collar: AvatarColor(0.15, 0.65, 0.68),
        lip: AvatarColor(0.62, 0.22, 0.36),
        innerMouth: AvatarColor(0.24, 0.06, 0.12),
        brow: AvatarColor(0.07, 0.08, 0.10),
        iris: AvatarColor(0.20, 0.32, 0.38),
        blush: AvatarColor(0.95, 0.45, 0.50),
        backdropTop: AvatarColor(0.08, 0.18, 0.24),
        backdropBottom: AvatarColor(0.05, 0.06, 0.09),
        accent: AvatarColor(0.10, 0.82, 0.90),
        accentSecondary: AvatarColor(0.55, 0.35, 0.95),
        metal: AvatarColor(0.82, 0.86, 0.90)
    )

    public static let zenaida = AvatarPalette(
        skin: AvatarColor(0.93, 0.76, 0.64),
        skinShade: AvatarColor(0.80, 0.60, 0.50),
        skinShadow: AvatarColor(0.64, 0.46, 0.38),
        hair: AvatarColor(0.21, 0.12, 0.08),
        hairShade: AvatarColor(0.12, 0.06, 0.04),
        hairShine: AvatarColor(0.44, 0.27, 0.16),
        top: AvatarColor(0.08, 0.26, 0.19),
        topShade: AvatarColor(0.04, 0.15, 0.11),
        collar: AvatarColor(0.96, 0.94, 0.88),
        lip: AvatarColor(0.78, 0.28, 0.36),
        innerMouth: AvatarColor(0.30, 0.07, 0.11),
        brow: AvatarColor(0.18, 0.10, 0.07),
        iris: AvatarColor(0.28, 0.36, 0.22),
        blush: AvatarColor(1.0, 0.46, 0.44),
        backdropTop: AvatarColor(0.12, 0.24, 0.18),
        backdropBottom: AvatarColor(0.06, 0.09, 0.08),
        accent: AvatarColor(0.18, 0.78, 0.55),
        accentSecondary: AvatarColor(0.95, 0.78, 0.40),
        metal: AvatarColor(0.96, 0.84, 0.58)
    )

    public static let coral = AvatarPalette(
        skin: AvatarColor(0.97, 0.80, 0.70),
        skinShade: AvatarColor(0.86, 0.65, 0.55),
        skinShadow: AvatarColor(0.70, 0.50, 0.42),
        hair: AvatarColor(0.42, 0.20, 0.12),
        hairShade: AvatarColor(0.27, 0.12, 0.07),
        hairShine: AvatarColor(0.68, 0.38, 0.22),
        top: AvatarColor(0.55, 0.16, 0.22),
        topShade: AvatarColor(0.36, 0.09, 0.13),
        collar: AvatarColor(0.98, 0.93, 0.86),
        lip: AvatarColor(0.84, 0.32, 0.32),
        innerMouth: AvatarColor(0.34, 0.08, 0.10),
        brow: AvatarColor(0.30, 0.13, 0.08),
        iris: AvatarColor(0.36, 0.24, 0.14),
        blush: AvatarColor(1.0, 0.44, 0.40),
        backdropTop: AvatarColor(0.30, 0.12, 0.16),
        backdropBottom: AvatarColor(0.12, 0.07, 0.09),
        accent: AvatarColor(1.0, 0.52, 0.40),
        accentSecondary: AvatarColor(1.0, 0.74, 0.42),
        metal: AvatarColor(1.0, 0.84, 0.52)
    )

    public static let indigo = AvatarPalette(
        skin: AvatarColor(0.88, 0.68, 0.56),
        skinShade: AvatarColor(0.74, 0.54, 0.44),
        skinShadow: AvatarColor(0.58, 0.40, 0.32),
        hair: AvatarColor(0.14, 0.12, 0.28),
        hairShade: AvatarColor(0.07, 0.06, 0.16),
        hairShine: AvatarColor(0.32, 0.28, 0.58),
        top: AvatarColor(0.16, 0.18, 0.42),
        topShade: AvatarColor(0.09, 0.10, 0.26),
        collar: AvatarColor(0.88, 0.90, 0.98),
        lip: AvatarColor(0.66, 0.28, 0.46),
        innerMouth: AvatarColor(0.24, 0.07, 0.14),
        brow: AvatarColor(0.10, 0.09, 0.18),
        iris: AvatarColor(0.22, 0.26, 0.48),
        blush: AvatarColor(0.96, 0.48, 0.56),
        backdropTop: AvatarColor(0.12, 0.12, 0.32),
        backdropBottom: AvatarColor(0.05, 0.05, 0.12),
        accent: AvatarColor(0.52, 0.56, 1.0),
        accentSecondary: AvatarColor(0.34, 0.84, 0.92),
        metal: AvatarColor(0.90, 0.86, 0.72)
    )

    // MARK: Paletas adicionales para los lugares

    private static func scaled(_ color: AvatarColor, _ factor: Double) -> AvatarColor {
        AvatarColor(color.red * factor, color.green * factor, color.blue * factor)
    }

    private static func mix(_ a: AvatarColor, _ b: AvatarColor, _ t: Double) -> AvatarColor {
        AvatarColor(
            a.red + (b.red - a.red) * t,
            a.green + (b.green - a.green) * t,
            a.blue + (b.blue - a.blue) * t
        )
    }

    private static func make(
        skin: AvatarColor,
        hair: AvatarColor,
        top: AvatarColor,
        collar: AvatarColor,
        lip: AvatarColor,
        iris: AvatarColor,
        backdropTop: AvatarColor,
        backdropBottom: AvatarColor,
        accent: AvatarColor,
        accentSecondary: AvatarColor,
        metal: AvatarColor = AvatarColor(1.0, 0.86, 0.58)
    ) -> AvatarPalette {
        AvatarPalette(
            skin: skin,
            skinShade: scaled(skin, 0.86),
            skinShadow: scaled(skin, 0.72),
            hair: hair,
            hairShade: scaled(hair, 0.65),
            hairShine: mix(hair, AvatarColor(1, 1, 1), 0.32),
            top: top,
            topShade: scaled(top, 0.68),
            collar: collar,
            lip: lip,
            innerMouth: scaled(lip, 0.42),
            brow: scaled(hair, 0.8),
            iris: iris,
            blush: AvatarColor(1.0, 0.46, 0.44),
            backdropTop: backdropTop,
            backdropBottom: backdropBottom,
            accent: accent,
            accentSecondary: accentSecondary,
            metal: metal
        )
    }

    public static let emerald = AvatarPalette.make(
        skin: AvatarColor(0.80, 0.58, 0.44),
        hair: AvatarColor(0.10, 0.08, 0.07),
        top: AvatarColor(0.07, 0.30, 0.22),
        collar: AvatarColor(0.93, 0.95, 0.88),
        lip: AvatarColor(0.76, 0.30, 0.34),
        iris: AvatarColor(0.24, 0.36, 0.24),
        backdropTop: AvatarColor(0.06, 0.20, 0.16),
        backdropBottom: AvatarColor(0.03, 0.07, 0.06),
        accent: AvatarColor(0.16, 0.82, 0.58),
        accentSecondary: AvatarColor(0.85, 0.92, 0.48)
    )

    public static let amber = AvatarPalette.make(
        skin: AvatarColor(0.95, 0.78, 0.66),
        hair: AvatarColor(0.36, 0.20, 0.10),
        top: AvatarColor(0.48, 0.30, 0.08),
        collar: AvatarColor(0.98, 0.93, 0.82),
        lip: AvatarColor(0.80, 0.34, 0.30),
        iris: AvatarColor(0.36, 0.28, 0.12),
        backdropTop: AvatarColor(0.28, 0.18, 0.06),
        backdropBottom: AvatarColor(0.10, 0.07, 0.04),
        accent: AvatarColor(1.0, 0.72, 0.24),
        accentSecondary: AvatarColor(0.96, 0.44, 0.30)
    )

    public static let lavender = AvatarPalette.make(
        skin: AvatarColor(0.97, 0.82, 0.74),
        hair: AvatarColor(0.28, 0.16, 0.34),
        top: AvatarColor(0.32, 0.22, 0.50),
        collar: AvatarColor(0.95, 0.92, 0.98),
        lip: AvatarColor(0.78, 0.36, 0.52),
        iris: AvatarColor(0.34, 0.26, 0.48),
        backdropTop: AvatarColor(0.20, 0.14, 0.34),
        backdropBottom: AvatarColor(0.08, 0.06, 0.14),
        accent: AvatarColor(0.72, 0.56, 1.0),
        accentSecondary: AvatarColor(1.0, 0.62, 0.84)
    )

    public static let ocean = AvatarPalette.make(
        skin: AvatarColor(0.76, 0.54, 0.42),
        hair: AvatarColor(0.07, 0.12, 0.20),
        top: AvatarColor(0.08, 0.24, 0.38),
        collar: AvatarColor(0.88, 0.94, 0.98),
        lip: AvatarColor(0.66, 0.28, 0.38),
        iris: AvatarColor(0.18, 0.30, 0.42),
        backdropTop: AvatarColor(0.06, 0.16, 0.28),
        backdropBottom: AvatarColor(0.03, 0.06, 0.11),
        accent: AvatarColor(0.24, 0.74, 0.96),
        accentSecondary: AvatarColor(0.36, 0.92, 0.80)
    )

    public static let berry = AvatarPalette.make(
        skin: AvatarColor(0.90, 0.68, 0.56),
        hair: AvatarColor(0.30, 0.06, 0.16),
        top: AvatarColor(0.42, 0.08, 0.24),
        collar: AvatarColor(0.97, 0.90, 0.94),
        lip: AvatarColor(0.84, 0.28, 0.42),
        iris: AvatarColor(0.32, 0.20, 0.26),
        backdropTop: AvatarColor(0.26, 0.08, 0.18),
        backdropBottom: AvatarColor(0.09, 0.04, 0.08),
        accent: AvatarColor(0.98, 0.34, 0.62),
        accentSecondary: AvatarColor(0.72, 0.42, 0.98)
    )

    public static let sunset = AvatarPalette.make(
        skin: AvatarColor(0.98, 0.80, 0.68),
        hair: AvatarColor(0.50, 0.22, 0.10),
        top: AvatarColor(0.58, 0.26, 0.16),
        collar: AvatarColor(0.99, 0.94, 0.86),
        lip: AvatarColor(0.86, 0.36, 0.32),
        iris: AvatarColor(0.40, 0.26, 0.14),
        backdropTop: AvatarColor(0.34, 0.16, 0.10),
        backdropBottom: AvatarColor(0.12, 0.07, 0.06),
        accent: AvatarColor(1.0, 0.58, 0.32),
        accentSecondary: AvatarColor(1.0, 0.82, 0.44)
    )

    public static let mint = AvatarPalette.make(
        skin: AvatarColor(0.92, 0.72, 0.60),
        hair: AvatarColor(0.16, 0.24, 0.22),
        top: AvatarColor(0.14, 0.42, 0.38),
        collar: AvatarColor(0.94, 0.97, 0.94),
        lip: AvatarColor(0.78, 0.32, 0.38),
        iris: AvatarColor(0.22, 0.36, 0.32),
        backdropTop: AvatarColor(0.10, 0.26, 0.24),
        backdropBottom: AvatarColor(0.04, 0.10, 0.10),
        accent: AvatarColor(0.42, 0.92, 0.76),
        accentSecondary: AvatarColor(0.98, 0.84, 0.46)
    )

    public static let slate = AvatarPalette.make(
        skin: AvatarColor(0.84, 0.64, 0.52),
        hair: AvatarColor(0.12, 0.13, 0.16),
        top: AvatarColor(0.20, 0.23, 0.30),
        collar: AvatarColor(0.90, 0.92, 0.96),
        lip: AvatarColor(0.72, 0.30, 0.40),
        iris: AvatarColor(0.26, 0.32, 0.44),
        backdropTop: AvatarColor(0.14, 0.16, 0.22),
        backdropBottom: AvatarColor(0.05, 0.06, 0.08),
        accent: AvatarColor(0.62, 0.74, 0.92),
        accentSecondary: AvatarColor(0.96, 0.72, 0.52)
    )

    public static let presets: [AvatarPalette] = [
        .arriane, .nayeli, .xiomara, .zenaida, .coral, .indigo,
        .emerald, .amber, .lavender, .ocean, .berry, .sunset, .mint, .slate
    ]

    public static func random() -> AvatarPalette {
        presets.randomElement() ?? .coral
    }
}

public enum AvatarAccessory: String, CaseIterable, Codable, Sendable, Hashable {
    case none
    case glasses
    case headphones
    case scarf
    case beanie
    case cap
    case earrings
    case beret

    public var title: String {
        switch self {
        case .none: return "Sin accesorio"
        case .glasses: return "Gafas"
        case .headphones: return "Auriculares"
        case .scarf: return "Bufanda"
        case .beanie: return "Gorro"
        case .cap: return "Gorra"
        case .earrings: return "Pendientes"
        case .beret: return "Boina"
        }
    }
}

// MARK: - Voces femeninas de Gemini Live

/// Voces prebuilt de Gemini Live con timbre femenino. Todos los avatares son
/// personajes femeninos adultos, así que solo se asignan voces de esta lista:
/// nunca Puck, Charon, Fenrir, Orus ni ninguna voz masculina.
public enum AvatarVoice {
    /// Las cuatro voces femeninas originales de Gemini Live (`gemini-live-1`).
    public static let femaleVoices: [String] = ["Leda", "Aoede", "Kore", "Zephyr"]

    public static let defaultFemale = "Leda"

    public static func isFemale(_ voice: String) -> Bool {
        femaleVoices.contains(voice)
    }

    /// Etiqueta breve para el selector de voz.
    public static func displayName(for voice: String) -> String {
        switch voice {
        case "Leda": return "Leda · juvenil"
        case "Aoede": return "Aoede · aireada"
        case "Kore": return "Kore · firme"
        case "Zephyr": return "Zephyr · brillante"
        default: return voice
        }
    }

    /// Resuelve la voz del avatar: si la preferida ya es femenina se respeta;
    /// si no (avatares antiguos con voz masculina), elige una femenina de forma
    /// determinista a partir del id/nombre para que cada avatar conserve su timbre.
    public static func femaleVoice(for avatarID: String, name: String, preferred: String) -> String {
        if isFemale(preferred) { return preferred }
        let key = avatarID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? name : avatarID
        return femaleVoice(forKey: key)
    }

    /// Selección determinista (djb2, estable entre ejecuciones) de una voz femenina.
    public static func femaleVoice(forKey key: String) -> String {
        var hash: UInt64 = 5381
        for scalar in key.lowercased().unicodeScalars {
            hash = (hash &* 33) &+ UInt64(scalar.value)
        }
        return femaleVoices[Int(hash % UInt64(femaleVoices.count))]
    }
}

// MARK: - Perfil de avatar

/// Personaje adulto de roleplay con identidad, contexto, ropa, actividad y voz propios.
/// Ariane (`AvatarCatalog.arrianeID`) es siempre el avatar por defecto.
public struct AvatarProfile: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: String
    public let name: String
    /// Edad adulta (18+). La app no crea personajes menores.
    public let age: Int
    /// Ocupación o actividad principal, en una línea.
    public let occupation: String
    /// Personalidad y forma de hablar (se inyecta en el prompt).
    public let personality: String
    public let contextTitle: String
    public let location: String
    public let activity: String
    public let outfit: String
    /// Situación completa que enmarca la conversación.
    public let situation: String
    public let greetingLines: [String]
    public let sampleOpeners: [String]
    public let palette: AvatarPalette
    public let accessory: AvatarAccessory
    /// Voz prebuilt de Gemini Live asignada al personaje.
    public let voiceName: String
    public let isBuiltIn: Bool
    /// Origen del avatar: de serie, creado por el usuario, encuentro efímero en
    /// un lugar o contacto guardado tras conseguir su Instagram.
    public let origin: AvatarOrigin
    /// Lugar donde se conoció al avatar (solo encuentros de lugar y contactos).
    public let locationID: String?
    /// Fecha en la que se conoció al avatar en el lugar.
    public let metAt: Date?

    public init(
        id: String,
        name: String,
        age: Int,
        occupation: String,
        personality: String,
        contextTitle: String,
        location: String,
        activity: String,
        outfit: String,
        situation: String,
        greetingLines: [String] = [],
        sampleOpeners: [String] = [],
        palette: AvatarPalette = .random(),
        accessory: AvatarAccessory = .none,
        voiceName: String = AvatarVoice.defaultFemale,
        isBuiltIn: Bool = false,
        origin: AvatarOrigin? = nil,
        locationID: String? = nil,
        metAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.age = age
        self.occupation = occupation
        self.personality = personality
        self.contextTitle = contextTitle
        self.location = location
        self.activity = activity
        self.outfit = outfit
        self.situation = situation
        self.greetingLines = greetingLines
        self.sampleOpeners = sampleOpeners
        self.palette = palette
        self.accessory = accessory
        // Todos los avatares son personajes femeninos: se garantiza una voz femenina
        // aunque se construya el perfil con un nombre de voz masculino.
        self.voiceName = AvatarVoice.femaleVoice(for: id, name: name, preferred: voiceName)
        self.isBuiltIn = isBuiltIn
        self.origin = origin ?? (isBuiltIn ? .builtIn : .custom)
        self.locationID = locationID
        self.metAt = metAt
    }

    // MARK: Codable tolerante (compatible con perfiles antiguos sin metadatos)

    private enum CodingKeys: String, CodingKey {
        case id, name, age, occupation, personality, contextTitle, location, activity
        case outfit, situation, greetingLines, sampleOpeners, palette, accessory
        case voiceName, isBuiltIn, origin, locationID, metAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decode(String.self, forKey: .id)
        let name = try container.decode(String.self, forKey: .name)
        let age = try container.decode(Int.self, forKey: .age)
        let occupation = try container.decode(String.self, forKey: .occupation)
        let personality = try container.decode(String.self, forKey: .personality)
        let contextTitle = try container.decode(String.self, forKey: .contextTitle)
        let location = try container.decode(String.self, forKey: .location)
        let activity = try container.decode(String.self, forKey: .activity)
        let outfit = try container.decode(String.self, forKey: .outfit)
        let situation = try container.decode(String.self, forKey: .situation)
        let greetingLines = try container.decodeIfPresent([String].self, forKey: .greetingLines) ?? []
        let sampleOpeners = try container.decodeIfPresent([String].self, forKey: .sampleOpeners) ?? []
        let palette = try container.decode(AvatarPalette.self, forKey: .palette)
        let accessory = try container.decodeIfPresent(AvatarAccessory.self, forKey: .accessory) ?? .none
        let voiceName = try container.decodeIfPresent(String.self, forKey: .voiceName) ?? AvatarVoice.defaultFemale
        let isBuiltIn = try container.decodeIfPresent(Bool.self, forKey: .isBuiltIn) ?? false
        let origin = try container.decodeIfPresent(AvatarOrigin.self, forKey: .origin)
        let locationID = try container.decodeIfPresent(String.self, forKey: .locationID)
        let metAt = try container.decodeIfPresent(Date.self, forKey: .metAt)
        self.init(
            id: id,
            name: name,
            age: age,
            occupation: occupation,
            personality: personality,
            contextTitle: contextTitle,
            location: location,
            activity: activity,
            outfit: outfit,
            situation: situation,
            greetingLines: greetingLines,
            sampleOpeners: sampleOpeners,
            palette: palette,
            accessory: accessory,
            voiceName: voiceName,
            isBuiltIn: isBuiltIn,
            origin: origin,
            locationID: locationID,
            metAt: metAt
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(age, forKey: .age)
        try container.encode(occupation, forKey: .occupation)
        try container.encode(personality, forKey: .personality)
        try container.encode(contextTitle, forKey: .contextTitle)
        try container.encode(location, forKey: .location)
        try container.encode(activity, forKey: .activity)
        try container.encode(outfit, forKey: .outfit)
        try container.encode(situation, forKey: .situation)
        try container.encode(greetingLines, forKey: .greetingLines)
        try container.encode(sampleOpeners, forKey: .sampleOpeners)
        try container.encode(palette, forKey: .palette)
        try container.encode(accessory, forKey: .accessory)
        try container.encode(voiceName, forKey: .voiceName)
        try container.encode(isBuiltIn, forKey: .isBuiltIn)
        try container.encode(origin, forKey: .origin)
        try container.encodeIfPresent(locationID, forKey: .locationID)
        try container.encodeIfPresent(metAt, forKey: .metAt)
    }

    // MARK: Copias con metadatos actualizados

    private func rebuilt(
        age: Int? = nil,
        voiceName: String? = nil,
        isBuiltIn: Bool? = nil,
        origin: AvatarOrigin? = nil,
        locationID: String? = nil,
        metAt: Date? = nil
    ) -> AvatarProfile {
        AvatarProfile(
            id: id,
            name: name,
            age: age ?? self.age,
            occupation: occupation,
            personality: personality,
            contextTitle: contextTitle,
            location: location,
            activity: activity,
            outfit: outfit,
            situation: situation,
            greetingLines: greetingLines,
            sampleOpeners: sampleOpeners,
            palette: palette,
            accessory: accessory,
            voiceName: voiceName ?? self.voiceName,
            isBuiltIn: isBuiltIn ?? self.isBuiltIn,
            origin: origin ?? self.origin,
            locationID: locationID ?? self.locationID,
            metAt: metAt ?? self.metAt
        )
    }

    public func withAge(_ age: Int) -> AvatarProfile {
        rebuilt(age: age)
    }

    public func withOrigin(_ origin: AvatarOrigin) -> AvatarProfile {
        rebuilt(origin: origin)
    }

    /// Asocia el avatar a un lugar (o lo desvincula si `locationID` es nil).
    public func withLocationID(_ locationID: String?) -> AvatarProfile {
        AvatarProfile(
            id: id,
            name: name,
            age: age,
            occupation: occupation,
            personality: personality,
            contextTitle: contextTitle,
            location: location,
            activity: activity,
            outfit: outfit,
            situation: situation,
            greetingLines: greetingLines,
            sampleOpeners: sampleOpeners,
            palette: palette,
            accessory: accessory,
            voiceName: voiceName,
            isBuiltIn: isBuiltIn,
            origin: origin,
            locationID: locationID,
            metAt: metAt
        )
    }

    /// El encuentro de un lugar se convierte en contacto persistente cuando el
    /// usuario consigue su Instagram y guarda la sesión.
    public func promotedToContact() -> AvatarProfile {
        rebuilt(origin: .contact)
    }

    /// Handle de Instagram simbólico y estable del avatar (para escenas y UI).
    public var instagramHandle: String {
        let folded = name
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_ES"))
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }
        var hash: UInt64 = 5381
        for scalar in id.unicodeScalars {
            hash = (hash &* 33) &+ UInt64(scalar.value)
        }
        let suffix = 10 + Int(hash % 90)
        return "@\(folded.isEmpty ? "avatar" : folded)\(suffix)"
    }

    /// Devuelve el perfil con una voz femenina válida (la misma si ya lo es).
    /// Útil para perfiles decodificados de disco que guardaron una voz masculina.
    public func sanitizedVoice() -> AvatarProfile {
        let resolved = AvatarVoice.femaleVoice(for: id, name: name, preferred: voiceName)
        guard resolved != voiceName else { return self }
        return rebuilt(voiceName: resolved)
    }

    /// Mantiene a los avatares de lugar/contacto dentro del rango juvenil 18–25,
    /// incluso si vienen de datos guardados con un catálogo anterior.
    public func sanitizedLocationAge() -> AvatarProfile {
        guard origin == .locationEncounter || origin == .contact else { return self }
        let clamped = Swift.min(Swift.max(age, LocationCatalog.castAgeRange.lowerBound), LocationCatalog.castAgeRange.upperBound)
        guard clamped != age else { return self }
        return rebuilt(age: clamped)
    }

    /// Texto de contexto listo para el prompt de sistema.
    public var promptContextBlock: String {
        """
        - Lugar: \(location)
        - Actividad: \(activity)
        - Ropa: \(outfit)
        - Situación: \(situation)
        """
    }

    /// Biografía breve para el prompt.
    public var biographyLine: String {
        "\(name), \(age) años, adulta. \(occupation). \(personality)"
    }
}

// MARK: - Catálogo y generación de perfiles

public enum AvatarCatalog {
    public static let arrianeID = "arriane"

    /// Ariane es el avatar por defecto y aparece siempre primero.
    public static let arriane = AvatarProfile(
        id: arrianeID,
        name: "Arriane",
        age: 20,
        occupation: "Estudiante de Comunicación y Diseño",
        personality: "Ingeniosa, directa y con poca paciencia para respuestas de manual. Le gusta el café de especialidad, la música indie y viajar sin planificar, y disfruta de la gente que dice cosas propias.",
        contextTitle: "Cafetería de especialidad",
        location: "una cafetería de especialidad con mesas de madera y música indie suave de fondo",
        activity: "tomando un café con calma antes de su próxima clase",
        outfit: "un jersey azul marino de cuello redondo con detalle crema y pendientes dorados pequeños",
        situation: "Estáis sentados frente a frente en una cafetería, con un café de por medio. Es una charla relajada pero con chispa; ella acaba de sacar un tema porque le ha llamado algo de ti.",
        greetingLines: [
            "Bueno, empiezo yo: ¿qué ha sido lo más raro que te ha pasado hoy?",
            "Estaba pensando en una cosa: ¿eres de los que planifican hasta el café o de los que improvisan?",
            "Primera pregunta fácil: ¿qué canción te ha puesto de buen humor esta semana?"
        ],
        sampleOpeners: [
            "¿Ese café de especialidad es para impresionar o ya viene con personalidad propia?",
            "Te vi dudar tres minutos frente a la carta: ¿estrategia o es que te gusta la tensión?",
            "Café doble y cara de prisa: ¿así ligas con la barista o es tu modo supervivencia?"
        ],
        palette: .arriane,
        accessory: .none,
        voiceName: "Leda",
        isBuiltIn: true
    )

    public static let nayeli = AvatarProfile(
        id: "nayeli",
        name: "Nayeli",
        age: 19,
        occupation: "Estudiante de Letras y ayudante en una librería de viejo",
        personality: "Soñadora, observadora y juguetona. Habla de los libros como si fueran gente viva, se ríe de todo con una ceja levantada y detesta la conversación de compromiso.",
        contextTitle: "Calle · librería de viejo",
        location: "la puerta de una librería de viejo en una calle peatonal, entre cajas de libros usados",
        activity: "ordenando cajas de libros y colocando un cartel escrito a mano en la puerta",
        outfit: "una gabardina mostaza, bufanda granate y zapatillas gastadas",
        situation: "Estáis en la calle, junto a la puerta de una librería de viejo. Ella está sacando libros de una caja y acaba de mirarte con curiosidad mientras sujetas la puerta o te paras a mirar el escaparate.",
        greetingLines: [
            "¿Buscas un libro concreto o te ha llamado la atención la caja de los raros?",
            "Te aviso: si entras aquí, es fácil salir con tres libros que no sabías que necesitabas. ¿Te arriesgas?",
            "Dime una cosa: ¿juzgas los libros por la portada o por la primera frase?"
        ],
        sampleOpeners: [
            "¿Esa pila de libros es para vender o es tu plan para no mirar a la gente?",
            "Te vi colocar el cartel al revés: ¿error o estrategia para atraer a los interesantes?",
            "¿Siempre vendes libros usados con esa cara de saberte todos los finales?"
        ],
        palette: .nayeli,
        accessory: .glasses,
        voiceName: "Aoede",
        isBuiltIn: true
    )

    public static let xiomara = AvatarProfile(
        id: "xiomara",
        name: "Xiomara",
        age: 22,
        occupation: "Técnica de sonido y DJ aficionada",
        personality: "Directa, irónica y creativa. Poco amiga de la charla vacía, con humor seco y debilidad por la gente que suelta ocurrencias propias. Si algo le gusta, lo dice sin adornos; si no, lo nota con una sonrisa.",
        contextTitle: "Barra de un bar · música en directo",
        location: "la barra de un bar pequeño antes de que abra, con cables, un altavoz y una mesa de mezclas cerca",
        activity: "probando la lista de canciones mientras espera que le sirvan la bebida",
        outfit: "una sobrecamisa negra arremangada, camiseta gráfica y auriculares al cuello",
        situation: "Estáis en la barra de un bar antes de que abra. Ella trastea con la música y la bebida tarda; hay complicidad de última hora y un poco de caos de cables por medio.",
        greetingLines: [
            "¿Qué suena mejor para abrir la noche: algo tranquilo o directamente una canción que obligue a moverse?",
            "Estoy esperando mi bebida y tú has llegado justo a tiempo para hacer la espera más entretenida. ¿Qué te trae por aquí?",
            "Pregunta técnica: ¿dejas que la música hable por ti o eres de los que ponen la primera canción?"
        ],
        sampleOpeners: [
            "¿Eso que suena tan raro lo has elegido tú o es una prueba para echarme del bar?",
            "Auriculares al cuello y cara de estar escuchando algo mejor que yo: ¿qué suena?",
            "¿Pides algo o esperas que la barra te haga una señal para empezar a hablar?"
        ],
        palette: .xiomara,
        accessory: .headphones,
        voiceName: "Kore",
        isBuiltIn: true
    )

    public static let zenaida = AvatarProfile(
        id: "zenaida",
        name: "Zenaida",
        age: 25,
        occupation: "Coordinadora de una galería de arte",
        personality: "Serena, elegante y selectiva. Habla poco y elige mucho, con humor seco y una amabilidad que sorprende cuando algo le gusta de verdad. No aguanta a quien solo intenta impresionar.",
        contextTitle: "Inauguración en una galería",
        location: "una galería de arte pequeña en plena inauguración, con gente, luces cálidas y cámaras",
        activity: "revisando la lista de invitados con una copa en la mano",
        outfit: "una americana verde botella sobre camisa blanca y pantalón negro",
        situation: "Estáis en una inauguración en una galería. Ella lleva la lista de invitados y una copa; hay música suave y gente alrededor, así que la conversación es breve, elegante y con un punto de juego.",
        greetingLines: [
            "¿Vienes a ver las obras o a ver a quién puedes impresionar con tu opinión?",
            "Te vi mirar el cuadro y luego a mí. ¿Ya decidiste cuál te interesa más?",
            "Confiesa: ¿el arte te gusta de verdad o es la excusa para el vino de la inauguración?"
        ],
        sampleOpeners: [
            "¿Vienes a ver el arte o a ver a quién puedes impresionar con tu opinión?",
            "Te vi mirar el cuadro y luego a mí: ¿ya decidiste cuál te gusta más?",
            "¿Esa copa es para disimular que estás aburrido o ya empezaste a disfrutar?"
        ],
        palette: .zenaida,
        accessory: .scarf,
        voiceName: "Zephyr",
        isBuiltIn: true
    )

    /// Los avatares de serie, con Ariane siempre primero.
    public static let builtInAvatars: [AvatarProfile] = [arriane, nayeli, xiomara, zenaida]

    public static let defaultAvatar: AvatarProfile = arriane

    /// Nombres poco comunes para generar perfiles al azar.
    public static let uncommonNames: [String] = [
        "Aurelia", "Berenice", "Casandra", "Dafne", "Elianor", "Fiorella",
        "Ginebra", "Hortensia", "Iliana", "Josefa", "Katia", "Loreley",
        "Marisol", "Nayeli", "Olimpia", "Paloma", "Quetzali", "Renata",
        "Sabina", "Talía", "Úrsula", "Valquiria", "Xiomara", "Yaretzi",
        "Zenaida", "Zoraida", "Aitana", "Alba", "Amaranta", "Camelia"
    ]

    public struct ContextTemplate: Sendable {
        public let occupation: String
        public let personality: String
        public let contextTitle: String
        public let location: String
        public let activity: String
        public let outfit: String
        public let situation: String
        public let greetingLines: [String]
        public let sampleOpeners: [String]
        public let accessory: AvatarAccessory
    }

    public static let contextTemplates: [ContextTemplate] = [
        ContextTemplate(
            occupation: "Ilustradora y camarera en un café de barrio",
            personality: "Curiosa, de risa fácil y con un punto de caos creativo. Dibuja en cualquier servilleta y se engancha a las conversaciones que empiezan con una tontería dicha con gracia.",
            contextTitle: "Café de barrio por la mañana",
            location: "la barra de un café de barrio con máquina de espresso y música suave de fondo",
            activity: "esperando su pedido mientras garabatea en una libreta",
            outfit: "una camisa de lino color arena y vaqueros claros",
            situation: "Estáis en la barra de un café de barrio por la mañana. Ella espera su pedido con una libreta abierta y te ha pillado mirando lo que dibuja.",
            greetingLines: [
                "¿El café de aquí te lo tomas para despertar o ya vienes despierto de fábrica?",
                "Te vi mirar mi libreta. ¿Eres de los que preguntan o de los que imaginan?",
                "Aviso: si la barra tarda mucho, tendremos que entretenernos. ¿Juegas a adivinar qué estoy dibujando?"
            ],
            sampleOpeners: [
                "¿Dibujas a la gente que mira o solo a los que tienen cara interesante?",
                "¿Ese café de barrio es tu combustible o tu excusa para quedarte mirando?",
                "Te vi garabatear en la libreta: ¿es arte o una lista de la compra disfrazada?"
            ],
            accessory: .glasses
        ),
        ContextTemplate(
            occupation: "Estudiante de Bellas Artes y vendedora en un mercadillo",
            personality: "Descarada, ocurrente y muy observadora. Le encanta encontrar el detalle gracioso de cualquiera y devolverlo convertido en pregunta juguetona.",
            contextTitle: "Mercadillo callejero de segunda mano",
            location: "un mercadillo callejero de discos y ropa vintage, entre puestos y gente curioseando",
            activity: "revisando una caja de vinilos sin precio",
            outfit: "una chaqueta vaquera recortada y un pañuelo al cuello",
            situation: "Estáis en un mercadillo callejero de segunda mano. Ella rebusca en una caja de vinilos y te ha visto mirar el mismo puesto.",
            greetingLines: [
                "¿Buscas música o solo un precio que no te haga sentir estafado?",
                "Ese vinilo lo he visto primero yo, pero te dejo negociar. ¿Qué ofreces?",
                "Dime: ¿compras discos por la portada o por lo que dicen que suena?"
            ],
            sampleOpeners: [
                "¿Ese vinilo lo buscas de verdad o solo querías una excusa para hablar conmigo?",
                "Te vi darle la vuelta a tres discos sin mirar el precio: ¿estrategia o disimulo?",
                "¿Coleccionas vinilos o solo te gusta el ruido que hacen al abrirlos?"
            ],
            accessory: .scarf
        ),
        ContextTemplate(
            occupation: "Community manager y aficionada a la música electrónica",
            personality: "Rápida, irónica y juguetona. Le gusta el humor seco, la gente que no se toma a sí misma demasiado en serio y los planes que empiezan sin reserva.",
            contextTitle: "Terraza con luces cálidas",
            location: "una terraza con luces cálidas, mesas altas y un altavoz que suena bajito",
            activity: "cambiando la lista de canciones desde su celular",
            outfit: "una camiseta negra de manga larga y una riñonera cruzada",
            situation: "Estáis en una terraza al atardecer. Ella controla la música desde su celular y ha notado que llevas un rato mirando la pantalla.",
            greetingLines: [
                "¿Qué prefieres para esta terraza: algo tranquilo o una canción que te haga mover el pie sin querer?",
                "Estoy a cargo de la música y tú tienes cara de tener una opinión. ¿La sueltas?",
                "Primera norma de la terraza: nada de canciones tristes antes del segundo refresco. ¿De acuerdo?"
            ],
            sampleOpeners: [
                "¿Esa playlist es para ambientar o para que nadie se dé cuenta de que estás cotilleando?",
                "Te vi cambiar de canción tres veces: ¿tan difícil es elegir o te gusta hacerte de rogar?",
                "¿Poner música en una terraza es un trabajo o tu forma de ligar sin hablar?"
            ],
            accessory: .headphones
        ),
        ContextTemplate(
            occupation: "Ceramista y profesora de talleres creativos",
            personality: "Tranquila, observadora y con un humor seco que aparece justo cuando menos lo esperas. Disfruta de la gente curiosa y de las preguntas que no tienen respuesta fácil.",
            contextTitle: "Taller de cerámica",
            location: "un taller de cerámica con mesas manchadas de barro y estantes llenos de piezas a medio hacer",
            activity: "limpiándose las manos mientras mira una pieza torcida",
            outfit: "un delantal verde salvia sobre una camiseta blanca",
            situation: "Estáis en un taller de cerámica. Ella acaba de terminar una pieza que salió torcida y te ha visto mirarla con curiosidad.",
            greetingLines: [
                "¿Vienes a aprender cerámica o a ver si se me pega algo del barro?",
                "Te aviso: aquí las piezas torcidas tienen más personalidad que las perfectas. ¿Cuál te gusta?",
                "Dime una cosa: ¿eres de los que se manchan sin miedo o de los que piden delantal?"
            ],
            sampleOpeners: [
                "¿Esa pieza torcida es arte abstracto o un ataque de honestidad?",
                "Te vi limpiarte las manos muy a fondo: ¿miedo al barro o ganas de irte?",
                "¿Enseñas cerámica o a aguantar que las cosas no salgan perfectas?"
            ],
            accessory: .none
        )
    ]

    public static func profile(id: String, builtIn: [AvatarProfile] = builtInAvatars, custom: [AvatarProfile] = []) -> AvatarProfile? {
        if let found = builtIn.first(where: { $0.id == id }) { return found }
        return custom.first(where: { $0.id == id })
    }

    /// Genera un avatar adulto nuevo con nombre poco común, contexto, ropa, actividad y paleta al azar.
    public static func randomProfile(excluding names: Set<String> = []) -> AvatarProfile {
        let availableNames = uncommonNames.filter { !names.contains($0.lowercased()) }
        let name = (availableNames.randomElement() ?? uncommonNames.randomElement() ?? "Nayeli")
        let agePool = [18, 19, 20, 21, 22, 23, 24, 25]
        let template = contextTemplates.randomElement() ?? contextTemplates[0]
        let palette = AvatarPalette.presets.filter { $0 != .arriane }.randomElement() ?? .coral
        let id = "custom-\(UUID().uuidString.lowercased())"
        return AvatarProfile(
            id: id,
            name: name,
            age: agePool.randomElement() ?? 22,
            occupation: template.occupation,
            personality: template.personality,
            contextTitle: template.contextTitle,
            location: template.location,
            activity: template.activity,
            outfit: template.outfit,
            situation: template.situation,
            greetingLines: template.greetingLines,
            sampleOpeners: template.sampleOpeners,
            palette: palette,
            accessory: template.accessory,
            voiceName: AvatarVoice.femaleVoice(forKey: id + name),
            isBuiltIn: false
        )
    }
}
