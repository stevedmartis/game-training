import Foundation

/// Generador procedural y determinista de casts efímeros por visita.
/// Con la misma `visitID` produce exactamente el mismo cast (útil para tests),
/// y cada visita nueva cambia nombres, orden, paleta, ropa y accesorio.
public enum LocationAvatarGenerator {
    /// Generador pseudoaleatorio reproducible (SplitMix64).
    public struct SeededGenerator: RandomNumberGenerator {
        private var state: UInt64

        public init(seed: UInt64) {
            self.state = seed &+ 0x9E37_79B9_7F4A_7C15
        }

        public init(visitID: UUID, salt: String = "") {
            var hash: UInt64 = 0xCBF2_9CE4_8422_2325
            for byte in visitID.uuidString.utf8 {
                hash ^= UInt64(byte)
                hash = hash &* 0x0000_0100_0000_01B3
            }
            for byte in salt.utf8 {
                hash ^= UInt64(byte)
                hash = hash &* 0x0000_0100_0000_01B3
            }
            self.init(seed: hash)
        }

        public mutating func next() -> UInt64 {
            state = state &+ 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    /// Genera el cast de una visita. `excludingNames` debe incluir los nombres de
    /// avatares de serie, custom, contactos y del cast de la visita anterior.
    public static func generateCast(
        for location: LocationDefinition,
        visitID: UUID = UUID(),
        excludingNames: Set<String> = [],
        now: Date = Date()
    ) -> LocationCast {
        var rng = SeededGenerator(visitID: visitID, salt: location.id)

        // Un lugar propio (sin catálogo de arquetipos ni nombres) no genera cast efímero.
        guard location.maxCast > 0,
              !location.names.isEmpty,
              !location.archetypes.isEmpty,
              !location.outfits.isEmpty,
              !location.palettes.isEmpty else {
            return LocationCast(id: visitID, locationID: location.id, createdAt: now, members: [])
        }

        let minCast = max(1, location.minCast)
        let maxCast = max(minCast, location.maxCast)
        let count = Int.random(in: minCast...maxCast, using: &rng)

        let subScene = location.subScenes.isEmpty
            ? LocationSubScene(id: "\(location.id)-general", title: location.name, location: "un lugar céntrico de la ciudad", situation: "Estás en \(location.name).")
            : location.subScenes[Int.random(in: 0..<location.subScenes.count, using: &rng)]

        // Nombres únicos dentro del cast y sin repetir los excluidos.
        let excluded = Set(excludingNames.map { $0.lowercased() })
        var namePool = location.names.filter { !excluded.contains($0.lowercased()) }
        if namePool.isEmpty {
            namePool = location.names
        }
        namePool = shuffled(namePool, using: &rng)

        let archetypes = shuffled(location.archetypes, using: &rng)
        let outfits = shuffled(location.outfits, using: &rng)
        let palettes = shuffled(location.palettes, using: &rng)
        let accessories = shuffled(location.accessories.filter { $0 != .none }, using: &rng)
        let ages = location.ages.filter { LocationCatalog.castAgeRange.contains($0) }
        let voices = shuffled(AvatarVoice.femaleVoices, using: &rng)
        let shortVisit = String(visitID.uuidString.prefix(8)).lowercased()

        var usedNames = excluded
        var usedPalettes: [AvatarPalette] = []
        var usedAccessories: [AvatarAccessory] = []
        var usedVoices: [String] = []
        var members: [AvatarProfile] = []

        for index in 0..<count {
            // Nombre
            var name = namePool.first { !usedNames.contains($0.lowercased()) }
            if name == nil {
                name = location.names.first { !usedNames.contains($0.lowercased()) } ?? location.names[index % max(1, location.names.count)]
            }
            let resolvedName = name ?? "Valeria"
            usedNames.insert(resolvedName.lowercased())

            // Arquetipo (sin repetir mientras haya)
            let archetype = archetypes[index % max(1, archetypes.count)]

            // Paleta distinta dentro del cast
            let palette = palettes.first { candidate in !usedPalettes.contains(candidate) }
                ?? palettes[index % max(1, palettes.count)]
            usedPalettes.append(palette)

            // Accesorio distinto dentro del cast; si se agotan, se usa .none
            let accessory: AvatarAccessory
            if let candidate = accessories.first(where: { !usedAccessories.contains($0) }) {
                accessory = candidate
                usedAccessories.append(candidate)
            } else {
                accessory = .none
            }

            // Voz femenina lo más repartida posible dentro del cast
            let voice: String
            if let candidate = voices.first(where: { !usedVoices.contains($0) }) {
                voice = candidate
                usedVoices.append(candidate)
            } else {
                voice = voices[index % max(1, voices.count)]
            }

            // Ropa: intenta que no se repita dentro del cast
            let outfit = outfits.first { candidate in
                !members.contains { $0.outfit == candidate }
            } ?? outfits[index % max(1, outfits.count)]

            let activity = archetype.activities.isEmpty
                ? "charlando tranquilamente"
                : archetype.activities[Int.random(in: 0..<archetype.activities.count, using: &rng)]
            let age = ages.isEmpty ? 24 : ages[Int.random(in: 0..<ages.count, using: &rng)]

            let greetingRotation = archetype.greetingLines.isEmpty
                ? 0
                : Int.random(in: 0..<archetype.greetingLines.count, using: &rng)
            let greetings = rotate(archetype.greetingLines, by: greetingRotation)
            // Los abridores rotan con su propio desfase para que dos visitas con el
            // mismo arquetipo no empiecen siempre por la misma frase.
            let openerRotation = archetype.openers.isEmpty
                ? 0
                : Int.random(in: 0..<archetype.openers.count, using: &rng)
            let openers = rotate(archetype.openers, by: openerRotation)

            let situation = [subScene.situation, archetype.situationTail]
                .filter { !$0.isEmpty }
                .joined(separator: " ")

            let profile = AvatarProfile(
                id: "encounter-\(location.id)-\(shortVisit)-\(index + 1)",
                name: resolvedName,
                age: age,
                occupation: archetype.title,
                personality: archetype.personality,
                contextTitle: "\(location.name) · \(subScene.title)",
                location: subScene.location,
                activity: activity,
                outfit: outfit,
                situation: situation,
                greetingLines: greetings,
                sampleOpeners: openers,
                palette: palette,
                accessory: accessory,
                voiceName: voice,
                isBuiltIn: false,
                origin: .locationEncounter,
                locationID: location.id,
                metAt: now
            )
            members.append(profile)
        }

        return LocationCast(id: visitID, locationID: location.id, createdAt: now, members: members)
    }

    // MARK: - Helpers deterministas

    private static func shuffled<T>(_ array: [T], using rng: inout SeededGenerator) -> [T] {
        var copy = array
        guard copy.count > 1 else { return copy }
        for i in stride(from: copy.count - 1, through: 1, by: -1) {
            let j = Int.random(in: 0...i, using: &rng)
            if i != j { copy.swapAt(i, j) }
        }
        return copy
    }

    private static func rotate<T>(_ array: [T], by offset: Int) -> [T] {
        guard !array.isEmpty, array.count > 1 else { return array }
        let shift = ((offset % array.count) + array.count) % array.count
        return Array(array[shift...] + array[..<shift])
    }
}
