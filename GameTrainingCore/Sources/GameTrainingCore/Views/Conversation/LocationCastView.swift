import SwiftUI

/// Vista de un lugar: muestra el cast efímero generado para esta visita.
/// Al salir del lugar el cast desaparece; solo los encuentros promocionados a
/// contacto (tras conseguir su Instagram y guardar la sesión) sobreviven.
struct LocationCastView: View {
    @ObservedObject var viewModel: ConversationViewModel
    let location: LocationDefinition

    @Environment(\.dismiss) private var dismiss
    @State private var detailAvatar: AvatarProfile?
    @State private var showCreateConversation = false

    private var cast: LocationCast? {
        guard viewModel.currentLocation?.id == location.id else { return nil }
        return viewModel.currentCast
    }

    private var residents: [AvatarProfile] {
        viewModel.residents(in: location.id)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                StudioUI.sheetBackground.ignoresSafeArea()
                RadialGradient(
                    colors: [location.accent.color.opacity(0.18), Color.clear],
                    center: UnitPoint(x: 0.2, y: 0.0),
                    startRadius: 10,
                    endRadius: 420
                )
                .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        heroCard
                        if location.isCustom {
                            customLocationNote
                        } else {
                            ephemeralNote
                        }
                        addResidentButton
                        if !residents.isEmpty {
                            residentsSection
                        }
                        if !location.isCustom {
                            castSection
                        }
                        disclaimer
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle(location.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Salir del lugar") { dismiss() }
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(StudioUI.secondaryWhite)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(action: { showCreateConversation = true }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(StudioUI.primaryWhite)
                    }
                    .accessibilityLabel("Añadir personaje en \(location.name)")
                }
            }
            .toolbarBackground(StudioUI.sheetBackground, for: .navigationBar)
        }
        .onAppear {
            if viewModel.currentLocation?.id != location.id || viewModel.currentCast == nil {
                viewModel.enterLocation(location)
            }
        }
        .sheet(item: $detailAvatar) { avatar in
            AvatarDetailView(viewModel: viewModel, avatar: avatar)
        }
        .sheet(isPresented: $showCreateConversation) {
            CreateConversationView(viewModel: viewModel, initialLocationID: location.id)
        }
        .onChange(of: viewModel.phase) { newPhase in
            // Al iniciar una conversación o abrir un debrief, la hoja del lugar debe
            // cerrarse para que la sesión a pantalla completa quede visible encima.
            guard newPhase != .idle else { return }
            dismiss()
        }
        .preferredColorScheme(.dark)
    }

    // MARK: Hero

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(location.accent.color.opacity(0.20))
                        .frame(width: 54, height: 54)
                    Image(systemName: location.iconName)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(location.accent.color)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(location.name)
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                    Text(location.tagline)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                if location.isCustom {
                    tagPill(
                        icon: "person.fill",
                        text: "\(residents.count) \(residents.count == 1 ? "personaje propio" : "personajes propios")",
                        tint: location.accent.color
                    )
                } else {
                    tagPill(icon: "person.3.fill", text: "\(cast?.members.count ?? 0) personas en esta visita", tint: location.accent.color)
                    if !residents.isEmpty {
                        tagPill(icon: "person.fill", text: "\(residents.count) \(residents.count == 1 ? "tuyo" : "tuyos")", tint: StudioUI.accentCyan)
                    }
                }
                if let scene = (location.isCustom ? residents.first?.contextTitle : cast?.members.first?.contextTitle) {
                    tagPill(icon: "mappin.circle.fill", text: scene, tint: StudioUI.accentCyan)
                }
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [location.accent.color.opacity(0.20), StudioUI.cardSurface],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(location.accent.color.opacity(0.35), lineWidth: 1)
        )
    }

    private func tagPill(icon: String, text: String, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .bold))
            Text(text)
                .font(.system(size: 9.5, weight: .black, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundColor(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Capsule().fill(tint.opacity(0.10)))
        .overlay(Capsule().stroke(tint.opacity(0.28), lineWidth: 1))
    }

    private var customLocationNote: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "house.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(StudioUI.accentCyan)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text("Lugar propio")
                    .font(.system(size: 12.5, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                Text("Aquí viven los personajes que creas tú. Añade uno nuevo y aparecerá como una card para acercarte y conversar.")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(StudioUI.accentCyan.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(StudioUI.accentCyan.opacity(0.28), lineWidth: 1))
    }

    private var addResidentButton: some View {
        Button(action: { showCreateConversation = true }) {
            HStack(spacing: 9) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 15, weight: .bold))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Añadir personaje en \(location.name)")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                        .multilineTextAlignment(.leading)
                    Text("Crea una conversación propia con su contexto")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundColor(StudioUI.secondaryWhite)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(StudioUI.mutedWhite)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(StudioUI.cardSurface))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Añadir personaje en \(location.name)")
    }

    private var ephemeralNote: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "hourglass")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(StudioUI.amberGold)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text("Encuentros efímeros")
                    .font(.system(size: 12.5, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                Text("Esta gente está aquí de paso. Si consigues su Instagram y terminas la sesión, se guardará como contacto. Si no, desaparecerá al salir del lugar.")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(StudioUI.amberGold.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(StudioUI.amberGold.opacity(0.28), lineWidth: 1))
    }

    // MARK: Personajes propios del lugar

    private var residentsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "person.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(StudioUI.accentCyan)
                Text("TUS PERSONAJES EN \(location.name.uppercased())")
                    .font(.system(size: 10.5, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .tracking(1.0)
            }
            ForEach(residents) { resident in
                memberCard(resident)
            }
        }
    }

    // MARK: Cast

    private var castSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "person.2.wave.2.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(StudioUI.arrianeRose)
                Text("GENTE EN \(location.name.uppercased())")
                    .font(.system(size: 10.5, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .tracking(1.0)
            }
            if let members = cast?.members, !members.isEmpty {
                ForEach(members) { member in
                    memberCard(member)
                }
            } else {
                Text("No hay nadie por aquí ahora mismo. Sal y vuelve a entrar para generar un cast nuevo.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.mutedWhite)
            }
        }
    }

    private func memberCard(_ member: AvatarProfile) -> some View {
        let resolved = viewModel.avatarProfile(id: member.id) ?? member
        let isContact = viewModel.contact(for: member.id) != nil
        let isResident = member.origin == .custom && member.locationID == location.id
        return Button(action: {
            if isContact {
                detailAvatar = resolved
            } else {
                viewModel.approachEncounter(avatarID: member.id)
            }
        }) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    ArrianeAvatarView(
                        state: .amused,
                        audioLevel: 0,
                        inputLevel: 0,
                        size: 78,
                        palette: member.palette,
                        accessory: member.accessory,
                        accessibilityName: member.name
                    )
                    .frame(width: 90, height: 90)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(member.name)
                            .font(.system(size: 19, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                        appearanceLine(icon: "tshirt.fill", text: member.outfit, tint: StudioUI.secondaryWhite)
                        appearanceLine(icon: "figure.walk", text: member.activity, tint: StudioUI.primaryWhite)
                    }
                }

                HStack(spacing: 4) {
                    Spacer(minLength: 0)
                    Text(isContact ? "Abrir contacto" : "Acercarse")
                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .black))
                }
                .foregroundColor(StudioUI.primaryWhite)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(StudioUI.cardSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(
                        isContact ? StudioUI.successGreen.opacity(0.55) : StudioUI.subtleBorder,
                        lineWidth: isContact ? 1.4 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(member.name). \(member.outfit). \(member.activity). \(isContact ? "Contacto guardado" : (isResident ? "Personaje propio" : "Encuentro efímero")). \(isContact ? "Toca para abrir el contacto." : "Toca para acercarte.")")
    }

    private func appearanceLine(icon: String, text: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 9.5, weight: .bold))
                .foregroundColor(tint.opacity(0.72))
                .frame(width: 12)
                .padding(.top, 2)
            Text(text)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundColor(tint)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private var disclaimer: some View {
        Text("Los avatares son personajes de roleplay, no personas reales. Práctica de conversación entre adultos, sin contenido sexual ni manipulación.")
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundColor(StudioUI.mutedWhite)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
    }
}
