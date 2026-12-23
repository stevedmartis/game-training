import SwiftUI

/// Vista de un lugar: muestra el cast efímero generado para esta visita.
/// Al salir del lugar el cast desaparece; solo los encuentros promocionados a
/// contacto (tras conseguir su Instagram y guardar la sesión) sobreviven.
struct LocationCastView: View {
    @ObservedObject var viewModel: ConversationViewModel
    let location: LocationDefinition

    @Environment(\.dismiss) private var dismiss
    @State private var detailAvatar: AvatarProfile?

    private var cast: LocationCast? {
        guard viewModel.currentLocation?.id == location.id else { return nil }
        return viewModel.currentCast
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
                        ephemeralNote
                        castSection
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
                tagPill(icon: "person.3.fill", text: "\(cast?.members.count ?? 0) personas en esta visita", tint: location.accent.color)
                if let scene = cast?.members.first?.contextTitle {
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
        let isApproaching = viewModel.isApproaching(avatarID: member.id)

        return Group {
            if isApproaching {
                memberCardSurface(
                    member: resolved,
                    isContact: isContact,
                    isApproaching: true,
                    progress: viewModel.approachProgress(for: member.id),
                    remainingSeconds: viewModel.approachRemainingSeconds
                )
            } else {
                Button(action: {
                    if isContact {
                        detailAvatar = resolved
                    } else {
                        viewModel.approachEncounter(avatarID: member.id)
                    }
                }) {
                    memberCardSurface(
                        member: resolved,
                        isContact: isContact,
                        isApproaching: false,
                        progress: 0,
                        remainingSeconds: 0
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(member.name). \(member.outfit). \(member.activity). \(isContact ? "Contacto guardado" : "Encuentro efímero"). \(isContact ? "Toca para abrir el contacto." : "Toca para acercarte.")")
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isApproaching)
    }

    private func memberCardSurface(
        member: AvatarProfile,
        isContact: Bool,
        isApproaching: Bool,
        progress: Double,
        remainingSeconds: Int
    ) -> some View {
        let clampedProgress = min(1, max(0, progress))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    if isApproaching {
                        Circle()
                            .stroke(Color.white.opacity(0.12), lineWidth: 3)
                        Circle()
                            .trim(from: 0, to: clampedProgress)
                            .stroke(StudioUI.primaryWhite, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 0.9), value: clampedProgress)
                    }
                    ArrianeAvatarView(
                        state: .amused,
                        audioLevel: 0,
                        inputLevel: 0,
                        size: 78,
                        palette: member.palette,
                        accessory: member.accessory,
                        accessibilityName: member.name
                    )
                }
                .frame(width: 90, height: 90)

                VStack(alignment: .leading, spacing: 6) {
                    Text(member.name)
                        .font(.system(size: 19, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                    appearanceLine(icon: "tshirt.fill", text: member.outfit, tint: StudioUI.secondaryWhite)
                    appearanceLine(icon: "figure.walk", text: member.activity, tint: StudioUI.primaryWhite)
                }
            }

            if isApproaching {
                approachingFooter(
                    name: member.name,
                    progress: clampedProgress,
                    remainingSeconds: remainingSeconds
                )
            } else {
                HStack(spacing: 4) {
                    Spacer(minLength: 0)
                    Text(isContact ? "Abrir contacto" : "Acercarse")
                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .black))
                }
                .foregroundColor(StudioUI.primaryWhite)
            }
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
                    isApproaching
                        ? StudioUI.primaryWhite.opacity(0.55)
                        : (isContact ? StudioUI.successGreen.opacity(0.55) : StudioUI.subtleBorder),
                    lineWidth: (isApproaching || isContact) ? 1.4 : 1
                )
        )
    }

    /// Progreso del acercamiento dentro de la propia tarjeta: barra, segundos
    /// restantes y cancelación sin salir de la lista ni abrir otra pantalla.
    private func approachingFooter(name: String, progress: Double, remainingSeconds: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.12))
                    Capsule()
                        .fill(StudioUI.primaryWhite)
                        .frame(width: max(4, proxy.size.width * CGFloat(progress)))
                        .animation(.linear(duration: 0.9), value: progress)
                }
            }
            .frame(height: 5)

            HStack(spacing: 8) {
                Text("Acercándote… \(max(0, remainingSeconds)) s")
                    .font(.system(size: 10.5, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.primaryWhite)
                    .monospacedDigit()
                Spacer(minLength: 4)
                Button(action: { viewModel.cancelApproach() }) {
                    HStack(spacing: 4) {
                        Image(systemName: "xmark")
                            .font(.system(size: 8.5, weight: .black))
                        Text("Cancelar")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                    }
                    .foregroundColor(StudioUI.secondaryWhite)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.white.opacity(0.07)))
                    .overlay(Capsule().stroke(StudioUI.subtleBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancelar acercamiento a \(name)")
            }
        }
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
