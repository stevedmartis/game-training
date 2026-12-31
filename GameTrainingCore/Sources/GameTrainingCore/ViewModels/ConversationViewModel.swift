import Foundation
import SwiftUI
import Combine

/// Fase de la sesión de conversación con Arriane.
public enum ConversationPhase: Equatable, Sendable {
    case idle
    /// Acercamiento a un encuentro de lugar: avatar e información superficial
    /// con un contador breve antes de abrir la conversación.
    case approaching
    case connecting
    case active
    case ending
    case debrief
}

/// Orquesta una sesión con Arriane: lobby, voz en vivo (Gemini Live), fallback a texto,
/// debrief estructurado, persistencia, memoria y XP compartida con el entrenamiento.
@MainActor
public final class ConversationViewModel: ObservableObject {
    // MARK: Preferencias del lobby
    @Published public var mode: ConversationMode = .libre {
        didSet { preferences.set(mode.rawValue, forKey: Keys.mode) }
    }
    @Published public var difficulty: ConversationDifficulty = .calida {
        didSet { preferences.set(difficulty.rawValue, forKey: Keys.difficulty) }
    }
    @Published public var energy: ArrianeEnergy = .calidaJuguetona {
        didSet { preferences.set(energy.rawValue, forKey: Keys.energy) }
    }
    @Published public var scenario: ConversationScenario = .temaLibre {
        didSet { preferences.set(scenario.rawValue, forKey: Keys.scenario) }
    }
    @Published public var register: ConversationRegister = .neutroLatino {
        didSet { preferences.set(register.rawValue, forKey: Keys.register) }
    }

    // MARK: Estado de la sesión
    @Published public private(set) var phase: ConversationPhase = .idle
    @Published public private(set) var inputMode: ConversationInputMode = .voz
    @Published public private(set) var messages: [ConversationMessage] = []
    /// Borrador editable del usuario: lo dictado por voz y/o lo escrito a mano.
    /// Nunca se agrega a la conversación ni se envía hasta que el usuario confirma.
    @Published public private(set) var liveUserDraft: String = ""
    @Published public private(set) var liveArrianeDraft: String = ""
    @Published public private(set) var isUserDictating: Bool = false
    @Published public private(set) var isLiveVoiceActive: Bool = false
    @Published public private(set) var isMuted: Bool = false
    @Published public private(set) var isArrianeSpeaking: Bool = false
    @Published public private(set) var isArrianeThinking: Bool = false
    @Published public private(set) var inputLevel: Float = 0
    @Published public private(set) var outputLevel: Float = 0
    @Published public private(set) var elapsedSeconds: Int = 0
    @Published public private(set) var isGeneratingDebrief: Bool = false
    @Published public private(set) var noticeMessage: String?
    @Published public private(set) var lastEngineSource: String = "Texto · Gemini"

    // MARK: Acercamiento a encuentros de lugar
    /// Segundos que dura el acercamiento actual (3–6 s por defecto).
    @Published public private(set) var approachTotalSeconds: Int = 0
    /// Segundos restantes del contador visible en la vista de acercamiento.
    @Published public private(set) var approachRemainingSeconds: Int = 0
    /// Modo de entrada elegido para la conversación que se abrirá tras acercarse.
    @Published public private(set) var approachInputMode: ConversationInputMode = .voz

    // MARK: Historial y debrief
    @Published public private(set) var debriefPresentation: DebriefPresentation?
    @Published public private(set) var sessions: [ConversationSessionRecord] = []
    @Published public private(set) var stats: ConversationStats = .empty
    @Published public private(set) var memory: ArrianeMemory = .empty

    // MARK: Avatares
    @Published public private(set) var customAvatars: [AvatarProfile] = []
    @Published public private(set) var selectedAvatarID: String = AvatarCatalog.arrianeID

    // MARK: Lugares, cast efímero y contactos
    /// Lugares propios creados por el usuario (persistentes, sin cast efímero).
    @Published public private(set) var customLocations: [LocationDefinition] = []
    /// Contactos guardados: encuentros de lugar que consiguieron Instagram y se guardaron.
    @Published public private(set) var contacts: [ContactRecord] = []
    /// Lugar abierto en el lobby (nil si estamos en la vista principal).
    @Published public private(set) var currentLocation: LocationDefinition?
    /// Cast efímero de la visita actual. Vive en memoria; se regenera al entrar de nuevo.
    @Published public private(set) var currentCast: LocationCast?
    /// Contacto recién guardado al cerrar una sesión de encuentro (banner del debrief).
    @Published public private(set) var lastPromotedContact: ContactRecord?

    /// Avatares de serie (Ariane primero) y los creados por el usuario.
    public var avatars: [AvatarProfile] {
        AvatarCatalog.builtInAvatars + customAvatars
    }

    /// Todos los lugares disponibles: los cinco de serie y los creados por el usuario.
    public var allLocations: [LocationDefinition] {
        LocationCatalog.all + customLocations
    }

    /// Resuelve un lugar (de serie o propio) por su id.
    public func location(id: String) -> LocationDefinition? {
        allLocations.first { $0.id == id } ?? LocationCatalog.location(id: id)
    }

    /// Personajes propios asociados a un lugar (se muestran como cards dentro de él).
    public func residents(in locationID: String) -> [AvatarProfile] {
        customAvatars.filter { $0.locationID == locationID }
    }

    /// Texto breve de la tarjeta del lugar: aforo del cast o nº de personajes propios.
    public func locationHint(for location: LocationDefinition) -> String {
        if location.isCustom {
            let count = residents(in: location.id).count
            return count == 0 ? "Lugar propio" : "\(count) \(count == 1 ? "persona" : "personas")"
        }
        return location.castHint
    }

    /// Miembros del cast efímero de la visita actual (vacío si no hay lugar abierto).
    public var encounterAvatars: [AvatarProfile] {
        currentCast?.members ?? []
    }

    /// Perfiles de los contactos guardados, en orden de guardado.
    public var contactAvatars: [AvatarProfile] {
        contacts.map(\.avatar)
    }

    /// Todos los avatares resolubles ahora mismo: serie, custom, contactos y cast actual.
    private var knownAvatars: [AvatarProfile] {
        AvatarCatalog.builtInAvatars + customAvatars + contactAvatars + encounterAvatars
    }

    public var selectedAvatar: AvatarProfile {
        knownAvatars.first(where: { $0.id == selectedAvatarID }) ?? AvatarCatalog.defaultAvatar
    }

    /// Nombre visible del usuario para la barra superior y el drawer.
    /// Se toma del primer avatar que ya conoce el nombre (el usuario se presentó en
    /// alguna conversación); si todavía no se conoce, se usa el nombre por defecto.
    public var displayUserName: String {
        let candidates = AvatarCatalog.builtInAvatars + customAvatars + contactAvatars
        for avatar in candidates {
            if let name = store.loadMemory(avatarID: avatar.id).userName?.trimmingCharacters(in: .whitespacesAndNewlines),
               !name.isEmpty {
                return name.uppercased()
            }
        }
        return "DAN MARTIS"
    }

    /// Iniciales del usuario para el círculo de la barra superior (máx. 2 letras).
    public var userInitials: String {
        let words = displayUserName.split(separator: " ").prefix(2)
        let letters = words.compactMap { $0.first }
        return String(letters).uppercased()
    }

    /// True si el avatar activo es un encuentro efímero de lugar que aún no es contacto.
    public var isEphemeralEncounterSelected: Bool {
        guard let profile = knownAvatars.first(where: { $0.id == selectedAvatarID }) else { return false }
        return profile.origin == .locationEncounter && !contacts.contains(where: { $0.avatarID == profile.id })
    }

    public func contact(for avatarID: String) -> ContactRecord? {
        contacts.first { $0.avatarID == avatarID }
    }

    public func avatarProfile(id: String, snapshot: AvatarProfile? = nil) -> AvatarProfile? {
        AvatarDirectory.profile(
            id: id,
            custom: customAvatars,
            contacts: contacts,
            snapshots: [snapshot].compactMap { $0 } + encounterAvatars
        )
    }

    // MARK: Dependencias
    private let store: ConversationStore
    private let aiService: ArrianeAIService
    private let storage: GameStorageService
    private let engine: GeminiLiveConversationEngine
    private let speech: ArrianeSpeechPlayer
    private let speechDraftRecognizer: SpeechDraftRecognizer
    private let preferences: UserDefaults
    private let avatarStore: AvatarStore
    private let contactStore: ContactStore
    private let locationStore: LocationStore
    private let director = ConversationDirector()

    private var sessionToken = UUID()
    private var sessionStartedAt: Date?
    private var timerTask: Task<Void, Never>?
    private var connectTimeoutTask: Task<Void, Never>?
    private var approachTask: Task<Void, Never>?
    private var approachToken = UUID()
    private var awaitingArrianeTurn = false
    private var liveTurnRecovery = LiveTurnRecovery()
    private var pendingDictationRestartTask: Task<Void, Never>?
    private var resumeDictationWhenPossible = false
    private var dictationErrorRetries = 0

    private enum Keys {
        static let mode = "arriane_pref_mode"
        static let difficulty = "arriane_pref_difficulty"
        static let energy = "arriane_pref_energy"
        static let scenario = "arriane_pref_scenario"
        static let register = "arriane_pref_register"
        static let registerSchemaVersion = "arriane_pref_register_schema_version"
    }

    /// Versión 2: el registro por defecto pasa de España a Neutro latino (matiz chileno sutil).
    private static let currentRegisterSchemaVersion = 2

