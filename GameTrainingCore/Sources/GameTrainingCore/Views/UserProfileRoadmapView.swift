import SwiftUI
import UIKit

/// Vista Principal de Perfil, Roadmap de Progreso y Métricas de Pensamiento Lateral.
/// Estilo Live Director AI: Minimalista, fondos oscuros, Circular Progress interactivo y CTA protagonista.
public enum RoadmapModalFlow {
    case trainingSession(concept: String)
    case evaluationView(round: RoundResult)
    case masteryRequirement
}

public class RoadmapSession: ObservableObject, Identifiable {
    public let id: UUID
    @Published public var flow: RoadmapModalFlow
    
    public init(id: UUID = UUID(), flow: RoadmapModalFlow) {
        self.id = id
        self.flow = flow
    }
}

private struct RoadmapScrollCommand: Equatable {
    let id: UUID = UUID()
    let target: String
    let animated: Bool
}

public struct UserProfileRoadmapView: View {
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var notificationService = NotificationSchedulerService.shared
    
    @State private var totalXP: Int = 3550
    @State private var displayedXP: Int = 0
    @State private var cardScale: CGFloat = 1.0
    @State private var cardGlowOpacity: Double = 0.0
    @State private var isAnimatingCardXP: Bool = false
    @State private var isAnimatingCardDecay: Bool = false
    @State private var decayReportBanner: XPDecayReport? = nil
    @State private var xpAnimationTask: Task<Void, Never>? = nil
    @State private var homeScrollToTopTrigger: UUID = UUID()
    @State private var roadmapScrollCommand: RoadmapScrollCommand? = nil
    @State private var roundHistory: [RoundResult] = []
    @State private var suggestedConcept: String = "Herencia"
    @State private var roadmapPhases: [RoadmapPhase] = []
    @State private var roadmapSessionId: UUID = UUID()
    @State private var activeSession: RoadmapSession? = nil
    @State private var animatedProgress: Double = 0.0
    @State private var isVoiceMuted: Bool = false
    @State private var currentCycle: Int = 1
    @State private var viewingCycle: Int = 0
    @State private var showWorldDrawer: Bool = false
    @State private var conceptForTraining: String? = nil
    @State private var userCognitiveTitle: String = "ESTÁNDAR"
    @State private var userCognitiveTitleReason: String = ""
    @State private var globalProfile: GlobalCognitiveProfile? = nil
    @State private var globalCognitiveDiagnosis: String = ""
    @State private var isRefreshingDiagnosis: Bool = false
    @State private var showCognitiveProfileDetailsSheet: Bool = false
    @State private var hasCopiedProfile: Bool = false

    /// ViewModel de Conversación para limpiar también avatares, historial y memoria
    /// cuando se pulsa RESET en la barra superior.
    private let conversation: ConversationViewModel?
    
