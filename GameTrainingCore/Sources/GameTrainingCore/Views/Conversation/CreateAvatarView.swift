import SwiftUI

/// Formulario para crear un avatar adulto propio. Empieza con una propuesta
/// aleatoria editable (nombre poco común, contexto, ropa, actividad y paleta).
struct CreateAvatarView: View {
    @ObservedObject var viewModel: ConversationViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var didPrefill = false

    @State private var name = ""
    @State private var age = 22
    @State private var occupation = ""
    @State private var personality = ""
    @State private var contextTitle = ""
    @State private var location = ""
    @State private var activity = ""
    @State private var outfit = ""
    @State private var situation = ""
    @State private var greetingLines: [String] = []
    @State private var sampleOpeners: [String] = []
    @State private var paletteIndex = 2
    @State private var accessory: AvatarAccessory = .none
    @State private var voiceName = AvatarVoice.defaultFemale

    private let palettes: [AvatarPalette] = [.nayeli, .xiomara, .zenaida, .coral, .indigo]

    private var previewPalette: AvatarPalette {
        palettes[min(max(paletteIndex, 0), palettes.count - 1)]
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !contextTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                StudioUI.sheetBackground.ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        previewCard
                        randomizeButton
                        field("NOMBRE", text: $name, placeholder: "Nombre poco común")
                        ageRow
                        field("OCUPACIÓN", text: $occupation, placeholder: "A qué se dedica")
                        field("PERSONALIDAD", text: $personality, placeholder: "Cómo es y cómo habla", axis: .vertical)
                        field("TÍTULO DEL CONTEXTO", text: $contextTitle, placeholder: "Café, calle, taller…")
                        field("LUGAR", text: $location, placeholder: "Dónde están")
                        field("ACTIVIDAD", text: $activity, placeholder: "Qué está haciendo ella")
                        field("ROPA", text: $outfit, placeholder: "Qué lleva puesto")
                        field("SITUACIÓN", text: $situation, placeholder: "Cómo arranca la escena", axis: .vertical)
                        palettePicker
                        accessoryPicker
                        voicePicker
                        saveButton
                        disclaimer
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Nuevo avatar")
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
            randomize()
        }
    }

    private var previewCard: some View {
        VStack(spacing: 8) {
            ArrianeAvatarView(
                state: .amused,
                audioLevel: 0,
                inputLevel: 0,
                size: 110,
                palette: previewPalette,
                accessory: accessory,
                accessibilityName: name.isEmpty ? "Vista previa" : name
            )
            Text(name.isEmpty ? "Tu personaje" : name)
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
            Text("\(age) años · \(contextTitle.isEmpty ? "Contexto propio" : contextTitle)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .multilineTextAlignment(.center)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(LinearGradient(colors: [previewPalette.backdropTop.color, previewPalette.backdropBottom.color], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(previewPalette.accent.color.opacity(0.4), lineWidth: 1))
    }

    private var randomizeButton: some View {
        Button(action: { randomize() }) {
            HStack(spacing: 7) {
                Image(systemName: "dice.fill")
                    .font(.system(size: 13, weight: .bold))
                Text("Generar otro al azar")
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
            HStack(spacing: 10) {
                ForEach(Array(palettes.enumerated()), id: \.offset) { index, palette in
                    Button(action: { paletteIndex = index }) {
                        Circle()
                            .fill(LinearGradient(colors: [palette.accent.color, palette.accentSecondary.color], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 34, height: 34)
                            .overlay(
                                Circle().stroke(
                                    paletteIndex == index ? Color.white : Color.clear,
                                    lineWidth: 2.5
                                )
                            )
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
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
        Button(action: save) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 15, weight: .bold))
                Text("Guardar avatar")
                    .font(.system(size: 16, weight: .black, design: .rounded))
            }
            .foregroundColor(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                LinearGradient(colors: [StudioUI.arrianeRose, StudioUI.arrianeCoral], startPoint: .leading, endPoint: .trailing)
            )
            .clipShape(Capsule())
            .opacity(canSave ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!canSave)
    }

    private var disclaimer: some View {
        Text("Los avatares deben ser personas adultas (18+). Se usan para roleplay de habilidad social, sin contenido sexual ni manipulación.")
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundColor(StudioUI.mutedWhite)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
    }

    private func randomize() {
        let usedNames = Set(viewModel.avatars.map { $0.name.lowercased() })
        let profile = AvatarCatalog.randomProfile(excluding: usedNames)
        name = profile.name
        age = max(18, profile.age)
        occupation = profile.occupation
        personality = profile.personality
        contextTitle = profile.contextTitle
        location = profile.location
        activity = profile.activity
        outfit = profile.outfit
        situation = profile.situation
        greetingLines = profile.greetingLines
        sampleOpeners = profile.sampleOpeners
        voiceName = AvatarVoice.femaleVoice(for: profile.id, name: profile.name, preferred: profile.voiceName)
        accessory = profile.accessory
        if let index = palettes.firstIndex(where: { $0.accent == profile.palette.accent }) {
            paletteIndex = index
        } else {
            paletteIndex = Int.random(in: 0..<palettes.count)
        }
    }

    private func save() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanContext = contextTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, !cleanContext.isEmpty else { return }

        let cleanOccupation = occupation.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanPersonality = personality.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanLocation = location.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanActivity = activity.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanOutfit = outfit.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanSituation = situation.trimmingCharacters(in: .whitespacesAndNewlines)

        let profile = AvatarProfile(
            id: "custom-\(UUID().uuidString.lowercased())",
            name: cleanName,
            age: max(18, age),
            occupation: cleanOccupation.isEmpty ? "Personaje con contexto propio" : cleanOccupation,
            personality: cleanPersonality.isEmpty ? "Curiosa, directa y con humor propio. Le gusta la gente que dice cosas propias." : cleanPersonality,
            contextTitle: cleanContext,
            location: cleanLocation.isEmpty ? "un lugar cotidiano con buena conversación" : cleanLocation,
            activity: cleanActivity.isEmpty ? "pasando el rato y charlando" : cleanActivity,
            outfit: cleanOutfit.isEmpty ? "ropa cómoda con un detalle que llama la atención" : cleanOutfit,
            situation: cleanSituation.isEmpty ? "Estáis en \(cleanContext.lowercased()) y surge una charla inesperada." : cleanSituation,
            greetingLines: greetingLines.isEmpty ? [
                "¿Vienes a lo de siempre o te ha llamado la atención algo de aquí?",
                "Te vi mirando y tengo curiosidad: ¿qué te trae por aquí?"
            ] : greetingLines,
            sampleOpeners: sampleOpeners,
            palette: previewPalette,
            accessory: accessory,
            voiceName: voiceName,
            isBuiltIn: false
        )
        viewModel.addCustomAvatar(profile)
        dismiss()
    }
}