    public init(
        store: ConversationStore = .shared,
        aiService: ArrianeAIService = .shared,
        storage: GameStorageService = .shared,
        engine: GeminiLiveConversationEngine = GeminiLiveConversationEngine(),
        speech: ArrianeSpeechPlayer = ArrianeSpeechPlayer(),
        speechDraftRecognizer: SpeechDraftRecognizer? = nil,
        preferences: UserDefaults = .standard,
        avatarStore: AvatarStore = .shared,
        contactStore: ContactStore = .shared,
        locationStore: LocationStore = .shared
    ) {
        self.store = store
        self.aiService = aiService
        self.storage = storage
        self.engine = engine
        self.speech = speech
        self.speechDraftRecognizer = speechDraftRecognizer ?? SpeechDraftRecognizer()
        self.preferences = preferences
        self.avatarStore = avatarStore
        self.contactStore = contactStore
        self.locationStore = locationStore

        loadPreferences()
        customAvatars = avatarStore.loadCustomAvatars()
        customLocations = locationStore.loadCustomLocations()
        contacts = contactStore.loadContacts()
        let storedAvatarID = avatarStore.selectedAvatarID
        let availableIDs = Set(
            AvatarCatalog.builtInAvatars.map(\.id)
                + customAvatars.map(\.id)
                + contacts.map(\.avatarID)
        )
        selectedAvatarID = availableIDs.contains(storedAvatarID) ? storedAvatarID : AvatarCatalog.arrianeID
        avatarStore.selectedAvatarID = selectedAvatarID
        refreshHistory()
        configureEngine()
        configureSpeechDraftRecognizer()

        speech.onSpeakingChanged = { [weak self] speaking in
            Task { @MainActor [weak self] in
                guard let self, !self.isLiveVoiceActive else { return }
                self.isArrianeSpeaking = speaking
                if !speaking {
                    self.outputLevel = 0
                }
            }
        }
    }

    // MARK: - Preferencias e historial

    private func loadPreferences() {
        if let raw = preferences.string(forKey: Keys.mode), let saved = ConversationMode(rawValue: raw) {
            mode = saved
        }
        let storedDifficulty = preferences.integer(forKey: Keys.difficulty)
        if let saved = ConversationDifficulty(rawValue: storedDifficulty) {
            difficulty = saved
        }
        if let raw = preferences.string(forKey: Keys.energy), let saved = ArrianeEnergy(rawValue: raw) {
            energy = saved
        }
        if let raw = preferences.string(forKey: Keys.scenario), let saved = ConversationScenario(rawValue: raw) {
            scenario = saved
        }
        if let raw = preferences.string(forKey: Keys.register), let saved = ConversationRegister(rawValue: raw) {
            register = saved
        }
        // Migración única: las instalaciones que tenían guardado el antiguo registro por defecto
        // (España) pasan a Neutro latino. Si después se elige España manualmente, se respeta.
        let schemaVersion = preferences.integer(forKey: Keys.registerSchemaVersion)
        if schemaVersion < Self.currentRegisterSchemaVersion {
            if register == .espana {
                register = .neutroLatino
                GameLogger.conversation("🌎 Registro migrado de España a Neutro latino (matiz chileno sutil).")
            }
            preferences.set(Self.currentRegisterSchemaVersion, forKey: Keys.registerSchemaVersion)
        }
    }

    public func refreshHistory() {
        sessions = store.loadSessions(avatarID: selectedAvatarID)
        stats = store.stats(from: sessions)
        memory = store.loadMemory(avatarID: selectedAvatarID)
    }

    // MARK: - Avatares

    /// Cambia el avatar activo y recarga su historial, estadísticas y memoria.
    public func selectAvatar(id: String) {
        guard phase == .idle || phase == .debrief else { return }
        let available = knownAvatars
        guard available.contains(where: { $0.id == id }) else { return }
        guard id != selectedAvatarID else { return }
        selectedAvatarID = id
        // Solo se persiste entre lanzamientos lo que seguirá existiendo: serie, custom y contactos.
        // Los encuentros efímeros viven en memoria durante la visita.
        let persistable = AvatarCatalog.builtInAvatars.contains { $0.id == id }
            || customAvatars.contains { $0.id == id }
            || contacts.contains { $0.avatarID == id }
        if persistable {
            avatarStore.selectedAvatarID = id
        }
        if phase == .debrief {
            debriefPresentation = nil
            phase = .idle
        }
        refreshHistory()
        GameLogger.conversation("🧑‍🎤 Avatar activo: \(selectedAvatar.name) (\(id)).")
    }

    /// Crea un avatar nuevo al azar con nombre poco común y contexto propio.
    @discardableResult
    public func addRandomAvatar() -> AvatarProfile {
        let usedNames = Set(knownAvatars.map { $0.name.lowercased() })
        let profile = AvatarCatalog.randomProfile(excluding: usedNames)
        customAvatars = avatarStore.add(profile)
        selectAvatar(id: profile.id)
        return profile
    }

    @discardableResult
    public func addCustomAvatar(_ profile: AvatarProfile, locationID: String? = nil) -> AvatarProfile {
        var sanitized = profile
        if sanitized.age < 18 {
            sanitized = sanitized.withAge(18)
        }
        if let locationID, sanitized.locationID != locationID {
            sanitized = sanitized.withLocationID(locationID)
        }
        customAvatars = avatarStore.add(sanitized)
        selectAvatar(id: sanitized.id)
        return sanitized
    }

    public func deleteAvatar(id: String) {
        guard phase == .idle else { return }
        guard customAvatars.contains(where: { $0.id == id }) else { return }
        customAvatars = avatarStore.delete(id: id)
        if selectedAvatarID == id {
            selectedAvatarID = AvatarCatalog.arrianeID
            avatarStore.selectedAvatarID = selectedAvatarID
        }
        refreshHistory()
    }

    /// Crea y persiste un lugar propio para las conversaciones del usuario.
    @discardableResult
    public func addCustomLocation(
        name: String,
        tagline: String,
        iconName: String,
        accent: AvatarColor,
        accentSecondary: AvatarColor
    ) -> LocationDefinition {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTagline = tagline.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanIcon = iconName.trimmingCharacters(in: .whitespacesAndNewlines)
        let location = LocationCatalog.customLocation(
            name: cleanName.isEmpty ? "Mi lugar" : cleanName,
            tagline: cleanTagline.isEmpty ? "Un lugar propio para conversar." : cleanTagline,
            iconName: cleanIcon.isEmpty ? "mappin.and.ellipse" : cleanIcon,
            accent: accent,
            accentSecondary: accentSecondary
        )
        customLocations = locationStore.add(location)
        GameLogger.conversation("🏠 Lugar propio creado: \(location.name) (\(location.id)).")
        return location
    }

    /// Elimina un lugar propio del store (no se borran los avatares asociados).
    public func deleteCustomLocation(id: String) {
        guard phase == .idle else { return }
        guard customLocations.contains(where: { $0.id == id }) else { return }
        customLocations = locationStore.delete(id: id)
        if currentLocation?.id == id {
            currentLocation = nil
            currentCast = nil
        }
    }

    // MARK: - Lugares, cast efímero y contactos

    /// Entra en un lugar: genera un cast efímero nuevo (3–5 adultos) y lo muestra.
    /// Volver a entrar en el mismo lugar genera otro cast distinto.
    public func enterLocation(_ location: LocationDefinition) {
        guard phase == .idle else { return }
        if location.isCustom {
            // Los lugares propios no generan cast efímero: solo viven en ellos
            // los personajes que el usuario ha creado para ese lugar.
            currentLocation = location
            currentCast = LocationCast(locationID: location.id, members: [])
            lastPromotedContact = nil
            let count = residents(in: location.id).count
            GameLogger.conversation("📍 Entrando a \(location.name): lugar propio con \(count) personajes.")
            return
        }
        let previousCastNames = Set((currentCast?.members ?? []).map { $0.name.lowercased() })
        let excluded = Set(knownAvatars.map { $0.name.lowercased() }).union(previousCastNames)
        let cast = LocationAvatarGenerator.generateCast(
            for: location,
            visitID: UUID(),
            excludingNames: excluded
        )
        currentLocation = location
        currentCast = cast
        lastPromotedContact = nil
        GameLogger.conversation("📍 Entrando a \(location.name): cast de \(cast.members.count) personas.")
    }

    /// Sale del lugar: el cast efímero desaparece de memoria. Los encuentros que no
    /// se guardaron como contacto dejan de estar disponibles; los contactos se conservan.
    public func leaveLocation() {
        guard phase == .idle else { return }
        let wasEphemeral = isEphemeralEncounterSelected
        currentLocation = nil
        currentCast = nil
        lastPromotedContact = nil
        if wasEphemeral || !knownAvatars.contains(where: { $0.id == selectedAvatarID }) {
            selectedAvatarID = AvatarCatalog.arrianeID
            avatarStore.selectedAvatarID = AvatarCatalog.arrianeID
            refreshHistory()
        }
    }

    /// Minutos/segundos que dura el acercamiento a un encuentro (3–6 s).
    /// Se deriva del id del avatar para que sea estable dentro de la misma visita
    /// y varíe entre personas sin necesitar reloj ni azar externo.
    public static func approachDuration(for avatarID: String) -> Int {
        let hash = avatarID.unicodeScalars.reduce(0) { (($0 &* 31) &+ Int($1.value)) & 0x7fff_ffff }
        return 3 + (hash % 4)
    }