    private var isRoadmapCompleted: Bool {
        guard !roadmapPhases.isEmpty else { return false }
        return roadmapPhases.allSatisfy { phase in
            roundHistory.contains { $0.concept.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(phase.concept.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame }
        }
    }
    
    private var phasesBelowMasteryRequirement: [(phase: RoadmapPhase, round: RoundResult)] {
        var result: [(phase: RoadmapPhase, round: RoundResult)] = []
        for phase in roadmapPhases {
            if let round = roundHistory.last(where: { $0.concept.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(phase.concept.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame }) {
                if round.gradeOutOf10 < 4.0 {
                    result.append((phase, round))
                }
            }
        }
        return result
    }
    
    private var canAdvanceRoadmapCycle: Bool {
        guard isRoadmapCompleted else { return false }
        return phasesBelowMasteryRequirement.isEmpty
    }
    
    private var isNewWorldJustUnlocked: Bool {
        guard viewingCycle == currentCycle, currentCycle > 1, !roadmapPhases.isEmpty else { return false }
        return !roadmapPhases.contains { phase in
            roundHistory.contains {
                $0.concept.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(phase.concept.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
            }
        }
    }
    
    /// Se incrementa cuando el usuario pide reset total (u otro cambio global) desde
    /// el drawer del inicio, para recargar el roadmap y las métricas desde cero.
    private let resetToken: UUID

    public init(conversation: ConversationViewModel? = nil, resetToken: UUID = UUID()) {
        self.conversation = conversation
        self.resetToken = resetToken
    }
    
    private var currentRank: UserRank {
        UserRank.calculate(from: totalXP)
    }
    
    private var currentDisplayedRank: UserRank {
        UserRank.calculate(from: displayedXP > 0 ? displayedXP : totalXP)
    }
    
    private var totalRoundsPlayed: Int {
        roundHistory.count
    }
    
    private var peakScore: Int {
        roundHistory.map { $0.totalScore }.max() ?? 0
    }
    
    /// Promedio real de las notas obtenidas (sobre 10) según cada ronda realizada
    private var averageGradeOutOf10: Double {
        guard !roundHistory.isEmpty else { return 0.0 }
        let sum = roundHistory.reduce(0.0) { $0 + $1.gradeOutOf10 }
        let avg = sum / Double(roundHistory.count)
        return Double(round(avg * 10) / 10)
    }
    
    public var body: some View {
        ZStack {
            // Fondo oscuro profundo Studio UI
            StudioUI.sheetBackground
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                ScrollViewReader { mainScrollProxy in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 20) {
                            Color.clear
                                .frame(height: 0)
                                .id("homeTopAnchor")
                            
                            // MARK: - Circular Progress Protagonista con Rango y XP (Solo tras la 1ª ronda jugada)
                            if !roundHistory.isEmpty && totalXP > 0 {
                                circularProgressSection
                                    .padding(.top, 6)
                                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                            }
                            
                            // MARK: - Estadísticas Rápidas de Rendimiento
                            metricsOverviewGrid
                            
                            // MARK: - Roadmap de Entrenamiento Lateral (Nodos interactivos)
                            roadmapSection
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 100) // Espacio para el botón fijo inferior
                    }
                    .onChange(of: homeScrollToTopTrigger) { _ in
                        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                            mainScrollProxy.scrollTo("homeTopAnchor", anchor: .top)
                        }
                    }
                }
            }
            
            // MARK: - Botón Fijo Protagonista en el Bottom (Fixed Bottom CTA)
            VStack {
                Spacer()
                fixedBottomCTA
            }
            .ignoresSafeArea(.keyboard)
        }
        #if os(iOS)
        .fullScreenCover(item: $activeSession) { session in
            RoadmapModalHostView(
                session: session,
                isVoiceMuted: isVoiceMuted,
                currentCycle: currentCycle,
                phasesBelowMastery: phasesBelowMasteryRequirement,
                onDismiss: {
                    activeSession = nil
                    conceptForTraining = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        loadSavedData(animated: true)
                    }
                },
                onPhaseTitle: { phase, stageNumber in
                    displayPhaseTitle(for: phase, stageNumber: stageNumber)
                },
                onPhaseTier: { grade in
                    phasePerformanceTier(for: grade)
                }
            )
        }
        #else
        .sheet(item: $activeSession) { session in
            RoadmapModalHostView(
                session: session,
                isVoiceMuted: isVoiceMuted,
                currentCycle: currentCycle,
                phasesBelowMastery: phasesBelowMasteryRequirement,
                onDismiss: {
                    activeSession = nil
                    conceptForTraining = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        loadSavedData(animated: true)
                    }
                },
                onPhaseTitle: { phase, stageNumber in
                    displayPhaseTitle(for: phase, stageNumber: stageNumber)
                },
                onPhaseTier: { grade in
                    phasePerformanceTier(for: grade)
                }
            )
        }
        #endif
        .sheet(isPresented: $showCognitiveProfileDetailsSheet) {
            cognitiveProfileDetailsSheet
        }
        .sheet(isPresented: $showWorldDrawer) {
            worldSelectionDrawer
        }
        .sheet(item: $decayReportBanner) { report in
            xpDecayReportSheet(for: report)
        }
        .onAppear {
            let initialXP = GameStorageService.shared.loadTotalXP()
            displayedXP = initialXP
            totalXP = initialXP
            loadSavedData(animated: false)
            withAnimation(.spring(response: 1.2, dampingFraction: 0.7)) {
                animatedProgress = currentRank.progress
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                evaluateXPDecayAndAnimateIfNeeded()
                NotificationSchedulerService.shared.requestAuthorizationAndSchedule()
                handlePendingNotificationConceptIfAny()
            }
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                evaluateXPDecayAndAnimateIfNeeded()
                NotificationSchedulerService.shared.rescheduleAllNotifications()
                handlePendingNotificationConceptIfAny()
            }
        }
        .onChange(of: notificationService.pendingConceptToTrain) { _ in
            handlePendingNotificationConceptIfAny()
        }
        .onChange(of: resetToken) { _ in
            displayedXP = GameStorageService.shared.loadTotalXP()
            totalXP = displayedXP
            loadSavedData(animated: false)
            withAnimation(.easeOut(duration: 0.8)) {
                animatedProgress = currentRank.progress
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .globalCognitiveProfileDidUpdate)) { _ in
            syncGlobalCognitiveProfileFromStorage()
        }
    }
    
    /// Refleja en pantalla el diagnóstico cognitivo recién guardado (por ejemplo,
    /// cuando termina en segundo plano la generación IA tras una fase).
    private func syncGlobalCognitiveProfileFromStorage() {
        guard let savedProfile = GameStorageService.shared.loadGlobalCognitiveProfile(),
              !savedProfile.realWorldImpact.isEmpty,
              !savedProfile.nextStep.isEmpty else { return }
        globalProfile = savedProfile
        globalCognitiveDiagnosis = savedProfile.detailedAnalysis
    }
    
    // MARK: - Circular Progress de Rango Central (Toca para ver detalles y diagnóstico)
    private var circularProgressSection: some View {
        Button(action: {
            showCognitiveProfileDetailsSheet = true
        }) {
            VStack(spacing: 14) {
                ZStack {
                    // Anillo de fondo
                    Circle()
                        .stroke(StudioUI.controlBlackContainer, lineWidth: 14)
                        .frame(width: 200, height: 200)
                    
                    // Anillo de progreso animado
                    Circle()
                        .trim(from: 0.0, to: CGFloat(animatedProgress))
                        .stroke(
                            AngularGradient(
                                gradient: Gradient(colors: [
                                    StudioUI.brandBlueLight,
                                    StudioUI.brandBlue,
                                    StudioUI.brandBlueDeep,
                                    StudioUI.brandBlueLight
                                ]),
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 200, height: 200)
                        .shadow(
                            color: isAnimatingCardDecay
                                ? StudioUI.recordRed.opacity(0.65)
                                : (isAnimatingCardXP ? StudioUI.brandBlueLight.opacity(0.75) : StudioUI.brandBlue.opacity(0.45)),
                            radius: (isAnimatingCardXP || isAnimatingCardDecay) ? 20 : 14,
                            x: 0,
                            y: 0
                        )
                    
                    // Contenido central del anillo con Título Cognitivo Protagonista
                    VStack(spacing: 3) {
                        Text((globalProfile?.title ?? (roundHistory.isEmpty ? "ESTÁNDAR" : currentDisplayedRank.title)).uppercased())
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.accentCyan)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .lineSpacing(1.5)
                            .minimumScaleFactor(0.70)
                            .frame(maxWidth: 135)
                        
                        Text(currentDisplayedRank.title.uppercased())
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .foregroundColor(isAnimatingCardDecay ? StudioUI.recordRed : StudioUI.primaryWhite)
                            .shadow(color: Color.white.opacity(0.35), radius: 8, x: 0, y: 0)
                            .scaleEffect(isAnimatingCardXP ? 1.05 : (isAnimatingCardDecay ? 0.96 : 1.0))
                            .animation(.spring(response: 0.4, dampingFraction: 0.7), value: currentDisplayedRank.title)
                        
                        HStack(spacing: 4) {
                            Text("\(displayedXP) XP")
                                .font(.system(size: 13, weight: .black, design: .monospaced))
                                .foregroundColor(isAnimatingCardDecay ? StudioUI.recordRed : StudioUI.amberGold)
                            
                            if isAnimatingCardXP {
                                Image(systemName: "arrow.up.forward")
                                    .font(.system(size: 10, weight: .black))
                                    .foregroundColor(StudioUI.amberGold)
                                    .transition(.scale.combined(with: .opacity))
                            } else if isAnimatingCardDecay {
                                Image(systemName: "arrow.down.forward")
                                    .font(.system(size: 10, weight: .black))
                                    .foregroundColor(StudioUI.recordRed)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .scaleEffect((isAnimatingCardXP || isAnimatingCardDecay) ? 1.12 : 1.0)
                        .animation(.spring(response: 0.35, dampingFraction: 0.65), value: isAnimatingCardXP)
                        .animation(.spring(response: 0.35, dampingFraction: 0.65), value: isAnimatingCardDecay)
                        
                        Text("\(Int(animatedProgress * 100))% hacia subrango")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(StudioUI.mutedWhite)
                            .padding(.top, 1)
                    }
                }
                
                // Leyenda inferior de XP
                HStack {
                    Text("\(currentDisplayedRank.currentDivisionMinXP) XP")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite)
                    Spacer()
                    Text("Meta: \(currentDisplayedRank.nextRankXP) XP")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite)
                }
                .padding(.horizontal, 28)
            }
            .padding(18)
            .background(
                ZStack {
                    StudioUI.elevatedBlackContainer
                    if isAnimatingCardDecay {
                        RadialGradient(
                            colors: [StudioUI.recordRed.opacity(0.16), Color.clear],
                            center: .center,
                            startRadius: 10,
                            endRadius: 160
                        )
                    } else if isAnimatingCardXP {
                        RadialGradient(
                            colors: [StudioUI.brandBlue.opacity(0.18), Color.clear],
                            center: .center,
                            startRadius: 10,
                            endRadius: 160
                        )
                    }
                }
            )
            .cornerRadius(22)
            .scaleEffect(cardScale)
            .shadow(
                color: (isAnimatingCardDecay ? StudioUI.recordRed : StudioUI.brandBlue).opacity(cardGlowOpacity),
                radius: (isAnimatingCardXP || isAnimatingCardDecay) ? 24 : 0,
                x: 0,
                y: 0
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22)
                    .stroke(
                        isAnimatingCardDecay ?
                            StudioUI.recordRed.opacity(cardGlowOpacity * 0.9) :
                            (isAnimatingCardXP ?
                                StudioUI.brandBlueLight.opacity(cardGlowOpacity * 0.85) :
                                StudioUI.subtleBorder),
                        lineWidth: (isAnimatingCardXP || isAnimatingCardDecay) ? 1.8 : 1.0
                    )
            )
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Cuadrícula de Métricas
    private var metricsOverviewGrid: some View {
        HStack(spacing: 10) {
            metricCard(
                title: "RONDAS",
                value: "\(totalRoundsPlayed)",
                subtitle: totalRoundsPlayed == 1 ? "Total jugada" : "Total jugadas",
                color: StudioUI.primaryWhite
            )
            metricCard(
                title: "PICO MÁXIMO",
                value: roundHistory.isEmpty ? "0/30" : "\(peakScore)/30",
                subtitle: "Mejor puntaje",
                color: StudioUI.amberGold
            )
            metricCard(
                title: "PROMEDIO",
                value: roundHistory.isEmpty ? "0.0" : String(format: "%.1f", averageGradeOutOf10),
                subtitle: "Nota sobre 10",
                color: StudioUI.accentCyan
            )
        }
    }
    
    private func metricCard(title: String, value: String, subtitle: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.mutedWhite)
            Text(value)
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundColor(color)
                .animation(.spring(response: 0.45, dampingFraction: 0.7), value: value)
            Text(subtitle)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(StudioUI.mutedWhite)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(StudioUI.elevatedBlackContainer)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(StudioUI.subtleBorder, lineWidth: 0.8)
        )
    }
    
    private var activeStageIndex: Int {
        // Encontrar la primera fase del roadmap activo que NO haya sido completada aún
        for (index, phase) in roadmapPhases.enumerated() {
            let completed = roundHistory.contains {
                $0.concept.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(phase.concept.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
            }
            if !completed {
                return index
            }
        }
        return max(0, roadmapPhases.count - 1)
    }
    
    // MARK: - Estado de cada Fase del Roadmap
    private enum RoadmapStatus {
        case completed, current, locked
    }
    
    private func statusForPhase(_ phase: RoadmapPhase, index: Int) -> (RoadmapStatus, String) {
        if let completed = roundHistory.last(where: { $0.concept.caseInsensitiveCompare(phase.concept) == .orderedSame }) {
            return (.completed, "Superado con \(completed.totalScore)/30 pts · Nota \(String(format: "%.1f", completed.gradeOutOf10))")
        } else if viewingCycle == currentCycle && index == activeStageIndex {
            return (.current, "EN CURSO · TOCA PARA ENTRENAR")
        } else if index < activeStageIndex || viewingCycle < currentCycle {
            return (.completed, "Superado")
        } else {
            return (.locked, "Desbloquea al superar Fase \(index)")
        }
    }
    
    // MARK: - Helper de Título de Fase sin Duplicados ("Fase X · Temática")
    private func displayPhaseTitle(for phase: RoadmapPhase, stageNumber: Int) -> String {
        var cleanTitle = phase.title.trimmingCharacters(in: .whitespacesAndNewlines)
        // Elimina prefijos redundantes tipo "Fase 1: ", "Fase 1 - ", "Fase 1 · "
        if let range = cleanTitle.range(of: "^Fase\\s*\\d+[:\\s·-]*", options: .regularExpression) {
            cleanTitle.removeSubrange(range)
            cleanTitle = cleanTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if cleanTitle.isEmpty {
            cleanTitle = phase.worldName
        }
        return "Fase \(stageNumber) · \(cleanTitle)"
    }
    
    // MARK: - Card Remarcada de la Fase Actual
    private func activePhaseHeroCard(phase: RoadmapPhase) -> some View {
        Button(action: {
            conceptForTraining = phase.concept
            suggestedConcept = phase.concept
            GameStorageService.shared.saveSuggestedConcept(phase.concept)
            activeSession = RoadmapSession(flow: .trainingSession(concept: phase.concept))
        }) {
            VStack(alignment: .leading, spacing: 10) {
                // Cabecera: Tag "FASE X" y nombre del mundo / temática
                HStack {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(StudioUI.brandBlueLight)
                            .frame(width: 6, height: 6)
                        Text("FASE \(phase.stageNumber)")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(StudioUI.brandBlueGradient))
                    .shadow(color: StudioUI.brandBlue.opacity(0.35), radius: 4, x: 0, y: 1)
                    
                    Spacer()
                    
                    Text(phase.worldName.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(StudioUI.amberGold)
                }
                
                // Fila principal: Concepto y botón de entrenar (SIN icono de fuego)
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(phase.concept.uppercased())
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                            .tracking(1.0)
                            .lineLimit(1)
                            .minimumScaleFactor(0.60)
                        
                        Text(phase.focusArea)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(StudioUI.secondaryWhite)
                            .lineLimit(1)
                    }
                    
                    Spacer()
                    
                    HStack(spacing: 6) {
                        Text("ENTRENAR")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.brandBlueLight)
                        
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(StudioUI.brandBlueLight)
                    }
                }
                
                if currentCycle >= 2 {
                    let difficulty = LateralGameEngine.difficultyProfile(forWorld: currentCycle)
                    HStack(spacing: 5) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(StudioUI.amberGold)
                        Text(difficulty.requirementHint)
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(StudioUI.amberGold.opacity(0.9))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 2)
                }
            }
            .padding(14)
            .background(StudioUI.controlBlackContainer)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(StudioUI.brandBlueHorizontalGradient, lineWidth: 1.6)
            )
            .shadow(color: StudioUI.brandBlue.opacity(0.35), radius: 10, x: 0, y: 3)
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Escala Cromática e Iconografía según Nota sobre 10
    private func phasePerformanceTier(for grade: Double) -> (color: Color, icon: String, statusText: String) {
        if grade >= 7.0 {
            return (StudioUI.successGreen, "checkmark", "Excelente")
        } else if grade >= 4.0 {
            return (Color(red: 0.42, green: 0.72, blue: 1.0), "checkmark", "Aprobado")
        } else {
            return (StudioUI.recordRed, "xmark", "No superada")
        }
    }
    
    // MARK: - Row de Fase Completada (Tocar para ver Evaluación)
    private func completedPhaseRow(phase: RoadmapPhase, stageNumber: Int, round: RoundResult?) -> some View {
        let grade = round?.gradeOutOf10 ?? 5.0
        let tier = phasePerformanceTier(for: grade)
        
        return HStack(alignment: .center, spacing: 12) {
            // Círculo con borde coloreado según la nota/estado de la fase
            ZStack {
                Circle()
                    .fill(tier.color.opacity(0.12))
                    .frame(width: 32, height: 32)
                    .overlay(
                        Circle().stroke(tier.color.opacity(0.85), lineWidth: 1.5)
                    )
                    .shadow(color: tier.color.opacity(0.25), radius: 4)
                Image(systemName: tier.icon)
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(tier.color)
            }
            
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(displayPhaseTitle(for: phase, stageNumber: stageNumber))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(StudioUI.primaryWhite)
                        .lineLimit(1)
                    Spacer()
                    // Palabra clave siempre en blanco puro
                    Text(phase.concept.uppercased())
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.primaryWhite)
                }
                
                if let r = round {
                    HStack(spacing: 8) {
                        Text("\(r.totalScore)/30 pts")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(StudioUI.mutedWhite)
                        
                        HStack(spacing: 3) {
                            Text("Nota")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(StudioUI.mutedWhite)
                            Text(String(format: "%.1f", r.gradeOutOf10))
                                .font(.system(size: 10, weight: .black))
                                .foregroundColor(StudioUI.primaryWhite)
                        }
                        
                        if r.gradeOutOf10 < 4.0 {
                            Text("· Requiere 4.0+")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundColor(StudioUI.mutedWhite)
                        } else {
                            Text("· Ver evaluación")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundColor(StudioUI.mutedWhite.opacity(0.7))
                        }
                    }
                } else {
                    Text("Superada")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(StudioUI.mutedWhite)
                }
            }
            
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(StudioUI.mutedWhite.opacity(0.5))
        }
        .padding(10)
        .background(StudioUI.controlBlackContainer.opacity(0.6))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(StudioUI.subtleBorder.opacity(0.7), lineWidth: 0.8)
        )
    }
    
    private func fallbackRoundResult(for phase: RoadmapPhase) -> RoundResult {
        if let found = roundHistory.last(where: {
            $0.concept.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(phase.concept.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
        }) {
            return found
        }
        return RoundResult(
            concept: phase.concept,
            associations: [
                AssociationItem(word: phase.concept, score: 3, reason: "Fase superada con éxito.")
            ],
            totalScore: 16,
            gradeOutOf10: 5.3,
            feedbackSummary: "Fase completada con éxito en el roadmap actual.",
            strongAlternatives: LateralGameEngine.shared.generateContextualAlternatives(for: phase.concept),
            nextConcept: "",
            xpEarned: 50,
            isEvaluatedByAI: true
        )
    }

    // MARK: - Row de Fase Bloqueada (disabled, en gris como el resto de pendientes)
    private func lockedPhaseRow(phase: RoadmapPhase, stageNumber: Int, note: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                Circle()
                    .fill(StudioUI.controlBlackContainer)
                    .frame(width: 32, height: 32)
                    .overlay(
                        Circle().stroke(StudioUI.subtleBorder.opacity(0.5), lineWidth: 0.8)
                    )
                Image(systemName: "lock.fill")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(StudioUI.mutedWhite.opacity(0.4))
            }
            
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(displayPhaseTitle(for: phase, stageNumber: stageNumber))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(StudioUI.mutedWhite)
                        .lineLimit(1)
                    Spacer()
                    Text(phase.concept.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite.opacity(0.4))
                }
                
                Text(note)
                    .font(.system(size: 9, weight: .regular))
                    .foregroundColor(StudioUI.mutedWhite.opacity(0.5))
                    .lineLimit(1)
            }
        }
        .padding(10)
        .background(StudioUI.controlBlackContainer.opacity(0.3))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(StudioUI.subtleBorder.opacity(0.3), lineWidth: 0.5)
        )
    }
    
    // MARK: - Roadmap de Entrenamiento Lateral (Scroll Continuo con Fase Actual Remarcada)
    private var roadmapSection: some View {
        return VStack(alignment: .leading, spacing: 12) {
            // Header del contenedor: Selector Drawer de MUNDO X
            HStack(spacing: 8) {
                Button(action: {
                    showWorldDrawer = true
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "globe.americas.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(StudioUI.accentCyan)
                        Text("MUNDO \(viewingCycle)")
                            .font(.system(size: 12, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.primaryWhite)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(StudioUI.accentCyan)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(StudioUI.controlBlackContainer)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(StudioUI.accentCyan.opacity(0.45), lineWidth: 0.9)
                    )
                }
                .buttonStyle(.plain)
                .fixedSize(horizontal: true, vertical: false)
                
                if viewingCycle != currentCycle {
                    Button(action: {
                        selectWorldCycle(currentCycle)
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 8, weight: .black))
                            Text("IR AL ACTUAL")
                                .font(.system(size: 8, weight: .black, design: .monospaced))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .foregroundColor(StudioUI.amberGold)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(StudioUI.amberGold.opacity(0.12))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(StudioUI.amberGold.opacity(0.4), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                    .fixedSize(horizontal: true, vertical: false)
                }
                
                Spacer(minLength: 4)
                
                if isRoadmapCompleted {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(canAdvanceRoadmapCycle ? StudioUI.amberGold : StudioUI.accentCyan)
                        Text("15/15 FASES")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundColor(canAdvanceRoadmapCycle ? StudioUI.amberGold : StudioUI.accentCyan)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        (canAdvanceRoadmapCycle ? StudioUI.amberGold : StudioUI.accentCyan).opacity(0.12)
                    )
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(
                                (canAdvanceRoadmapCycle ? StudioUI.amberGold : StudioUI.accentCyan).opacity(0.35),
                                lineWidth: 0.8
                            )
                    )
                    .fixedSize(horizontal: true, vertical: false)
                } else if viewingCycle < currentCycle {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(StudioUI.amberGold)
                        Text("15/15 FASES")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.amberGold)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(StudioUI.amberGold.opacity(0.12))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(StudioUI.amberGold.opacity(0.35), lineWidth: 0.8)
                    )
                    .fixedSize(horizontal: true, vertical: false)
                } else {
                    Text("FASE \(activeStageIndex + 1)/15 TOTAL")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.accentCyan)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            
            if viewingCycle < currentCycle {
                // Card informativa de Mundo Pasado Archivado (Revisión)
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(StudioUI.amberGold.opacity(0.18))
                            .frame(width: 44, height: 44)
                            .overlay(
                                Circle().stroke(StudioUI.amberGold.opacity(0.75), lineWidth: 1.5)
                            )
                        Image(systemName: "archivebox.fill")
                            .font(.system(size: 18, weight: .black))
                            .foregroundColor(StudioUI.amberGold)
                    }
                    
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("MUNDO \(viewingCycle) ARCHIVADO")
                                .font(.system(size: 13, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.primaryWhite)
                            Text("15/15 SUPERADO")
                                .font(.system(size: 8, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.amberGold)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(StudioUI.amberGold.opacity(0.15))
                                .clipShape(Capsule())
                        }
                        Text("Toca cualquier fase completada abajo para revisar tu diagnóstico y notas.")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(StudioUI.mutedWhite)
                            .lineLimit(2)
                    }
                    
                    Spacer()
                }
                .padding(14)
                .background(StudioUI.controlBlackContainer.opacity(0.85))
                .cornerRadius(16)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(StudioUI.amberGold.opacity(0.35), lineWidth: 1.0)
                )
            } else if isRoadmapCompleted {
                // Card vibrante y colorida de Mundo Completado (15/15 Fases)
                Button(action: {
                    handleCycleAdvanceAttempt()
                }) {
                    HStack(spacing: 14) {
                        // Icono circular con gradiente luminoso
                        ZStack {
                            Circle()
                                .fill(
                                    canAdvanceRoadmapCycle ?
                                    LinearGradient(
                                        colors: [StudioUI.amberGold.opacity(0.3), StudioUI.amberGold.opacity(0.1)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ) :
                                    LinearGradient(
                                        colors: [StudioUI.accentCyan.opacity(0.3), StudioUI.amberGold.opacity(0.15)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 48, height: 48)
                                .overlay(
                                    Circle()
                                        .stroke(
                                            canAdvanceRoadmapCycle ? StudioUI.amberGold.opacity(0.8) : StudioUI.accentCyan.opacity(0.75),
                                            lineWidth: 1.5
                                        )
                                )
                            
                            Image(systemName: canAdvanceRoadmapCycle ? "trophy.fill" : "sparkles")
                                .font(.system(size: 21, weight: .black))
                                .foregroundColor(canAdvanceRoadmapCycle ? StudioUI.amberGold : StudioUI.accentCyan)
                                .shadow(color: (canAdvanceRoadmapCycle ? StudioUI.amberGold : StudioUI.accentCyan).opacity(0.6), radius: 6)
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 7) {
                                Text("¡Mundo completado!")
                                    .font(.system(size: 15, weight: .black, design: .rounded))
                                    .foregroundColor(StudioUI.primaryWhite)
                                
                                Text("15/15")
                                    .font(.system(size: 10, weight: .black, design: .monospaced))
                                    .foregroundColor(canAdvanceRoadmapCycle ? StudioUI.amberGold : StudioUI.accentCyan)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(StudioUI.controlBlackContainer)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule()
                                            .stroke((canAdvanceRoadmapCycle ? StudioUI.amberGold : StudioUI.accentCyan).opacity(0.6), lineWidth: 0.8)
                                    )
                            }
                            
                            if canAdvanceRoadmapCycle {
                                Text("¡Maestría total lograda! Toca para desbloquear Mundo \(currentCycle + 1)")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(StudioUI.amberGold)
                                    .lineLimit(1)
                            } else {
                                Text("\(phasesBelowMasteryRequirement.count) \(phasesBelowMasteryRequirement.count == 1 ? "fase requiere" : "fases requieren") Nota 4.0+ para pasar al siguiente mundo")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(StudioUI.primaryWhite.opacity(0.9))
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        
                        Spacer(minLength: 4)
                        
                        Image(systemName: canAdvanceRoadmapCycle ? "arrow.right.circle.fill" : "chevron.right.circle.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(canAdvanceRoadmapCycle ? StudioUI.amberGold : StudioUI.accentCyan)
                    }
                    .padding(14)
                    .background(
                        ZStack {
                            StudioUI.elevatedBlackContainer
                            LinearGradient(
                                colors: [
                                    (canAdvanceRoadmapCycle ? StudioUI.amberGold : StudioUI.accentCyan).opacity(0.10),
                                    Color.clear
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        }
                    )
                    .cornerRadius(16)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        (canAdvanceRoadmapCycle ? StudioUI.amberGold : StudioUI.accentCyan).opacity(0.75),
                                        (canAdvanceRoadmapCycle ? StudioUI.accentCyan : StudioUI.amberGold).opacity(0.35)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.2
                            )
                    )
                    .shadow(color: (canAdvanceRoadmapCycle ? StudioUI.amberGold : StudioUI.accentCyan).opacity(0.2), radius: 10, x: 0, y: 3)
                }
                .buttonStyle(.plain)
            } else if isNewWorldJustUnlocked {
                // Card de Felicitación y Premio por desbloquear nuevo mundo
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [StudioUI.amberGold.opacity(0.32), StudioUI.amberGold.opacity(0.08)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 46, height: 46)
                            .overlay(
                                Circle().stroke(StudioUI.amberGold.opacity(0.8), lineWidth: 1.5)
                            )
                        
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 20, weight: .black))
                            .foregroundColor(StudioUI.amberGold)
                            .shadow(color: StudioUI.amberGold.opacity(0.55), radius: 6)
                    }
                    
                    VStack(alignment: .leading, spacing: 3) {
                        Text("¡MUNDO \(currentCycle) DESBLOQUEADO!")
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.amberGold)
                            .lineLimit(1)
                        
                        Text("Premio por superar el Mundo \(currentCycle - 1) completo. ¡Comienza la Fase 1!")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(StudioUI.primaryWhite.opacity(0.9))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    
                    Spacer(minLength: 4)
                }
                .padding(14)
                .background(
                    ZStack {
                        StudioUI.elevatedBlackContainer
                        LinearGradient(
                            colors: [StudioUI.amberGold.opacity(0.10), Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
                )
                .cornerRadius(16)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(StudioUI.amberGold.opacity(0.5), lineWidth: 1.1)
                )
            }
            
            // Pista discreta cuando hay fases completadas por encima en la banda desplazable
            if viewingCycle == currentCycle && !isRoadmapCompleted && activeStageIndex > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.to.line.compact")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(StudioUI.mutedWhite.opacity(0.75))
                    Text("Desliza hacia abajo para revisar \(activeStageIndex) \(activeStageIndex == 1 ? "fase completada" : "fases completadas")")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(StudioUI.mutedWhite.opacity(0.8))
                    Spacer()
                }
                .padding(.horizontal, 4)
            }
            
            // Banda interactiva desplazable de fases (tipo carrete continuo con la fase siguiente fija arriba)
            ScrollViewReader { phaseProxy in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 10) {
                        ForEach(Array(roadmapPhases.enumerated()), id: \.element.id) { index, phase in
                            let (status, note) = statusForPhase(phase, index: index)
                            let completedRound = roundHistory.last(where: { $0.concept.caseInsensitiveCompare(phase.concept) == .orderedSame })
                            
                            Group {
                                if status == .current {
                                    // 🌟 FASE ACTUAL: Card remarcada protagonista de entrenamiento
                                    activePhaseHeroCard(phase: phase)
                                } else if status == .completed {
                                    // ✅ FASE COMPLETADA: Row estilizado con nota e insignia
                                    Button(action: {
                                        let round = completedRound ?? fallbackRoundResult(for: phase)
                                        activeSession = RoadmapSession(flow: .evaluationView(round: round))
                                    }) {
                                        completedPhaseRow(phase: phase, stageNumber: phase.stageNumber, round: completedRound)
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    // 🔒 FASE BLOQUEADA: Row estilizado con candado
                                    lockedPhaseRow(phase: phase, stageNumber: phase.stageNumber, note: note)
                                }
                            }
                            .id("phase-\(index)")
                        }
                    }
                    .padding(.top, 2)
                    .padding(.bottom, 260)
                    .padding(.horizontal, 2)
                }
                .frame(height: 360)
                .onChange(of: roadmapScrollCommand) { cmd in
                    guard let cmd = cmd else { return }
                    if cmd.animated {
                        withAnimation(.spring(response: 0.6, dampingFraction: 0.82)) {
                            phaseProxy.scrollTo(cmd.target, anchor: .top)
                        }
                    } else {
                        phaseProxy.scrollTo(cmd.target, anchor: .top)
                    }
                }
                .onAppear {
                    if viewingCycle == currentCycle && !isRoadmapCompleted {
                        let target = "phase-\(activeStageIndex)"
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                            phaseProxy.scrollTo(target, anchor: .top)
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(StudioUI.elevatedBlackContainer)
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(StudioUI.subtleBorder, lineWidth: 1.0)
        )
    }
    

    // MARK: - Botón Fijo Protagonista en el Bottom (Fixed Bottom CTA)
    private var fixedBottomCTA: some View {
        VStack(spacing: 0) {
            if viewingCycle != currentCycle {
                Button(action: {
                    selectWorldCycle(currentCycle)
                }) {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.uturn.backward.circle.fill")
                            .font(.system(size: 18, weight: .black))
                            .foregroundColor(StudioUI.accentCyan)
                        
                        Text("REVISANDO MUNDO \(viewingCycle)")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.mutedWhite)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        
                        Spacer(minLength: 4)
                        
                        HStack(spacing: 6) {
                            Text("IR AL MUNDO \(currentCycle)")
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundColor(StudioUI.primaryWhite)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                            
                            Image(systemName: "arrow.right")
                                .font(.system(size: 13, weight: .black))
                                .foregroundColor(StudioUI.accentCyan)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .background(StudioUI.elevatedBlackContainer)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(StudioUI.accentCyan.opacity(0.55), lineWidth: 1.2)
                    )
                    .shadow(color: StudioUI.accentCyan.opacity(0.25), radius: 12, x: 0, y: 4)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            } else if isRoadmapCompleted {
                Button(action: {
                    handleCycleAdvanceAttempt()
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: canAdvanceRoadmapCycle ? "trophy.fill" : "lock.shield.fill")
                            .font(.system(size: 18, weight: .black))
                            .foregroundColor(.black)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            if canAdvanceRoadmapCycle {
                                Text("¡MUNDO \(currentCycle) SUPERADO! · 15 FASES")
                                    .font(.system(size: 10, weight: .black, design: .monospaced))
                                    .foregroundColor(.black.opacity(0.75))
                                    .lineLimit(1)
                                Text("DESBLOQUEAR MUNDO \(currentCycle + 1)")
                                    .font(.system(size: 16, weight: .black, design: .rounded))
                                    .foregroundColor(.black)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            } else {
                                Text("\(phasesBelowMasteryRequirement.count) \(phasesBelowMasteryRequirement.count == 1 ? "FASE REQUIERE" : "FASES REQUIEREN") NOTA 4.0+")
                                    .font(.system(size: 10, weight: .black, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.85))
                                    .lineLimit(1)
                                Text("PARA PASAR AL SIGUIENTE MUNDO")
                                    .font(.system(size: 15, weight: .black, design: .rounded))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                        }
                        
                        Spacer()
                        
                        Image(systemName: canAdvanceRoadmapCycle ? "arrow.right.circle.fill" : "exclamationmark.circle.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(canAdvanceRoadmapCycle ? .black.opacity(0.85) : .white)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
                    .background(
                        canAdvanceRoadmapCycle
                            ? StudioUI.primaryButtonBackground
                            : StudioUI.controlBlackContainer
                    )
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(
                                canAdvanceRoadmapCycle ? Color.clear : StudioUI.buttonBorder,
                                lineWidth: canAdvanceRoadmapCycle ? 0 : 1
                            )
                    )
                    .shadow(
                        color: canAdvanceRoadmapCycle ? Color.white.opacity(0.20) : Color.clear,
                        radius: 14,
                        x: 0,
                        y: 6
                    )
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            } else {
                let isCustomTraining = conceptForTraining != nil && !conceptForTraining!.isEmpty
                let targetConcept = isCustomTraining ? conceptForTraining! : suggestedConcept
                Button(action: {
                    if isCustomTraining {
                        conceptForTraining = targetConcept
                    }
                    activeSession = RoadmapSession(flow: .trainingSession(concept: targetConcept))
                }) {
                    HStack(spacing: 10) {
                        Image(systemName: isCustomTraining ? "arrow.counterclockwise.circle.fill" : "waveform.and.mic")
                            .font(.system(size: 18, weight: .black))
                            .foregroundColor(.black)
                        
                        // Cinta / Badge indicador a la izquierda
                        Text(isCustomTraining ? "REINTENTO" : "SIGUIENTE")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(.black.opacity(0.85))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.12))
                            .clipShape(Capsule())
                        
                        Spacer()
                        
                        // Concepto y flecha alineados a la derecha
                        HStack(spacing: 8) {
                            Text(targetConcept.uppercased())
                                .font(.system(size: 15, weight: .black, design: .rounded))
                                .foregroundColor(.black)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            
                            Image(systemName: "arrow.right")
                                .font(.system(size: 14, weight: .black))
                                .foregroundColor(.black.opacity(0.85))
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .background(StudioUI.primaryButtonBackground)
                    .clipShape(Capsule())
                    .shadow(color: Color.white.opacity(0.20), radius: 14, x: 0, y: 6)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            }
        }
        .background(
            LinearGradient(
                colors: [StudioUI.sheetBackground.opacity(0.0), StudioUI.sheetBackground],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 90)
        )
    }
    
    private func handleCycleAdvanceAttempt() {
        if canAdvanceRoadmapCycle {
            advanceToNextRoadmapCycle()
        } else {
            activeSession = RoadmapSession(flow: .masteryRequirement)
        }
    }
    
    // MARK: - Sheet Modal de Perfil Cognitivo y Nivel
    private var cognitiveProfileDetailsSheet: some View {
        ZStack {
            StudioUI.sheetBackground
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                cognitiveProfileHeaderView
                
                Divider()
                    .background(StudioUI.subtleBorder)
                
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 18) {
                        cognitiveDiagnosisCard
                        cognitiveProgressCard
                    }
                    .padding(20)
                }
                
                cognitiveProfileFooterView
            }
            
            if hasCopiedProfile {
                cognitiveToastView
            }
        }
    }
    
    private var cognitiveProfileHeaderView: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(StudioUI.accentCyan)
                    Text("PERFIL COGNITIVO & RANGO")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.accentCyan)
                }
                Text("Diagnóstico Cognitivo")
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
            }
            
            Spacer()
            
            Button(action: {
                showCognitiveProfileDetailsSheet = false
            }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(StudioUI.mutedWhite.opacity(0.8))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 16)
    }
    
    private var cognitiveDiagnosisCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            cognitiveDiagnosisCardHeader
            
            Divider()
                .background(StudioUI.accentCyan.opacity(0.25))
            
            cognitiveDiagnosisBodyView
            
            // Hint de copia rápida
            HStack(spacing: 5) {
                Image(systemName: "hand.tap.fill")
                    .font(.system(size: 9))
                Text("Toca la tarjeta o usa «Copiar todo» abajo para copiar el diagnóstico completo")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
            }
            .foregroundColor(StudioUI.mutedWhite.opacity(0.6))
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.top, 2)
        }
        .padding(16)
        .background(StudioUI.elevatedBlackContainer)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(hasCopiedProfile ? StudioUI.successGreen.opacity(0.8) : StudioUI.accentCyan.opacity(0.4), lineWidth: hasCopiedProfile ? 1.5 : 1.0)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            copyFullProfileText()
        }
    }
    
    private var cognitiveDiagnosisCardHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                Circle()
                    .fill(StudioUI.accentCyan.opacity(0.18))
                    .frame(width: 44, height: 44)
                    .overlay(Circle().stroke(StudioUI.accentCyan.opacity(0.7), lineWidth: 1.2))
                Image(systemName: "sparkles")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(StudioUI.accentCyan)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("DIAGNÓSTICO COGNITIVO GLOBAL (IA)")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.accentCyan)
                        .tracking(0.5)
                    
                    if !roundHistory.isEmpty {
                        Text("· \(roundHistory.count) \(roundHistory.count == 1 ? "FASE" : "FASES")")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundColor(StudioUI.mutedWhite)
                    }
                }
                
                Text((globalProfile?.title ?? (roundHistory.isEmpty ? "PERFIL PENDIENTE" : "ESTRATEGA COGNITIVO")).uppercased())
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            Spacer(minLength: 0)
            
            Button(action: {
                copyFullProfileText()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: hasCopiedProfile ? "checkmark.circle.fill" : "doc.on.doc")
                        .font(.system(size: 11, weight: .bold))
                    Text(hasCopiedProfile ? "¡COPIADO!" : "COPIAR")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                }
                .foregroundColor(hasCopiedProfile ? StudioUI.successGreen : StudioUI.accentCyan)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(hasCopiedProfile ? StudioUI.successGreen.opacity(0.18) : StudioUI.accentCyan.opacity(0.12))
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(hasCopiedProfile ? StudioUI.successGreen.opacity(0.7) : StudioUI.accentCyan.opacity(0.4), lineWidth: 0.9)
                )
            }
            .buttonStyle(.plain)
        }
    }
    
    @ViewBuilder
    private var cognitiveDiagnosisBodyView: some View {
        if roundHistory.isEmpty {
            Text("Aún no tienes fases registradas. A medida que completes tus rondas de entrenamiento, la IA analizará la audacia de tus conexiones, la consistencia de tus respuestas y tu agilidad en cada mundo para construir tu diagnóstico cognitivo global.")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(StudioUI.secondaryWhite)
                .lineSpacing(3)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                if let summary = globalProfile?.summary, !summary.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("SÍNTESIS EJECUTIVA")
                            .font(.system(size: 8, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.accentCyan)
                        Text(summary)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(StudioUI.primaryWhite.opacity(0.95))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(StudioUI.controlBlackContainer)
                    .cornerRadius(10)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(StudioUI.accentCyan.opacity(0.3), lineWidth: 0.8)
                    )
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("ANÁLISIS COGNITIVO & APLICACIÓN PRÁCTICA")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite)
                    
                    let analysisText = globalProfile?.detailedAnalysis ?? (globalCognitiveDiagnosis.isEmpty ? "Generando diagnóstico con tu historial acumulado..." : globalCognitiveDiagnosis)
                    Text(analysisText)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(StudioUI.primaryWhite)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                
                if let impact = globalProfile?.realWorldImpact, !impact.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "bubble.left.and.bubble.right.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(StudioUI.brandBlueLight)
                            Text("CÓMO IMPACTA EN TUS INTERACCIONES SOCIALES")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.brandBlueLight)
                                .tracking(0.4)
                        }
                        Text(impact)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(StudioUI.primaryWhite)
                            .lineSpacing(5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        LinearGradient(
                            colors: [StudioUI.brandBlue.opacity(0.16), StudioUI.brandBlueDeep.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .cornerRadius(10)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(StudioUI.brandBlueGradient, lineWidth: 1.0)
                    )
                }
                
                if let nextStep = globalProfile?.nextStep, !nextStep.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.up.forward.circle.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(StudioUI.accentCyan)
                            Text("CÓMO SEGUIR MEJORANDO")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.mutedWhite)
                                .tracking(0.4)
                        }
                        Text(nextStep)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(StudioUI.primaryWhite)
                            .lineSpacing(5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                
                if let tips = globalProfile?.practicalTips, !tips.isEmpty {
                    cognitiveTipsSection(tips: tips)
                }
            }
        }
    }
    
    private func cognitiveTipsSection(tips: [PracticalTip]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(StudioUI.amberGold)
                Text("CONSEJOS PRÁCTICOS & EJEMPLOS")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.amberGold)
                    .tracking(0.5)
            }
            
            VStack(spacing: 8) {
                ForEach(Array(tips.enumerated()), id: \.offset) { index, tip in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(tip.title)
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                            .fixedSize(horizontal: false, vertical: true)
                        
                        Text(tip.detail)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(StudioUI.secondaryWhite)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                        
                        if !tip.example.isEmpty {
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "arrow.turn.down.right")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(StudioUI.accentCyan)
                                    .padding(.top, 2)
                                Text(tip.example)
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                    .foregroundColor(StudioUI.accentCyan.opacity(0.95))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(7)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(StudioUI.controlBlackContainer.opacity(0.8))
                            .cornerRadius(8)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(StudioUI.accentCyan.opacity(0.25), lineWidth: 0.6)
                            )
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(StudioUI.controlBlackContainer.opacity(0.5))
                    .cornerRadius(10)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(StudioUI.subtleBorder.opacity(0.4), lineWidth: 0.6)
                    )
                }
            }
        }
        .padding(.top, 4)
    }
    
    private var cognitiveProgressCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("ESTADO DE RANGO Y NIVEL")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.accentCyan)
                Spacer()
                Text(currentRank.title.uppercased())
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.primaryWhite)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(StudioUI.controlBlackContainer)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(StudioUI.buttonBorder, lineWidth: 0.8))
            }
            
            // Barra de progreso de división
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(totalXP) XP acumulados")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(StudioUI.primaryWhite)
                    Spacer()
                    Text("\(Int(currentRank.progress * 100))% completado")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite)
                }
                
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(StudioUI.controlBlackContainer)
                            .frame(height: 8)
                        Capsule()
                            .fill(Color.white)
                            .frame(width: max(0, min(geo.size.width * CGFloat(currentRank.progress), geo.size.width)), height: 8)
                    }
                }
                .frame(height: 8)
                
                HStack {
                    Text("\(currentRank.currentDivisionMinXP) XP")
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite)
                    Spacer()
                    if currentRank.tier == .maestro {
                        Text("Rango Máximo Alcanzado")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(StudioUI.amberGold)
                    } else {
                        Text("Faltan \(max(0, currentRank.nextRankXP - totalXP)) XP para el siguiente rango")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(StudioUI.mutedWhite)
                    }
                }
            }
            
            Divider()
                .background(StudioUI.subtleBorder)
            
            // Desglose de métricas
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("RONDAS")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite)
                    Text("\(totalRoundsPlayed)")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("PROMEDIO")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite)
                    Text(roundHistory.isEmpty ? "0.0" : String(format: "%.1f", averageGradeOutOf10))
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.accentCyan)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("PICO MÁXIMO")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite)
                    Text(roundHistory.isEmpty ? "0/30" : "\(peakScore)/30")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.amberGold)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(16)
        .background(StudioUI.elevatedBlackContainer)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(StudioUI.subtleBorder, lineWidth: 1.0)
        )
    }
    
    private var cognitiveProfileFooterView: some View {
        VStack(spacing: 10) {
            Button(action: {
                copyFullProfileText()
            }) {
                HStack(spacing: 7) {
                    Image(systemName: hasCopiedProfile ? "checkmark.circle.fill" : "doc.on.doc.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text(hasCopiedProfile ? "¡COPIADO AL PORTAPAPELES!" : "COPIAR TODA LA INFORMACIÓN")
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    Capsule().fill(hasCopiedProfile ? StudioUI.successGreen : StudioUI.accentCyan)
                )
            }
            .buttonStyle(.plain)
            
            Button(action: {
                showCognitiveProfileDetailsSheet = false
            }) {
                Text("ENTENDIDO")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(StudioUI.elevatedBlackContainer)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(StudioUI.subtleBorder, lineWidth: 0.8)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 24)
        .background(StudioUI.sheetBackground)
    }
    
    private var cognitiveToastView: some View {
        VStack {
            Spacer()
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(StudioUI.successGreen)
                Text("Perfil cognitivo copiado al portapapeles")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(StudioUI.elevatedBlackContainer.opacity(0.95))
            .clipShape(Capsule())
            .overlay(
                Capsule().stroke(StudioUI.successGreen.opacity(0.7), lineWidth: 1.0)
            )
            .shadow(color: StudioUI.successGreen.opacity(0.3), radius: 12, x: 0, y: 4)
            .padding(.bottom, 28)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: hasCopiedProfile)
    }
    
    private func advanceToNextRoadmapCycle() {
        let cycleInfo = GameStorageService.shared.advanceToNextCycle()
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
            currentCycle = cycleInfo.newCycle
            viewingCycle = cycleInfo.newCycle
            roadmapPhases = cycleInfo.newRoadmap
            suggestedConcept = cycleInfo.firstConcept
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            roadmapScrollCommand = RoadmapScrollCommand(target: "phase-0", animated: true)
            homeScrollToTopTrigger = UUID()
        }
        GameSoundEffects.shared.playCommandSuccessSound()
    }
    
    private func selectWorldCycle(_ cycle: Int) {
        guard cycle != viewingCycle else {
            showWorldDrawer = false
            return
        }
        #if os(iOS)
        UISelectionFeedbackGenerator().selectionChanged()
        #endif
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
            viewingCycle = cycle
            roadmapPhases = GameStorageService.shared.getOrCreateRoadmap(forCycle: cycle)
            if viewingCycle == currentCycle {
                if roadmapPhases.indices.contains(activeStageIndex) {
                    suggestedConcept = roadmapPhases[activeStageIndex].concept
                    GameStorageService.shared.saveSuggestedConcept(suggestedConcept)
                }
            }
        }
        let targetIndex = (cycle == currentCycle && !isRoadmapCompleted) ? activeStageIndex : 0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            roadmapScrollCommand = RoadmapScrollCommand(target: "phase-\(targetIndex)", animated: true)
        }
        showWorldDrawer = false
    }
    
    // MARK: - Drawer de Selección de Mundos (Drawer Option)
    private var worldSelectionDrawer: some View {
        ZStack {
            StudioUI.sheetBackground
                .ignoresSafeArea()
            
            VStack(alignment: .leading, spacing: 16) {
                // Indicador de arrastre superior
                HStack {
                    Spacer()
                    Capsule()
                        .fill(StudioUI.subtleBorder)
                        .frame(width: 38, height: 4)
                    Spacer()
                }
                .padding(.top, 10)
                
                // Cabecera del Drawer
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(StudioUI.accentCyan)
                                .frame(width: 6, height: 6)
                            Text("SELECCIÓN DE MUNDO")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.accentCyan)
                        }
                        
                        Text("MUNDOS DE ENTRENAMIENTO")
                            .font(.system(size: 18, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                        
                        Text("Revisa tus fases de mundos anteriores o cambia a tu mundo activo.")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(StudioUI.mutedWhite)
                            .lineLimit(2)
                    }
                    
                    Spacer()
                    
                    Button(action: {
                        showWorldDrawer = false
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(StudioUI.mutedWhite.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                
                Divider()
                    .background(StudioUI.subtleBorder)
                
                // Lista de Mundos disponibles
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 12) {
                        let availableCycles = Array(1...max(currentCycle, 1)).reversed()
                        ForEach(availableCycles, id: \.self) { cycle in
                            let isCurrent = cycle == currentCycle
                            let isViewing = cycle == viewingCycle
                            let cyclePhases = GameStorageService.shared.getOrCreateRoadmap(forCycle: cycle)
                            let completedPhases = cycle < currentCycle ? 15 : cyclePhases.filter { p in
                                roundHistory.contains { $0.concept.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(p.concept.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame }
                            }.count
                            let rounds = cyclePhases.compactMap { p in
                                roundHistory.last(where: { $0.concept.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(p.concept.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame })
                            }
                            let avgGrade = rounds.isEmpty ? 0.0 : (rounds.reduce(0.0) { $0 + $1.gradeOutOf10 } / Double(rounds.count))
                            
                            Button(action: {
                                selectWorldCycle(cycle)
                            }) {
                                HStack(spacing: 14) {
                                    // Icono del Mundo
                                    ZStack {
                                        Circle()
                                            .fill(
                                                isCurrent ? StudioUI.accentCyan.opacity(0.15) :
                                                (completedPhases >= 15 ? StudioUI.amberGold.opacity(0.15) : StudioUI.controlBlackContainer)
                                            )
                                            .frame(width: 44, height: 44)
                                            .overlay(
                                                Circle()
                                                    .stroke(
                                                        isViewing ? StudioUI.accentCyan :
                                                        (isCurrent ? StudioUI.accentCyan.opacity(0.5) : StudioUI.subtleBorder),
                                                        lineWidth: isViewing ? 2.0 : 1.0
                                                    )
                                            )
                                        
                                        Image(systemName: completedPhases >= 15 ? "trophy.fill" : (isCurrent ? "globe.americas.fill" : "globe.americas"))
                                            .font(.system(size: 18, weight: .bold))
                                            .foregroundColor(
                                                isCurrent ? StudioUI.accentCyan :
                                                (completedPhases >= 15 ? StudioUI.amberGold : StudioUI.primaryWhite)
                                            )
                                    }
                                    
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 8) {
                                            Text("MUNDO \(cycle)")
                                                .font(.system(size: 15, weight: .black, design: .monospaced))
                                                .foregroundColor(StudioUI.primaryWhite)
                                            
                                            if isCurrent {
                                                Text("ACTIVO")
                                                    .font(.system(size: 8, weight: .black, design: .monospaced))
                                                    .foregroundColor(StudioUI.accentCyan)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(StudioUI.accentCyan.opacity(0.15))
                                                    .clipShape(Capsule())
                                            } else if completedPhases >= 15 {
                                                Text("SUPERADO")
                                                    .font(.system(size: 8, weight: .black, design: .monospaced))
                                                    .foregroundColor(StudioUI.amberGold)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(StudioUI.amberGold.opacity(0.15))
                                                    .clipShape(Capsule())
                                            }
                                        }
                                        
                                        HStack(spacing: 8) {
                                            Text("\(completedPhases)/15 Fases")
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundColor(StudioUI.mutedWhite)
                                            
                                            if !rounds.isEmpty {
                                                Text("· Nota \(String(format: "%.1f", avgGrade))")
                                                    .font(.system(size: 11, weight: .bold))
                                                    .foregroundColor(isCurrent ? StudioUI.accentCyan : StudioUI.amberGold)
                                            }
                                        }
                                    }
                                    
                                    Spacer()
                                    
                                    if isViewing {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 20, weight: .bold))
                                            .foregroundColor(StudioUI.accentCyan)
                                    } else {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(StudioUI.mutedWhite.opacity(0.4))
                                    }
                                }
                                .padding(12)
                                .background(isViewing ? StudioUI.accentCyan.opacity(0.08) : StudioUI.controlBlackContainer.opacity(0.7))
                                .cornerRadius(14)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(isViewing ? StudioUI.accentCyan.opacity(0.8) : StudioUI.subtleBorder.opacity(0.6), lineWidth: isViewing ? 1.5 : 0.8)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }
            }
        }
        .presentationDetents([.height(390), .medium])
        .presentationDragIndicator(.visible)
    }
    
    private func loadSavedData(animated: Bool = false) {
        let oldXP = totalXP
        let oldProgress = animatedProgress
        let previousCurrentCycle = currentCycle
        let newXP = GameStorageService.shared.loadTotalXP()
        roundHistory = GameStorageService.shared.loadRoundHistory()
        currentCycle = GameStorageService.shared.loadCurrentCycle()
        if viewingCycle == 0 || viewingCycle > currentCycle || currentCycle > previousCurrentCycle {
            viewingCycle = currentCycle
        }
        roadmapPhases = GameStorageService.shared.getOrCreateRoadmap(forCycle: viewingCycle)
        isVoiceMuted = GameStorageService.shared.loadIsVoiceMuted()
        
        // Precargar en segundo plano todas las definiciones de los conceptos del mundo visible
        let worldConcepts = roadmapPhases.map(\.concept)
        Task.detached(priority: .utility) {
            await GeminiAIService.shared.prefetchConceptDefinitionsIfNeeded(for: worldConcepts)
        }
        
        let cognitive = GameStorageService.shared.loadUserCognitiveTitle()
        userCognitiveTitle = cognitive.title
        userCognitiveTitleReason = cognitive.reason
        
        let calculatedRankForDiagnosis = UserRank.calculate(from: newXP)
        if let savedProfile = GameStorageService.shared.loadGlobalCognitiveProfile() {
            if !savedProfile.realWorldImpact.isEmpty && !savedProfile.nextStep.isEmpty {
                globalProfile = savedProfile
                globalCognitiveDiagnosis = savedProfile.detailedAnalysis
            } else if !roundHistory.isEmpty {
                // Migración de perfiles antiguos (análisis de 3 párrafos sin sección de impacto real):
                // conserva título, síntesis y primer párrafo, y añade impacto en interacciones y siguiente paso.
                let localProfile = GeminiAIService.shared.generateLocalCognitiveDiagnosis(history: roundHistory, rank: calculatedRankForDiagnosis)
                let legacyFirstParagraph = savedProfile.detailedAnalysis
                    .components(separatedBy: "\n\n")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .first(where: { !$0.isEmpty })
                let migrated = GlobalCognitiveProfile(
                    title: savedProfile.title,
                    summary: savedProfile.summary,
                    detailedAnalysis: legacyFirstParagraph ?? localProfile.detailedAnalysis,
                    realWorldImpact: localProfile.realWorldImpact,
                    nextStep: localProfile.nextStep,
                    practicalTips: savedProfile.practicalTips.isEmpty ? localProfile.practicalTips : savedProfile.practicalTips
                )
                globalProfile = migrated
                globalCognitiveDiagnosis = migrated.detailedAnalysis
                GameStorageService.shared.saveGlobalCognitiveProfile(migrated)
                GameStorageService.shared.saveGlobalCognitiveDiagnosis(migrated.detailedAnalysis)
            } else {
                globalProfile = savedProfile
                globalCognitiveDiagnosis = savedProfile.detailedAnalysis
            }
        } else if !roundHistory.isEmpty {
            let localProfile = GeminiAIService.shared.generateLocalCognitiveDiagnosis(history: roundHistory, rank: calculatedRankForDiagnosis)
            globalProfile = localProfile
            globalCognitiveDiagnosis = localProfile.detailedAnalysis
            GameStorageService.shared.saveGlobalCognitiveProfile(localProfile)
            GameStorageService.shared.saveGlobalCognitiveDiagnosis(localProfile.detailedAnalysis)
        } else if let saved = GameStorageService.shared.loadGlobalCognitiveDiagnosis(), !saved.isEmpty {
            globalCognitiveDiagnosis = saved
            globalProfile = GlobalCognitiveProfile(title: "Perfil Cognitivo", summary: "Síntesis acumulada de tus fases jugadas.", detailedAnalysis: saved)
        } else {
            globalProfile = nil
            globalCognitiveDiagnosis = ""
        }
        
        // Sincronizar siempre con la primera fase pendiente real del roadmap
        if roadmapPhases.indices.contains(activeStageIndex) {
            suggestedConcept = roadmapPhases[activeStageIndex].concept
            GameStorageService.shared.saveSuggestedConcept(suggestedConcept)
        } else {
            suggestedConcept = GameStorageService.shared.loadSuggestedConcept()
        }
        
        totalXP = newXP
        let targetRank = UserRank.calculate(from: newXP)
        let targetProgress = targetRank.progress
        
        // Posicionar siempre la banda del roadmap con la siguiente fase activa fija arriba
        if viewingCycle == currentCycle && !isRoadmapCompleted {
            let target = "phase-\(activeStageIndex)"
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                roadmapScrollCommand = RoadmapScrollCommand(target: target, animated: animated)
            }
        }
        
        if animated {
            // Mover la vista principal al top absoluto si estaba más abajo
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                homeScrollToTopTrigger = UUID()
            }
        }
        
        if animated && newXP > oldXP {
            triggerCardCelebrationAnimation(fromXP: oldXP, toXP: newXP, fromProgress: oldProgress, toProgress: targetProgress)
        } else {
            displayedXP = newXP
            withAnimation(.easeOut(duration: 0.8)) {
                animatedProgress = targetProgress
            }
        }
    }
    
    private func triggerCardCelebrationAnimation(fromXP: Int, toXP: Int, fromProgress: Double, toProgress: Double) {
        xpAnimationTask?.cancel()
        
        displayedXP = fromXP
        animatedProgress = fromProgress
        
        let fromRank = UserRank.calculate(from: fromXP)
        let toRank = UserRank.calculate(from: toXP)
        let isRankUp = toRank.tier != fromRank.tier || toRank.division != fromRank.division
        
        // 1. Efecto de palpito / zoom suave y resplandor en la card
        withAnimation(.spring(response: 0.45, dampingFraction: 0.65)) {
            cardScale = 1.035
            cardGlowOpacity = 0.85
            isAnimatingCardXP = true
        }
        
        #if os(iOS)
        let haptic = UIImpactFeedbackGenerator(style: .light)
        haptic.prepare()
        #endif
        
        // 2. Animación de la barra de progreso a velocidad media
        if isRankUp {
            withAnimation(.easeInOut(duration: 0.6)) {
                animatedProgress = 1.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.62) {
                self.animatedProgress = 0.0
                withAnimation(.easeInOut(duration: 0.75)) {
                    self.animatedProgress = toProgress
                }
            }
        } else {
            withAnimation(.easeInOut(duration: 1.35)) {
                animatedProgress = toProgress
            }
        }
        
        // 3. Conteo dinámico progresivo de números (XP) con curva EaseOut fluida
        let duration: Double = 1.35
        let steps = 40
        let interval = duration / Double(steps)
        let delta = toXP - fromXP
        
        xpAnimationTask = Task { @MainActor in
            for step in 1...steps {
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                if Task.isCancelled { break }
                
                let progressFactor = Double(step) / Double(steps)
                let easeFactor = 1.0 - pow(1.0 - progressFactor, 3.0)
                let currentVal = fromXP + Int(Double(delta) * easeFactor)
                
                displayedXP = min(currentVal, toXP)
                
                #if os(iOS)
                if step % 7 == 0 || step == steps {
                    haptic.impactOccurred()
                }
                #endif
            }
            
            displayedXP = toXP
            
            // 4. Asentar el zoom y el resplandor de la card
            withAnimation(.spring(response: 0.55, dampingFraction: 0.75)) {
                cardScale = 1.0
                cardGlowOpacity = 0.0
                isAnimatingCardXP = false
            }
            
            #if os(iOS)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            #endif
        }
    }
    
    // MARK: - Evaluación de Decaimiento de XP al Entrar y Animación Inversa de Bajada
    private func evaluateXPDecayAndAnimateIfNeeded() {
        guard let report = XPDecayEngine.shared.evaluateAndApplyDecayIfNeeded() else { return }
        
        totalXP = report.newXP
        homeScrollToTopTrigger = UUID()
        triggerCardDecayAnimation(report: report)
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            self.decayReportBanner = report
        }
        NotificationSchedulerService.shared.rescheduleAllNotifications()
    }
    
    private func triggerCardDecayAnimation(report: XPDecayReport) {
        xpAnimationTask?.cancel()
        
        let fromXP = report.oldXP
        let toXP = report.newXP
        let fromProgress = report.oldRank.progress
        let toProgress = report.newRank.progress
        
        displayedXP = fromXP
        animatedProgress = fromProgress
        
        // 1. Pulso de alerta rojo y contracción leve en la card
        withAnimation(.spring(response: 0.45, dampingFraction: 0.65)) {
            cardScale = 0.975
            cardGlowOpacity = 0.85
            isAnimatingCardDecay = true
        }
        
        #if os(iOS)
        let haptic = UIImpactFeedbackGenerator(style: .light)
        haptic.prepare()
        #endif
        
        // 2. Animación inversa de la barra de progreso (baja hacia 0 y si degrada división cruza el límite)
        if report.didDemote {
            withAnimation(.easeInOut(duration: 0.6)) {
                animatedProgress = 0.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.62) {
                self.animatedProgress = 1.0
                withAnimation(.easeInOut(duration: 0.75)) {
                    self.animatedProgress = toProgress
                }
            }
        } else {
            withAnimation(.easeInOut(duration: 1.35)) {
                animatedProgress = toProgress
            }
        }
        
        // 3. Conteo regresivo dinámico de XP (odómetro hacia abajo)
        let duration: Double = 1.35
        let steps = 40
        let interval = duration / Double(steps)
        let delta = fromXP - toXP
        
        xpAnimationTask = Task { @MainActor in
            for step in 1...steps {
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                if Task.isCancelled { break }
                
                let progressFactor = Double(step) / Double(steps)
                let easeFactor = 1.0 - pow(1.0 - progressFactor, 3.0)
                let currentVal = fromXP - Int(Double(delta) * easeFactor)
                
                displayedXP = max(currentVal, toXP)
                
                #if os(iOS)
                if step % 8 == 0 || step == steps {
                    haptic.impactOccurred()
                }
                #endif
            }
            
            displayedXP = toXP
            
            // 4. Asentar la card de nivel
            withAnimation(.spring(response: 0.55, dampingFraction: 0.75)) {
                cardScale = 1.0
                cardGlowOpacity = 0.0
                isAnimatingCardDecay = false
            }
            
            #if os(iOS)
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            #endif
        }
    }
    
    private func handlePendingNotificationConceptIfAny() {
        guard let concept = notificationService.pendingConceptToTrain, !concept.isEmpty else { return }
        notificationService.pendingConceptToTrain = nil
        decayReportBanner = nil
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            self.activeSession = RoadmapSession(flow: .trainingSession(concept: concept))
        }
    }
    
    private func xpDecayReportSheet(for report: XPDecayReport) -> some View {
        ZStack {
            StudioUI.sheetBackground
                .ignoresSafeArea()
            
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Spacer()
                    Capsule()
                        .fill(StudioUI.subtleBorder)
                        .frame(width: 38, height: 4)
                    Spacer()
                }
                .padding(.top, 8)
                
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(StudioUI.recordRed.opacity(0.18))
                            .frame(width: 48, height: 48)
                            .overlay(
                                Circle().stroke(StudioUI.recordRed.opacity(0.75), lineWidth: 1.5)
                            )
                        Image(systemName: report.didDemote ? "arrow.down.circle.fill" : "clock.badge.exclamationmark.fill")
                            .font(.system(size: 22, weight: .black))
                            .foregroundColor(StudioUI.recordRed)
                    }
                    
                    VStack(alignment: .leading, spacing: 3) {
                        Text(report.didDemote ? "DESCENSO DE DIVISIÓN" : "DESCUENTO POR INACTIVIDAD")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.recordRed)
                            .tracking(1.0)
                        Text(report.didDemote ? "Bajaste a \(report.newRank.title)" : "-\(report.xpLost) XP descontados")
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                    }
                    
                    Spacer()
                }
                
                Divider()
                    .background(StudioUI.subtleBorder)
                
                VStack(alignment: .leading, spacing: 10) {
                    Text("Pasaste \(report.daysMissed) \(report.daysMissed == 1 ? "día" : "días") sin registrar práctica después de la hora de corte (\(GameStorageService.shared.loadXPDecayCutoffHour()):00 hrs).")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .lineSpacing(3)
                    
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("XP DESCONTADO")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.mutedWhite)
                            Text("-\(report.xpLost) XP")
                                .font(.system(size: 16, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.recordRed)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(StudioUI.controlBlackContainer)
                        .cornerRadius(10)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(report.didDemote ? "RANGO ACTUAL" : "XP ACTUAL")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.mutedWhite)
                            Text(report.didDemote ? report.newRank.title.uppercased() : "\(report.newXP) XP")
                                .font(.system(size: 16, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.amberGold)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(StudioUI.controlBlackContainer)
                        .cornerRadius(10)
                    }
                }
                
                Spacer()
                
                VStack(spacing: 10) {
                    Button(action: {
                        let targetConcept = suggestedConcept
                        decayReportBanner = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            activeSession = RoadmapSession(flow: .trainingSession(concept: targetConcept))
                        }
                    }) {
                        Text("RECUPERAR XP AHORA ('\(suggestedConcept.uppercased())')")
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(StudioUI.accentCyan)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    
                    Button(action: {
                        decayReportBanner = nil
                    }) {
                        Text("ENTENDIDO")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(StudioUI.mutedWhite)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.bottom, 10)
            }
            .padding(.horizontal, 20)
        }
        .presentationDetents([.height(370)])
        .presentationDragIndicator(.hidden)
    }
    
    private func refreshGlobalDiagnosisWithAI() {
        guard !roundHistory.isEmpty else { return }
        isRefreshingDiagnosis = true
        Task {
            let profile = await GeminiAIService.shared.generateGlobalCognitiveDiagnosis(
                history: roundHistory,
                rank: currentRank
            )
            await MainActor.run {
                globalProfile = profile
                globalCognitiveDiagnosis = profile.detailedAnalysis
                GameStorageService.shared.saveGlobalCognitiveProfile(profile)
                GameStorageService.shared.saveGlobalCognitiveDiagnosis(profile.detailedAnalysis)
                isRefreshingDiagnosis = false
            }
        }
    }
    
    // MARK: - Copia de Perfil Cognitivo Completo
    private func copyFullProfileText() {
        var parts: [String] = []
        
        let title = (globalProfile?.title ?? (roundHistory.isEmpty ? "PERFIL PENDIENTE" : "ESTRATEGA COGNITIVO")).uppercased()
        parts.append("🧠 PERFIL COGNITIVO: \(title)")
        
        if roundHistory.isEmpty {
            parts.append("Aún no tienes fases registradas. A medida que completes tus rondas de entrenamiento, la IA analizará la audacia de tus conexiones, la consistencia de tus respuestas y tu agilidad en cada mundo para construir tu diagnóstico cognitivo global.")
        } else {
            if let summary = globalProfile?.summary, !summary.isEmpty {
                parts.append("\n📌 SÍNTESIS EJECUTIVA:\n\(summary)")
            }
            
            let analysisText = globalProfile?.detailedAnalysis ?? (globalCognitiveDiagnosis.isEmpty ? "Generando diagnóstico con tu historial acumulado..." : globalCognitiveDiagnosis)
            if !analysisText.isEmpty {
                parts.append("\n🔍 ANÁLISIS COGNITIVO & APLICACIÓN PRÁCTICA:\n\(analysisText)")
            }
            
            if let impact = globalProfile?.realWorldImpact, !impact.isEmpty {
                parts.append("\n🌍 CÓMO IMPACTA EN TUS INTERACCIONES SOCIALES:\n\(impact)")
            }
            
            if let nextStep = globalProfile?.nextStep, !nextStep.isEmpty {
                parts.append("\n🚀 CÓMO SEGUIR MEJORANDO:\n\(nextStep)")
            }
            
            if let tips = globalProfile?.practicalTips, !tips.isEmpty {
                parts.append("\n💡 CONSEJOS PRÁCTICOS & EJEMPLOS:")
                for (i, tip) in tips.enumerated() {
                    var tipBlock = "\(i + 1). \(tip.title)\n\(tip.detail)"
                    if !tip.example.isEmpty {
                        tipBlock += "\nEjemplo: \(tip.example)"
                    }
                    parts.append(tipBlock)
                }
            }
        }
        
        var rankLines: [String] = []
        rankLines.append("Rango: \(currentRank.title.uppercased())")
        rankLines.append("XP acumulados: \(totalXP) XP")
        rankLines.append("Progreso de división: \(Int(currentRank.progress * 100))%")
        rankLines.append("Base de la división: \(currentRank.currentDivisionMinXP) XP")
        if currentRank.tier == .maestro {
            rankLines.append("Rango máximo alcanzado")
        } else {
            rankLines.append("Faltan \(max(0, currentRank.nextRankXP - totalXP)) XP para el siguiente rango")
        }
        rankLines.append("Rondas jugadas: \(totalRoundsPlayed)")
        rankLines.append("Promedio: \(roundHistory.isEmpty ? "0.0" : String(format: "%.1f", averageGradeOutOf10)) / 10")
        rankLines.append("Pico máximo: \(roundHistory.isEmpty ? "0" : "\(peakScore)") / 30")
        parts.append("\n📊 ESTADO DE RANGO Y NIVEL:\n" + rankLines.joined(separator: "\n"))
        
        let fullText = parts.joined(separator: "\n")
        UIPasteboard.general.string = fullText
        
        #if os(iOS)
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred()
        #endif
        
        withAnimation(.easeInOut(duration: 0.2)) {
            hasCopiedProfile = true
        }
        
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.2)) {
                    hasCopiedProfile = false
                }
            }
        }
    }
}

