import XCTest
@testable import GameTrainingCore

// MARK: - Catálogo de lugares

final class LocationCatalogTests: XCTestCase {

    func testCatalogHasFiveStandardLocationsWithExpectedCastSizes() {
        XCTAssertEqual(LocationCatalog.all.count, 5)
        XCTAssertEqual(
            LocationCatalog.all.map(\.id),
            [LocationCatalog.gimnasioID, LocationCatalog.cafeteriaID, LocationCatalog.bibliotecaID, LocationCatalog.barID, LocationCatalog.calleID]
        )
        XCTAssertEqual(LocationCatalog.gimnasio.minCast, 3)
        XCTAssertEqual(LocationCatalog.gimnasio.maxCast, 4)
        XCTAssertEqual(LocationCatalog.cafeteria.minCast, 4)
        XCTAssertEqual(LocationCatalog.cafeteria.maxCast, 5)
        XCTAssertEqual(LocationCatalog.biblioteca.minCast, 3)
        XCTAssertEqual(LocationCatalog.biblioteca.maxCast, 4)
        XCTAssertEqual(LocationCatalog.bar.minCast, 4)
        XCTAssertEqual(LocationCatalog.bar.maxCast, 5)
        XCTAssertEqual(LocationCatalog.calle.minCast, 5)
        XCTAssertEqual(LocationCatalog.calle.maxCast, 5)
        XCTAssertEqual(LocationCatalog.gimnasio.castHint, "3–4 personas")
        XCTAssertEqual(LocationCatalog.calle.castHint, "5 personas")

        for location in LocationCatalog.all {
            XCTAssertGreaterThanOrEqual(location.minCast, 3, location.name)
            XCTAssertLessThanOrEqual(location.maxCast, 5, location.name)
            XCTAssertFalse(location.name.isEmpty)
            XCTAssertFalse(location.tagline.isEmpty)
            XCTAssertFalse(location.iconName.isEmpty)
            XCTAssertGreaterThanOrEqual(location.subScenes.count, 2, location.name)
            XCTAssertGreaterThanOrEqual(location.archetypes.count, 5, location.name)
            XCTAssertGreaterThanOrEqual(location.names.count, location.maxCast + 6, location.name)
            XCTAssertGreaterThanOrEqual(location.outfits.count, location.maxCast, location.name)
            XCTAssertGreaterThanOrEqual(location.accessories.filter { $0 != .none }.count, location.maxCast, location.name)
            XCTAssertGreaterThanOrEqual(location.palettes.count, location.maxCast, location.name)
            XCTAssertTrue(location.ages.allSatisfy { LocationCatalog.castAgeRange.contains($0) }, location.name)
            XCTAssertFalse(location.ages.isEmpty, location.name)
            XCTAssertEqual(Set(location.names).count, location.names.count, "Nombres duplicados en \(location.name)")
            XCTAssertEqual(Set(location.subScenes.map(\.id)).count, location.subScenes.count, location.name)
            XCTAssertEqual(Set(location.archetypes.map(\.id)).count, location.archetypes.count, location.name)

            for subScene in location.subScenes {
                XCTAssertFalse(subScene.title.isEmpty)
                XCTAssertFalse(subScene.location.isEmpty)
                XCTAssertFalse(subScene.situation.isEmpty)
            }
            for archetype in location.archetypes {
                XCTAssertFalse(archetype.title.isEmpty, location.name)
                XCTAssertFalse(archetype.personality.isEmpty, location.name)
                XCTAssertFalse(archetype.situationTail.isEmpty, location.name)
                XCTAssertFalse(archetype.activities.isEmpty, archetype.id)
                XCTAssertFalse(archetype.greetingLines.isEmpty, archetype.id)
                XCTAssertGreaterThanOrEqual(archetype.openers.count, 2, archetype.id)
                XCTAssertTrue(archetype.openers.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
            }
            for outfit in location.outfits {
                XCTAssertFalse(outfit.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    func testLocationNamesDoNotCollideAcrossLocationsOrWithBuiltInAvatars() {
        var allNames: [String] = []
        for location in LocationCatalog.all {
            allNames += location.names.map { $0.lowercased() }
        }
        XCTAssertEqual(Set(allNames).count, allNames.count, "Un nombre se repite entre lugares")
        let builtInNames = Set(AvatarCatalog.builtInAvatars.map { $0.name.lowercased() })
        XCTAssertTrue(Set(allNames).isDisjoint(with: builtInNames))
    }

    func testCatalogCopyAvoidsSpainLexicon() {
        for location in LocationCatalog.all {
            var texts = [location.name, location.tagline]
            texts += location.subScenes.flatMap { [$0.title, $0.location, $0.situation] }
            for archetype in location.archetypes {
                texts += [archetype.title, archetype.personality, archetype.situationTail]
                texts += archetype.activities + archetype.greetingLines + archetype.openers
            }
            texts += location.outfits
            for text in texts {
                XCTAssertFalse(
                    ConversationHeuristics.containsSpainLexicon(text),
                    "Léxico de España en \(location.name): «\(text)»"
                )
            }
        }
    }

    func testArchetypeOpenersAreVariedSituationalAndAvoidRoboticFormulas() {
        var allOpeners: [String] = []
        var binaryAlternatives = 0
        for location in LocationCatalog.all {
            for archetype in location.archetypes {
                XCTAssertGreaterThanOrEqual(archetype.openers.count, 5, archetype.id)
                XCTAssertEqual(
                    Set(archetype.openers.map { ConversationHeuristics.fold($0) }).count,
                    archetype.openers.count,
                    "Abridores repetidos en \(archetype.id)"
                )
                let robotic = archetype.openers.filter { line in
                    let folded = ConversationHeuristics.fold(line)
                    return folded.hasPrefix("te vi ") || folded.hasPrefix("vi como ") || folded.hasPrefix("vi que ")
                }
                XCTAssertLessThanOrEqual(robotic.count, 1, "Fórmula repetitiva en \(archetype.id): \(robotic)")
                for line in archetype.openers {
                    XCTAssertLessThanOrEqual(ConversationHeuristics.wordCount(line), 20, "\(archetype.id): \(line)")
                    XCTAssertFalse(ConversationHeuristics.containsSpainLexicon(line), "\(archetype.id): \(line)")
                    let tokens = ConversationHeuristics.fold(line).split { !$0.isLetter }.map(String.init)
                    if tokens.contains("o") && line.contains("?") {
                        binaryAlternatives += 1
                    }
                }
                allOpeners += archetype.openers
            }
        }
        XCTAssertLessThanOrEqual(
            binaryAlternatives,
            30,
            "Demasiados abridores con la fórmula «¿X o Y?» (\(binaryAlternatives) de \(allOpeners.count))"
        )
        XCTAssertEqual(
            Set(allOpeners.map { ConversationHeuristics.fold($0) }).count,
            allOpeners.count,
            "Hay abridores curados duplicados entre arquetipos"
        )
    }

    func testLocationLookupByID() {
        for location in LocationCatalog.all {
            XCTAssertEqual(LocationCatalog.location(id: location.id), location)
        }
        XCTAssertNil(LocationCatalog.location(id: "inexistente"))
    }
}

// MARK: - Generador de cast efímero

final class LocationAvatarGeneratorTests: XCTestCase {

    private func visitID(_ seed: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", seed))!
    }

    func testCastIsDeterministicForSameVisitID() {
        let id = visitID(7)
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let first = LocationAvatarGenerator.generateCast(for: LocationCatalog.cafeteria, visitID: id, now: now)
        let second = LocationAvatarGenerator.generateCast(for: LocationCatalog.cafeteria, visitID: id, now: now)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first.id, id)
        XCTAssertEqual(first.locationID, LocationCatalog.cafeteriaID)
        XCTAssertEqual(first.members.map(\.id), second.members.map(\.id))
    }

    func testDifferentVisitsProduceDifferentCasts() {
        let first = LocationAvatarGenerator.generateCast(for: LocationCatalog.bar, visitID: visitID(1), now: Date(timeIntervalSince1970: 1_700_000_000))
        let second = LocationAvatarGenerator.generateCast(for: LocationCatalog.bar, visitID: visitID(2), now: Date(timeIntervalSince1970: 1_700_000_000))
        XCTAssertNotEqual(first.members.map(\.id), second.members.map(\.id))
        XCTAssertNotEqual(first.members.map(\.name), second.members.map(\.name))
    }

    func testGeneratedCastMeetsAdultAndVarietyRules() {
        for location in LocationCatalog.all {
            for seed in 0..<8 {
                let cast = LocationAvatarGenerator.generateCast(for: location, visitID: visitID(seed))
                XCTAssertTrue(
                    (location.minCast...location.maxCast).contains(cast.members.count),
                    "\(location.name) generó \(cast.members.count) miembros"
                )
                XCTAssertEqual(cast.locationID, location.id)
                XCTAssertEqual(cast.location, location)

                let names = cast.members.map(\.name)
                XCTAssertEqual(Set(names).count, names.count, "Nombres repetidos en \(location.name) (visita \(seed))")

                let palettes = cast.members.map(\.palette)
                XCTAssertEqual(Set(palettes).count, palettes.count, "Paletas repetidas en \(location.name)")

                let accessories = cast.members.map(\.accessory)
                XCTAssertEqual(Set(accessories).count, accessories.count, "Accesorios repetidos en \(location.name)")

                let outfits = cast.members.map(\.outfit)
                XCTAssertEqual(Set(outfits).count, outfits.count, "Ropa repetida en \(location.name)")

                let voices = cast.members.map(\.voiceName)
                XCTAssertEqual(
                    Set(voices).count,
                    min(cast.members.count, AvatarVoice.femaleVoices.count),
                    "Voces mal repartidas en \(location.name)"
                )

                for member in cast.members {
                    XCTAssertGreaterThanOrEqual(member.age, 18, member.name)
                    XCTAssertLessThanOrEqual(member.age, 25, member.name)
                    XCTAssertTrue(LocationCatalog.castAgeRange.contains(member.age), member.name)
                    XCTAssertTrue(location.ages.contains(member.age), member.name)
                    XCTAssertTrue(AvatarVoice.isFemale(member.voiceName), "\(member.name) tiene voz no femenina")
                    XCTAssertEqual(member.origin, .locationEncounter)
                    XCTAssertEqual(member.locationID, location.id)
                    XCTAssertFalse(member.isBuiltIn)
                    XCTAssertTrue(member.id.hasPrefix("encounter-\(location.id)-"))
                    XCTAssertTrue(location.names.contains(member.name), "\(member.name) no es del lugar \(location.name)")
                    XCTAssertTrue(member.contextTitle.hasPrefix(location.name), member.contextTitle)
                    XCTAssertTrue(location.outfits.contains(member.outfit), member.outfit)
                    XCTAssertFalse(member.activity.isEmpty)
                    XCTAssertFalse(member.situation.isEmpty)
                    XCTAssertFalse(member.sampleOpeners.isEmpty)
                    XCTAssertFalse(member.greetingLines.isEmpty)
                    XCTAssertFalse(member.personality.isEmpty)
                    XCTAssertFalse(member.instagramHandle.isEmpty)
                    XCTAssertEqual(member.instagramHandle, member.promotedToContact().instagramHandle)
                }
            }
        }
    }

    func testExcludingNamesAvoidsPreviousCastNames() {
        let location = LocationCatalog.calle
        let first = LocationAvatarGenerator.generateCast(for: location, visitID: visitID(11))
        let previousNames = Set(first.members.map { $0.name.lowercased() })
        let second = LocationAvatarGenerator.generateCast(
            for: location,
            visitID: visitID(12),
            excludingNames: previousNames
        )
        XCTAssertEqual(second.members.count, 5)
        XCTAssertTrue(second.members.allSatisfy { !previousNames.contains($0.name.lowercased()) })
        XCTAssertTrue(Set(second.members.map(\.name)).isDisjoint(with: previousNames))
    }

    func testEveryArchetypeIsAYoungStudentProfileBetween18And25() {
        for location in LocationCatalog.all {
            XCTAssertEqual(location.ages, Array(18...25), location.name)
            for archetype in location.archetypes {
                XCTAssertTrue(
                    archetype.title.contains("Estudiante"),
                    "\(archetype.id) debería presentarse como estudiante o estar empezando: \(archetype.title)"
                )
            }
        }
    }

    func testSampleOpenersRotateWithTheirOwnOffsetAndStayVaried() {
        let location = LocationCatalog.bar
        var orderings = Set<[String]>()
        for seed in 0..<24 {
            let cast = LocationAvatarGenerator.generateCast(
                for: location,
                visitID: visitID(seed),
                now: Date(timeIntervalSince1970: 1_700_000_000)
            )
            for member in cast.members {
                XCTAssertEqual(member.sampleOpeners.count, 5)
                XCTAssertEqual(Set(member.sampleOpeners).count, 5)
                orderings.insert(member.sampleOpeners)
            }
        }
        XCTAssertGreaterThanOrEqual(orderings.count, 2, "Los abridores deben rotar entre visitas")
    }

    func testSeededGeneratorIsReproducible() {
        var a = LocationAvatarGenerator.SeededGenerator(seed: 42)
        var b = LocationAvatarGenerator.SeededGenerator(seed: 42)
        for _ in 0..<10 {
            XCTAssertEqual(a.next(), b.next())
        }
        var c = LocationAvatarGenerator.SeededGenerator(seed: 43)
        XCTAssertNotEqual(a.next(), c.next())
    }
}

// MARK: - Contactos, directorio y snapshots

final class ContactStoreAndDirectoryTests: XCTestCase {

    private func makeDefaults() throws -> (String, UserDefaults) {
        let suiteName = "ContactStoreTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        addTeardownBlock { defaults.removePersistentDomain(forName: suiteName) }
        return (suiteName, defaults)
    }

    func testPromotedContactRoundTripKeepsIdentityAndOrigin() throws {
        let place = LocationCatalog.biblioteca
        let encounter = LocationAvatarGenerator.generateCast(for: place, visitID: UUID()).members[0]
        XCTAssertEqual(encounter.origin, .locationEncounter)

        let promoted = encounter.promotedToContact()
        XCTAssertEqual(promoted.origin, .contact)
        XCTAssertEqual(promoted.id, encounter.id)
        XCTAssertEqual(promoted.name, encounter.name)
        XCTAssertEqual(promoted.age, encounter.age)
        XCTAssertEqual(promoted.voiceName, encounter.voiceName)
        XCTAssertEqual(promoted.locationID, place.id)
        XCTAssertEqual(promoted.instagramHandle, encounter.instagramHandle)
        XCTAssertTrue(promoted.instagramHandle.hasPrefix("@"))

        let savedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let record = ContactRecord(avatar: encounter, locationID: place.id, savedAt: savedAt)
        XCTAssertEqual(record.avatar.origin, .contact)
        XCTAssertEqual(record.locationID, place.id)
        XCTAssertEqual(record.instagramHandle, promoted.instagramHandle)
        XCTAssertEqual(record.avatarID, encounter.id)

        let data = try JSONEncoder().encode(record)
        let decoded = try JSONDecoder().decode(ContactRecord.self, from: data)
        XCTAssertEqual(decoded, record)
        XCTAssertEqual(decoded.avatar.origin, .contact)
        XCTAssertEqual(decoded.avatar.instagramHandle, record.instagramHandle)
    }

    func testContactStorePersistsUpdatesDeletesAndClears() throws {
        let (_, defaults) = try makeDefaults()
        let store = ContactStore(defaults: defaults)
        XCTAssertTrue(store.loadContacts().isEmpty)

        let place = LocationCatalog.bar
        let cast = LocationAvatarGenerator.generateCast(for: place, visitID: UUID())
        let first = cast.members[0]
        let second = cast.members[1]

        let savedFirst = store.save(
            avatar: first.promotedToContact(),
            locationID: place.id,
            savedAt: Date(timeIntervalSince1970: 100)
        )
        XCTAssertEqual(store.loadContacts().map(\.avatarID), [first.id])
        XCTAssertEqual(store.contact(id: first.id), savedFirst)

        // Guardar el mismo id actualiza el registro en lugar de duplicarlo.
        _ = store.save(
            avatar: first.promotedToContact(),
            locationID: place.id,
            savedAt: Date(timeIntervalSince1970: 150)
        )
        XCTAssertEqual(store.loadContacts().count, 1)
        XCTAssertEqual(store.loadContacts().first?.savedAt, Date(timeIntervalSince1970: 150))

        _ = store.save(
            avatar: second.promotedToContact(),
            locationID: place.id,
            savedAt: Date(timeIntervalSince1970: 200)
        )
        // Los más recientes aparecen primero.
        XCTAssertEqual(store.loadContacts().map(\.avatarID), [second.id, first.id])

        let afterDelete = store.delete(id: second.id)
        XCTAssertEqual(afterDelete.map(\.avatarID), [first.id])
        XCTAssertNil(store.contact(id: second.id))

        store.clear()
        XCTAssertTrue(store.loadContacts().isEmpty)
        XCTAssertNil(store.contact(id: first.id))
    }

    func testContactStoreClampsLegacyLocationContactAgeIntoYouthRange() throws {
        let (_, defaults) = try makeDefaults()
        let store = ContactStore(defaults: defaults)
        let encounter = LocationAvatarGenerator.generateCast(
            for: LocationCatalog.bar,
            visitID: UUID()
        ).members[0]
        let older = encounter.withAge(32)
        let saved = store.save(avatar: older.promotedToContact(), locationID: LocationCatalog.barID)
        XCTAssertEqual(saved.avatar.age, 25)
        XCTAssertEqual(store.loadContacts().first?.avatar.age, 25)
    }

    func testAvatarDirectoryResolvesBuiltInCustomContactAndSnapshot() throws {
        let place = LocationCatalog.gimnasio
        let cast = LocationAvatarGenerator.generateCast(for: place, visitID: UUID())
        let encounter = cast.members[0]
        let snapshot = cast.members[1]
        let contact = ContactRecord(avatar: encounter)
        let custom = AvatarCatalog.randomProfile()

        let builtIn = AvatarDirectory.profile(
            id: AvatarCatalog.arrianeID,
            custom: [custom],
            contacts: [contact],
            snapshots: [snapshot]
        )
        XCTAssertEqual(builtIn?.id, AvatarCatalog.arrianeID)
        XCTAssertEqual(builtIn?.origin, .builtIn)

        let resolvedCustom = AvatarDirectory.profile(
            id: custom.id,
            custom: [custom],
            contacts: [contact],
            snapshots: [snapshot]
        )
        XCTAssertEqual(resolvedCustom, custom)

        // Si el encuentro ya es contacto, el contacto tiene prioridad sobre el snapshot efímero.
        let resolvedContact = AvatarDirectory.profile(
            id: encounter.id,
            custom: [custom],
            contacts: [contact],
            snapshots: [encounter]
        )
        XCTAssertEqual(resolvedContact?.origin, .contact)
        XCTAssertEqual(resolvedContact?.id, encounter.id)

        let resolvedSnapshot = AvatarDirectory.profile(
            id: snapshot.id,
            custom: [custom],
            contacts: [contact],
            snapshots: [snapshot]
        )
        XCTAssertEqual(resolvedSnapshot, snapshot)
        XCTAssertEqual(resolvedSnapshot?.origin, .locationEncounter)

        XCTAssertNil(
            AvatarDirectory.profile(
                id: "no-existe",
                custom: [custom],
                contacts: [contact],
                snapshots: [snapshot]
            )
        )
    }

    func testSessionRecordAndDebriefRoundTripKeepAvatarSnapshotAndLocation() throws {
        let place = LocationCatalog.calle
        let encounter = LocationAvatarGenerator.generateCast(for: place, visitID: UUID()).members[0]
        let messages = [
            ConversationMessage(speaker: .user, text: "Hola, me llamo Dani."),
            ConversationMessage(speaker: .arriane, text: "Encantada, Dani.")
        ]
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 30,
            avatar: encounter
        )
        let record = ConversationSessionRecord(
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 30,
            messages: messages,
            debrief: debrief,
            engineSource: "Texto · local",
            xpEarned: 20,
            avatarID: encounter.id,
            avatarSnapshot: encounter,
            locationID: place.id
        )

        let data = try JSONEncoder().encode(record)
        let decoded = try JSONDecoder().decode(ConversationSessionRecord.self, from: data)
        XCTAssertEqual(decoded.avatarSnapshot, encounter)
        XCTAssertEqual(decoded.avatarSnapshot?.origin, .locationEncounter)
        XCTAssertEqual(decoded.locationID, place.id)
        XCTAssertEqual(decoded.avatarID, encounter.id)

        let presentation = DebriefPresentation(record: decoded)
        XCTAssertEqual(presentation.avatarSnapshot, encounter)
        XCTAssertEqual(presentation.locationID, place.id)
        XCTAssertEqual(presentation.avatarID, encounter.id)
    }

    func testLegacySessionJSONWithoutSnapshotStillDecodes() throws {
        let messages = [ConversationMessage(speaker: .user, text: "Hola, me llamo Dani.")]
        let debrief = LocalConversationDebriefer.debrief(
            messages: messages,
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 30
        )
        let record = ConversationSessionRecord(
            mode: .libre,
            difficulty: .calida,
            durationSeconds: 30,
            messages: messages,
            debrief: debrief,
            engineSource: "Texto · local",
            xpEarned: 10,
            avatarID: "nayeli"
        )
        var json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(record)) as? [String: Any]
        )
        json.removeValue(forKey: "avatarSnapshot")
        json.removeValue(forKey: "locationID")
        let legacyData = try JSONSerialization.data(withJSONObject: json)
        let decoded = try JSONDecoder().decode(ConversationSessionRecord.self, from: legacyData)
        XCTAssertNil(decoded.avatarSnapshot)
        XCTAssertNil(decoded.locationID)
        XCTAssertEqual(decoded.avatarID, "nayeli")
    }
}

// MARK: - Flujo de lugares, contactos y reset

@MainActor
final class LocationConversationFlowTests: XCTestCase {

