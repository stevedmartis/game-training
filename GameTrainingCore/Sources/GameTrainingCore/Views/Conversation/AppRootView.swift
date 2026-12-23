import SwiftUI

/// Pestañas principales de la app.
public enum AppTab: String, CaseIterable, Identifiable, Sendable {
    case home
    case training
    case conversation

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .home: return "Inicio"
        case .training: return "Gaming Training"
        case .conversation: return "Conversación"
        }
    }

    public var eyebrow: String {
        switch self {
        case .home: return "INICIO"
        case .training: return "ENTRENAMIENTO LATERAL"
        case .conversation: return "ROL SOCIAL"
        }
    }

    public var iconName: String {
        switch self {
        case .home: return "house"
        case .training: return "arrow.triangle.branch"
        case .conversation: return "bubble.left.and.bubble.right"
        }
    }

    public var selectedIconName: String {
        switch self {
        case .home: return "house.fill"
        case .training: return "arrow.triangle.branch"
        case .conversation: return "bubble.left.and.bubble.right.fill"
        }
    }
}

/// Raíz de la app: barra superior compartida + bottom nav con Inicio, Gaming Training
/// y Conversación. En Inicio la barra muestra el círculo del usuario (abre un drawer
/// lateral con opciones); en el resto muestra el nombre de la sección, siempre con el
/// mismo diseño. Las sesiones con el avatar activo se muestran a pantalla completa.
public struct AppRootView: View {
    @StateObject private var conversationViewModel: ConversationViewModel
    @State private var selectedTab: AppTab = .home

    @State private var showDrawer = false
    @State private var showResetConfirmation = false
    @State private var showCharactersSheet = false
    @State private var showDiagnostics = false
    @State private var isResetting = false
    /// Se incrementa tras reset o cambio de preferencias para refrescar las pantallas hijas.
    @State private var refreshToken = UUID()
    @State private var voiceMuted = GameStorageService.shared.loadIsVoiceMuted()

    public init(viewModel: ConversationViewModel? = nil) {
        if let viewModel {
            _conversationViewModel = StateObject(wrappedValue: viewModel)
        } else {
            _conversationViewModel = StateObject(wrappedValue: ConversationViewModel())
        }
    }

    private var isOverlayPresented: Bool {
        conversationViewModel.isSessionPresented
    }

    public var body: some View {
        ZStack {
            StudioUI.sheetBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                appBar
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 8)

                Group {
                    switch selectedTab {
                    case .home:
                        HomeDashboardView(
                            conversation: conversationViewModel,
                            refreshToken: refreshToken
                        ) { tab in
                            select(tab)
                        }
                    case .training:
                        UserProfileRoadmapView(
                            conversation: conversationViewModel,
                            resetToken: refreshToken
                        )
                    case .conversation:
                        ConversationLobbyView(viewModel: conversationViewModel)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                ArrianeBottomNav(selectedTab: $selectedTab) { tab in
                    select(tab)
                }
            }
            .opacity(isOverlayPresented ? 0 : 1)
            .disabled(isOverlayPresented)
            .allowsHitTesting(!isOverlayPresented)

            if isOverlayPresented {
                sessionOverlay
                    .zIndex(2)
            }

            if showDrawer {
                drawerOverlay
                    .zIndex(3)
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.24), value: isOverlayPresented)
        .animation(.easeInOut(duration: 0.22), value: conversationViewModel.phase)
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: showDrawer)
        .sheet(isPresented: $showCharactersSheet) {
            CharactersSheetView(viewModel: conversationViewModel)
        }
        .sheet(isPresented: $showDiagnostics) {
            DiagnosticsLogView()
        }
        .alert("Reiniciar todo desde cero", isPresented: $showResetConfirmation) {
            Button("Reiniciar todo", role: .destructive) {
                performReset()
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Se pondrá TODO a 0 como en una instalación nueva: XP, historial de rondas, mundos y ciclos (volverás al Mundo 1), diagnósticos, sesiones, memoria, medidores, relación de todos los avatares, contactos guardados, cast y lugar actuales, avatar activo Ariane y preferencias por defecto. Se generará un Roadmap nuevo con palabras aleatorias. Los avatares personalizados se conservan, pero sin historial ni interacción.")
        }
    }

