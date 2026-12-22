import SwiftUI

/// Detalle de un avatar: contexto, historia, estadísticas, configuración de sesión,
/// últimas sesiones, reinicio y botón para llamar o escribir.
struct AvatarDetailView: View {
    @ObservedObject var viewModel: ConversationViewModel
    let avatar: AvatarProfile

    @Environment(\.dismiss) private var dismiss
    @State private var showPersonalization = false
    @State private var showResetConfirmation = false
    @State private var showDeleteConfirmation = false

    private var sessions: [ConversationSessionRecord] { viewModel.sessions(for: avatar.id) }
    private var stats: ConversationStats { viewModel.stats(for: avatar.id) }
    private var memory: ArrianeMemory { viewModel.memory(for: avatar.id) }
    private var profile: RelationshipProfile { memory.relationship ?? RelationshipProfile(avatarID: avatar.id) }
    private var contactRecord: ContactRecord? { viewModel.contact(for: avatar.id) }
    private var isContact: Bool { avatar.origin == .contact || contactRecord != nil }
    private var isEncounter: Bool { avatar.origin == .locationEncounter && !isContact }
    private var locationName: String {
        LocationCatalog.location(id: avatar.locationID ?? "")?.name ?? "un lugar"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                StudioUI.sheetBackground.ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        heroCard
                        if isContact {
                            contactContinuityCard
                            contactOpenersCard
                        } else {
                            contextCard
                            if isEncounter {
                                encounterNoteCard
                            }
                        }
                        storyCard
                        statsGrid
                        modeSection
                        difficultySection
                        personalizationCard
                        memoryCard
                        historySection
                        resetButtons
                        disclaimer
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
                    .padding(.bottom, 130)
                }