    private func makeViewModel() throws -> (ConversationViewModel, UserDefaults, ConversationStore, AvatarStore, ContactStore) {
        let suiteName = "LocationFlowTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        addTeardownBlock { defaults.removePersistentDomain(forName: suiteName) }
        let store = ConversationStore(defaults: defaults)
        let avatarStore = AvatarStore(defaults: defaults)
        let contactStore = ContactStore(defaults: defaults)
        let locationStore = LocationStore(defaults: defaults)
        let viewModel = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults,
            avatarStore: avatarStore,
            contactStore: contactStore,
            locationStore: locationStore
        )
        return (viewModel, defaults, store, avatarStore, contactStore)
    }

    private func waitUntil(
        timeout: TimeInterval = 8,
        _ condition: @escaping @MainActor () -> Bool
    ) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            try await Task.sleep(nanoseconds: 25_000_000)
        }
        XCTFail("Tiempo de espera agotado")
    }

    private func preserveTotalXP() {
        let previousXP = GameStorageService.shared.loadTotalXP()
        addTeardownBlock {
            GameStorageService.shared.saveTotalXP(previousXP)
        }
    }

    func testEnteringLocationGeneratesEphemeralCastAndLeavingClearsIt() throws {
        let (viewModel, _, _, avatarStore, contactStore) = try makeViewModel()

        XCTAssertTrue(viewModel.contacts.isEmpty)
        XCTAssertNil(viewModel.currentLocation)
        XCTAssertNil(viewModel.currentCast)
        XCTAssertEqual(viewModel.avatars.map(\.id), AvatarCatalog.builtInAvatars.map(\.id))

        viewModel.enterLocation(LocationCatalog.gimnasio)
        XCTAssertEqual(viewModel.currentLocation?.id, LocationCatalog.gimnasioID)
        let cast = try XCTUnwrap(viewModel.currentCast)
        XCTAssertTrue((3...4).contains(cast.members.count))
        XCTAssertEqual(viewModel.encounterAvatars.count, cast.members.count)
        XCTAssertTrue(viewModel.contacts.isEmpty)
        XCTAssertTrue(viewModel.contactAvatars.isEmpty)
        // Los avatares de serie/custom no se mezclan con el cast del lugar.
        XCTAssertEqual(viewModel.avatars.map(\.id), AvatarCatalog.builtInAvatars.map(\.id))

        let member = cast.members[0]
        viewModel.selectAvatar(id: member.id)
        XCTAssertEqual(viewModel.selectedAvatarID, member.id)
        XCTAssertEqual(viewModel.selectedAvatar.origin, .locationEncounter)
        XCTAssertTrue(viewModel.isEphemeralEncounterSelected)
        // Un encuentro efímero no se persiste como selección entre lanzamientos.
        XCTAssertEqual(avatarStore.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertNotNil(viewModel.avatarProfile(id: member.id))

        viewModel.leaveLocation()
        XCTAssertNil(viewModel.currentLocation)
        XCTAssertNil(viewModel.currentCast)
        XCTAssertTrue(viewModel.encounterAvatars.isEmpty)
        XCTAssertEqual(viewModel.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertFalse(viewModel.isEphemeralEncounterSelected)
        XCTAssertNil(viewModel.contact(for: member.id))
        XCTAssertNil(viewModel.avatarProfile(id: member.id))
        XCTAssertTrue(contactStore.loadContacts().isEmpty)
    }

    func testEncounterWithoutInstagramIsNotPromotedAndDisappearsOnLeave() async throws {
        let (viewModel, _, store, avatarStore, contactStore) = try makeViewModel()
        preserveTotalXP()

        viewModel.enterLocation(LocationCatalog.biblioteca)
        let member = try XCTUnwrap(viewModel.currentCast?.members.first)
        viewModel.startEncounter(avatarID: member.id, inputMode: .texto)
        XCTAssertEqual(viewModel.phase, .active)
        XCTAssertEqual(viewModel.selectedAvatarID, member.id)
        viewModel.toggleMute()

        viewModel.sendText("Hola, me llamo Dani y estaba mirando los libros de esta mesa.")
        try await waitUntil {
            viewModel.messages.filter { $0.speaker == .arriane }.count == 1 && !viewModel.isArrianeThinking
        }
        viewModel.finishSession()
        try await waitUntil { viewModel.phase == .debrief }

        XCTAssertTrue(viewModel.contacts.isEmpty)
        XCTAssertNil(viewModel.lastPromotedContact)
        XCTAssertTrue(contactStore.loadContacts().isEmpty)
        XCTAssertNil(viewModel.contact(for: member.id))
        XCTAssertEqual(viewModel.memory(for: member.id).relationship?.stage, .primerEncuentro)

        let record = try XCTUnwrap(viewModel.sessions(for: member.id).first)
        XCTAssertEqual(record.avatarID, member.id)
        XCTAssertEqual(record.avatarSnapshot?.id, member.id)
        XCTAssertEqual(record.avatarSnapshot?.origin, .locationEncounter)
        XCTAssertEqual(record.locationID, LocationCatalog.bibliotecaID)
        XCTAssertEqual(viewModel.debriefPresentation?.avatarSnapshot?.id, member.id)
        XCTAssertEqual(viewModel.debriefPresentation?.locationID, LocationCatalog.bibliotecaID)

        // Al cerrar el debrief sigue siendo un encuentro efímero de la visita.
        viewModel.closeDebrief()
        XCTAssertNil(viewModel.contact(for: member.id))
        XCTAssertEqual(viewModel.selectedAvatarID, member.id)
        XCTAssertTrue(viewModel.isEphemeralEncounterSelected)

        // Al salir del lugar desaparece de la sesión activa, pero el snapshot del historial lo conserva.
        viewModel.leaveLocation()
        XCTAssertNil(viewModel.currentCast)
        XCTAssertNil(viewModel.avatarProfile(id: member.id))
        XCTAssertEqual(viewModel.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertEqual(avatarStore.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertEqual(viewModel.avatarProfile(id: member.id, snapshot: record.avatarSnapshot)?.name, member.name)
        XCTAssertEqual(store.loadSessions(avatarID: member.id).count, 1)
        XCTAssertTrue(contactStore.loadContacts().isEmpty)
    }

    func testEncounterWithInstagramIsPromotedToContactOnlyWhenSessionIsSaved() async throws {
        let (viewModel, defaults, store, avatarStore, contactStore) = try makeViewModel()
        preserveTotalXP()

        viewModel.enterLocation(LocationCatalog.cafeteria)
        let cast = try XCTUnwrap(viewModel.currentCast)
        let member = cast.members[0]
        viewModel.startEncounter(avatarID: member.id, inputMode: .texto)
        XCTAssertEqual(viewModel.phase, .active)
        viewModel.toggleMute()

        let turns = [
            "Hola, me llamo Dani y me gusta el café de especialidad.",
            "¿Siempre vienes por aquí a estas horas?",
            "Qué buen ambiente tiene este sitio hoy.",
            "Me encanta cómo preparan el café aquí.",
            "¿Me pasas tu Instagram para seguir en contacto?"
        ]
        for (index, text) in turns.enumerated() {
            viewModel.sendText(text)
            try await waitUntil {
                viewModel.messages.filter { $0.speaker == .arriane }.count == index + 1 && !viewModel.isArrianeThinking
            }
        }

        // Antes de guardar la sesión todavía no hay contacto: el encuentro es efímero.
        XCTAssertTrue(viewModel.contacts.isEmpty)
        XCTAssertNil(contactStore.contact(id: member.id))
        XCTAssertTrue(viewModel.isEphemeralEncounterSelected)

        viewModel.finishSession()
        try await waitUntil { viewModel.phase == .debrief }

        XCTAssertEqual(viewModel.memory(for: member.id).relationship?.stage, .instagram)
        let contact = try XCTUnwrap(viewModel.contact(for: member.id))
        XCTAssertEqual(contact.avatarID, member.id)
        XCTAssertEqual(contact.avatar.origin, .contact)
        XCTAssertEqual(contact.locationID, LocationCatalog.cafeteriaID)
        XCTAssertEqual(contact.instagramHandle, member.instagramHandle)
        XCTAssertEqual(contactStore.loadContacts().map(\.avatarID), [member.id])
        XCTAssertEqual(viewModel.lastPromotedContact?.avatarID, member.id)
        XCTAssertEqual(viewModel.contacts.count, 1)
        XCTAssertEqual(viewModel.contactAvatars.map(\.id), [member.id])

        let record = try XCTUnwrap(viewModel.sessions(for: member.id).first)
        XCTAssertEqual(record.avatarSnapshot?.origin, .contact)
        XCTAssertEqual(record.locationID, LocationCatalog.cafeteriaID)
        XCTAssertEqual(viewModel.debriefPresentation?.avatarSnapshot?.origin, .contact)
        XCTAssertEqual(viewModel.selectedAvatar.origin, .contact)
        XCTAssertFalse(viewModel.isEphemeralEncounterSelected)

        // El miembro del cast ya figura como contacto guardado.
        XCTAssertEqual(viewModel.currentCast?.members.first(where: { $0.id == member.id })?.origin, .contact)
        XCTAssertEqual(store.loadSessions(avatarID: member.id).count, 1)

        // Al salir del lugar el contacto sobrevive y sigue seleccionado.
        viewModel.closeDebrief()
        viewModel.leaveLocation()
        XCTAssertNil(viewModel.currentCast)
        XCTAssertNil(viewModel.currentLocation)
        XCTAssertEqual(viewModel.contacts.count, 1)
        XCTAssertEqual(viewModel.selectedAvatarID, member.id)
        XCTAssertEqual(viewModel.selectedAvatar.origin, .contact)
        XCTAssertEqual(avatarStore.selectedAvatarID, member.id)
        XCTAssertEqual(viewModel.avatarProfile(id: member.id)?.origin, .contact)

        // Un ViewModel nuevo con los mismos stores conserva el contacto seleccionado.
        let reloaded = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults,
            avatarStore: avatarStore,
            contactStore: contactStore
        )
        XCTAssertEqual(reloaded.contacts.map(\.avatarID), [member.id])
        XCTAssertEqual(reloaded.selectedAvatarID, member.id)
        XCTAssertEqual(reloaded.selectedAvatar.origin, .contact)
        XCTAssertEqual(reloaded.avatarProfile(id: member.id)?.origin, .contact)
        XCTAssertEqual(reloaded.avatarProfile(id: member.id)?.instagramHandle, contact.instagramHandle)
    }

    func testContactConversationUsesContinuitySceneAndOpeners() throws {
        let place = LocationCatalog.calle
        let encounter = LocationAvatarGenerator.generateCast(for: place, visitID: UUID()).members[0]
        let contactAvatar = encounter.promotedToContact()

        let profile = RelationshipProfile(
            avatarID: contactAvatar.id,
            stage: .primerEncuentro,
            sessionRecaps: ["Hablamos de conciertos en la calle."],
            openThreads: ["La banda que te recomendé"],
            agreedNextStep: "Quedaron en mandarse la playlist."
        )
        let memory = ArrianeMemory(relationship: profile)

        let scene = try XCTUnwrap(
            RelationshipMeterEngine.scene(stage: .primerEncuentro, memory: memory, avatar: contactAvatar)
        )
        XCTAssertTrue(scene.title.contains("Contacto guardado"))
        XCTAssertTrue(scene.title.contains(contactAvatar.name))
        XCTAssertTrue(scene.context.contains("Quedaron en mandarse la playlist."))
        XCTAssertTrue(scene.context.contains("guardaste su contacto"))
        XCTAssertTrue(scene.context.contains("Hablamos de conciertos en la calle."))
        XCTAssertFalse(scene.title.contains(place.name), "El contacto no debe mostrar la card de lugar")
        XCTAssertEqual(scene.placeholder, "Ej.: «\(LocalConversationDebriefer.continuityOpeners(for: contactAvatar, memory: memory)[0])»")

        let openers = LocalConversationDebriefer.continuityOpeners(for: contactAvatar, memory: memory)
        XCTAssertEqual(openers.count, 3)
        XCTAssertTrue(openers.contains { $0.contains("Quedaron en mandarse la playlist.") })
        XCTAssertTrue(openers.contains { $0.contains("La banda que te recomendé") })
        XCTAssertTrue(openers.contains { $0.contains("Hablamos de conciertos en la calle.") })

        // En etapas posteriores el contacto conserva su escena de Instagram/WhatsApp.
        let instagramScene = try XCTUnwrap(
            RelationshipMeterEngine.scene(
                stage: .instagram,
                memory: ArrianeMemory(relationship: RelationshipProfile(avatarID: contactAvatar.id, stage: .instagram)),
                avatar: contactAvatar
            )
        )
        XCTAssertTrue(instagramScene.title.contains("Instagram"))
        XCTAssertTrue(instagramScene.title.contains(contactAvatar.name))
        XCTAssertTrue(instagramScene.context.contains("Ya se siguen en Instagram"))

        let whatsAppScene = try XCTUnwrap(
            RelationshipMeterEngine.scene(
                stage: .whatsapp,
                memory: ArrianeMemory(relationship: RelationshipProfile(avatarID: contactAvatar.id, stage: .whatsapp)),
                avatar: contactAvatar
            )
        )
        XCTAssertTrue(whatsAppScene.title.contains("WhatsApp"))
        XCTAssertTrue(whatsAppScene.title.contains(contactAvatar.name))
    }

    func testSavedContactIsAvailableInLobbyConversationAndCanBeDeleted() throws {
        let suiteName = "LocationFlowContact-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        addTeardownBlock { defaults.removePersistentDomain(forName: suiteName) }

        let store = ConversationStore(defaults: defaults)
        let avatarStore = AvatarStore(defaults: defaults)
        let contactStore = ContactStore(defaults: defaults)
        let place = LocationCatalog.biblioteca
        let encounter = LocationAvatarGenerator.generateCast(for: place, visitID: UUID()).members[0]
        let saved = contactStore.save(avatar: encounter.promotedToContact(), locationID: place.id)

        let viewModel = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults,
            avatarStore: avatarStore,
            contactStore: contactStore
        )
        XCTAssertEqual(viewModel.contacts.map(\.avatarID), [saved.avatarID])
        XCTAssertTrue(viewModel.avatars.contains { $0.id == saved.avatarID } == false, "Los contactos no son personajes fijos")
        XCTAssertTrue(viewModel.contactAvatars.contains { $0.id == saved.avatarID })

        // El contacto se puede seleccionar sin entrar a ningún lugar.
        viewModel.selectAvatar(id: saved.avatarID)
        XCTAssertEqual(viewModel.selectedAvatarID, saved.avatarID)
        XCTAssertEqual(viewModel.selectedAvatar.origin, .contact)
        XCTAssertFalse(viewModel.isEphemeralEncounterSelected)
        XCTAssertEqual(avatarStore.selectedAvatarID, saved.avatarID)

        // Entrar y salir de un lugar no borra ni deselecciona un contacto guardado.
        viewModel.enterLocation(LocationCatalog.gimnasio)
        XCTAssertNotNil(viewModel.currentCast)
        viewModel.leaveLocation()
        XCTAssertNil(viewModel.currentCast)
        XCTAssertEqual(viewModel.selectedAvatarID, saved.avatarID)
        XCTAssertEqual(viewModel.contacts.count, 1)

        // Iniciar charla con un contacto funciona y no requiere que su lugar siga abierto.
        viewModel.startContactConversation(contactID: saved.avatarID, inputMode: .texto)
        XCTAssertEqual(viewModel.phase, .active)
        XCTAssertEqual(viewModel.selectedAvatarID, saved.avatarID)
        XCTAssertEqual(viewModel.selectedAvatar.origin, .contact)
        XCTAssertEqual(viewModel.storyScene?.stage, .primerEncuentro)
        XCTAssertTrue(viewModel.storyScene?.title.contains("Contacto guardado") == true)
        XCTAssertTrue(viewModel.storyScene?.title.contains(encounter.name) == true)
        // Sin interacción, cerrar la sesión no evalúa ni crea historial.
        viewModel.finishSession()
        XCTAssertEqual(viewModel.phase, .idle)
        XCTAssertTrue(viewModel.sessions(for: saved.avatarID).isEmpty)

        // Eliminar el contacto lo quita del store y vuelve a Ariane si estaba activo.
        viewModel.deleteContact(id: saved.avatarID)
        XCTAssertTrue(viewModel.contacts.isEmpty)
        XCTAssertTrue(contactStore.loadContacts().isEmpty)
        XCTAssertEqual(viewModel.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertEqual(avatarStore.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertNil(viewModel.contact(for: saved.avatarID))
        XCTAssertNil(viewModel.avatarProfile(id: saved.avatarID))
    }

    func testApproachShowsSuperficialInfoThenOpensConversation() async throws {
        let (viewModel, _, store, _, _) = try makeViewModel()
        viewModel.enterLocation(LocationCatalog.biblioteca)
        let member = try XCTUnwrap(viewModel.currentCast?.members.first)

        let duration = ConversationViewModel.approachDuration(for: member.id)
        XCTAssertTrue((3...6).contains(duration), "El contador debe durar entre 3 y 6 s")
        XCTAssertEqual(
            ConversationViewModel.approachDuration(for: member.id),
            duration,
            "La duración debe ser estable para el mismo avatar"
        )

        viewModel.approachEncounter(avatarID: member.id, inputMode: .texto)
        XCTAssertEqual(viewModel.phase, .approaching)
        XCTAssertEqual(viewModel.selectedAvatarID, member.id)
        XCTAssertEqual(viewModel.approachTotalSeconds, duration)
        XCTAssertEqual(viewModel.approachRemainingSeconds, duration)
        XCTAssertEqual(viewModel.selectedAvatar.outfit, member.outfit)
        XCTAssertEqual(viewModel.selectedAvatar.activity, member.activity)
        XCTAssertEqual(viewModel.selectedAvatar.contextTitle, member.contextTitle)

        // Cancelar vuelve a idle sin iniciar sesión, sin debrief y conservando el cast.
        viewModel.cancelApproach()
        XCTAssertEqual(viewModel.phase, .idle)
        XCTAssertEqual(viewModel.currentLocation?.id, LocationCatalog.bibliotecaID)
        XCTAssertNotNil(viewModel.currentCast)
        XCTAssertEqual(viewModel.selectedAvatarID, member.id)
        XCTAssertNil(viewModel.debriefPresentation)
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertTrue(store.loadSessions(avatarID: member.id).isEmpty)

        // Con una duración corta, al agotarse el contador entra solo en la conversación.
        viewModel.approachEncounter(avatarID: member.id, inputMode: .texto, durationSeconds: 1)
        XCTAssertEqual(viewModel.phase, .approaching)
        try await waitUntil(timeout: 4) { viewModel.phase == .active }
        XCTAssertEqual(viewModel.selectedAvatarID, member.id)
        XCTAssertEqual(viewModel.inputMode, .texto)
        XCTAssertEqual(viewModel.approachRemainingSeconds, 0)
        viewModel.finishSession()
        XCTAssertEqual(viewModel.phase, .idle)
    }

    func testCompleteApproachSkipsCounterAndStartsNormalChat() throws {
        let (viewModel, _, _, _, contactStore) = try makeViewModel()
        viewModel.enterLocation(LocationCatalog.gimnasio)
        let member = try XCTUnwrap(viewModel.currentCast?.members.first)

        viewModel.approachEncounter(avatarID: member.id, inputMode: .voz)
        XCTAssertEqual(viewModel.phase, .approaching)
        // Se puede cambiar a texto antes de que termine el contador.
        viewModel.completeApproach(inputMode: .texto)
        XCTAssertEqual(viewModel.phase, .active)
        XCTAssertEqual(viewModel.inputMode, .texto)
        XCTAssertEqual(viewModel.selectedAvatarID, member.id)
        viewModel.finishSession()
        XCTAssertEqual(viewModel.phase, .idle)
        XCTAssertTrue(contactStore.loadContacts().isEmpty)
    }

    func testResetEverythingClearsContactsCastAndLocationAndKeepsCustomAvatars() throws {
        let (_, defaults, store, avatarStore, contactStore) = try makeViewModel()

        // Un avatar personalizado y un contacto guardado antes del reset.
        let custom = AvatarCatalog.randomProfile()
        avatarStore.add(custom)
        let place = LocationCatalog.bar
        let encounter = LocationAvatarGenerator.generateCast(for: place, visitID: UUID()).members[0]
        let saved = contactStore.save(avatar: encounter.promotedToContact(), locationID: place.id)
        avatarStore.selectedAvatarID = saved.avatarID

        let fresh = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults,
            avatarStore: avatarStore,
            contactStore: contactStore,
            locationStore: LocationStore(defaults: defaults)
        )
        XCTAssertEqual(fresh.selectedAvatarID, saved.avatarID)
        XCTAssertEqual(fresh.contacts.count, 1)
        XCTAssertTrue(fresh.avatars.contains { $0.id == custom.id })

        fresh.enterLocation(LocationCatalog.bar)
        let member = try XCTUnwrap(fresh.currentCast?.members.first)
        fresh.selectAvatar(id: member.id)
        XCTAssertNotNil(fresh.currentCast)
        XCTAssertNotNil(fresh.currentLocation)

        fresh.resetEverythingForNewStart()

        XCTAssertTrue(fresh.contacts.isEmpty)
        XCTAssertTrue(fresh.contactAvatars.isEmpty)
        XCTAssertTrue(contactStore.loadContacts().isEmpty)
        XCTAssertNil(fresh.currentLocation)
        XCTAssertNil(fresh.currentCast)
        XCTAssertTrue(fresh.encounterAvatars.isEmpty)
        XCTAssertNil(fresh.lastPromotedContact)
        XCTAssertEqual(fresh.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertEqual(fresh.selectedAvatar.id, AvatarCatalog.arrianeID)
        XCTAssertEqual(avatarStore.selectedAvatarID, AvatarCatalog.arrianeID)
        XCTAssertNil(fresh.avatarProfile(id: saved.avatarID))
        XCTAssertNil(fresh.avatarProfile(id: member.id))
        XCTAssertEqual(fresh.phase, .idle)
        XCTAssertNil(fresh.debriefPresentation)
        XCTAssertTrue(store.loadSessions().isEmpty)
        XCTAssertEqual(store.loadMemory(avatarID: saved.avatarID), .empty)
        XCTAssertEqual(store.loadMemory(avatarID: member.id), .empty)
        // Los avatares personalizados se conservan como personajes, sin interacción.
        XCTAssertTrue(fresh.avatars.contains { $0.id == custom.id })
        XCTAssertTrue(avatarStore.loadCustomAvatars().contains { $0.id == custom.id })
    }

    // MARK: - Conversaciones propias

    private func makeCustomProfile(
        locationID: String?,
        name: String = "Alondra",
        contextTitle: String = "Cafetería · mesa junto a la ventana"
    ) -> AvatarProfile {
        AvatarProfile(
            id: "custom-\(UUID().uuidString.lowercased())",
            name: name,
            age: 23,
            occupation: "Estudiante de cerámica",
            personality: "Curiosa, directa y con humor propio.",
            contextTitle: contextTitle,
            location: "una cafetería de barrio con mesas de madera y música suave",
            activity: "dibujando en una libreta mientras espera su pedido",
            outfit: "un jersey de punto color arena y vaqueros claros",
            situation: "Estáis en la cafetería y surge una charla inesperada.",
            greetingLines: ["¿Siempre apareces por aquí o es la primera vez?"],
            sampleOpeners: [],
            palette: .coral,
            accessory: .glasses,
            voiceName: "Kore",
            isBuiltIn: false,
            origin: .custom,
            locationID: locationID
        )
    }

    func testCustomLocationPersistsAndAppearsInLobbyCatalog() throws {
        let (viewModel, defaults, store, avatarStore, contactStore) = try makeViewModel()
        XCTAssertEqual(viewModel.allLocations.map(\.id), LocationCatalog.all.map(\.id))

        let place = viewModel.addCustomLocation(
            name: "Taller de cerámica",
            tagline: "Torno, barro y buena charla",
            iconName: "leaf.fill",
            accent: AvatarPalette.coral.accent,
            accentSecondary: AvatarPalette.coral.accentSecondary
        )

        XCTAssertTrue(place.isCustom)
        XCTAssertTrue(place.id.hasPrefix(LocationCatalog.customIDPrefix))
        XCTAssertEqual(place.name, "Taller de cerámica")
        XCTAssertEqual(place.tagline, "Torno, barro y buena charla")
        XCTAssertEqual(place.castHint, "Lugar propio")
        XCTAssertEqual(LocationCatalog.all.count, 5, "El catálogo de serie sigue teniendo cinco lugares")
        XCTAssertEqual(viewModel.allLocations.count, 6)
        XCTAssertEqual(viewModel.allLocations.last?.id, place.id)
        XCTAssertEqual(viewModel.location(id: place.id)?.name, "Taller de cerámica")
        XCTAssertEqual(viewModel.locationHint(for: place), "Lugar propio")
        XCTAssertEqual(LocationStore(defaults: defaults).loadCustomLocations().map(\.id), [place.id])

        let reloaded = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults,
            avatarStore: avatarStore,
            contactStore: contactStore,
            locationStore: LocationStore(defaults: defaults)
        )
        XCTAssertEqual(reloaded.customLocations.map(\.id), [place.id])
        XCTAssertEqual(reloaded.allLocations.count, 6)
    }

    func testCustomConversationInExistingLocationAppearsAsResidentAndFollowsApproachFlow() throws {
        let (viewModel, defaults, store, avatarStore, contactStore) = try makeViewModel()
        let profile = makeCustomProfile(locationID: nil)
        let resident = viewModel.addCustomAvatar(profile, locationID: LocationCatalog.cafeteriaID)

        XCTAssertEqual(resident.locationID, LocationCatalog.cafeteriaID)
        XCTAssertEqual(resident.origin, .custom)
        XCTAssertEqual(viewModel.selectedAvatarID, resident.id)
        XCTAssertEqual(viewModel.residents(in: LocationCatalog.cafeteriaID).map(\.id), [resident.id])
        XCTAssertEqual(viewModel.locationHint(for: LocationCatalog.cafeteria), LocationCatalog.cafeteria.castHint)
        XCTAssertTrue(viewModel.avatars.contains { $0.id == resident.id })

        // El lugar de serie conserva su cast efímero y suma la card del personaje propio.
        viewModel.enterLocation(LocationCatalog.cafeteria)
        XCTAssertEqual(viewModel.currentLocation?.id, LocationCatalog.cafeteriaID)
        XCTAssertTrue((4...5).contains(viewModel.currentCast?.members.count ?? 0))
        XCTAssertTrue(viewModel.encounterAvatars.contains { $0.origin == .locationEncounter })
        XCTAssertEqual(viewModel.residents(in: LocationCatalog.cafeteriaID).map(\.id), [resident.id])

        // Acercarse a un personaje propio usa el mismo contador y abre el chat normal.
        viewModel.approachEncounter(avatarID: resident.id, inputMode: .texto)
        XCTAssertEqual(viewModel.phase, .approaching)
        XCTAssertEqual(viewModel.selectedAvatarID, resident.id)
        XCTAssertTrue((3...6).contains(viewModel.approachTotalSeconds))
        XCTAssertEqual(viewModel.selectedAvatar.outfit, resident.outfit)
        XCTAssertEqual(viewModel.selectedAvatar.activity, resident.activity)
        XCTAssertEqual(viewModel.selectedAvatar.contextTitle, resident.contextTitle)

        viewModel.completeApproach(inputMode: .texto)
        XCTAssertEqual(viewModel.phase, .active)
        XCTAssertEqual(viewModel.inputMode, .texto)
        XCTAssertEqual(viewModel.selectedAvatarID, resident.id)
        XCTAssertTrue(viewModel.storyScene?.title.contains(resident.contextTitle) == true)

        // El chat tiene abridores generados para su contexto aunque no traiga curados.
        let openers = LocalConversationDebriefer.suggestedOpeners(for: viewModel.selectedAvatar)
        XCTAssertFalse(openers.isEmpty)
        for line in openers {
            XCTAssertLessThanOrEqual(ConversationHeuristics.wordCount(line), 20, line)
            XCTAssertFalse(ConversationHeuristics.containsSpainLexicon(line), line)
            XCTAssertFalse(ConversationHeuristics.containsDisrespectfulContent(line), line)
        }

        viewModel.finishSession()
        XCTAssertEqual(viewModel.phase, .idle)
        viewModel.leaveLocation()
        XCTAssertNil(viewModel.currentLocation)
        XCTAssertNil(viewModel.currentCast)
        // El personaje propio sigue existiendo y seleccionado fuera del lugar.
        XCTAssertEqual(viewModel.selectedAvatarID, resident.id)

        let reloaded = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults,
            avatarStore: avatarStore,
            contactStore: contactStore,
            locationStore: LocationStore(defaults: defaults)
        )
        XCTAssertEqual(reloaded.residents(in: LocationCatalog.cafeteriaID).map(\.id), [resident.id])
        XCTAssertEqual(reloaded.selectedAvatarID, resident.id)
        XCTAssertEqual(reloaded.avatarProfile(id: resident.id)?.locationID, LocationCatalog.cafeteriaID)
    }

    func testCustomConversationInNewLocationShowsOnlyResidentAndNoEphemeralCast() throws {
        let (viewModel, defaults, store, avatarStore, contactStore) = try makeViewModel()
        let place = viewModel.addCustomLocation(
            name: "Azotea al atardecer",
            tagline: "Luces cálidas y vista abierta",
            iconName: "sunset.fill",
            accent: AvatarPalette.amber.accent,
            accentSecondary: AvatarPalette.amber.accentSecondary
        )
        let profile = makeCustomProfile(locationID: place.id, name: "Berenice", contextTitle: "Azotea al atardecer")
        let resident = viewModel.addCustomAvatar(profile)
        XCTAssertEqual(resident.locationID, place.id)
        XCTAssertEqual(viewModel.locationHint(for: place), "1 persona")

        viewModel.enterLocation(place)
        XCTAssertEqual(viewModel.currentLocation?.id, place.id)
        XCTAssertEqual(viewModel.currentCast?.members.count, 0)
        XCTAssertTrue(viewModel.encounterAvatars.isEmpty)
        XCTAssertEqual(viewModel.residents(in: place.id).map(\.id), [resident.id])

        viewModel.approachEncounter(avatarID: resident.id, inputMode: .texto)
        XCTAssertEqual(viewModel.phase, .approaching)
        viewModel.cancelApproach()
        XCTAssertEqual(viewModel.phase, .idle)
        XCTAssertEqual(viewModel.currentLocation?.id, place.id)
        XCTAssertEqual(viewModel.selectedAvatarID, resident.id)

        // Recargar el ViewModel conserva lugar, residente y asociación.
        let reloaded = ConversationViewModel(
            store: store,
            aiService: ArrianeAIService(apiKeyProvider: { "" }),
            preferences: defaults,
            avatarStore: avatarStore,
            contactStore: contactStore,
            locationStore: LocationStore(defaults: defaults)
        )
        XCTAssertEqual(reloaded.allLocations.last?.id, place.id)
        XCTAssertEqual(reloaded.residents(in: place.id).map(\.id), [resident.id])
        XCTAssertEqual(reloaded.selectedAvatarID, resident.id)
        XCTAssertEqual(reloaded.avatarProfile(id: resident.id)?.locationID, place.id)
    }
}
