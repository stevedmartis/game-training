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

    public var accent: Color {
        switch self {
        case .home: return StudioUI.amberGold
        case .training: return StudioUI.accentCyan
        case .conversation: return StudioUI.arrianeRose
        }
    }
}

/// Raíz de la app: bottom nav con Inicio, Gaming Training y Conversación.
/// Las sesiones con el avatar activo (llamada en vivo y debrief) se muestran a pantalla completa
/// por encima del bottom nav para una experiencia inmersiva.
public struct AppRootView: View {
    @StateObject private var conversationViewModel: ConversationViewModel
    @State private var selectedTab: AppTab = .home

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
                Group {
                    switch selectedTab {
                    case .home:
                        HomeDashboardView(conversation: conversationViewModel) { tab in
                            select(tab)
                        }
                    case .training:
                        UserProfileRoadmapView(conversation: conversationViewModel)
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
        }
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.24), value: isOverlayPresented)
    }

    private func select(_ tab: AppTab) {
        guard !isOverlayPresented else { return }
        selectedTab = tab
    }

    @ViewBuilder
    private var sessionOverlay: some View {
        if conversationViewModel.phase == .debrief,
           let presentation = conversationViewModel.debriefPresentation {
            ConversationDebriefView(viewModel: conversationViewModel, presentation: presentation)
                .transition(.opacity)
        } else {
            LiveConversationView(viewModel: conversationViewModel)
                .transition(.move(edge: .bottom).combined(with: .opacity))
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
                                    .fill(tab.accent.opacity(0.16))
                                    .frame(width: 54, height: 28)
                            }
                            Image(systemName: isSelected ? tab.selectedIconName : tab.iconName)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(isSelected ? tab.accent : StudioUI.mutedWhite)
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