                VStack {
                    Spacer()
                    callCTA
                }
                .ignoresSafeArea(.keyboard)
            }
            .navigationTitle(avatar.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                        .foregroundColor(StudioUI.secondaryWhite)
                }
            }
            .toolbarBackground(StudioUI.sheetBackground, for: .navigationBar)
        }
        .confirmationDialog(
            "¿Empezar la historia con \(avatar.name) de cero?",
            isPresented: $showResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("Empezar de cero", role: .destructive) {
                viewModel.resetStoryFromLobby()
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Se borrarán las sesiones, estadísticas y memoria de \(avatar.name): vuelve a Primer encuentro con Chispa y Conexión a 0. También se descuenta el XP ganado en esas charlas.")
        }
        .confirmationDialog(
            isContact ? "¿Eliminar el contacto de \(avatar.name)?" : "¿Eliminar a \(avatar.name)?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button(isContact ? "Eliminar contacto" : "Eliminar avatar", role: .destructive) {
                if isContact {
                    viewModel.deleteContact(id: avatar.id)
                } else {
                    viewModel.deleteAvatar(id: avatar.id)
                }
                dismiss()
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text(isContact
                 ? "Se quitará \(avatar.name) de Contactos. Su historial guardado se conserva en las sesiones."
                 : "Se quitará este avatar de la lista. Su historial guardado no se borra salvo que reinicies su historia antes.")
        }
    }

    // MARK: Hero

    private var heroCard: some View {
        VStack(spacing: 10) {
            ArrianeAvatarView(
                state: .amused,
                audioLevel: 0,
                inputLevel: 0,
                size: 150,
                palette: avatar.palette,
                accessory: avatar.accessory,
                accessibilityName: avatar.name
            )

            HStack(spacing: 8) {
                Text(avatar.name)
                    .font(.system(size: 25, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                Text("\(avatar.age)")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.arrianeRose)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(StudioUI.arrianeRose.opacity(0.16)))
                    .overlay(Capsule().stroke(StudioUI.arrianeRose.opacity(0.4), lineWidth: 0.8))
                Text("IA")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.arrianeViolet)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(StudioUI.arrianeViolet.opacity(0.16)))
                    .overlay(Capsule().stroke(StudioUI.arrianeViolet.opacity(0.4), lineWidth: 0.8))
                if isContact {
                    Text("CONTACTO")
                        .font(.system(size: 8, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.successGreen)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(StudioUI.successGreen.opacity(0.16)))
                        .overlay(Capsule().stroke(StudioUI.successGreen.opacity(0.4), lineWidth: 0.8))
                } else if isEncounter {
                    Text("ENCUENTRO")
                        .font(.system(size: 8, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.amberGold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(StudioUI.amberGold.opacity(0.16)))
                        .overlay(Capsule().stroke(StudioUI.amberGold.opacity(0.4), lineWidth: 0.8))
                } else if !avatar.isBuiltIn {
                    Text("TUYO")
                        .font(.system(size: 8, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.accentCyan)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(StudioUI.accentCyan.opacity(0.16)))
                }
            }

            Text(avatar.occupation)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .multilineTextAlignment(.center)

            Text(avatar.personality)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [avatar.palette.backdropTop.color, avatar.palette.backdropBottom.color],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [avatar.palette.accent.color.opacity(0.55), avatar.palette.accentSecondary.color.opacity(0.35)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
    }

    // MARK: Contexto

    private var contextCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "CONTEXTO Y ESCENA", icon: "mappin.and.ellipse")
            contextRow(icon: "mappin.circle.fill", title: "Lugar", value: avatar.location, tint: avatar.palette.accent.color)
            contextRow(icon: "figure.walk", title: "Actividad", value: avatar.activity, tint: StudioUI.accentCyan)
            contextRow(icon: "tshirt.fill", title: "Ropa", value: avatar.outfit, tint: StudioUI.amberGold)
            contextRow(icon: "text.quote", title: "Situación", value: avatar.situation, tint: StudioUI.arrianeRose)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(StudioUI.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
    }

    private func contextRow(icon: String, title: String, value: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(tint)
                .frame(width: 18)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(title.uppercased())
                    .font(.system(size: 8.5, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.mutedWhite)
                Text(value)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Contacto guardado (continuidad sin card de lugar)

    private var contactContinuityCard: some View {
        let stage = profile.meters.stage
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                sectionHeader(title: "CONTACTO GUARDADO", icon: "person.crop.circle.badge.checkmark")
                Spacer()
                Text(contactRecord?.instagramHandle ?? avatar.instagramHandle)
                    .font(.system(size: 10.5, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.successGreen)
            }
            contextRow(
                icon: "bubble.left.and.bubble.right.fill",
                title: "Escena actual",
                value: contactSceneText(stage),
                tint: StudioUI.accentCyan
            )
            contextRow(
                icon: "camera.fill",
                title: "Instagram",
                value: contactRecord?.instagramHandle ?? avatar.instagramHandle,
                tint: StudioUI.successGreen
            )
            contextRow(
                icon: "mappin.circle.fill",
                title: "Se conocieron en",
                value: locationName,
                tint: avatar.palette.accent.color
            )
            if let agreed = profile.agreedNextStep, !agreed.isEmpty {
                contextRow(icon: "handshake.fill", title: "Lo que quedaron", value: agreed, tint: StudioUI.amberGold)
            }
            if let recap = profile.sessionRecaps.last, !recap.isEmpty {
                contextRow(icon: "clock.arrow.circlepath", title: "Última charla", value: recap, tint: StudioUI.arrianeRose)
            }
            if !profile.openThreads.isEmpty {
                contextRow(icon: "list.bullet", title: "Pendientes", value: profile.openThreads.joined(separator: " · "), tint: StudioUI.secondaryWhite)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(LinearGradient(colors: [StudioUI.successGreen.opacity(0.10), StudioUI.cardSurface], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(StudioUI.successGreen.opacity(0.32), lineWidth: 1))
    }

    private func contactSceneText(_ stage: RelationshipStage) -> String {
        switch stage {
        case .primerEncuentro:
            return "Contacto guardado: se conocen y pueden retomar la conversación cuando quieran."
        case .instagram:
            return "Se siguen en Instagram. La conversación sigue por mensajes directos y una historia suya."
        case .whatsapp:
            return "Ya tienen WhatsApp. El chat está abierto para retomar lo que quedó pendiente."
        case .encuentro:
            return "Quedaron en verse. La cita es el siguiente paso de la historia."
        }
    }

    private var contactOpenersCard: some View {
        let openers = LocalConversationDebriefer.continuityOpeners(for: avatar, memory: memory)
        return VStack(alignment: .leading, spacing: 9) {
            sectionHeader(title: "PARA RETOMAR LA CHARLA", icon: "sparkles")
            ForEach(openers, id: \.self) { opener in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "quote.bubble.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(StudioUI.accentCyan)
                        .padding(.top, 1)
                    Text(opener)
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.04)))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(StudioUI.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
    }

    private var encounterNoteCard: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "hourglass")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(StudioUI.amberGold)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text("Encuentro efímero en \(locationName)")
                    .font(.system(size: 12.5, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                Text("Está aquí de paso. Si consigues su Instagram y terminas la sesión, se guardará como contacto; si no, desaparecerá al salir del lugar.")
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

    // MARK: Historia

    private var storyCard: some View {
        let meters = profile.meters
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionHeader(title: "HISTORIA CON \(avatar.name.uppercased())", icon: "book.closed.fill")
                Spacer()
                Text(meters.stage.shortTitle)
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.arrianeRose)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(StudioUI.arrianeRose.opacity(0.12)))
                    .overlay(Capsule().stroke(StudioUI.arrianeRose.opacity(0.35), lineWidth: 1))
            }

            HStack(spacing: 6) {
                ForEach(RelationshipStage.allCases, id: \.self) { stage in
                    storyStagePill(stage, current: meters.stage)
                    if stage != RelationshipStage.allCases.last {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 8, weight: .black))
                            .foregroundColor(StudioUI.mutedWhite)
                    }
                }
            }

            storyMeter(title: "Chispa / marco", value: meters.spark, tint: StudioUI.arrianeRose)
            storyMeter(title: "Conexión / comodidad", value: meters.connection, tint: StudioUI.accentCyan)

            Text(profile.isStoryCompleted ? "Historia completada: puedes seguir charlando en modo libre o empezar de cero." : "Objetivo: \(meters.stage.goal).")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .fixedSize(horizontal: false, vertical: true)

            Text(meters.statusTitle)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)

            Text(meters.statusSummary(avatarName: avatar.name))
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)

            if let agreed = profile.agreedNextStep, !agreed.isEmpty {
                Text("Lo que quedaron: \(agreed)")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(StudioUI.accentCyan)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let recap = profile.sessionRecaps.last, !recap.isEmpty {
                Text("Última charla: \(recap)")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !profile.openThreads.isEmpty {
                Text("Pendientes: \(profile.openThreads.joined(separator: " · "))")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.mutedWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !profile.insideJokes.isEmpty {
                Text("Bromas internas: \(profile.insideJokes.joined(separator: " · "))")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.mutedWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(LinearGradient(colors: [StudioUI.arrianeRose.opacity(0.10), StudioUI.arrianeViolet.opacity(0.07)], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(StudioUI.arrianeRose.opacity(0.28), lineWidth: 1))
    }

    private func storyStagePill(_ stage: RelationshipStage, current: RelationshipStage) -> some View {
        let isCurrent = stage == current
        let isPast = RelationshipStage.allCases.firstIndex(of: stage) ?? 0
            < (RelationshipStage.allCases.firstIndex(of: current) ?? 0)
        return HStack(spacing: 4) {
            Image(systemName: stage.icon)
                .font(.system(size: 9, weight: .bold))
            Text(stage.shortTitle)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundColor(isCurrent ? StudioUI.arrianeRose : (isPast ? StudioUI.successGreen : StudioUI.mutedWhite))
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Capsule().fill(isCurrent ? StudioUI.arrianeRose.opacity(0.14) : Color.white.opacity(0.04)))
        .overlay(Capsule().stroke(isCurrent ? StudioUI.arrianeRose.opacity(0.45) : StudioUI.subtleBorder, lineWidth: isCurrent ? 1.2 : 0.8))
    }

    private func storyMeter(title: String, value: Int, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                Spacer()
                Text("\(value)/100")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(tint)
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(LinearGradient(colors: [tint.opacity(0.55), tint], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(5, geometry.size.width * CGFloat(value) / 100.0))
                }
            }
            .frame(height: 7)
        }
    }

    // MARK: Stats

    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            statCard(icon: "bubble.left.and.bubble.right.fill", value: "\(stats.totalSessions)", label: "Sesiones", tint: StudioUI.arrianeRose)
            statCard(icon: "star.fill", value: stats.averageGradeOutOf10.map { String(format: "%.1f", $0) } ?? "—", label: "Nota media", tint: StudioUI.amberGold)
            statCard(icon: "checkmark.shield.fill", value: "\(stats.testsPassed)/\(stats.testsTotal)", label: "Retos superados", tint: StudioUI.successGreen)
            statCard(icon: "clock.fill", value: "\(stats.totalMinutes) min", label: "Tiempo hablando", tint: StudioUI.accentCyan)
        }
    }

    private func statCard(icon: String, value: String, label: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(tint.opacity(0.15))
                    .frame(width: 34, height: 34)
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(tint)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(label)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(StudioUI.mutedWhite)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(StudioUI.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
    }

    // MARK: Modo y dificultad

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "MODO DE SESIÓN", icon: "slider.horizontal.3")
            HStack(spacing: 9) {
                ForEach(ConversationMode.allCases) { mode in
                    let selected = viewModel.mode == mode
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            viewModel.mode = mode
                            if mode == .presion && viewModel.difficulty == .calida {
                                viewModel.difficulty = .exigente
                            }
                        }
                    }) {
                        VStack(spacing: 6) {
                            ZStack {
                                Circle()
                                    .fill(selected ? StudioUI.arrianeRose.opacity(0.22) : Color.white.opacity(0.06))
                                    .frame(width: 36, height: 36)
                                Image(systemName: mode.iconName)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(selected ? StudioUI.arrianeRose : StudioUI.secondaryWhite)
                            }
                            Text(mode.title)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundColor(StudioUI.primaryWhite)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Text(mode.badge)
                                .font(.system(size: 7.5, weight: .black, design: .monospaced))
                                .foregroundColor(selected ? StudioUI.arrianeRose : StudioUI.mutedWhite)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 6)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(selected ? StudioUI.arrianeRose.opacity(0.12) : StudioUI.cardSurface))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(selected ? StudioUI.arrianeRose.opacity(0.75) : StudioUI.subtleBorder, lineWidth: selected ? 1.4 : 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(viewModel.mode.subtitle)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 2)
        }
    }

    private var difficultySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "NIVEL DE RETO", icon: "flame.fill")
            HStack(spacing: 8) {
                ForEach(ConversationDifficulty.allCases) { level in
                    let selected = viewModel.difficulty == level
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.18)) { viewModel.difficulty = level }
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: level.iconName)
                                .font(.system(size: 11, weight: .bold))
                            Text(level.title)
                                .font(.system(size: 12, weight: selected ? .black : .semibold, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .foregroundColor(selected ? .black : StudioUI.secondaryWhite)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(selected ? StudioUI.arrianeRose : StudioUI.chipInactiveContainer))
                        .overlay(Capsule().stroke(selected ? Color.clear : StudioUI.subtleBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(viewModel.difficulty.subtitle)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 2)
        }
    }

    // MARK: Personalización

    private var personalizationCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: {
                withAnimation(.easeInOut(duration: 0.22)) { showPersonalization.toggle() }
            }) {
                HStack(spacing: 9) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(StudioUI.arrianeViolet.opacity(0.16))
                            .frame(width: 32, height: 32)
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(StudioUI.arrianeViolet)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Personalizar la sesión")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                        Text("\(viewModel.energy.title) · \(viewModel.scenario.title) · \(viewModel.register.title)")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(StudioUI.mutedWhite)
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .rotationEffect(.degrees(showPersonalization ? 180 : 0))
                }
            }
            .buttonStyle(.plain)

            if showPersonalization {
                VStack(alignment: .leading, spacing: 16) {
                    Divider().background(StudioUI.subtleBorder)

                    VStack(alignment: .leading, spacing: 8) {
                        subHeader("ENERGÍA DEL PERSONAJE")
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                            ForEach(ArrianeEnergy.allCases) { energy in
                                energyCard(energy)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        subHeader("ESCENARIO")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(ConversationScenario.allCases) { scenario in
                                    selectablePill(title: scenario.title, icon: scenario.iconName, selected: viewModel.scenario == scenario) {
                                        viewModel.scenario = scenario
                                    }
                                }
                            }
                            .padding(.vertical, 1)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        subHeader("REGISTRO DE LENGUA")
                        HStack(spacing: 8) {
                            ForEach(ConversationRegister.allCases) { register in
                                selectablePill(title: register.title, icon: register.iconName, selected: viewModel.register == register, fillWidth: true) {
                                    viewModel.register = register
                                }
                            }
                        }
                        Text(viewModel.register.voiceAccentHint)
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(StudioUI.secondaryWhite)
                    }
                }
                .padding(.top, 14)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(StudioUI.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
    }

    private func energyCard(_ energy: ArrianeEnergy) -> some View {
        let selected = viewModel.energy == energy
        return Button(action: { viewModel.energy = energy }) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: energy.iconName)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(selected ? StudioUI.arrianeViolet : StudioUI.secondaryWhite)
                    Text(energy.title)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                Text(energy.subtitle)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.mutedWhite)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineLimit(3)
            }
            .padding(11)
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(selected ? StudioUI.arrianeViolet.opacity(0.14) : Color.white.opacity(0.035)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(selected ? StudioUI.arrianeViolet.opacity(0.7) : StudioUI.subtleBorder, lineWidth: selected ? 1.3 : 1))
        }
        .buttonStyle(.plain)
    }

    private func selectablePill(title: String, icon: String, selected: Bool, fillWidth: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                Text(title)
                    .font(.system(size: 11, weight: selected ? .black : .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundColor(selected ? StudioUI.primaryWhite : StudioUI.secondaryWhite)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .frame(maxWidth: fillWidth ? .infinity : nil)
            .background(Capsule().fill(selected ? StudioUI.arrianeRose.opacity(0.18) : Color.white.opacity(0.04)))
            .overlay(Capsule().stroke(selected ? StudioUI.arrianeRose.opacity(0.55) : StudioUI.subtleBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: Memoria

    private var memoryCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionHeader(title: "MEMORIA CON \(avatar.name.uppercased())", icon: "brain.head.profile")
            if let name = memory.userName, !name.isEmpty {
                memoryLine(icon: "person.fill", text: "Te llamas \(name).")
            }
            if !memory.topics.isEmpty {
                memoryLine(icon: "tag.fill", text: "Temas: \(memory.topics.joined(separator: ", ")).")
            }
            if memory.totalSessions > 0 {
                memoryLine(icon: "bubble.left.and.bubble.right.fill", text: "\(memory.totalSessions) sesiones previas.")
            }
            if !profile.userFacts.isEmpty {
                memoryLine(icon: "person.text.rectangle", text: "Hechos: \(profile.userFacts.joined(separator: " · ")).")
            }
            if !profile.arrianeFacts.isEmpty {
                memoryLine(icon: "sparkles", text: "Lo que te contó: \(profile.arrianeFacts.joined(separator: " · ")).")
            }
            if memory.userName == nil, memory.topics.isEmpty, memory.totalSessions == 0, profile.userFacts.isEmpty {
                Text("Todavía no hay recuerdos guardados. La memoria de \(avatar.name) se irá construyendo con cada charla.")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.mutedWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(StudioUI.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
    }

    private func memoryLine(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(StudioUI.accentCyan)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Historial

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "ÚLTIMAS SESIONES", icon: "clock.arrow.circlepath")
            if sessions.isEmpty {
                Text("Aún no hay sesiones con \(avatar.name).")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.mutedWhite)
                    .padding(.vertical, 8)
            } else {
                ForEach(sessions.prefix(8)) { session in
                    Button(action: { openDebrief(session) }) {
                        HStack(spacing: 11) {
                            Text(session.debrief.gradeText)
                                .font(.system(size: 15, weight: .black, design: .rounded))
                                .foregroundColor(.black)
                                .frame(width: 42, height: 42)
                                .background(Circle().fill(StudioUI.arrianeRose))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(session.mode.title) · Nivel \(session.difficulty.rawValue) · \(session.date.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.system(size: 9, weight: .black, design: .monospaced))
                                    .foregroundColor(StudioUI.mutedWhite)
                                    .lineLimit(1)
                                Text(session.debrief.headline)
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundColor(StudioUI.primaryWhite)
                                    .lineLimit(1)
                                Text("\(session.userTurnCount) turnos · +\(session.xpEarned) XP")
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .foregroundColor(StudioUI.secondaryWhite)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(StudioUI.mutedWhite)
                        }
                        .padding(11)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(StudioUI.cardSurface))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Reinicio / borrado

    @ViewBuilder
    private var resetButtons: some View {
        if !isEncounter {
            VStack(spacing: 10) {
                Button(action: { showResetConfirmation = true }) {
                    HStack(spacing: 7) {
                        Image(systemName: "arrow.counterclockwise.circle.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("Empezar de cero con \(avatar.name)")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(StudioUI.arrianeRose)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(StudioUI.arrianeRose.opacity(0.10)))
                    .overlay(Capsule().stroke(StudioUI.arrianeRose.opacity(0.35), lineWidth: 1))
                }
                .buttonStyle(.plain)

                if avatar.origin == .custom || isContact {
                    Button(action: { showDeleteConfirmation = true }) {
                        HStack(spacing: 7) {
                            Image(systemName: "trash.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text(isContact ? "Eliminar contacto" : "Eliminar avatar")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(StudioUI.mutedWhite)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Color.white.opacity(0.04)))
                        .overlay(Capsule().stroke(StudioUI.subtleBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var disclaimer: some View {
        Text("\(avatar.name) es un personaje de roleplay, no una persona real. Práctica de conversación entre adultos, sin contenido sexual ni manipulación.")
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundColor(StudioUI.mutedWhite)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
    }

    // MARK: CTA

    private var callCTA: some View {
        VStack(spacing: 8) {
            Button(action: { start(.voz) }) {
                HStack(spacing: 10) {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 16, weight: .black))
                    Text("Llamar a \(avatar.name)")
                        .font(.system(size: 17, weight: .black, design: .rounded))
                    Spacer()
                    Image(systemName: "waveform.and.mic")
                        .font(.system(size: 15, weight: .black))
                }
                .foregroundColor(.black)
                .padding(.horizontal, 20)
                .padding(.vertical, 15)
                .background(
                    LinearGradient(
                        colors: [avatar.palette.accent.color, StudioUI.arrianeCoral],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(Capsule())
                .shadow(color: avatar.palette.accent.color.opacity(0.4), radius: 14, x: 0, y: 6)
            }
            .buttonStyle(.plain)

            Button(action: { start(.texto) }) {
                HStack(spacing: 6) {
                    Image(systemName: "keyboard.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text("Prefiero escribir a \(avatar.name)")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                }
                .foregroundColor(StudioUI.secondaryWhite)
                .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 14)
        .background(
            LinearGradient(
                colors: [StudioUI.sheetBackground.opacity(0.0), StudioUI.sheetBackground],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 130)
        )
    }

    // MARK: Helpers

    private func sectionHeader(title: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(StudioUI.arrianeRose)
            Text(title)
                .font(.system(size: 10.5, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.secondaryWhite)
                .tracking(1.1)
        }
    }

    private func subHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 9.5, weight: .black, design: .monospaced))
            .foregroundColor(StudioUI.mutedWhite)
            .tracking(0.9)
    }

    private func start(_ mode: ConversationInputMode) {
        viewModel.selectAvatar(id: avatar.id)
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 320_000_000)
            viewModel.startSession(inputMode: mode)
        }
    }

    private func openDebrief(_ session: ConversationSessionRecord) {
        viewModel.selectAvatar(id: avatar.id)
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 320_000_000)
            viewModel.openDebrief(for: session)
        }
    }
}
