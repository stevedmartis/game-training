import SwiftUI

/// Formulario para crear una conversación propia: se elige un lugar existente
/// o se crea uno nuevo, se define el personaje adulto y su contexto. Al guardar,
/// el personaje queda como una card dentro del lugar para acercarse y conversar.
struct CreateConversationView: View {
    @ObservedObject var viewModel: ConversationViewModel
    var initialLocationID: String? = nil
    var onCreated: ((LocationDefinition) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss

    private static let newPlaceChoice = "__new_place__"

    private struct PlaceIconOption: Identifiable {
        let id: String
        let title: String
    }

    private let locationIcons: [PlaceIconOption] = [
        PlaceIconOption(id: "mappin.and.ellipse", title: "Lugar"),
        PlaceIconOption(id: "cup.and.saucer.fill", title: "Café"),
        PlaceIconOption(id: "books.vertical.fill", title: "Libros"),
        PlaceIconOption(id: "music.note.house.fill", title: "Música"),
        PlaceIconOption(id: "figure.run", title: "Deporte"),
        PlaceIconOption(id: "building.2.fill", title: "Ciudad"),
        PlaceIconOption(id: "leaf.fill", title: "Parque"),
        PlaceIconOption(id: "tram.fill", title: "Viaje")
    ]

    /// Paletas disponibles para el personaje (el acento del lugar nuevo sale de aquí).
    private let palettes: [AvatarPalette] = [
        .nayeli, .xiomara, .zenaida, .coral, .indigo,
        .emerald, .amber, .lavender, .ocean, .berry, .sunset, .mint, .slate
    ]

    @State private var didPrefill = false
    @State private var lastAppliedPlaceChoice = ""
    @State private var lastAutoContextTitle = ""

    @State private var placeChoice = ""
    @State private var newLocationName = ""
    @State private var newLocationTagline = ""
    @State private var newLocationIcon = "mappin.and.ellipse"

    @State private var name = ""
    @State private var age = 22
    @State private var occupation = ""
    @State private var personality = ""
    @State private var contextTitle = ""
    @State private var activity = ""
    @State private var outfit = ""
    @State private var situation = ""
    @State private var locationDescription = ""
    @State private var palette: AvatarPalette = .nayeli
    @State private var accessory: AvatarAccessory = .none
    @State private var voiceName = AvatarVoice.defaultFemale

    private var isNewLocation: Bool { placeChoice == Self.newPlaceChoice }

    private var selectedExistingLocation: LocationDefinition? {
        guard !isNewLocation else { return nil }
        return viewModel.allLocations.first { $0.id == placeChoice }
    }

    private var resolvedPlaceName: String {
        if isNewLocation {
            let clean = newLocationName.trimmingCharacters(in: .whitespacesAndNewlines)
            return clean.isEmpty ? "tu lugar" : clean
        }
        return selectedExistingLocation?.name ?? "tu lugar"
    }

    private var canSave: Bool {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNewPlace = newLocationName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { return false }
        if isNewLocation { return !cleanNewPlace.isEmpty }
        return selectedExistingLocation != nil
    }

    var body: some View {
        NavigationStack {
            ZStack {
                StudioUI.sheetBackground.ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        previewCard
                        randomizeButton

                        stepHeader(
                            "1",
                            title: "LUGAR",
                            subtitle: "Elige un lugar de siempre o crea uno nuevo. Ahí aparecerá la card de tu personaje."
                        )
                        placePicker
                        if isNewLocation {
                            field("NOMBRE DEL LUGAR", text: $newLocationName, placeholder: "Taller de cerámica, terraza, tu barrio…")
                            field("DESCRIPCIÓN BREVE", text: $newLocationTagline, placeholder: "Qué se siente al entrar o qué se hace allí")
                            newPlaceIconPicker
                        }

                        stepHeader(
                            "2",
                            title: "PERSONAJE",
                            subtitle: "Nombre, edad adulta (18+) y cómo se ve y qué está haciendo cuando llegas."
                        )
                        field("NOMBRE", text: $name, placeholder: "Nombre poco común")
                        ageRow
                        field("OCUPACIÓN", text: $occupation, placeholder: "A qué se dedica")
                        field("ROPA", text: $outfit, placeholder: "Qué lleva puesto")
                        field("ACTIVIDAD", text: $activity, placeholder: "Qué está haciendo ella")

                        stepHeader(
                            "3",
                            title: "CONTEXTO",
                            subtitle: "Cómo es, cómo habla y cómo arranca la escena. Se usa para el prompt y los abridores."
                        )
                        field("TÍTULO DEL CONTEXTO", text: $contextTitle, placeholder: "Lugar y momento de la escena")
                        field("PERSONALIDAD", text: $personality, placeholder: "Cómo es y cómo habla", axis: .vertical)
                        field("SITUACIÓN", text: $situation, placeholder: "Cómo arranca la escena", axis: .vertical)

                        palettePicker
                        accessoryPicker
                        voicePicker
                        saveButton
                        disclaimer
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle("Nueva conversación")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                        .foregroundColor(StudioUI.secondaryWhite)
                }
            }
            .toolbarBackground(StudioUI.sheetBackground, for: .navigationBar)
        }
        .onAppear {
            guard !didPrefill else { return }
            didPrefill = true
            if let initialLocationID, viewModel.allLocations.contains(where: { $0.id == initialLocationID }) {
                placeChoice = initialLocationID
            } else if let first = viewModel.allLocations.first {
                placeChoice = first.id
            } else {
                placeChoice = Self.newPlaceChoice
            }
            lastAppliedPlaceChoice = placeChoice
            randomize()
        }
        .onChange(of: placeChoice) { newValue in
            guard didPrefill, newValue != lastAppliedPlaceChoice else { return }
            lastAppliedPlaceChoice = newValue
            randomize()
        }
        .onChange(of: newLocationName) { newValue in
            guard isNewLocation else { return }
            let clean = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if contextTitle == lastAutoContextTitle || contextTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                contextTitle = clean
                lastAutoContextTitle = contextTitle
            }
        }
    }

    // MARK: - Vista previa

    private var previewCard: some View {
        VStack(spacing: 8) {
            ArrianeAvatarView(
                state: .amused,
                audioLevel: 0,
                inputLevel: 0,
                size: 110,
                palette: palette,
                accessory: accessory,
                accessibilityName: name.isEmpty ? "Vista previa" : name
            )
            Text(name.isEmpty ? "Tu personaje" : name)
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
            Text("\(age) años · \(resolvedPlaceName)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .multilineTextAlignment(.center)
            if !contextTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(contextTitle)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundColor(StudioUI.mutedWhite)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(LinearGradient(colors: [palette.backdropTop.color, palette.backdropBottom.color], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(palette.accent.color.opacity(0.4), lineWidth: 1))
    }

    private var randomizeButton: some View {
        Button(action: { randomize() }) {
            HStack(spacing: 7) {
                Image(systemName: "dice.fill")
                    .font(.system(size: 13, weight: .bold))
                Text("Proponer otro personaje")
                    .font(.system(size: 13, weight: .black, design: .rounded))
            }
            .foregroundColor(StudioUI.accentCyan)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(Capsule().fill(StudioUI.accentCyan.opacity(0.10)))
            .overlay(Capsule().stroke(StudioUI.accentCyan.opacity(0.30), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func stepHeader(_ number: String, title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Text(number)
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.primaryWhite)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Color.white.opacity(0.10)))
                    .overlay(Circle().stroke(StudioUI.subtleBorder, lineWidth: 1))
                Text(title)
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.primaryWhite)
                    .tracking(1.1)
            }
            Text(subtitle)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.mutedWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 4)
    }

    // MARK: - Lugar

    private var placePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(viewModel.allLocations) { location in
                    let selected = placeChoice == location.id
                    Button(action: { placeChoice = location.id }) {
                        HStack(spacing: 6) {
                            Image(systemName: location.iconName)
                                .font(.system(size: 11, weight: .bold))
                            Text(location.name)
                                .font(.system(size: 12, weight: selected ? .black : .semibold, design: .rounded))
                                .lineLimit(1)
                        }
                        .foregroundColor(selected ? StudioUI.primaryWhite : StudioUI.secondaryWhite)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(selected ? StudioUI.accentCyan.opacity(0.18) : Color.white.opacity(0.04)))
                        .overlay(Capsule().stroke(selected ? StudioUI.accentCyan.opacity(0.55) : StudioUI.subtleBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                Button(action: { placeChoice = Self.newPlaceChoice }) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("Lugar nuevo")
                            .font(.system(size: 12, weight: isNewLocation ? .black : .semibold, design: .rounded))
                    }
                    .foregroundColor(isNewLocation ? StudioUI.primaryWhite : StudioUI.secondaryWhite)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(isNewLocation ? StudioUI.accentCyan.opacity(0.18) : Color.white.opacity(0.04)))
                    .overlay(Capsule().stroke(isNewLocation ? StudioUI.accentCyan.opacity(0.55) : StudioUI.subtleBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var newPlaceIconPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ICONO DEL LUGAR")
                .font(.system(size: 9.5, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.mutedWhite)
                .tracking(0.9)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(locationIcons) { option in
                        let selected = newLocationIcon == option.id
                        Button(action: { newLocationIcon = option.id }) {
                            VStack(spacing: 4) {
                                Image(systemName: option.id)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(selected ? StudioUI.primaryWhite : StudioUI.secondaryWhite)
                                    .frame(width: 40, height: 40)
                                    .background(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .fill(selected ? palette.accent.color.opacity(0.24) : Color.white.opacity(0.04))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .stroke(selected ? palette.accent.color.opacity(0.75) : StudioUI.subtleBorder, lineWidth: 1)
                                    )
                                Text(option.title)
                                    .font(.system(size: 8.5, weight: selected ? .black : .semibold, design: .rounded))
                                    .foregroundColor(selected ? StudioUI.primaryWhite : StudioUI.mutedWhite)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Campos

    private var ageRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("EDAD (ADULTA, 18+)")
                .font(.system(size: 9.5, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.mutedWhite)
                .tracking(0.9)
            HStack {
                Text("\(age) años")
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                Spacer()
                Stepper("", value: $age, in: 18...45)
                    .labelsHidden()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(StudioUI.cardSurface))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
        }
    }

    private func field(_ label: String, text: Binding<String>, placeholder: String, axis: Axis = .horizontal) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 9.5, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.mutedWhite)
                .tracking(0.9)
            TextField(placeholder, text: text, axis: axis)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(StudioUI.cardSurface))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
        }
    }

    private var palettePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("PALETA")
                .font(.system(size: 9.5, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.mutedWhite)
                .tracking(0.9)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(palettes.enumerated()), id: \.offset) { _, item in
                        let selected = palette == item
                        Button(action: { palette = item }) {
                            Circle()
                                .fill(LinearGradient(colors: [item.accent.color, item.accentSecondary.color], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 34, height: 34)
                                .overlay(
                                    Circle().stroke(
                                        selected ? Color.white : Color.clear,
                                        lineWidth: 2.5
                                    )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var accessoryPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ACCESORIO")
                .font(.system(size: 9.5, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.mutedWhite)
                .tracking(0.9)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(AvatarAccessory.allCases, id: \.self) { item in
                        let selected = accessory == item
                        Button(action: { accessory = item }) {
                            Text(item.title)
                                .font(.system(size: 11, weight: selected ? .black : .semibold, design: .rounded))
                                .foregroundColor(selected ? StudioUI.primaryWhite : StudioUI.secondaryWhite)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(selected ? StudioUI.arrianeRose.opacity(0.18) : Color.white.opacity(0.04)))
                                .overlay(Capsule().stroke(selected ? StudioUI.arrianeRose.opacity(0.55) : StudioUI.subtleBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var voicePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("VOZ")
                .font(.system(size: 9.5, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.mutedWhite)
                .tracking(0.9)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(AvatarVoice.femaleVoices, id: \.self) { voice in
                        let selected = voiceName == voice
                        Button(action: { voiceName = voice }) {
                            Text(AvatarVoice.displayName(for: voice))
                                .font(.system(size: 11, weight: selected ? .black : .semibold, design: .rounded))
                                .foregroundColor(selected ? StudioUI.primaryWhite : StudioUI.secondaryWhite)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(selected ? StudioUI.accentCyan.opacity(0.18) : Color.white.opacity(0.04)))
                                .overlay(Capsule().stroke(selected ? StudioUI.accentCyan.opacity(0.55) : StudioUI.subtleBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var saveButton: some View {
        VStack(spacing: 8) {
            Text("Se guardará como una card dentro de \(resolvedPlaceName). Al tocarla podrás acercarte, ver el contador y abrir el chat con sus abridores.")
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: save) {
                HStack(spacing: 8) {
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.system(size: 15, weight: .bold))
                    Text("Crear conversación")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                }
                .foregroundColor(StudioUI.primaryButtonForeground)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(StudioUI.primaryButtonBackground)
                .clipShape(Capsule())
                .opacity(canSave ? 1 : 0.45)
            }
            .buttonStyle(.plain)
            .disabled(!canSave)
        }
    }

    private var disclaimer: some View {
        Text("Los avatares deben ser personas adultas (18+). Se usan para roleplay de habilidad social, sin contenido sexual ni manipulación.")
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundColor(StudioUI.mutedWhite)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
    }

    // MARK: - Lógica

    private func randomize() {
        if let location = selectedExistingLocation {
            if location.archetypes.isEmpty {
                randomizeForCustomLocation(location)
            } else {
                randomizeForExistingLocation(location)
            }
        } else {
            randomizeForNewLocation()
        }
    }

    private func randomizeForCustomLocation(_ location: LocationDefinition) {
        let usedNames = Set(viewModel.avatars.map { $0.name.lowercased() })
        let template = AvatarCatalog.contextTemplates.randomElement()
            ?? AvatarCatalog.contextTemplates[0]
        name = AvatarCatalog.uncommonNames.filter { !usedNames.contains($0.lowercased()) }.randomElement()
            ?? AvatarCatalog.uncommonNames.randomElement()
            ?? "Nayeli"
        age = [18, 19, 20, 21, 22, 23, 24, 25].randomElement() ?? 22
        occupation = template.occupation
        personality = template.personality
        activity = template.activity
        outfit = template.outfit
        contextTitle = location.name
        lastAutoContextTitle = contextTitle
        let tag = location.tagline.trimmingCharacters(in: .whitespacesAndNewlines)
        locationDescription = tag.isEmpty ? "un lugar llamado \(location.name)" : "\(location.name): \(tag)"
        situation = "Estáis en \(location.name.lowercased()) y surge una charla inesperada."
        palette = AvatarPalette.presets.filter { $0 != .arriane }.randomElement() ?? .coral
        accessory = template.accessory
        voiceName = AvatarVoice.femaleVoice(forKey: "\(name)-\(location.id)")
    }

    private func randomizeForExistingLocation(_ location: LocationDefinition) {
        let archetype = location.archetypes.randomElement() ?? LocationArchetype(
            id: "general",
            title: "Persona con contexto propio",
            personality: "Curiosa, directa y con humor propio. Le gusta la gente que dice cosas propias.",
            activities: ["charlando tranquilamente"],
            situationTail: "",
            greetingLines: [],
            openers: []
        )
        let subScene = location.subScenes.randomElement()

        let usedNames = Set(viewModel.avatars.map { $0.name.lowercased() })
        let availableNames = location.names.filter { !usedNames.contains($0.lowercased()) }
        name = availableNames.randomElement()
            ?? location.names.randomElement()
            ?? AvatarCatalog.uncommonNames.filter { !usedNames.contains($0.lowercased()) }.randomElement()
            ?? "Nayeli"
        age = location.ages.randomElement() ?? 22
        occupation = archetype.title
        personality = archetype.personality
        activity = archetype.activities.randomElement() ?? "charlando tranquilamente"
        outfit = location.outfits.randomElement() ?? "ropa cómoda con un detalle que llama la atención"
        contextTitle = subScene.map { "\(location.name) · \($0.title)" } ?? location.name
        lastAutoContextTitle = contextTitle
        locationDescription = subScene?.location ?? location.tagline
        situation = [subScene?.situation, archetype.situationTail]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        palette = location.palettes.randomElement() ?? AvatarPalette.random()
        accessory = location.accessories.filter { $0 != .none }.randomElement() ?? .none
        voiceName = AvatarVoice.femaleVoice(forKey: "\(name)-\(location.id)")
    }

    private func randomizeForNewLocation() {
        let usedNames = Set(viewModel.avatars.map { $0.name.lowercased() })
        let template = AvatarCatalog.contextTemplates.randomElement()
            ?? AvatarCatalog.contextTemplates[0]
        name = AvatarCatalog.uncommonNames.filter { !usedNames.contains($0.lowercased()) }.randomElement()
            ?? AvatarCatalog.uncommonNames.randomElement()
            ?? "Nayeli"
        age = [18, 19, 20, 21, 22, 23, 24, 25].randomElement() ?? 22
        occupation = template.occupation
        personality = template.personality
        activity = template.activity
        outfit = template.outfit
        let cleanPlace = newLocationName.trimmingCharacters(in: .whitespacesAndNewlines)
        contextTitle = cleanPlace.isEmpty ? template.contextTitle : cleanPlace
        lastAutoContextTitle = contextTitle
        locationDescription = template.location
        situation = template.situation
        palette = AvatarPalette.presets.filter { $0 != .arriane }.randomElement() ?? .coral
        accessory = template.accessory
        voiceName = AvatarVoice.femaleVoice(forKey: "\(name)-nuevo-lugar")
    }

    private func save() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNewPlaceName = newLocationName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { return }

        let location: LocationDefinition
        if isNewLocation {
            guard !cleanNewPlaceName.isEmpty else { return }
            let cleanTagline = newLocationTagline.trimmingCharacters(in: .whitespacesAndNewlines)
            location = viewModel.addCustomLocation(
                name: cleanNewPlaceName,
                tagline: cleanTagline.isEmpty ? "Un lugar propio para conversar." : cleanTagline,
                iconName: newLocationIcon,
                accent: palette.accent,
                accentSecondary: palette.accentSecondary
            )
        } else if let existing = selectedExistingLocation {
            location = existing
        } else {
            return
        }

        let cleanContextInput = contextTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanContext = cleanContextInput.isEmpty ? location.name : cleanContextInput
        let cleanActivity = activity.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanOutfit = outfit.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanPersonality = personality.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanOccupation = occupation.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanSituation = situation.trimmingCharacters(in: .whitespacesAndNewlines)

        let resolvedLocation: String = {
            if isNewLocation {
                let tag = newLocationTagline.trimmingCharacters(in: .whitespacesAndNewlines)
                return tag.isEmpty
                    ? "un lugar llamado \(cleanNewPlaceName)"
                    : "\(cleanNewPlaceName): \(tag)"
            }
            let desc = locationDescription.trimmingCharacters(in: .whitespacesAndNewlines)
            return desc.isEmpty ? location.tagline : desc
        }()

        let profile = AvatarProfile(
            id: "custom-\(UUID().uuidString.lowercased())",
            name: cleanName,
            age: max(18, age),
            occupation: cleanOccupation.isEmpty ? "Personaje con contexto propio" : cleanOccupation,
            personality: cleanPersonality.isEmpty ? "Curiosa, directa y con humor propio. Le gusta la gente que dice cosas propias." : cleanPersonality,
            contextTitle: cleanContext,
            location: resolvedLocation,
            activity: cleanActivity.isEmpty ? "charlando tranquilamente" : cleanActivity,
            outfit: cleanOutfit.isEmpty ? "ropa cómoda con un detalle que llama la atención" : cleanOutfit,
            situation: cleanSituation.isEmpty ? "Estáis en \(cleanContext.lowercased()) y surge una charla inesperada." : cleanSituation,
            greetingLines: [
                "¿Siempre apareces por aquí o es la primera vez?",
                "Tengo curiosidad: ¿qué te trae por aquí hoy?"
            ],
            sampleOpeners: [],
            palette: palette,
            accessory: accessory,
            voiceName: voiceName,
            isBuiltIn: false,
            origin: .custom,
            locationID: location.id
        )
        viewModel.addCustomAvatar(profile, locationID: location.id)
        onCreated?(location)
        dismiss()
    }
}