    private func select(_ tab: AppTab) {
        guard !isOverlayPresented else { return }
        selectedTab = tab
    }

    @ViewBuilder
    private var sessionOverlay: some View {
        if conversationViewModel.phase == .approaching {
            EncounterApproachView(viewModel: conversationViewModel)
                .transition(.opacity)
        } else if conversationViewModel.phase == .debrief,
           let presentation = conversationViewModel.debriefPresentation {
            ConversationDebriefView(viewModel: conversationViewModel, presentation: presentation)
                .transition(.opacity)
        } else {
            LiveConversationView(viewModel: conversationViewModel)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: - Barra superior compartida

    private var appBar: some View {
        HStack(spacing: 12) {
            switch selectedTab {
            case .home:
                Button(action: { withAnimation { showDrawer = true } }) {
                    HStack(spacing: 12) {
                        userCircle
                        VStack(alignment: .leading, spacing: 2) {
                            Text(conversationViewModel.displayUserName)
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.secondaryWhite)
                                .tracking(0.6)
                                .lineLimit(1)
                            Text("Tu progreso")
                                .font(.system(size: 20, weight: .black, design: .rounded))
                                .foregroundColor(StudioUI.primaryWhite)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Abrir menú del usuario")

                Spacer(minLength: 0)

                appBarCircle("gearshape.fill") {
                    withAnimation { showDrawer = true }
                }

            case .training:
                sectionTitleBlock(eyebrow: AppTab.training.eyebrow, title: AppTab.training.title)
                Spacer(minLength: 0)
                appBarCircle(isVoiceOn ? "speaker.wave.2.fill" : "speaker.slash.fill", active: isVoiceOn) {
                    toggleVoice()
                }

            case .conversation:
                sectionTitleBlock(eyebrow: AppTab.conversation.eyebrow, title: AppTab.conversation.title)
                Spacer(minLength: 0)
                appBarCircle("doc.text.magnifyingglass") {
                    showDiagnostics = true
                }
            }
        }
        .frame(height: 46)
    }

    private var userCircle: some View {
        ZStack {
            Circle()
                .fill(StudioUI.controlBlackContainer)
                .overlay(
                    Circle()
                        .stroke(StudioUI.buttonBorder, lineWidth: 1)
                )
            Text(conversationViewModel.userInitials)
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
        }
        .frame(width: 42, height: 42)
    }

    private func sectionTitleBlock(eyebrow: String, title: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(eyebrow)
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.mutedWhite)
                .tracking(1.4)
            Text(title)
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .lineLimit(1)
        }
    }

    private func appBarCircle(_ systemImage: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(StudioUI.primaryWhite)
                .frame(width: 36, height: 36)
                .background(Circle().fill(active ? StudioUI.topButtonActiveWhiteContainer : StudioUI.controlBlackContainer))
                .overlay(Circle().stroke(active ? Color.white.opacity(0.6) : StudioUI.subtleBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var isVoiceOn: Bool {
        !voiceMuted
    }

    private func toggleVoice() {
        voiceMuted.toggle()
        GameStorageService.shared.saveIsVoiceMuted(voiceMuted)
        refreshToken = UUID()
    }

    // MARK: - Drawer lateral

    private var drawerOverlay: some View {
        ZStack(alignment: .leading) {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation { showDrawer = false }
                }

            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        userCircle
                        VStack(alignment: .leading, spacing: 2) {
                            Text(conversationViewModel.displayUserName)
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .foregroundColor(StudioUI.primaryWhite)
                            Text("Game Training")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(StudioUI.mutedWhite)
                        }
                        Spacer(minLength: 0)
                        Button(action: { withAnimation { showDrawer = false } }) {
                            Image(systemName: "xmark")
                                .font(.system(size: 12, weight: .black))
                                .foregroundColor(StudioUI.primaryWhite)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(StudioUI.controlBlackContainer))
                                .overlay(Circle().stroke(StudioUI.subtleBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }

                    Text("MENÚ")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite)
                        .tracking(1.4)
                }
                .padding(18)

                Rectangle()
                    .fill(StudioUI.subtleBorder)
                    .frame(height: 0.6)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 4) {
                        ForEach(AppTab.allCases) { tab in
                            drawerRow(
                                icon: selectedTab == tab ? tab.selectedIconName : tab.iconName,
                                title: tab.title,
                                isSelected: selectedTab == tab
                            ) {
                                select(tab)
                                withAnimation { showDrawer = false }
                            }
                        }

                        drawerRow(icon: "person.2.fill", title: "Tus personajes", isSelected: false) {
                            showDrawer = false
                            showCharactersSheet = true
                        }

                        drawerRow(
                            icon: isVoiceOn ? "speaker.wave.2.fill" : "speaker.slash.fill",
                            title: isVoiceOn ? "Voz de entrenamiento: ON" : "Voz de entrenamiento: OFF",
                            isSelected: false
                        ) {
                            toggleVoice()
                        }
                    }
                    .padding(.vertical, 10)
                }

                Rectangle()
                    .fill(StudioUI.subtleBorder)
                    .frame(height: 0.6)

                VStack(spacing: 10) {
                    Button(action: { showResetConfirmation = true }) {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 13, weight: .black))
                            Text("Resetear todo")
                                .font(.system(size: 14, weight: .black, design: .rounded))
                            Spacer(minLength: 0)
                            if isResetting {
                                ProgressView()
                                    .tint(StudioUI.primaryWhite)
                            }
                        }
                        .foregroundColor(StudioUI.primaryWhite)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(StudioUI.recordRed.opacity(0.16))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(StudioUI.recordRed.opacity(0.5), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(isResetting)

                    Text("Los avatares son personajes de roleplay, no personas reales. Práctica entre adultos, sin contenido sexual ni manipulación.")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(StudioUI.mutedWhite)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(18)
            }
            .frame(width: 308)
            .frame(maxHeight: .infinity)
            .background(StudioUI.drawerBackground.ignoresSafeArea())
            .overlay(alignment: .trailing) {
                Rectangle()
                    .fill(StudioUI.subtleBorder)
                    .frame(width: 0.6)
            }
        }
    }

