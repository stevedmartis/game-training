import SwiftUI

/// Pantalla principal de Conversación: lugares con cast efímero y contactos
/// guardados (avatares con Instagram). Los personajes propios se gestionan desde
/// el drawer del inicio; aquí solo se muestran los lugares y los contactos.
public struct ConversationLobbyView: View {
    @ObservedObject var viewModel: ConversationViewModel

    @State private var detailAvatar: AvatarProfile?
    @State private var activeLocation: LocationDefinition?
    @State private var showContactsSheet = false
    @State private var showCreateConversation = false
    @State private var pendingCreatedLocation: LocationDefinition?

    public init(viewModel: ConversationViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        ZStack {
            StudioUI.sheetBackground.ignoresSafeArea()

            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        intro
                        createConversationCard
                        lugaresSection
                            .id("lugares")
                        contactosSection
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
        .sheet(isPresented: $showContactsSheet) {
            ContactsSheetView(viewModel: viewModel)
        }
        .sheet(isPresented: $showCreateConversation, onDismiss: {
            if let created = pendingCreatedLocation {
                pendingCreatedLocation = nil
                activeLocation = created
            }
        }) {
            CreateConversationView(viewModel: viewModel) { location in
                pendingCreatedLocation = location
            }
        }
    }

    // MARK: Intro

    private var intro: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Elige a quién conocer")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
            Text("Entra a un lugar y conoce gente nueva, o crea tu propia conversación con lugar, personaje y contexto.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Crear conversación propia

    private var createConversationCard: some View {
        Button(action: { showCreateConversation = true }) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 46, height: 46)
                    Image(systemName: "plus.bubble.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(StudioUI.primaryWhite)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Crear conversación propia")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                    Text("Elige un lugar o crea uno nuevo, define el personaje y su contexto. Quedará como una card dentro del lugar.")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(StudioUI.mutedWhite)
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(StudioUI.cardSurface))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(StudioUI.selectedBorder.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Crear conversación propia. Elige lugar o crea uno nuevo, define el personaje y su contexto.")
    }

    // MARK: Lugares

    private var lugaresSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("LUGARES", subtitle: "Entra y conoce a 3–5 personas nuevas. También están tus lugares con personajes propios.")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(viewModel.allLocations) { location in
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
                    Text(viewModel.locationHint(for: location))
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
                .foregroundColor(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule().fill(StudioUI.brandBlueGradient))
                .shadow(color: StudioUI.brandBlue.opacity(0.30), radius: 4, x: 0, y: 1)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 142, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(StudioUI.cardSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(location.accent.color.opacity(0.30), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Entrar a \(location.name). \(viewModel.locationHint(for: location)).")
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
                contactsSummaryCard
            }
        }
    }

    private var contactsSummaryCard: some View {
        Button(action: { showContactsSheet = true }) {
            HStack(spacing: 12) {
                contactAvatarStack
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(viewModel.contacts.count) \(viewModel.contacts.count == 1 ? "contacto" : "contactos")")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                    Text(contactStatusSummary)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Abrir")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(StudioUI.mutedWhite)
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(StudioUI.cardSurface))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Abrir contactos guardados")
    }

    /// Avatares apilados en miniatura (máx. 4 + contador).
    private var contactAvatarStack: some View {
        let shown = Array(viewModel.contacts.prefix(4))
        return ZStack(alignment: .leading) {
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, contact in
                ArrianeAvatarView(
                    state: .idle,
                    audioLevel: 0,
                    inputLevel: 0,
                    size: 34,
                    palette: contact.avatar.palette,
                    accessory: contact.avatar.accessory,
                    accessibilityName: contact.avatar.name
                )
                .frame(width: 34, height: 34)
                .overlay(
                    Circle()
                        .stroke(StudioUI.sheetBackground, lineWidth: 2)
                )
                .offset(x: CGFloat(index) * 20)
            }
            if viewModel.contacts.count > shown.count {
                Text("+\(viewModel.contacts.count - shown.count)")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(StudioUI.controlBlackContainer))
                    .overlay(Circle().stroke(StudioUI.sheetBackground, lineWidth: 2))
                    .offset(x: CGFloat(shown.count) * 20)
            }
        }
        .frame(width: 34 + CGFloat(min(viewModel.contacts.count, 4)) * 20, height: 34, alignment: .leading)
    }

    private var contactStatusSummary: String {
        let stages = viewModel.contacts.map {
            viewModel.memory(for: $0.avatarID).relationship?.stage ?? .instagram
        }
        let instagram = stages.filter { $0 == .instagram }.count
        let whatsapp = stages.filter { $0 == .whatsapp }.count
        let cita = stages.filter { $0 == .encuentro }.count
        var parts: [String] = []
        if instagram > 0 { parts.append("\(instagram) en Instagram") }
        if whatsapp > 0 { parts.append("\(whatsapp) en WhatsApp") }
        if cita > 0 { parts.append("\(cita) en cita") }
        if parts.isEmpty { parts.append("Con Instagram conseguido") }
        return parts.joined(separator: " · ")
    }

    // MARK: CTA fijo

    private func fixedCallCTA(action: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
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
                .foregroundColor(StudioUI.primaryButtonForeground)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .background(StudioUI.primaryButtonBackground)
                .clipShape(Capsule())
                .shadow(color: Color.white.opacity(0.18), radius: 14, x: 0, y: 6)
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

    private func sectionTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.mutedWhite)
                .tracking(1.3)
            Text(subtitle)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.mutedWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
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