// MARK: - Host Unificado de Modales con Identidad Estable (Zero-Dismiss Transition)
private struct RoadmapModalHostView: View {
    @ObservedObject var session: RoadmapSession
    let isVoiceMuted: Bool
    let currentCycle: Int
    let phasesBelowMastery: [(phase: RoadmapPhase, round: RoundResult)]
    let onDismiss: () -> Void
    let onPhaseTitle: (RoadmapPhase, Int) -> String
    let onPhaseTier: (Double) -> (color: Color, icon: String, statusText: String)
    
    var body: some View {
        switch session.flow {
        case .trainingSession(let concept):
            LateralAmbiguoMainView(
                initialConcept: concept,
                initialIsMuted: isVoiceMuted,
                onDismiss: onDismiss
            )
            .id("session-\(concept)")
            
        case .evaluationView(let round):
            CinematicEvaluationView(
                result: round,
                onDismiss: onDismiss,
                onTrainConcept: { concept in
                    GameStorageService.shared.saveSuggestedConcept(concept)
                    withAnimation(.easeInOut(duration: 0.22)) {
                        session.flow = .trainingSession(concept: concept)
                    }
                }
            )
            
        case .masteryRequirement:
            masteryRequirementView
        }
    }
    
    private var masteryRequirementView: some View {
        ZStack {
            StudioUI.sheetBackground
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header del Modal
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(StudioUI.recordRed)
                                .frame(width: 8, height: 8)
                            Text("REQUISITO DE ASCENSO · MUNDO \(currentCycle + 1)")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.recordRed)
                        }
                        Text("Maestría Mínima Requerida")
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                    }
                    
                    Spacer()
                    
                    Button(action: onDismiss) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(StudioUI.mutedWhite.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 16)
                
                Divider()
                    .background(StudioUI.subtleBorder)
                
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 18) {
                        // Mensaje explicativo
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Para desbloquear el Mundo \(currentCycle + 1), cada una de las 15 fases debe estar aprobada con al menos Nota 4.0.")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(StudioUI.secondaryWhite)
                                .lineSpacing(3)
                            
                            Text("Tienes \(phasesBelowMastery.count) fase(s) pendiente(s) de mejora. Selecciona una para entrenarla de inmediato:")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(StudioUI.primaryWhite)
                        }
                        .padding(14)
                        .background(StudioUI.elevatedBlackContainer)
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(StudioUI.recordRed.opacity(0.5), lineWidth: 1)
                        )
                        
                        // Lista de fases deficientes
                        VStack(spacing: 10) {
                            ForEach(phasesBelowMastery, id: \.phase.id) { item in
                                let tier = onPhaseTier(item.round.gradeOutOf10)
                                HStack(spacing: 12) {
                                    ZStack {
                                        Circle()
                                            .fill(StudioUI.controlBlackContainer)
                                            .frame(width: 38, height: 38)
                                            .overlay(Circle().stroke(StudioUI.subtleBorder, lineWidth: 0.8))
                                        Image(systemName: tier.icon)
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(tier.color)
                                    }
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.phase.concept.uppercased())
                                            .font(.system(size: 15, weight: .black, design: .rounded))
                                            .foregroundColor(StudioUI.primaryWhite)
                                        HStack(spacing: 6) {
                                            Text(onPhaseTitle(item.phase, item.phase.stageNumber))
                                                .font(.system(size: 10, weight: .medium))
                                                .foregroundColor(StudioUI.mutedWhite)
                                                .lineLimit(1)
                                            HStack(spacing: 2) {
                                                Text("· Nota")
                                                    .font(.system(size: 10, weight: .medium))
                                                    .foregroundColor(StudioUI.mutedWhite)
                                                Text(String(format: "%.1f", item.round.gradeOutOf10))
                                                    .font(.system(size: 10, weight: .black))
                                                    .foregroundColor(tier.color)
                                            }
                                        }
                                    }
                                    
                                    Spacer()
                                    
                                    Button(action: {
                                        GameStorageService.shared.saveSuggestedConcept(item.phase.concept)
                                        withAnimation(.easeInOut(duration: 0.22)) {
                                            session.flow = .trainingSession(concept: item.phase.concept)
                                        }
                                    }) {
                                        HStack(spacing: 4) {
                                            Text("SUBIR NOTA")
                                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                            Image(systemName: "arrow.up.circle.fill")
                                                .font(.system(size: 12, weight: .bold))
                                        }
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 7)
                                        .background(StudioUI.accentCyan)
                                        .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(12)
                                .background(StudioUI.controlBlackContainer)
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(StudioUI.subtleBorder, lineWidth: 0.8)
                                )
                            }
                        }
                    }
                    .padding(20)
                }
                
                // Footer
                VStack(spacing: 8) {
                    Button(action: onDismiss) {
                        Text("ENTENDIDO, VOLVER AL ROADMAP")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(StudioUI.secondaryWhite)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(StudioUI.elevatedBlackContainer)
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(StudioUI.subtleBorder, lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
    }
}