    /// Inicia el acercamiento a un miembro del cast actual: selecciona al avatar,
    /// muestra la vista de acercamiento con información superficial y un contador
    /// de 3–6 s, y al terminar abre la conversación normal (voz o texto).
    /// No evalúa ni guarda nada si se cancela.
    public func approachEncounter(
        avatarID: String,
        inputMode: ConversationInputMode? = nil,
        durationSeconds: Int? = nil
    ) {
        guard phase == .idle || phase == .debrief else { return }
        let isCastMember = encounterAvatars.contains { $0.id == avatarID }
        let isResident = currentLocation.map { location in
            residents(in: location.id).contains { $0.id == avatarID }
        } ?? false
        guard isCastMember || isResident else { return }
        if selectedAvatarID != avatarID {
            selectAvatar(id: avatarID)
        }
        guard selectedAvatarID == avatarID else { return }

        // Deja limpio cualquier resto de sesión o debrief antes de acercarse.
        debriefPresentation = nil
        messages = []
        liveUserDraft = ""
        liveArrianeDraft = ""
        isUserDictating = false
        awaitingArrianeTurn = false
        liveTurnRecovery.reset()
        isGeneratingDebrief = false
        isLiveVoiceActive = false
        isMuted = false
        isArrianeSpeaking = false
        isArrianeThinking = false
        inputLevel = 0
        outputLevel = 0
        elapsedSeconds = 0
        noticeMessage = nil

        let chosenMode = inputMode ?? self.inputMode
        self.inputMode = chosenMode
        approachInputMode = chosenMode
        let seconds = max(1, durationSeconds ?? Self.approachDuration(for: avatarID))
        approachTotalSeconds = seconds
        approachRemainingSeconds = seconds

        approachTask?.cancel()
        approachToken = UUID()
        let token = approachToken
        phase = .approaching
        GameLogger.conversation("🚶 Acercándose a \(selectedAvatar.name) en \(selectedAvatar.contextTitle) · \(seconds) s · modo=\(chosenMode == .voz ? "voz" : "texto")")

        approachTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, let self else { return }
                guard self.phase == .approaching, self.approachToken == token else { return }
                if self.approachRemainingSeconds > 1 {
                    self.approachRemainingSeconds -= 1
                } else {
                    self.completeApproach()
                    return
                }
            }
        }
    }

    /// Termina el acercamiento y abre la conversación normal con el modo elegido
    /// (el que se pasó al acercarse, o el indicado aquí si se elige otro).
    public func completeApproach(inputMode: ConversationInputMode? = nil) {
        guard phase == .approaching else { return }
        approachTask?.cancel()
        approachTask = nil
        approachToken = UUID()
        let mode = inputMode ?? approachInputMode
        approachRemainingSeconds = 0
        // `startSession` exige idle/debrief; el acercamiento es transitorio.
        phase = .idle
        startSession(inputMode: mode)
    }

    /// Cancela el acercamiento sin iniciar sesión, sin evaluar y sin guardar nada.
    /// El cast del lugar sigue disponible para volver a acercarse.
    public func cancelApproach() {
        guard phase == .approaching else { return }
        approachTask?.cancel()
        approachTask = nil
        approachToken = UUID()
        approachRemainingSeconds = 0
        phase = .idle
        GameLogger.conversation("↩️ Acercamiento a \(selectedAvatar.name) cancelado.")
    }

    /// Inicia una sesión con un miembro del cast actual (encuentro de lugar).
    public func startEncounter(avatarID: String, inputMode: ConversationInputMode? = nil) {
        guard phase == .idle || phase == .debrief else { return }
        if selectedAvatarID != avatarID {
            selectAvatar(id: avatarID)
        }
        guard selectedAvatarID == avatarID else { return }
        startSession(inputMode: inputMode ?? self.inputMode)
    }

    /// Inicia una sesión con un contacto guardado (continúa desde su memoria).
    public func startContactConversation(contactID: String, inputMode: ConversationInputMode? = nil) {
        guard contacts.contains(where: { $0.avatarID == contactID }) else { return }
        startEncounter(avatarID: contactID, inputMode: inputMode)
    }

    /// Elimina un contacto guardado. Si era el avatar activo, vuelve a Ariane.
    public func deleteContact(id: String) {
        guard phase == .idle else { return }
        contacts = contactStore.delete(id: id)
        if selectedAvatarID == id {
            selectedAvatarID = AvatarCatalog.arrianeID
            avatarStore.selectedAvatarID = AvatarCatalog.arrianeID
            refreshHistory()
        }
    }

    /// Si un encuentro de lugar consiguió su Instagram (la etapa avanzó más allá de
    /// Primer encuentro) y se está guardando la sesión, se promociona a contacto persistente.
    private func promoteEncounterIfNeeded(avatar: AvatarProfile, memory: ArrianeMemory) -> AvatarProfile {
        guard avatar.origin == .locationEncounter else { return avatar }
        let stage = memory.relationship?.stage ?? .primerEncuentro
        guard stage != .primerEncuentro else { return avatar }
        let promoted = avatar.promotedToContact()
        let saved = contactStore.save(avatar: promoted, locationID: avatar.locationID)
        contacts = contactStore.loadContacts()
        lastPromotedContact = saved
        // Si el encuentro promocionado era el avatar activo, ahora que es un
        // contacto persistente su selección también sobrevive entre lanzamientos.
        if selectedAvatarID == promoted.id {
            avatarStore.selectedAvatarID = promoted.id
        }
        if let cast = currentCast, cast.members.contains(where: { $0.id == promoted.id }) {
            let members = cast.members.map { $0.id == promoted.id ? promoted : $0 }
            currentCast = LocationCast(id: cast.id, locationID: cast.locationID, createdAt: cast.createdAt, members: members)
        }
        GameLogger.conversation("📸 \(promoted.name) se guardó como contacto (\(promoted.instagramHandle)).")
        return promoted
    }

    public func sessions(for avatarID: String) -> [ConversationSessionRecord] {
        store.loadSessions(avatarID: avatarID)
    }

    public func stats(for avatarID: String) -> ConversationStats {
        store.stats(from: sessions(for: avatarID))
    }

    public func memory(for avatarID: String) -> ArrianeMemory {
        store.loadMemory(avatarID: avatarID)
    }

    private func configureEngine() {
        engine.onEvent = { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleEngineEvent(event)
            }
        }
    }

    private func configureSpeechDraftRecognizer() {
        // El dictado usa el mismo AVAudioEngine que reproduce a Arriane: un solo motor
        // evita conflictos de formato/sesión y entrega buffers estables durante la frase.
        speechDraftRecognizer.externalCaptureStarter = { [weak self] handler in
            guard let self else { return false }
            return self.engine.startDraftCapture(handler)
        }
        speechDraftRecognizer.externalCaptureStopper = { [weak self] in
            self?.engine.stopDraftCapture()
        }
        speechDraftRecognizer.onTranscript = { [weak self] text in
            // Se acepta mientras la ronda siga abierta (incluido el resultado final que
            // llega después del silencio); cancelar o editar a mano cierra la ronda.
            guard let self, self.isLiveVoiceActive, self.phase == .active,
                  self.isUserDictating || self.speechDraftRecognizer.hasOpenSession else { return }
            let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if self.liveUserDraft != clean {
                self.liveUserDraft = clean
            }
        }
        speechDraftRecognizer.onListeningChanged = { [weak self] listening in
            guard let self else { return }
            // `isUserDictating` es el modo de dictado del turno (lo controla el
            // ViewModel); aquí solo se registra el estado real del micrófono.
            GameLogger.stt("🎙️ Dictado: micrófono=\(listening ? "escuchando" : "en pausa") · modo=\(self.isUserDictating ? "activo" : "apagado") · borrador=\(self.liveUserDraft.count) car.")
            if !listening {
                self.inputLevel = 0
            }
        }
        speechDraftRecognizer.onRoundClosed = { [weak self] reason, producedText in
            self?.handleDictationRoundClosed(reason: reason, producedText: producedText)
        }
        speechDraftRecognizer.onLevel = { [weak self] level in
            guard let self, self.isLiveVoiceActive, self.isUserDictating else { return }
            self.inputLevel = level
        }
        speechDraftRecognizer.onError = { [weak self] message in
            guard let self else { return }
            GameLogger.stt("⚠️ Dictado: aviso al usuario · \(message)")
            self.cancelPendingDictationRestart()
            self.resumeDictationWhenPossible = false
            self.dictationErrorRetries = 0
            self.isUserDictating = false
            self.inputLevel = 0
            self.noticeMessage = message
        }
    }

    // MARK: - Propiedades derivadas para la UI

    public var userTurnCount: Int {
        messages.filter { $0.speaker == .user }.count
    }

    /// True solo si el usuario ya confirmó y envió al menos un mensaje. Un borrador
    /// dictado o escrito sin enviar no cuenta como interacción ni se evalúa al salir.
    public var hasEvaluableInteraction: Bool {
        messages.contains {
            $0.speaker == .user &&
            !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    public var formattedElapsed: String {
        String(format: "%02d:%02d", elapsedSeconds / 60, elapsedSeconds % 60)
    }

    public var isSessionPresented: Bool {
        phase != .idle
    }

    public var isConnectingOrActive: Bool {
        phase == .connecting || phase == .active || phase == .ending
    }

    public var latestArrianeCaption: String {
        let draft = liveArrianeDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !draft.isEmpty { return draft }
        return messages.last(where: { $0.speaker == .arriane })?.text ?? ""
    }

    public var latestUserCaption: String {
        let draft = liveUserDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !draft.isEmpty { return draft }
        return messages.last(where: { $0.speaker == .user })?.text ?? ""
    }

    // MARK: - Historia por etapas

    /// Etapa actual de la historia con Arriane (primer encuentro por defecto).
    public var currentStoryStage: RelationshipStage {
        memory.relationship?.stage ?? .primerEncuentro
    }

    /// Perfil persistente actual; si aún no hay historia, uno nuevo desde cero.
    public var storyProfile: RelationshipProfile {
        memory.relationship ?? RelationshipProfile(avatarID: selectedAvatarID, stage: currentStoryStage)
    }

    /// Escena de apertura del nivel activo. En niveles activos el usuario habla primero.
    public var storyScene: StoryScene? {
        RelationshipMeterEngine.scene(stage: currentStoryStage, scenario: scenario, memory: memory, avatar: selectedAvatar)
    }

    /// Evaluación en vivo del objetivo de la etapa actual con los mensajes de esta
    /// sesión: avanza en cuanto Arriane acepta explícitamente el paso correcto.
    public var liveStageOutcome: StoryOutcome {
        RelationshipMeterEngine.storyOutcome(
            messages: messages,
            previousStage: currentStoryStage,
            avatarName: selectedAvatar.name
        )
    }

    /// Resultado de la etapa recién conseguida en la sesión activa, si ya cuenta.
    /// La UI lo usa para mostrar "ya lo conseguiste" y ofrecer terminar y evaluar.
    public var liveAchievedStoryOutcome: StoryOutcome? {
        RelationshipMeterEngine.liveAchievedOutcome(
            messages: messages,
            stage: currentStoryStage,
            sessionActive: phase == .active,
            avatarName: selectedAvatar.name
        )
    }

    // MARK: - Inicio de sesión

    public func startSession(inputMode: ConversationInputMode) {
        guard phase == .idle || phase == .debrief else { return }

        sessionToken = UUID()
        timerTask?.cancel()
        timerTask = nil
        connectTimeoutTask?.cancel()
        connectTimeoutTask = nil
        approachTask?.cancel()
        approachTask = nil
        approachToken = UUID()
        approachRemainingSeconds = 0
        engine.disconnect()
        speech.stop()
        cancelPendingDictationRestart()
        resumeDictationWhenPossible = false
        dictationErrorRetries = 0
        speechDraftRecognizer.cancel()

        messages = []
        liveUserDraft = ""
        liveArrianeDraft = ""
        isUserDictating = false
        awaitingArrianeTurn = false
        debriefPresentation = nil
        isGeneratingDebrief = false
        isLiveVoiceActive = false
        isMuted = false
        isArrianeSpeaking = false
        isArrianeThinking = false
        inputLevel = 0
        outputLevel = 0
        elapsedSeconds = 0
        noticeMessage = nil
        liveTurnRecovery.reset()
        lastEngineSource = inputMode == .voz ? "Voz · Gemini Live 1" : "Texto · Gemini"
        director.reset()

        self.inputMode = inputMode
        phase = .connecting
        sessionStartedAt = Date()
        startTimer()
        GameLogger.conversation("🚀 Nueva sesión con \(selectedAvatar.name) · modo=\(inputMode == .voz ? "voz" : "texto") · reto=\(mode.title) · dificultad=\(difficulty.shortTitle) · energía=\(energy.title) · escenario=\(scenario.title) · registro=\(register.title)")

        if inputMode == .voz {
            startVoiceSession()
        } else {
            beginTextSession(notice: nil)
        }
    }

    private func startVoiceSession() {
        let token = sessionToken

        connectTimeoutTask?.cancel()
        connectTimeoutTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 14_000_000_000)
            guard !Task.isCancelled, let self else { return }
            guard self.sessionToken == token, self.phase == .connecting, !self.isLiveVoiceActive else { return }
            self.beginTextSession(notice: "Gemini Live tardó demasiado en responder. Seguimos por texto.")
        }

        Task { [weak self] in
            let granted = await LiveAudioPermission.requestRecordPermission()
            guard let self else { return }
            guard self.sessionToken == token, self.phase == .connecting else { return }
            GameLogger.mic("🎙️ Permiso de micrófono: \(granted ? "concedido" : "denegado").")

            guard granted else {
                self.beginTextSession(notice: "Sin permiso de micrófono: hemos activado el modo texto.")
                return
            }

            let speechGranted = await SpeechDraftRecognizer.requestSpeechPermission()
            guard self.sessionToken == token, self.phase == .connecting else { return }
            GameLogger.stt("🎙️ Permiso de reconocimiento de voz: \(speechGranted ? "concedido" : "denegado").")
            guard speechGranted else {
                self.beginTextSession(notice: "Sin permiso de reconocimiento de voz: puedes escribir a \(selectedAvatar.name) en modo texto.")
                return
            }

            let apiKey = GeminiAIService.shared.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !apiKey.isEmpty else {
                GameLogger.live("🔑 Sin API key de Gemini: pasando a modo texto local.")
                self.beginTextSession(notice: "No hay clave de Gemini configurada: \(self.selectedAvatar.name) seguirá en modo texto local.")
                return
            }

            let config = GeminiLiveSetupConfig(
                apiKey: apiKey,
                mode: self.mode,
                difficulty: self.difficulty,
                energy: self.energy,
                scenario: self.scenario,
                register: self.register,
                memory: self.memory,
                avatar: self.selectedAvatar,
                languageCode: self.register.liveLanguageCode
            )
            // El micrófono no se transmite directo: se dicta a un borrador editable
            // y el usuario decide cuándo enviarlo con `sendUserDraft()`.
            self.engine.connect(config: config, streamMicrophone: false)
        }
    }

    /// Activa el modo texto (elegido o como fallback) y abre la conversación si aún está vacía.
    private func beginTextSession(notice: String?) {
        connectTimeoutTask?.cancel()
        connectTimeoutTask = nil
        engine.disconnect()
        cancelPendingDictationRestart()
        resumeDictationWhenPossible = false
        dictationErrorRetries = 0
        speechDraftRecognizer.cancel()
        isUserDictating = false
        awaitingArrianeTurn = false
        liveTurnRecovery.reset()
        liveUserDraft = ""

        GameLogger.conversation("💬 Sesión en modo texto activada. Aviso: \(notice ?? "ninguno")")
        isLiveVoiceActive = false
        inputMode = .texto
        phase = .active
        noticeMessage = notice
        if lastEngineSource.hasPrefix("Voz") {
            lastEngineSource = "Texto · Gemini"
        }

        if messages.isEmpty && !ArrianePersona.userSpeaksFirst(memory: memory) {
            let opening = ArrianePersona.openingLine(
                mode: mode,
                difficulty: difficulty,
                memory: memory,
                energy: energy,
                scenario: scenario,
                register: register,
                avatar: selectedAvatar
            )
            appendArriane(opening)
            speakIfNeeded(opening)
        }
    }

    // MARK: - Envío de texto

    /// Edita manualmente el borrador del composer (voz o texto) sin enviarlo.
    /// Si había una ronda de dictado abierta, se cierra para no pisar lo que escribes.
    public func updateUserDraft(_ text: String) {
        guard phase == .active else { return }
        // Si el texto recibido coincide con el borrador dictado, es un eco del binding
        // y no una edición manual: no debe tocar la ronda de dictado.
        let isDictationEcho = text == liveUserDraft
        guard !isDictationEcho else { return }
        if liveUserDraft != text {
            liveUserDraft = text
        }
        if isUserDictating {
            // Edición manual con dictado activo: se cancela la ronda en curso para que
            // los parciales pendientes no pisen lo editado/borrado y se reanuda sola
            // en cuanto el usuario deja de escribir, conservando el texto actual como base.
            if speechDraftRecognizer.isListening || speechDraftRecognizer.hasOpenSession {
                GameLogger.stt("✏️ Edición manual del borrador: se pausa la ronda de dictado (se reanudará con el texto editado).")
                speechDraftRecognizer.cancel()
                inputLevel = 0
            }
            scheduleDictationRestart(after: 0.55)
        } else if speechDraftRecognizer.isListening || speechDraftRecognizer.hasOpenSession {
            GameLogger.stt("✏️ Edición manual del borrador: se cierra la ronda de dictado.")
            speechDraftRecognizer.cancel()
            inputLevel = 0
        }
    }

    /// Envía el borrador actual: solo en este momento se agrega a la conversación.
    public func sendUserDraft() {
        let clean = liveUserDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        sendText(clean)
    }

    public func sendText(_ text: String) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, phase == .active else { return }
        noticeMessage = nil

        if isLiveVoiceActive {
            stopDictation(clearDraft: true)
            // Si Arriane seguía hablando, se interrumpe para que escuche el mensaje confirmado.
            if isArrianeSpeaking || !liveArrianeDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                engine.interruptPlayback()
                flushArrianeDraft(isInterrupted: true)
                isArrianeSpeaking = false
                outputLevel = 0
            }
            liveTurnRecovery.registerUserTurn()
            awaitingArrianeTurn = true
            isArrianeThinking = true
            messages.append(ConversationMessage(speaker: .user, text: clean))
            injectDirectorNoteIfNeeded()
            engine.sendText(clean)
            return
        }

        guard !isArrianeThinking else { return }
        stopDictation(clearDraft: true)
        liveUserDraft = ""
        speech.stop()
        isArrianeSpeaking = false
        messages.append(ConversationMessage(speaker: .user, text: clean))
        isArrianeThinking = true

        let token = sessionToken
        let history = messages
        let capturedMode = mode
        let capturedDifficulty = difficulty
        let capturedEnergy = energy
        let capturedScenario = scenario
        let capturedRegister = register
        let capturedMemory = memory
        let capturedAvatar = selectedAvatar
        let capturedStage = capturedMemory.relationship?.stage ?? .primerEncuentro
        let combinedNote = director.turnNote(
            messages: history,
            mode: capturedMode,
            difficulty: capturedDifficulty,
            stage: capturedStage,
            energy: capturedEnergy,
            previous: capturedMemory.relationship
        ) ?? ""

        Task { [weak self] in
            guard let self else { return }
            var reply: String
            var source = "Texto · Gemini"
            do {
                reply = try await self.aiService.reply(
                    to: history,
                    mode: capturedMode,
                    difficulty: capturedDifficulty,
                    memory: capturedMemory,
                    energy: capturedEnergy,
                    scenario: capturedScenario,
                    register: capturedRegister,
                    directorNote: combinedNote,
                    avatar: capturedAvatar
                )
            } catch {
                reply = ArrianeLocalBrain.reply(
                    history: history,
                    mode: capturedMode,
                    difficulty: capturedDifficulty,
                    memory: capturedMemory,
                    directorNote: combinedNote.isEmpty ? nil : combinedNote,
                    avatar: capturedAvatar
                )
                source = "Texto · local"
            }

            guard self.sessionToken == token, self.phase == .active, !self.isLiveVoiceActive else { return }
            self.isArrianeThinking = false
            self.lastEngineSource = source
            self.appendArriane(reply)
            self.speakIfNeeded(reply)
        }
    }

    // MARK: - Controles durante la sesión

    public func toggleMute() {
        guard phase == .active else { return }
        isMuted.toggle()
        if isLiveVoiceActive {
            engine.setMuted(isMuted)
            if isMuted {
                stopDictation(clearDraft: false, keepResumeIntent: true)
                inputLevel = 0
            } else {
                maybeStartDictationIfReady()
            }
        } else if isMuted {
            speech.stop()
            isArrianeSpeaking = false
            outputLevel = 0
        }
    }

    // MARK: - Dictado a borrador editable

    /// Empieza a escuchar y transcribir en vivo al borrador. El texto no se envía.
    public func startDictation() {
        guard isLiveVoiceActive, phase == .active, !isUserDictating else { return }
        guard !isArrianeSpeaking, !isArrianeThinking else { return }
        if isMuted {
            isMuted = false
            engine.setMuted(false)
        }
        noticeMessage = nil
        awaitingArrianeTurn = false
        cancelPendingDictationRestart()
        dictationErrorRetries = 0
        resumeDictationWhenPossible = false
        isUserDictating = true
        GameLogger.stt("🎙️ Iniciando dictado local · registro=\(register.title) · locales=\(register.speechLocaleIdentifiers.joined(separator: ",")) · borrador previo=\(liveUserDraft.count) car.")
        startRecognizerRoundIfPossible(logPrefix: "inicio manual")
    }

    /// Detiene el dictado y deja la transcripción en el campo de texto para editarla.
    public func stopDictation() {
        guard isUserDictating || speechDraftRecognizer.isListening || speechDraftRecognizer.hasOpenSession else { return }
        GameLogger.stt("⏹️ Dictado detenido manualmente.")
        stopDictation(clearDraft: false, keepResumeIntent: false)
    }

    private func cancelPendingDictationRestart() {
        pendingDictationRestartTask?.cancel()
        pendingDictationRestartTask = nil
    }

    /// Reinicia el dictado tras una pausa breve (p. ej. mientras el usuario edita
    /// el borrador a mano). Cada tecla cancela y reprograma esta tarea.
    private func scheduleDictationRestart(after delay: TimeInterval) {
        cancelPendingDictationRestart()
        let token = sessionToken
        pendingDictationRestartTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled, let self, self.sessionToken == token else { return }
            self.pendingDictationRestartTask = nil
            guard self.isUserDictating else { return }
            GameLogger.stt("▶️ [dictado] Reanudando escucha tras la edición · borrador base=\(self.liveUserDraft.count) car.")
            self.startRecognizerRoundIfPossible(logPrefix: "reanudación tras edición")
        }
    }

    private func stopDictation(clearDraft: Bool, keepResumeIntent: Bool = false) {
        cancelPendingDictationRestart()
        if keepResumeIntent {
            if isUserDictating { resumeDictationWhenPossible = true }
        } else {
            resumeDictationWhenPossible = false
        }
        if clearDraft {
            speechDraftRecognizer.cancel()
        } else if speechDraftRecognizer.isListening || speechDraftRecognizer.hasOpenSession || isUserDictating {
            speechDraftRecognizer.finishListening()
        }
        isUserDictating = false
        inputLevel = 0
        if clearDraft {
            liveUserDraft = ""
            dictationErrorRetries = 0
        }
    }

    /// Condiciones para que el micrófono local escuche sin pisar a Arriane.
    private func canRunDictationRound() -> Bool {
        guard isLiveVoiceActive, phase == .active, inputMode == .voz else { return false }
        guard !isMuted, !awaitingArrianeTurn else { return false }
        guard !isArrianeSpeaking, !isArrianeThinking else { return false }
        return liveArrianeDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func startRecognizerRoundIfPossible(logPrefix: String) {
        guard isUserDictating, canRunDictationRound() else { return }
        guard !speechDraftRecognizer.isListening else { return }
        // Si aún se está cerrando la ronda anterior, `onRoundClosed` reintentará.
        guard !speechDraftRecognizer.hasOpenSession else { return }
        GameLogger.stt("🎙️ [\(logPrefix)] Arrancando micrófono de dictado · borrador base=\(liveUserDraft.count) car.")
        speechDraftRecognizer.start(
            localeIdentifiers: register.speechLocaleIdentifiers,
            existingText: liveUserDraft
        )
    }

    /// Se llama cuando una ronda del reconocedor se cerró de verdad (final, timeout
    /// o error). Si el dictado sigue activo, encadena otra ronda para no perder
    /// lo que el usuario siga hablando; ante errores transitorios reintenta con límite.
    private func handleDictationRoundClosed(reason: String, producedText: Bool) {
        guard isLiveVoiceActive, phase == .active, isUserDictating else { return }
        if reason == "error" {
            if producedText {
                dictationErrorRetries = 0
            } else {
                dictationErrorRetries += 1
            }
            if dictationErrorRetries >= 4 {
                GameLogger.stt("❌ [dictado] Cuatro errores seguidos sin texto: se detiene la escucha automática.")
                dictationErrorRetries = 0
                cancelPendingDictationRestart()
                isUserDictating = false
                inputLevel = 0
                noticeMessage = "No se pudo transcribir bien. Toca el micrófono para intentar de nuevo o escribe tu mensaje."
                return
            }
            GameLogger.stt("🔁 [dictado] Error del reconocedor (\(producedText ? "con texto" : "sin texto")); reintento \(dictationErrorRetries)/3 en breve.")
            let token = sessionToken
            let delay: TimeInterval = producedText ? 0.4 : 0.65
            cancelPendingDictationRestart()
            pendingDictationRestartTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                guard !Task.isCancelled, let self, self.sessionToken == token else { return }
                self.pendingDictationRestartTask = nil
                self.startRecognizerRoundIfPossible(logPrefix: "reintento tras error")
            }
            return
        }
        dictationErrorRetries = 0
        GameLogger.stt("🔁 [dictado] Ronda cerrada (\(reason)) con dictado activo: se encadena una ronda nueva.")
        startRecognizerRoundIfPossible(logPrefix: "ronda encadenada (\(reason))")
    }

    private func maybeStartDictationIfReady() {
        guard isLiveVoiceActive, phase == .active, inputMode == .voz else { return }
        guard !isMuted, !awaitingArrianeTurn else { return }
        guard !isArrianeSpeaking, !isArrianeThinking else { return }
        guard liveArrianeDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let draftEmpty = liveUserDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard draftEmpty || resumeDictationWhenPossible else { return }
        resumeDictationWhenPossible = false
        cancelPendingDictationRestart()
        if !isUserDictating {
            isUserDictating = true
            dictationErrorRetries = 0
            GameLogger.stt("🎙️ Dictado automático activado (turno del usuario).")
        }
        startRecognizerRoundIfPossible(logPrefix: "turno del usuario")
    }

    /// Interrumpe a Arriane (voz o TTS del modo texto) sin esperar a que termine su turno.
    public func interruptArriane() {
        guard phase == .active else { return }
        if isLiveVoiceActive {
            engine.interruptPlayback()
        } else {
            speech.stop()
            isArrianeSpeaking = false
            outputLevel = 0
            if !liveArrianeDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                flushArrianeDraft(isInterrupted: true)
            }
        }
    }

    /// Pide a Arriane más chispa: en voz inyecta una nota al Director Oculto; en texto lanza un reto local inmediato.
    public func requestChallenge() {
        guard phase == .active else { return }
        if isLiveVoiceActive {
            let note = "[RETO SOLICITADO POR EL USUARIO · NO LO MENCIONES] El usuario pide más chispa. En tu próxima respuesta lanza un reto de congruencia breve, natural y distinto a los anteriores, sin anunciarlo como prueba."
            engine.sendContextNote(note)
        } else {
            guard !isArrianeThinking else { return }
            let reply = ArrianeLocalBrain.reply(
                history: messages,
                mode: mode,
                difficulty: difficulty,
                memory: memory,
                directorNote: "lanza un reto de congruencia",
                avatar: selectedAvatar
            )
            appendArriane(reply)
            speakIfNeeded(reply)
        }
    }

    // MARK: - Fin de sesión y debrief

    /// Salir sin evaluación: si el usuario no envió ningún mensaje (un borrador sin
    /// confirmar no cuenta), se descarta la sesión sin debrief, sin guardar historial,
    /// sin tocar memoria/XP. Devuelve `true` si se descartó así.
    @discardableResult
    public func cancelSessionIfNoInteraction() -> Bool {
        guard phase == .active || phase == .connecting else { return false }
        guard !hasEvaluableInteraction else { return false }
        discardSessionWithoutEvaluation(logReason: "sin interacción")
        return true
    }

    /// Cierra la sesión activa descartándola sin evaluar (confirmación de la X),
    /// aunque haya habido interacción: no genera debrief, no guarda historial,
    /// no otorga XP ni modifica memoria o etapa. Devuelve `true` si descartó la sesión.
    @discardableResult
    public func discardSessionWithoutEvaluating() -> Bool {
        guard phase == .active || phase == .connecting else { return false }
        guard !isGeneratingDebrief else { return false }
        discardSessionWithoutEvaluation(logReason: "cerrada sin evaluar con confirmación")
        return true
    }

    private func discardSessionWithoutEvaluation(logReason: String) {
        sessionToken = UUID()
        connectTimeoutTask?.cancel()
        connectTimeoutTask = nil
        stopTimer()
        engine.disconnect()
        speech.stop()
        cancelPendingDictationRestart()
        resumeDictationWhenPossible = false
        dictationErrorRetries = 0
        speechDraftRecognizer.cancel()

        messages = []
        liveUserDraft = ""
        liveArrianeDraft = ""
        isUserDictating = false
        awaitingArrianeTurn = false
        debriefPresentation = nil
        isGeneratingDebrief = false
        isLiveVoiceActive = false
        isArrianeSpeaking = false
        isArrianeThinking = false
        inputLevel = 0
        outputLevel = 0
        elapsedSeconds = 0
        noticeMessage = nil
        liveTurnRecovery.reset()
        phase = .idle
        GameLogger.conversation("🚪 Sesión cerrada sin evaluación (\(logReason)): no se evalúa, no se guarda ni otorga XP.")
    }

    public func finishSession() {
        guard phase == .active || phase == .connecting else { return }
        guard !isGeneratingDebrief else { return }

        // Sin ningún mensaje confirmado del usuario no hay nada que evaluar ni guardar.
        if !hasEvaluableInteraction {
            discardSessionWithoutEvaluation(logReason: "sin interacción")
            return
        }

        connectTimeoutTask?.cancel()
        connectTimeoutTask = nil
        // Un borrador dictado o escrito pero no confirmado nunca se envía solo al salir.
        cancelPendingDictationRestart()
        resumeDictationWhenPossible = false
        dictationErrorRetries = 0
        speechDraftRecognizer.cancel()
        isUserDictating = false
        liveUserDraft = ""
        // Si queda un borrador de Arriane sin `turnComplete`, la sesión se cortó a mitad de
        // su turno: se guarda como interrumpido para no evaluar una pregunta incompleta.
        flushArrianeDraft(isInterrupted: true)

        phase = .ending
        stopTimer()
        engine.disconnect()
        speech.stop()
        isArrianeSpeaking = false
        isArrianeThinking = false
        isLiveVoiceActive = false
        awaitingArrianeTurn = false
        liveTurnRecovery.reset()
        inputLevel = 0
        outputLevel = 0
        isGeneratingDebrief = true

        let token = sessionToken
        let capturedMessages = messages
        let capturedMode = mode
        let capturedDifficulty = difficulty
        let capturedMemory = memory
        let capturedAvatar = selectedAvatar
        let duration = max(1, Date().timeIntervalSince(sessionStartedAt ?? Date()))
        let source = lastEngineSource
        let sanitizedCount = ConversationTranscriptSanitizer.sanitizedForEvaluation(capturedMessages).count
        GameLogger.conversation("🏁 Sesión finalizada · \(capturedMessages.count) mensajes (\(sanitizedCount) tras limpiar interrupciones/ecos) · \(Int(duration)) s · motor=\(source)")
        GameLogger.debrief("📊 Iniciando debrief · mensajes crudos=\(capturedMessages.count) · evaluables=\(sanitizedCount)")

        Task { [weak self] in
            guard let self else { return }
            let debrief = await self.aiService.generateDebrief(
                messages: capturedMessages,
                mode: capturedMode,
                difficulty: capturedDifficulty,
                durationSeconds: duration,
                memory: capturedMemory,
                avatar: capturedAvatar,
                goodOpeners: self.store.openerLibrary.exampleOpeners()
            )
            guard self.sessionToken == token else { return }

            let xp = Self.xpForSession(messages: capturedMessages, debrief: debrief, durationSeconds: duration)
            let keepsSnapshot = capturedAvatar.origin == .locationEncounter || capturedAvatar.origin == .contact
            var record = ConversationSessionRecord(
                mode: capturedMode,
                difficulty: capturedDifficulty,
                durationSeconds: duration,
                messages: capturedMessages,
                debrief: debrief,
                engineSource: source,
                xpEarned: xp,
                arcID: capturedMemory.relationship?.arcID,
                avatarID: capturedAvatar.id,
                avatarSnapshot: keepsSnapshot ? capturedAvatar : nil,
                locationID: keepsSnapshot ? capturedAvatar.locationID : nil
            )

            self.store.saveSession(record)
            let updatedMemory = self.store.updateMemory(with: record)
            self.memory = updatedMemory
            // Regla de oro: si el encuentro de lugar consiguió su Instagram y se
            // guarda la sesión, se promociona a contacto persistente.
            let savedAvatar = self.promoteEncounterIfNeeded(avatar: capturedAvatar, memory: updatedMemory)
            if savedAvatar != capturedAvatar {
                record = ConversationSessionRecord(
                    id: record.id,
                    date: record.date,
                    mode: record.mode,
                    difficulty: record.difficulty,
                    durationSeconds: record.durationSeconds,
                    messages: record.messages,
                    debrief: record.debrief,
                    engineSource: record.engineSource,
                    xpEarned: record.xpEarned,
                    arcID: record.arcID,
                    avatarID: record.avatarID,
                    avatarSnapshot: savedAvatar,
                    locationID: savedAvatar.locationID
                )
                self.store.saveSession(record)
            }
            if xp > 0 {
                self.storage.saveTotalXP(self.storage.loadTotalXP() + xp)
                if record.userTurnCount > 0 {
                    self.storage.recordCompletedRoundToday(
                        passed: debrief.scoreOutOf100 >= 60,
                        concept: "Conversación con \(self.selectedAvatar.name)"
                    )
                }
            }
            self.sessions = self.store.loadSessions(avatarID: self.selectedAvatarID)
            self.stats = self.store.stats(from: self.sessions)
            self.isGeneratingDebrief = false
            self.debriefPresentation = DebriefPresentation(record: record)
            self.phase = .debrief
            GameLogger.debrief("✅ Debrief listo · nota=\(debrief.scoreOutOf100)/100 · retos=\(debrief.tests.count) · XP=\(xp) · generadoPorIA=\(debrief.generatedByAI)")
        }
    }

    public func closeDebrief() {
        guard phase == .debrief else { return }
        sessionToken = UUID()
        cancelPendingDictationRestart()
        resumeDictationWhenPossible = false
        dictationErrorRetries = 0
        debriefPresentation = nil
        messages = []
        liveUserDraft = ""
        liveArrianeDraft = ""
        isUserDictating = false
        awaitingArrianeTurn = false
        isLiveVoiceActive = false
        isArrianeSpeaking = false
        isArrianeThinking = false
        noticeMessage = nil
        elapsedSeconds = 0
        isGeneratingDebrief = false
        liveTurnRecovery.reset()
        lastPromotedContact = nil
        phase = .idle
        refreshHistory()
    }

    /// Continuar historia: mantiene memoria, etapa y medidores; abre una nueva
    /// conversación desde donde quedaron.
    public func restartSession() {
        let preferredInput = inputMode
        closeDebrief()
        startSession(inputMode: preferredInput)
    }

    /// Empezar de cero: borra sesiones, estadísticas, memoria y medidores de
    /// Arriane, crea una historia nueva y abre una sesión desde Primer encuentro.
    public func restartFreshStory() {
        let preferredInput = inputMode
        applyFreshStoryReset()
        if phase == .debrief { phase = .idle }
        startSession(inputMode: preferredInput)
    }

    /// Reinicia la historia desde el lobby sin iniciar sesión todavía.
    public func resetStoryFromLobby() {
        guard phase == .idle else { return }
        applyFreshStoryReset()
    }

    /// Reset total desde la barra superior: deja Conversación como recién instalada.
    /// Borra sesiones, estadísticas, memoria, medidores y relación de TODOS los avatares
    /// (de serie y personalizados), vuelve a seleccionar a Ariane, restaura las
    /// preferencias por defecto y limpia cualquier resto de sesión en memoria.
    /// Los avatares personalizados se conservan como personajes, pero sin interacción.
    public func resetEverythingForNewStart() {
        engine.disconnect()
        speech.stop()
        cancelPendingDictationRestart()
        resumeDictationWhenPossible = false
        dictationErrorRetries = 0
        speechDraftRecognizer.cancel()
        stopTimer()
        approachTask?.cancel()
        approachTask = nil
        approachToken = UUID()
        approachRemainingSeconds = 0
        approachTotalSeconds = 0
        approachInputMode = .voz
        sessionToken = UUID()
        sessionStartedAt = nil

        store.clearAll()
        contactStore.clear()
        contacts = []
        currentLocation = nil
        currentCast = nil
        lastPromotedContact = nil
        avatarStore.selectedAvatarID = AvatarCatalog.arrianeID
        selectedAvatarID = AvatarCatalog.arrianeID
        customAvatars = avatarStore.loadCustomAvatars()
        // Los lugares y avatares propios son contenido del usuario: se conservan
        // (sin sesiones ni memoria) para que sus personajes sigan teniendo lugar.
        customLocations = locationStore.loadCustomLocations()

        // Preferencias por defecto de una instalación nueva.
        mode = .libre
        difficulty = .calida
        energy = .calidaJuguetona
        scenario = .temaLibre
        register = .neutroLatino
        preferences.set(Self.currentRegisterSchemaVersion, forKey: Keys.registerSchemaVersion)

        // Estado en memoria a 0.
        phase = .idle
        inputMode = .voz
        debriefPresentation = nil
        messages = []
        liveUserDraft = ""
        liveArrianeDraft = ""
        isUserDictating = false
        awaitingArrianeTurn = false
        liveTurnRecovery.reset()
        elapsedSeconds = 0
        noticeMessage = nil
        isGeneratingDebrief = false
        isArrianeThinking = false
        isArrianeSpeaking = false
        isLiveVoiceActive = false
        isMuted = false
        inputLevel = 0
        outputLevel = 0
        lastEngineSource = "Texto · Gemini"
        refreshHistory()
        GameLogger.conversation("🧹 Reset total de Conversación: sesiones, memoria, medidores y preferencias a 0. Avatar activo: Ariane.")
    }

    /// Deja la vista de conversación completamente a 0: historial y estadísticas
    /// borrados, memoria vacía, medidores en 0 y sin restos de la sesión anterior.
    /// Resta del XP global solo el XP ganado en las charlas con Arriane borradas.
    private func applyFreshStoryReset() {
        let removedSessions = store.loadSessions(avatarID: selectedAvatarID)
        let removedXP = removedSessions.reduce(0) { $0 + $1.xpEarned }
        if removedXP > 0 {
            storage.saveTotalXP(max(0, storage.loadTotalXP() - removedXP))
        }
        _ = store.resetStory(avatarID: selectedAvatarID)

        cancelPendingDictationRestart()
        resumeDictationWhenPossible = false
        dictationErrorRetries = 0
        speechDraftRecognizer.cancel()
        debriefPresentation = nil
        messages = []
        liveUserDraft = ""
        liveArrianeDraft = ""
        isUserDictating = false
        awaitingArrianeTurn = false
        liveTurnRecovery.reset()
        elapsedSeconds = 0
        noticeMessage = nil
        isGeneratingDebrief = false
        isArrianeThinking = false
        isArrianeSpeaking = false
        isLiveVoiceActive = false
        isMuted = false
        inputLevel = 0
        outputLevel = 0
        lastEngineSource = inputMode == .voz ? "Voz · Gemini Live 1" : "Texto · Gemini"
        refreshHistory()
    }

    public func openDebrief(for record: ConversationSessionRecord) {
        guard phase == .idle else { return }
        debriefPresentation = DebriefPresentation(record: record)
        phase = .debrief
    }

    /// Reintenta el debrief con la IA cuando el informe se generó con el evaluador local
    /// (por un fallo puntual de red, cuota o formato). Conserva la sesión y recalcula XP.
    public func retryAIDebrief() {
        guard phase == .debrief,
              !isGeneratingDebrief,
              let presentation = debriefPresentation,
              !presentation.debrief.generatedByAI else { return }

        isGeneratingDebrief = true
        let transcript = presentation.transcript
        let sessionMode = presentation.mode
        let sessionDifficulty = presentation.difficulty
        let duration = presentation.durationSeconds
        let recordID = presentation.id
        let sessionAvatar = avatarProfile(id: presentation.avatarID, snapshot: presentation.avatarSnapshot)
            ?? AvatarCatalog.defaultAvatar
        // Reconstruye la etapa previa a la sesión para que el reintento no evalúe
        // el avance sobre una etapa ya actualizada ni duplique intentos.
        var memorySnapshot = store.loadMemory(avatarID: sessionAvatar.id)
        let stageBefore = presentation.debrief.storyOutcome?.stageBefore
            ?? presentation.debrief.relationship?.stage
            ?? .primerEncuentro
        if var relation = memorySnapshot.relationship {
            relation.stage = stageBefore
            memorySnapshot.relationship = relation
        } else {
            memorySnapshot.relationship = RelationshipProfile(avatarID: sessionAvatar.id, stage: stageBefore)
        }

        Task { [weak self] in
            guard let self else { return }
            let debrief = await self.aiService.generateDebrief(
                messages: transcript,
                mode: sessionMode,
                difficulty: sessionDifficulty,
                durationSeconds: duration,
                memory: memorySnapshot,
                avatar: sessionAvatar,
                goodOpeners: self.store.openerLibrary.exampleOpeners()
            )
            self.isGeneratingDebrief = false

            guard debrief.generatedByAI else {
                // Conserva el informe local, pero actualiza el motivo visible del respaldo
                // para que el usuario sepa si fue cuota, timeout o JSON inválido.
                if let record = self.store.loadSessions().first(where: { $0.id == recordID }) {
                    let failed = ConversationSessionRecord(
                        id: record.id,
                        date: record.date,
                        mode: record.mode,
                        difficulty: record.difficulty,
                        durationSeconds: record.durationSeconds,
                        messages: record.messages,
                        debrief: debrief,
                        engineSource: record.engineSource,
                        xpEarned: record.xpEarned,
                        arcID: record.arcID,
                        avatarID: record.avatarID,
                        avatarSnapshot: record.avatarSnapshot,
                        locationID: record.locationID
                    )
                    self.store.saveSession(failed)
                    self.debriefPresentation = DebriefPresentation(record: failed)
                }
                self.noticeMessage = debrief.analysisNotice ?? "La IA no está disponible ahora mismo. Se mantiene el análisis local."
                GameLogger.debrief("⚠️ Reintento de debrief IA sin éxito; se conserva el informe local.")
                return
            }
            guard let record = self.store.loadSessions().first(where: { $0.id == recordID }) else { return }

            let newXP = Self.xpForSession(messages: transcript, debrief: debrief, durationSeconds: duration)
            let updated = ConversationSessionRecord(
                id: record.id,
                date: record.date,
                mode: record.mode,
                difficulty: record.difficulty,
                durationSeconds: record.durationSeconds,
                messages: record.messages,
                debrief: debrief,
                engineSource: record.engineSource,
                xpEarned: newXP,
                arcID: record.arcID,
                avatarID: record.avatarID,
                avatarSnapshot: record.avatarSnapshot,
                locationID: record.locationID
            )
            self.store.saveSession(updated)
            self.memory = self.store.syncRelationship(with: updated)
            let delta = newXP - record.xpEarned
            if delta != 0 {
                self.storage.saveTotalXP(max(0, self.storage.loadTotalXP() + delta))
            }
            self.sessions = self.store.loadSessions(avatarID: self.selectedAvatarID)
            self.stats = self.store.stats(from: self.sessions)
            self.debriefPresentation = DebriefPresentation(record: updated)
            GameLogger.debrief("✅ Debrief IA recuperado · nota=\(debrief.scoreOutOf100)/100 · XP=\(newXP)")
        }
    }

    public func deleteSession(id: UUID) {
        guard phase == .idle || phase == .debrief else { return }
        store.deleteSession(id: id)
        if debriefPresentation?.id == id {
            debriefPresentation = nil
            if phase == .debrief { phase = .idle }
        }
        refreshHistory()
    }

    public func clearHistory() {
        guard phase == .idle || phase == .debrief else { return }
        store.clearAll()
        debriefPresentation = nil
        if phase == .debrief { phase = .idle }
        refreshHistory()
    }

    // MARK: - Eventos del motor Live

    /// Deja la sesión en estado de voz Live silenciada sin abrir conexión ni micrófono.
    /// Punto de entrada interno para probar los eventos del motor sin red ni permisos.
    func activateMutedLiveVoiceForTesting() {
        connectTimeoutTask?.cancel()
        connectTimeoutTask = nil
        phase = .active
        isLiveVoiceActive = true
        inputMode = .voz
        isMuted = true
        lastEngineSource = "Voz · Gemini Live 1"
    }

    func handleEngineEvent(_ event: GeminiLiveEvent) {
        switch event {
        case .setupComplete:
            guard phase == .connecting else { return }
            connectTimeoutTask?.cancel()
            connectTimeoutTask = nil
            isLiveVoiceActive = true
            phase = .active
            lastEngineSource = "Voz · Gemini Live 1"
            noticeMessage = nil
            GameLogger.conversation("✅ Gemini Live conectado: sesión de voz activa (borrador editable).")
            maybeStartDictationIfReady()

        case .inputTranscription(let text):
            guard isLiveVoiceActive else { return }
            // Con captura local el servidor no transcribe al usuario; si llegara algo,
            // solo se muestra en el borrador sin enviarlo.
            let merged = TranscriptionMerger.merge(existing: liveUserDraft, incoming: text)
            if merged != liveUserDraft {
                liveUserDraft = merged
            }
            GameLogger.stt("📝 Borrador usuario fusionado (\(liveUserDraft.count) car.): \(liveUserDraft)")

        case .lateInputTranscription(let text):
            guard isLiveVoiceActive else { return }
            let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { return }
            if !liveUserDraft.isEmpty {
                liveUserDraft = TranscriptionMerger.merge(existing: liveUserDraft, incoming: clean)
            } else if let last = messages.last, last.speaker == .user {
                let merged = TranscriptionMerger.merge(existing: last.text, incoming: clean)
                if merged != last.text {
                    messages[messages.count - 1] = ConversationMessage(
                        id: last.id,
                        speaker: .user,
                        text: merged,
                        date: last.date,
                        isInterrupted: last.isInterrupted
                    )
                    GameLogger.stt("📝 Turno de usuario completado tardíamente: \(merged)")
                }
            } else {
                liveUserDraft = clean
                GameLogger.stt("📝 Transcripción tardía abierta como borrador de usuario: \(clean)")
            }

        case .userTranscriptionDiscarded:
            guard isLiveVoiceActive else { return }
            liveUserDraft = ""
            GameLogger.stt("🧹 Borrador de usuario descartado: el servidor repitió una transcripción ya procesada.")

        case .outputTranscription(let text):
            guard isLiveVoiceActive else { return }
            let merged = TranscriptionMerger.merge(existing: liveArrianeDraft, incoming: text)
            if merged != liveArrianeDraft {
                liveArrianeDraft = merged
            }
            GameLogger.stt("📝 Borrador \(selectedAvatar.name) fusionado (\(liveArrianeDraft.count) car.): \(liveArrianeDraft)")

        case .turnComplete:
            guard isLiveVoiceActive else { return }
            flushArrianeDraft(isInterrupted: false)
            if resolveDiscardedTurnIfNeeded() { return }
            awaitingArrianeTurn = false
            isArrianeThinking = false
            // La nota del Director se inyecta justo antes del siguiente mensaje del
            // usuario (sendText), con su texto ya incluido; inyectarla aquí dejaba
            // una nota obsoleta y duplicaba clientContent en cada turno.
            maybeStartDictationIfReady()

        case .interrupted:
            guard isLiveVoiceActive else { return }
            GameLogger.conversation("⏹️ Interrupción gestionada: se guarda el fragmento de \(selectedAvatar.name) como interrumpido y no se evaluará.")
            flushArrianeDraft(isInterrupted: true)
            isArrianeSpeaking = false
            outputLevel = 0
            if resolveDiscardedTurnIfNeeded() { return }
            awaitingArrianeTurn = false
            isArrianeThinking = false
            maybeStartDictationIfReady()

        case .outputDiscarded(let reason):
            guard isLiveVoiceActive else { return }
            // Turno degenerado (bucle de repetición o audio sin transcripción): se
            // descarta entero en vez de dejar un fragmento roto en amarillo, pero se
            // mantiene el último mensaje del usuario y se pedirá una respuesta nueva
            // en cuanto el servidor cierre el turno.
            GameLogger.conversation("🧹 Turno de \(selectedAvatar.name) descartado (\(reason)): no se guarda el fragmento corrupto; se pedirá una respuesta nueva al cerrar el turno.")
            liveArrianeDraft = ""
            liveTurnRecovery.markOutputDiscarded()
            awaitingArrianeTurn = true
            isArrianeThinking = true
            isArrianeSpeaking = false
            outputLevel = 0

        case .outputTurnReleased:
            guard isLiveVoiceActive else { return }
            _ = resolveDiscardedTurnIfNeeded()

        case .arrianeSpeakingChanged(let speaking):
            guard isLiveVoiceActive else { return }
            isArrianeSpeaking = speaking
            if speaking {
                isArrianeThinking = false
                // Si el dictado local estaba abierto, se pausa para no capturar la voz de Arriane.
                stopDictation(clearDraft: false, keepResumeIntent: true)
            } else {
                outputLevel = 0
                // La cola de reproducción quedó vacía: es buen momento para volver a escuchar.
                maybeStartDictationIfReady()
            }

        case .inputLevel(let level):
            guard isLiveVoiceActive, !isMuted else { return }
            inputLevel = level

        case .outputLevel(let level):
            guard isLiveVoiceActive else { return }
            outputLevel = level

        case .goAway:
            guard isLiveVoiceActive || phase == .connecting else { return }
            noticeMessage = "\(selectedAvatar.name) se está despidiendo; la sesión de voz se cerrará en breve."

        case .failed(let reason):
            handleLiveFailure(reason)

        case .closed(let code, let reason):
            _ = reason
            guard phase == .connecting || phase == .active else { return }
            handleLiveFailure("La conexión de voz se ha cortado (código \(code)).")
        }
    }

    private func handleLiveFailure(_ reason: String) {
        guard phase == .connecting || phase == .active else { return }
        guard isLiveVoiceActive || phase == .connecting else { return }

        connectTimeoutTask?.cancel()
        connectTimeoutTask = nil
        engine.disconnect()
        // El borrador del usuario nunca se envía solo: si había dictado o texto a medio
        // escribir se conserva en modo texto para que decida si lo envía o lo descarta.
        cancelPendingDictationRestart()
        resumeDictationWhenPossible = false
        dictationErrorRetries = 0
        speechDraftRecognizer.finishListening()
        isUserDictating = false
        awaitingArrianeTurn = false
        liveTurnRecovery.reset()
        flushArrianeDraft(isInterrupted: true)

        isLiveVoiceActive = false
        isArrianeSpeaking = false
        isArrianeThinking = false
        inputLevel = 0
        outputLevel = 0
        inputMode = .texto
        phase = .active
        if lastEngineSource.hasPrefix("Voz") {
            lastEngineSource = "Texto · Gemini"
        }

        GameLogger.engine("🎙️ \(selectedAvatar.name) Live → fallback a texto: \(reason)")
        GameLogger.conversation("⚠️ Fallback de voz a texto: \(reason)")
        noticeMessage = "No se pudo mantener la voz en vivo. Sigues en modo texto con \(selectedAvatar.name)."

        if messages.isEmpty && !ArrianePersona.userSpeaksFirst(memory: memory) {
            let opening = ArrianePersona.openingLine(
                mode: mode,
                difficulty: difficulty,
                memory: memory,
                energy: energy,
                scenario: scenario,
                register: register,
                avatar: selectedAvatar
            )
            appendArriane(opening)
            speakIfNeeded(opening)
        }
    }

    // MARK: - Borradores de transcripción

    private func flushArrianeDraft(isInterrupted: Bool) {
        let text = liveArrianeDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        liveArrianeDraft = ""
        messages.append(ConversationMessage(speaker: .arriane, text: text, isInterrupted: isInterrupted))
        let tag = isInterrupted ? "interrumpido" : "completo"
        GameLogger.conversation("💬 Turno de \(selectedAvatar.name) (\(tag)): \(text)")
    }

    /// Cierra la gestión de un turno descartado: pide una respuesta nueva al modelo
    /// con límite de reintentos o libera la conversación si ya se agotaron.
    /// Devuelve `true` si había un turno descartado pendiente y lo consumió.
    @discardableResult
    private func resolveDiscardedTurnIfNeeded() -> Bool {
        switch liveTurnRecovery.resolveAfterDiscardedTurn() {
        case .none:
            return false
        case .retry(let attempt):
            guard isLiveVoiceActive, phase == .active else { return true }
            let lastUser = messages.last(where: { $0.speaker == .user })?.text ?? ""
            awaitingArrianeTurn = true
            isArrianeThinking = true
            isArrianeSpeaking = false
            outputLevel = 0
            liveArrianeDraft = ""
            GameLogger.conversation("🔁 Reintentando respuesta de \(selectedAvatar.name) tras descartar un turno (intento \(attempt)).")
            engine.requestResponseRetry(lastUserMessage: lastUser)
            return true
        case .exhausted:
            awaitingArrianeTurn = false
            isArrianeThinking = false
            isArrianeSpeaking = false
            outputLevel = 0
            noticeMessage = "No se pudo completar la respuesta. Puedes volver a intentarlo."
            GameLogger.conversation("⚠️ Se agotaron los reintentos de \(selectedAvatar.name) para este turno.")
            maybeStartDictationIfReady()
            return true
        }
    }

    private func injectDirectorNoteIfNeeded() {
        guard isLiveVoiceActive, phase == .active else { return }
        let stage = memory.relationship?.stage ?? .primerEncuentro
        let combined = director.turnNote(
            messages: messages,
            mode: mode,
            difficulty: difficulty,
            stage: stage,
            energy: energy,
            previous: memory.relationship
        ) ?? ""
        guard !combined.isEmpty else { return }
        engine.sendContextNote(combined)
    }

    // MARK: - Utilidades

    private func appendArriane(_ text: String) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        messages.append(ConversationMessage(speaker: .arriane, text: clean))
    }

    private func speakIfNeeded(_ text: String) {
        guard phase == .active, !isLiveVoiceActive, !isMuted else { return }
        speech.speak(text, languageCode: register.liveLanguageCode)
    }

    private func startTimer() {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, let self else { break }
                if self.phase == .active || self.phase == .connecting {
                    self.elapsedSeconds += 1
                }
            }
        }
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
    }

    /// XP de la sesión: base por participar, bonus por nota, duración y retos gestionados.
    public nonisolated static func xpForSession(
        messages: [ConversationMessage],
        debrief: ConversationDebrief,
        durationSeconds: Double
    ) -> Int {
        let userTurns = messages.filter {
            $0.speaker == .user && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }.count
        guard userTurns > 0 else { return 0 }
        let base = 15 + min(userTurns, 15) * 5
        let scoreBonus = Int((Double(debrief.scoreOutOf100) / 100.0 * 45.0).rounded())
        let durationBonus = durationSeconds >= 120 ? 10 : 0
        let testsBonus = min(debrief.tests.count, 4) * 3
        return min(130, base + scoreBonus + durationBonus + testsBonus)
    }
}