    private func drawerRow(icon: String, title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(isSelected ? StudioUI.primaryWhite : StudioUI.secondaryWhite)
                    .frame(width: 22)
                Text(title)
                    .font(.system(size: 14, weight: isSelected ? .black : .semibold, design: .rounded))
                    .foregroundColor(isSelected ? StudioUI.primaryWhite : StudioUI.secondaryWhite)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .black))
                        .foregroundColor(StudioUI.primaryWhite)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? StudioUI.topButtonActiveWhiteContainer : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Reset total

    private func performReset() {
        guard !isResetting else { return }
        isResetting = true
        Task { @MainActor in
            let previousConcept = GameStorageService.shared.loadSuggestedConcept()
            _ = await GameStorageService.shared.resetAllProgressWithAI(avoiding: previousConcept)
            conversationViewModel.resetEverythingForNewStart()
            voiceMuted = false
            GameStorageService.shared.saveIsVoiceMuted(false)
            refreshToken = UUID()
            isResetting = false
            showDrawer = false
            selectedTab = .home
        }
    }
}

// MARK: - Bottom nav

private struct ArrianeBottomNav: View {
    @Binding var selectedTab: AppTab
    let onSelect: (AppTab) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button(action: { onSelect(tab) }) {
                    VStack(spacing: 4) {
                        ZStack {
                            if isSelected {
                                Capsule()
                                    .fill(Color.white.opacity(0.16))
                                    .frame(width: 54, height: 28)
                            }
                            Image(systemName: isSelected ? tab.selectedIconName : tab.iconName)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(isSelected ? StudioUI.primaryWhite : StudioUI.mutedWhite)
                        }
                        .frame(height: 28)

                        Text(tab.title)
                            .font(.system(size: 9.5, weight: isSelected ? .black : .semibold, design: .rounded))
                            .foregroundColor(isSelected ? StudioUI.primaryWhite : StudioUI.mutedWhite)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 9)
                    .padding(.bottom, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8)
        .background(
            ZStack(alignment: .top) {
                Color(red: 0.04, green: 0.04, blue: 0.065)
                Rectangle()
                    .fill(StudioUI.subtleBorder)
                    .frame(height: 0.6)
            }
            .ignoresSafeArea(edges: .bottom)
        )
    }
}
