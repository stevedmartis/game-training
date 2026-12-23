import SwiftUI

/// Tarjeta grande y estándar (monocromática) para un avatar: se usa tanto en la
/// hoja de «Tus personajes» como en la de «Contactos». El color del avatar se
/// limita a su retrato; el resto de la tarjeta usa el sistema negro/blanco.
struct AvatarListCard: View {
    @ObservedObject var viewModel: ConversationViewModel
    let avatar: AvatarProfile
    let contact: ContactRecord?
    let isActive: Bool
    let onTap: () -> Void

    private var sessions: [ConversationSessionRecord] { viewModel.sessions(for: avatar.id) }
    private var stats: ConversationStats { viewModel.stats(for: avatar.id) }
    private var stage: RelationshipStage {
        viewModel.memory(for: avatar.id).relationship?.stage ?? .primerEncuentro
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ArrianeAvatarView(
                    state: .amused,
                    audioLevel: 0,
                    inputLevel: 0,
                    size: 56,
                    palette: avatar.palette,
                    accessory: avatar.accessory,
                    accessibilityName: avatar.name
                )
                .frame(width: 66, height: 66)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(avatar.name)
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                            .lineLimit(1)
                        Text("\(avatar.age)")
                            .font(.system(size: 8.5, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.secondaryWhite)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                        if contact != nil {
                            Text("CONTACTO")
                                .font(.system(size: 7, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.successGreen)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(StudioUI.successGreen.opacity(0.14)))
                        }
                        Spacer(minLength: 0)
                    }
                    Text(avatar.contextTitle)
                        .font(.system(size: 10.5, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .lineLimit(1)
                    Text(contact?.instagramHandle ?? avatar.occupation)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundColor(contact != nil ? StudioUI.successGreen : StudioUI.mutedWhite)
                        .lineLimit(1)
                    HStack(spacing: 8) {
                        miniStat(icon: "bubble.left.and.bubble.right.fill", value: "\(stats.totalSessions)")
                        miniStat(icon: "star.fill", value: stats.averageGradeOutOf10.map { String(format: "%.1f", $0) } ?? "—")
                        miniStat(icon: "book.closed.fill", value: stage.shortTitle)
                        Spacer(minLength: 0)
                        if isActive {
                            Text("ACTIVO")
                                .font(.system(size: 7.5, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.primaryWhite)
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
                    .fill(StudioUI.cardSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(
                        isActive ? StudioUI.selectedBorder : StudioUI.subtleBorder,
                        lineWidth: isActive ? 1.4 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Abrir el perfil de \(avatar.name)")
    }

    private func miniStat(icon: String, value: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 8.5, weight: .bold))
                .foregroundColor(StudioUI.secondaryWhite)
            Text(value)
                .font(.system(size: 8.5, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.secondaryWhite)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color.black.opacity(0.22)))
    }
}

/// Hoja con la lista de personajes propios (Ariane primero) y las acciones para
/// generar o crear avatares. Accesible desde el drawer lateral del inicio.
struct CharactersSheetView: View {
    @ObservedObject var viewModel: ConversationViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var detailAvatar: AvatarProfile?
    @State private var showCreateAvatar = false

    var body: some View {
        ZStack {
            StudioUI.sheetBackground.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    ForEach(viewModel.avatars) { avatar in
                        AvatarListCard(
                            viewModel: viewModel,
                            avatar: avatar,
                            contact: nil,
                            isActive: avatar.id == viewModel.selectedAvatarID
                        ) {
                            viewModel.selectAvatar(id: avatar.id)
                            detailAvatar = avatar
                        }
                    }
                    addAvatarActions
                    disclaimer
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
        }
        .sheet(item: $detailAvatar) { avatar in
            AvatarDetailView(viewModel: viewModel, avatar: avatar)
        }
        .sheet(isPresented: $showCreateAvatar) {
            CreateAvatarView(viewModel: viewModel)
        }
        .onChange(of: viewModel.phase) { newPhase in
            guard newPhase != .idle else { return }
            dismiss()
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("TUS PERSONAJES")
                    .font(.system(size: 10.5, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.mutedWhite)
                    .tracking(1.2)
                Text("Los de siempre y los que creaste tú")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
            }
            Spacer(minLength: 0)
            Button(action: { dismiss() }) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .black))
                    .foregroundColor(StudioUI.primaryWhite)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(StudioUI.controlBlackContainer))
                    .overlay(Circle().stroke(StudioUI.subtleBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cerrar")
        }
    }

    private var addAvatarActions: some View {
        VStack(spacing: 10) {
            Button(action: {
                let profile = viewModel.addRandomAvatar()
                detailAvatar = profile
            }) {
                HStack(spacing: 11) {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.08))
                            .frame(width: 42, height: 42)
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(StudioUI.primaryWhite)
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
                .foregroundColor(StudioUI.primaryWhite)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(Capsule().fill(Color.white.opacity(0.06)))
                .overlay(Capsule().stroke(StudioUI.subtleBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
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

/// Hoja con los contactos guardados (avatares de lugar a los que ya conseguiste
/// su Instagram/WhatsApp). Cada uno aparece en tarjeta grande para seguir hablando.
struct ContactsSheetView: View {
    @ObservedObject var viewModel: ConversationViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var detailAvatar: AvatarProfile?

    /// Solo los contactos con etapa avanzada (Instagram o posterior).
    private var eligibleContacts: [ContactRecord] {
        viewModel.contacts.filter { contact in
            let stage = viewModel.memory(for: contact.avatarID).relationship?.stage ?? .primerEncuentro
            return stage != .primerEncuentro
        }
    }

    var body: some View {
        ZStack {
            StudioUI.sheetBackground.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    if eligibleContacts.isEmpty {
                        emptyState
                    } else {
                        ForEach(eligibleContacts) { contact in
                            AvatarListCard(
                                viewModel: viewModel,
                                avatar: contact.avatar,
                                contact: contact,
                                isActive: contact.avatarID == viewModel.selectedAvatarID
                            ) {
                                viewModel.selectAvatar(id: contact.avatarID)
                                detailAvatar = contact.avatar
                            }
                        }
                    }
                    disclaimer
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
        }
        .sheet(item: $detailAvatar) { avatar in
            AvatarDetailView(viewModel: viewModel, avatar: avatar)
        }
        .onChange(of: viewModel.phase) { newPhase in
            guard newPhase != .idle else { return }
            dismiss()
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("CONTACTOS")
                    .font(.system(size: 10.5, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.mutedWhite)
                    .tracking(1.2)
                Text("Sigue hablando con ellos")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
            }
            Spacer(minLength: 0)
            Button(action: { dismiss() }) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .black))
                    .foregroundColor(StudioUI.primaryWhite)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(StudioUI.controlBlackContainer))
                    .overlay(Circle().stroke(StudioUI.subtleBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cerrar")
        }
    }

    private var emptyState: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "person.crop.circle.badge.plus")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(StudioUI.mutedWhite)
                .padding(.top, 1)
            Text("Aún no tienes contactos con Instagram o WhatsApp. Entra a un lugar, consigue el Instagram de alguien y guarda la sesión para que aparezca aquí.")
                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(StudioUI.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
    }

    private var disclaimer: some View {
        Text("Los contactos son personajes de roleplay, no personas reales. Práctica de conversación entre adultos, sin contenido sexual ni manipulación.")
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundColor(StudioUI.mutedWhite)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
    }
}
