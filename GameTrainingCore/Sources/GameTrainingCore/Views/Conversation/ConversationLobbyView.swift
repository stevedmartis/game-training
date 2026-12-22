import SwiftUI

/// Pantalla principal de Conversación: lugares con cast efímero, contactos
/// guardados (avatares con Instagram) y tus personajes (Ariane siempre primero).
public struct ConversationLobbyView: View {
    @ObservedObject var viewModel: ConversationViewModel

    @State private var detailAvatar: AvatarProfile?
    @State private var activeLocation: LocationDefinition?
    @State private var showCreateAvatar = false
    @State private var showDiagnostics = false

    public init(viewModel: ConversationViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        ZStack {
            StudioUI.sheetBackground.ignoresSafeArea()
            RadialGradient(
                colors: [StudioUI.arrianeRose.opacity(0.10), StudioUI.arrianeViolet.opacity(0.06), Color.clear],
                center: UnitPoint(x: 0.15, y: 0.0),
                startRadius: 10,
                endRadius: 430
            )
            .ignoresSafeArea()

            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        intro
                        lugaresSection
                            .id("lugares")
                        contactosSection
                        personajesSection
                        addAvatarCard
                        disclaimer
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 138)
                }
                .overlay(alignment: .bottom) {
                    fixedCallCTA {
                        withAnimation(.easeInOut(duration: 0.35)) {
                            proxy.scrollTo("lugares", anchor: .top)
                        }
                    }
                }
            }
        }
        .sheet(item: $activeLocation, onDismiss: {
            if viewModel.phase == .idle {
                viewModel.leaveLocation()
            }
        }) { location in
            LocationCastView(viewModel: viewModel, location: location)
        }
        .sheet(item: $detailAvatar) { avatar in
            AvatarDetailView(viewModel: viewModel, avatar: avatar)
        }
        .sheet(isPresented: $showCreateAvatar) {
            CreateAvatarView(viewModel: viewModel)
        }
        .sheet(isPresented: $showDiagnostics) {
            DiagnosticsLogView()
        }
    }

    // MARK: Cabecera

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top) {
                Text("CONVERSACIÓN")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.arrianeRose)
                    .tracking(1.6)
                Spacer()
                Button(action: { showDiagnostics = true }) {
                    HStack(spacing: 5) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 11, weight: .bold))
                        Text("Diagnóstico")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(StudioUI.secondaryWhite)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(StudioUI.controlBlackContainer))
                    .overlay(Capsule().stroke(StudioUI.subtleBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            Text("Elige a quién conocer")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
            Text("Entra a un lugar y conoce gente nueva. Si consigues su Instagram y guardas la sesión, se queda como contacto.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var intro: some View {
        HStack(spacing: 10) {
            Image(systemName: "person.2.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(StudioUI.accentCyan)
            Text("\(viewModel.avatars.count) personajes · \(viewModel.contacts.count) contactos · \(viewModel.stats.totalSessions) sesiones")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(StudioUI.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
    }

    // MARK: Lugares

    private var lugaresSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("LUGARES", subtitle: "Entra y conoce a 3–5 personas nuevas. El cast cambia en cada visita.")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(LocationCatalog.all) { location in
                    locationCard(location)
                }
            }
        }
    }

    private func locationCard(_ location: LocationDefinition) -> some View {
        Button(action: { activeLocation = location }) {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(location.accent.color.opacity(0.18))
                            .frame(width: 40, height: 40)
                        Image(systemName: location.iconName)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(location.accent.color)
                    }
                    Spacer(minLength: 0)
                    Text(location.castHint)
                        .font(.system(size: 8.5, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.black.opacity(0.28)))
                }
                Text(location.name)
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.leading)
                Text(location.tagline)
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 4) {
                    Text("Entrar")
                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                    Image(systemName: "arrow.right")
                        .font(.system(size: 9, weight: .black))
                }
                .foregroundColor(location.accent.color)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 142, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [location.accent.color.opacity(0.16), StudioUI.cardSurface],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(location.accent.color.opacity(0.30), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Entrar a \(location.name). \(location.castHint).")
    }

    // MARK: Contactos

    private var contactosSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("CONTACTOS", subtitle: "Avatares de lugar a los que ya les conseguiste su Instagram.")
            if viewModel.contacts.isEmpty {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(StudioUI.mutedWhite)
                        .padding(.top, 1)
                    Text("Aún no tienes contactos. Entra a un lugar, consigue el Instagram de alguien y termina la sesión para guardarlo aquí.")
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(StudioUI.cardSurface))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(viewModel.contacts) { contact in
                        contactCard(contact)
                    }
                }
            }
        }
    }

    private func contactCard(_ contact: ContactRecord) -> some View {
        let avatar = contact.avatar
        let stage = viewModel.memory(for: avatar.id).relationship?.stage ?? .primerEncuentro
        let sessions = viewModel.sessions(for: avatar.id)
        return Button(action: { detailAvatar = avatar }) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    ArrianeAvatarView(
                        state: .amused,
                        audioLevel: 0,
                        inputLevel: 0,
                        size: 52,
                        palette: avatar.palette,
                        accessory: avatar.accessory,
                        accessibilityName: avatar.name
                    )
                    VStack(alignment: .leading, spacing: 1) {
                        Text(avatar.name)
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                            .lineLimit(1)
                        Text(contact.instagramHandle)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(StudioUI.successGreen)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    Spacer(minLength: 0)
                }
                Text(avatar.occupation)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(stage.shortTitle)
                        .font(.system(size: 8.5, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.accentCyan)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(StudioUI.accentCyan.opacity(0.12)))
                    if let last = sessions.first {
                        Text("\(last.debrief.gradeText) · \(sessions.count) charlas")
                            .font(.system(size: 8.5, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.mutedWhite)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(StudioUI.mutedWhite)
                }
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [avatar.palette.backdropTop.color.opacity(0.60), StudioUI.cardSurface],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(avatar.palette.accent.color.opacity(0.30), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Abrir contacto \(avatar.name), \(contact.instagramHandle)")
    }

    // MARK: Tus personajes

    private var personajesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("TUS PERSONAJES", subtitle: "Los de siempre y los que creaste tú.")
            ForEach(viewModel.avatars) { avatar in
                characterCard(avatar)
            }
        }
    }

    private func characterCard(_ avatar: AvatarProfile) -> some View {
        let sessions = viewModel.sessions(for: avatar.id)
        let stats = viewModel.stats(for: avatar.id)
        let isSelected = avatar.id == viewModel.selectedAvatarID
        return Button(action: {
            viewModel.selectAvatar(id: avatar.id)
            detailAvatar = avatar
        }) {
            HStack(spacing: 12) {
                ArrianeAvatarView(
                    state: .amused,
                    audioLevel: 0,
                    inputLevel: 0,
                    size: 58,
                    palette: avatar.palette,
                    accessory: avatar.accessory,
                    accessibilityName: avatar.name
                )
                .frame(width: 68, height: 68)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(avatar.name)
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                            .lineLimit(1)
                        Text("\(avatar.age)")
                            .font(.system(size: 8.5, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.arrianeRose)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(StudioUI.arrianeRose.opacity(0.16)))
                        if avatar.id == AvatarCatalog.arrianeID {
                            Text("PRINCIPAL")
                                .font(.system(size: 7, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.amberGold)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(StudioUI.amberGold.opacity(0.14)))
                        } else if !avatar.isBuiltIn {
                            Text("TUYO")
                                .font(.system(size: 7, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.accentCyan)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(StudioUI.accentCyan.opacity(0.14)))
                        }
                        Spacer(minLength: 0)
                    }
                    Text(avatar.contextTitle)
                        .font(.system(size: 10.5, weight: .black, design: .monospaced))
                        .foregroundColor(avatar.palette.accent.color)
                        .lineLimit(1)
                    Text(avatar.occupation)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .lineLimit(1)
                    HStack(spacing: 8) {
                        miniStat(icon: "bubble.left.and.bubble.right.fill", value: "\(stats.totalSessions)", tint: StudioUI.arrianeRose)
                        miniStat(icon: "star.fill", value: stats.averageGradeOutOf10.map { String(format: "%.1f", $0) } ?? "—", tint: StudioUI.amberGold)
                        miniStat(icon: "book.closed.fill", value: viewModel.memory(for: avatar.id).relationship?.stage.shortTitle ?? "Inicio", tint: StudioUI.accentCyan)
                        Spacer(minLength: 0)
                        if isSelected {
                            Text("ACTIVO")
                                .font(.system(size: 7.5, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.successGreen)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .black))
                            .foregroundColor(StudioUI.mutedWhite)
                    }
                    if let last = sessions.first {
                        Text("Última: \(last.debrief.headline)")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(StudioUI.mutedWhite)
                            .lineLimit(1)
                    }
                }
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                avatar.palette.backdropTop.color.opacity(0.66),
                                StudioUI.cardSurface
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(
                        isSelected
                            ? avatar.palette.accent.color.opacity(0.75)
                            : avatar.palette.accent.color.opacity(0.22),
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Abrir el perfil de \(avatar.name)")
    }

    private func miniStat(icon: String, value: String, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 8.5, weight: .bold))
                .foregroundColor(tint)
            Text(value)
                .font(.system(size: 8.5, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.secondaryWhite)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color.black.opacity(0.22)))
    }

    private func sectionTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.arrianeRose)
                .tracking(1.3)
            Text(subtitle)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.mutedWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var addAvatarCard: some View {
        VStack(spacing: 10) {
            Button(action: {
                let profile = viewModel.addRandomAvatar()
                detailAvatar = profile
            }) {
                HStack(spacing: 11) {
                    ZStack {
                        Circle()
                            .fill(StudioUI.accentCyan.opacity(0.14))
                            .frame(width: 42, height: 42)
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(StudioUI.accentCyan)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Generar avatar al azar")
                            .font(.system(size: 14, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                        Text("Nombre poco común, contexto y ropa nuevos.")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(StudioUI.mutedWhite)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "sparkles")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(StudioUI.amberGold)
                }
                .padding(13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(StudioUI.cardSurface))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button(action: { showCreateAvatar = true }) {
                HStack(spacing: 7) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text("Crear avatar personalizado")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                }
                .foregroundColor(StudioUI.accentCyan)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(Capsule().fill(StudioUI.accentCyan.opacity(0.10)))
                .overlay(Capsule().stroke(StudioUI.accentCyan.opacity(0.30), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: CTA fijo

    private func fixedCallCTA(action: @escaping () -> Void) -> some View {
        let accent = StudioUI.arrianeRose
        return VStack(spacing: 0) {
            Button(action: action) {
                HStack(spacing: 10) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 16, weight: .black))
                    Text("Entrar a un lugar")
                        .font(.system(size: 17, weight: .black, design: .rounded))
                    Spacer()
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.system(size: 15, weight: .black))
                }
                .foregroundColor(.black)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .background(
                    LinearGradient(
                        colors: [accent, StudioUI.arrianeCoral],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(Capsule())
                .shadow(color: accent.opacity(0.4), radius: 14, x: 0, y: 6)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Baja a la lista de lugares para entrar y conocer gente nueva")
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 18)
        .background(
            LinearGradient(
                colors: [StudioUI.sheetBackground.opacity(0.0), StudioUI.sheetBackground],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 110)
        )
    }

    private var disclaimer: some View {
        Text("Los avatares son personajes de roleplay, no personas reales. Práctica de conversación entre adultos, sin contenido sexual ni manipulación.")
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundColor(StudioUI.mutedWhite)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.top, 6)
    }
}
