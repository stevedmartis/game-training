import SwiftUI

/// Vista Principal de "Game Train" (Pensamiento Lateral)
/// Consola minimalista con ciclo de juego fluido:
/// 1. Cuenta regresiva 3s automática
/// 2. Escucha activa enfocada 100% en el concepto (sin ruido visual inferior)
/// 3. Procesamiento neuronal IA
/// 4. Tarjeta de Evaluación cinematográfica con Circular Progress de Nota y botón de avance continuo.
public struct LateralAmbiguoMainView: View {
    @StateObject private var voiceEngine = VoiceAgentEngine()
    
    // Fases del Ciclo de Juego
    public enum GameFlowPhase: Equatable {
        case countdown(Int)
        case activeListening
        case aiProcessing
        case evaluation(RoundResult)
    }
    
    // Estado del Juego
    @State private var flowPhase: GameFlowPhase = .countdown(3)
    @State private var currentConcept: String = "Reloj"
    @State private var activeMode: GameMode = .normal
    @State private var currentXP: Int = 0
    @State private var roundHistory: [RoundResult] = []
    @State private var roundStartTime: Date = Date()
    @State private var isMuted: Bool = false
    
    // Control de Temporizador de Cuenta Regresiva Inicial y de Ronda (2 minutos)
    @State private var countdownTimer: Timer? = nil
    @State private var roundTimer: Timer? = nil
    @State private var roundTimeRemaining: Int = 120 // 2 minutos de tiempo total para pensar y responder
    @State private var isProcessingRotating: Bool = false
    @State private var submittedWordsForProcessing: [String] = []
    @State private var evaluationTask: Task<Void, Never>? = nil
    @State private var aiProcessingError: String? = nil
    
    // Auto-avance y modo manos libres en evaluación
    @State private var autoAdvanceSecondsRemaining: Int = 0
    @State private var autoAdvanceTimer: Timer? = nil
    
    // Entrada manual alternativa y edición de palabras
    @State private var manualInputText: String = ""
    @State private var showManualInput: Bool = false
    @State private var wordToEditIndex: Int? = nil
    @State private var wordToEditText: String = ""
    @State private var showEditWordDialog: Bool = false
    
    // Modal de Explicación de Recomendaciones y Definición de Concepto
    @State private var selectedAlternativeExplanation: AlternativeExplanation? = nil
    @State private var conceptDefinitionSheet: ConceptDefinitionSheetItem? = nil
    
    // Alerta de confirmación para salir durante una partida activa
    @State private var showExitConfirmation: Bool = false
    @State private var showMasteryRequirementSheet: Bool = false
    @State private var showAIErrorAlert: Bool = false
    
    // Ciclo de Prestigio y Roadmap Activo
    @State private var currentCycle: Int = 1
    @State private var activeRoadmap: [RoadmapPhase] = []
    
    private var phasesBelowMasteryRequirement: [(phase: RoadmapPhase, round: RoundResult)] {
        var deficient: [(phase: RoadmapPhase, round: RoundResult)] = []
        for phase in activeRoadmap {
            if let round = roundHistory.last(where: { $0.concept.caseInsensitiveCompare(phase.concept) == .orderedSame }) {
                if round.gradeOutOf10 < 4.0 {
                    deficient.append((phase, round))
                }
            }
        }
        return deficient
    }
    
    private var isRoadmapCompleted: Bool {
        guard !activeRoadmap.isEmpty else { return false }
        return activeRoadmap.allSatisfy { phase in
            roundHistory.contains { $0.concept.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(phase.concept.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame }
        }
    }
    
    private var isRoadmapFullyMastered: Bool {
        guard isRoadmapCompleted else { return false }
        return phasesBelowMasteryRequirement.isEmpty
    }
    
    private func isLastPhaseOrCycleEnd(concept: String) -> Bool {
        let clean = concept.trimmingCharacters(in: .whitespacesAndNewlines)
        if let lastConcept = activeRoadmap.last?.concept.trimmingCharacters(in: .whitespacesAndNewlines),
           lastConcept.caseInsensitiveCompare(clean) == .orderedSame {
            return true
        }
        if isRoadmapCompleted {
            return true
        }
        return false
    }
    
    private func phasePerformanceTier(for grade: Double) -> (color: Color, icon: String) {
        if grade >= 7.0 {
            return (StudioUI.primaryWhite, "sparkles")
        } else if grade >= 5.0 {
            return (StudioUI.secondaryWhite, "bolt.fill")
        } else if grade >= 4.0 {
            return (StudioUI.mutedWhite, "arrow.triangle.2.circlepath")
        } else {
            return (StudioUI.recordRed, "exclamationmark.circle.fill")
        }
    }
    
    private let initialConcept: String?
    private var onDismiss: (() -> Void)?
    
    public init(initialConcept: String? = nil, initialIsMuted: Bool? = nil, onDismiss: (() -> Void)? = nil) {
        self.initialConcept = initialConcept
        self.onDismiss = onDismiss
        if let initial = initialConcept, !initial.isEmpty {
            _currentConcept = State(initialValue: initial)
        }
        let muted = initialIsMuted ?? GameStorageService.shared.loadIsVoiceMuted()
        _isMuted = State(initialValue: muted)
        _currentCycle = State(initialValue: GameStorageService.shared.loadCurrentCycle())
        _activeRoadmap = State(initialValue: GameStorageService.shared.loadActiveRoadmap())
    }
    
    public var body: some View {
        ZStack {
            // Fondo oscuro profundo Studio UI
            StudioUI.sheetBackground
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // MARK: - Barra Superior Minimalista
                topNavigationBar
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 6)
                
                // MARK: - Contenedor Dinámico Según Fase de Juego
                Group {
                    switch flowPhase {
                    case .countdown(let count):
                        countdownView(seconds: count)
                            .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    case .activeListening:
                        activeListeningView
                            .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    case .aiProcessing:
                        aiProcessingView
                            .transition(.opacity)
                    case .evaluation(let result):
                        evaluationView(result: result)
                            .transition(.asymmetric(
                                insertion: .move(edge: .bottom).combined(with: .opacity),
                                removal: .opacity
                            ))
                    }
                }
                .animation(.spring(response: 0.45, dampingFraction: 0.8), value: flowPhase)
            }
            
            // Input manual flotante si el usuario lo activa
            if showManualInput {
                manualInputOverlay
            }
            
            // Modal de error de IA (se puede cerrar tocando fuera para ver el detalle en pantalla)
            if showAIErrorAlert {
                aiErrorModal
                    .transition(.opacity)
                    .zIndex(30)
            }
        }
        .sheet(item: $selectedAlternativeExplanation) { explanation in
            explanationSheet(for: explanation)
        }
        .sheet(item: $conceptDefinitionSheet) { item in
            ConceptDefinitionDialogView(concept: item.concept) {
                conceptDefinitionSheet = nil
            }
        }
        .sheet(isPresented: $showMasteryRequirementSheet) {
            masteryRequirementSheet
        }
        .alert("Corregir Asociación", isPresented: $showEditWordDialog) {
            TextField("Palabra correcta", text: $wordToEditText)
            Button("Guardar") {
                if let idx = wordToEditIndex, !wordToEditText.isEmpty {
                    voiceEngine.replaceAssociation(at: idx, with: wordToEditText)
                }
                wordToEditIndex = nil
                wordToEditText = ""
            }
            Button("Eliminar palabra", role: .destructive) {
                if let idx = wordToEditIndex {
                    voiceEngine.removeAssociation(at: idx)
                    GameSoundEffects.shared.playPauseSound()
                }
                wordToEditIndex = nil
                wordToEditText = ""
            }
            Button("Cancelar", role: .cancel) {
                wordToEditIndex = nil
                wordToEditText = ""
            }
        } message: {
            Text("Escribe la palabra correcta para sustituirla o elimínala para decir una nueva.")
        }
        .alert("¿Cancelar entrenamiento actual?", isPresented: $showExitConfirmation) {
            Button("Sí, cancelar y salir", role: .destructive) {
                abortAndDismiss()
            }
            Button("Continuar jugando", role: .cancel) {
                if case .activeListening = flowPhase {
                    voiceEngine.resumeListening()
                }
            }
        } message: {
            Text("La ronda en curso con '\(currentConcept)' se detendrá y no se guardará el progreso.")
        }
        .interactiveDismissDisabled(isPlayingActiveGame)
        .task {
            // Cargar persistencia
            currentXP = GameStorageService.shared.loadTotalXP()
            roundHistory = GameStorageService.shared.loadRoundHistory()
            activeMode = GameStorageService.shared.loadActiveMode()
            currentCycle = GameStorageService.shared.loadCurrentCycle()
            activeRoadmap = GameStorageService.shared.loadActiveRoadmap()
            
            if let initial = initialConcept, !initial.isEmpty {
                currentConcept = initial
            } else if currentConcept.isEmpty {
                currentConcept = GameStorageService.shared.loadSuggestedConcept()
            }
            
            _ = await voiceEngine.requestPermissions()
            setupVoiceCallbacks()
            startCountdownAndPlay()
        }
        .onDisappear {
            abortAndDismiss()
        }
    }
    
    @State private var hasCleanedUp: Bool = false
    
    // MARK: - Modal de Error de Conexión con IA (Cierre con Tap Fuera)
    private var aiErrorModal: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.easeOut(duration: 0.18)) {
                        showAIErrorAlert = false
                    }
                }
            
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(StudioUI.amberGold)
                    
                    Text("ERROR DE CONEXIÓN CON IA")
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.primaryWhite)
                    
                    Spacer()
                    
                    Button(action: {
                        withAnimation(.easeOut(duration: 0.18)) {
                            showAIErrorAlert = false
                        }
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundColor(StudioUI.mutedWhite)
                    }
                    .buttonStyle(.plain)
                }
                
                Text(aiProcessingError ?? "Ocurrió un error al procesar el turno con Gemini AI. Puedes reintentar o evaluarlo localmente para no interrumpir tu partida.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                
                VStack(spacing: 8) {
                    Button(action: {
                        showAIErrorAlert = false
                        submitTurn(words: submittedWordsForProcessing)
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text("REINTENTAR CON GEMINI AI")
                                .font(.system(size: 11, weight: .black, design: .monospaced))
                        }
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(StudioUI.accentCyan)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    
                    Button(action: {
                        showAIErrorAlert = false
                        evaluateTurnLocally(words: submittedWordsForProcessing)
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 11, weight: .bold))
                            Text("EVALUAR LOCALMENTE (SIN ESPERAR)")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                        }
                        .foregroundColor(StudioUI.primaryWhite)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(StudioUI.controlBlackContainer)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(StudioUI.amberGold.opacity(0.6), lineWidth: 0.8)
                        )
                    }
                    .buttonStyle(.plain)
                    
                    Button(action: {
                        showAIErrorAlert = false
                        aiProcessingError = nil
                        withAnimation(.easeInOut(duration: 0.25)) {
                            flowPhase = .activeListening
                        }
                        voiceEngine.startContinuousListening()
                    }) {
                        Text("VOLVER A ESCUCHAR")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(StudioUI.mutedWhite)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                    }
                    .buttonStyle(.plain)
                }
                
                Text("Toca fuera del recuadro para cerrar y ver el detalle en pantalla.")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(StudioUI.mutedWhite)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
            }
            .padding(18)
            .background(StudioUI.elevatedBlackContainer)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(StudioUI.amberGold.opacity(0.45), lineWidth: 1.0)
            )
            .contentShape(RoundedRectangle(cornerRadius: 18))
            .padding(.horizontal, 24)
            .frame(maxWidth: 420)
        }
    }
    
    private var isPlayingActiveGame: Bool {
        switch flowPhase {
        case .countdown, .activeListening, .aiProcessing:
            return true
        case .evaluation:
            return false
        }
    }
    
    private func handleExitAttempt() {
        if isPlayingActiveGame {
            voiceEngine.pauseListening()
            voiceEngine.interruptSpeechImmediately()
            showExitConfirmation = true
        } else {
            abortAndDismiss()
        }
    }
    
    private func abortAndDismiss() {
        guard !hasCleanedUp else { return }
        hasCleanedUp = true
        evaluationTask?.cancel()
        evaluationTask = nil
        countdownTimer?.invalidate()
        countdownTimer = nil
        roundTimer?.invalidate()
        roundTimer = nil
        autoAdvanceTimer?.invalidate()
        autoAdvanceTimer = nil
        voiceEngine.cleanupAndTeardown()
        onDismiss?()
    }
    
    // MARK: - Barra Superior Minimalista (Sin Desbordes)
    private var topNavigationBar: some View {
        HStack {
            if onDismiss != nil {
                Button(action: {
                    handleExitAttempt()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("Perfil")
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(StudioUI.accentCyan)
                }
                .padding(.trailing, 6)
            }
            
            // Título Minimalista
            HStack(spacing: 6) {
                Circle()
                    .fill(voiceEngine.isListening ? StudioUI.recordRed : StudioUI.accentCyan)
                    .frame(width: 7, height: 7)
                
                Text("GAME TRAIN")
                    .font(.system(size: 13, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.primaryWhite)
                    .lineLimit(1)
                    .fixedSize()
            }
            
            Spacer()
            
            // Selector de Entrada Manual
            StudioTopBarCircleButton(
                systemImage: showManualInput ? "keyboard.fill" : "keyboard",
                isActive: showManualInput
            ) {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showManualInput.toggle()
                }
            }
        }
    }
    
    // MARK: - 1. Vista de Cuenta Regresiva Automática (3s) Foco en el Concepto
    private func countdownView(seconds: Int) -> some View {
        VStack(spacing: 28) {
            Spacer()
            
            // HUD Superior de Preparación
            HStack(spacing: 8) {
                Circle()
                    .fill(StudioUI.accentCyan)
                    .frame(width: 7, height: 7)
                Text("FASE DE PREPARACIÓN")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.accentCyan)
                    .tracking(1.5)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(StudioUI.controlBlackContainer)
            .clipShape(Capsule())
            .overlay(
                Capsule().stroke(StudioUI.accentCyan.opacity(0.35), lineWidth: 0.8)
            )
            
            VStack(spacing: 8) {
                Text("PREPÁRATE PARA:")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.mutedWhite)
                    .tracking(2.5)
                
                Text(currentConcept.uppercased())
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .tracking(2.0)
                    .lineLimit(1)
                    .minimumScaleFactor(0.50)
                    .padding(.horizontal, 20)
                    .shadow(color: StudioUI.accentCyan.opacity(0.4), radius: 16)
            }
            
            // Anillo Pulsante de Cuenta Regresiva
            ZStack {
                Circle()
                    .stroke(StudioUI.controlBlackContainer, lineWidth: 6)
                    .frame(width: 110, height: 110)
                
                Circle()
                    .trim(from: 0.0, to: CGFloat(seconds) / 3.0)
                    .stroke(
                        LinearGradient(
                            colors: [
                                StudioUI.brandBlueLight,
                                StudioUI.brandBlue,
                                StudioUI.brandBlueDeep
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 110, height: 110)
                    .shadow(color: StudioUI.brandBlue.opacity(0.45), radius: 8, x: 0, y: 0)
                    .animation(.easeInOut(duration: 0.35), value: seconds)
                
                Text("\(seconds)")
                    .font(.system(size: 48, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .transition(.scale.combined(with: .opacity))
                    .id(seconds)
            }
            
            VStack(spacing: 6) {
                Text("El micrófono se abrirá tras el pitido de inicio...")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(StudioUI.primaryWhite)
                Text("Tienes 2 minutos para pensar y dar 5 asociaciones laterales")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(StudioUI.mutedWhite)
            }
            
            Spacer()
        }
        .padding(.horizontal, 20)
    }
    
    // Formateo del temporizador de ronda de 2 minutos
    private var formattedRoundTime: String {
        let minutes = max(0, roundTimeRemaining) / 60
        let seconds = max(0, roundTimeRemaining) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    private var roundTimerColor: Color {
        if voiceEngine.isPaused {
            return StudioUI.amberGold
        } else if roundTimeRemaining > 30 {
            return StudioUI.accentCyan
        } else if roundTimeRemaining > 10 {
            return StudioUI.amberGold
        } else {
            return StudioUI.recordRed
        }
    }
    
    // MARK: - 2. Vista de Escucha Activa (Foco 100% en la palabra, pausar en botón central)
    private var activeListeningView: some View {
        VStack(spacing: 22) {
            Spacer()
            
            // HUD Superior de Escucha: Estado en vivo/pausa a la izquierda, y Cuenta Regresiva de 2 Minutos a la derecha
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(voiceEngine.isPaused ? StudioUI.amberGold : StudioUI.recordRed)
                        .frame(width: 8, height: 8)
                        .scaleEffect(voiceEngine.isPaused ? 1.0 : (1.0 + CGFloat(voiceEngine.audioLevel * 0.5)))
                        .shadow(color: (voiceEngine.isPaused ? StudioUI.amberGold : StudioUI.recordRed).opacity(0.8), radius: 6)
                    Text(voiceEngine.isPaused ? "GRABACIÓN PAUSADA" : "GRABANDO EN VIVO")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(voiceEngine.isPaused ? StudioUI.amberGold : StudioUI.recordRed)
                        .tracking(1.0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(StudioUI.controlBlackContainer)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke((voiceEngine.isPaused ? StudioUI.amberGold : StudioUI.recordRed).opacity(0.4), lineWidth: 0.8)
                )
                
                Spacer()
                
                // Temporizador de Cuenta Regresiva de 2 Minutos (120s)
                HStack(spacing: 6) {
                    Image(systemName: "timer")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(roundTimerColor)
                    Text(formattedRoundTime)
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                        .foregroundColor(roundTimerColor)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(StudioUI.controlBlackContainer)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(roundTimerColor.opacity(0.6), lineWidth: 1.0)
                )
                .shadow(color: roundTimerColor.opacity(0.25), radius: 8, x: 0, y: 1)
            }
            .padding(.horizontal, 18)
            
            // Concepto Activo en Grande (tocar para abrir definición del concepto)
            Button(action: {
                #if os(iOS)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                #endif
                conceptDefinitionSheet = ConceptDefinitionSheetItem(concept: currentConcept)
            }) {
                VStack(spacing: 4) {
                    HStack(spacing: 8) {
                        Text(currentConcept.uppercased())
                            .font(.system(size: 46, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                            .tracking(2.0)
                            .minimumScaleFactor(0.50)
                            .lineLimit(1)
                            .shadow(color: (voiceEngine.isPaused ? StudioUI.amberGold : StudioUI.accentCyan).opacity(0.35), radius: 14)
                        
                        Image(systemName: "info.circle")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(StudioUI.accentCyan.opacity(0.75))
                            .offset(y: -10)
                    }
                    
                    Text("Toca el concepto para ver su definición")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite.opacity(0.65))
                }
                .padding(.horizontal, 16)
            }
            .buttonStyle(.plain)
            
            // Botón Central Interactivo: Pausar / Reanudar el Juego con UX Cinemática
            Button(action: {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                    voiceEngine.togglePauseListening()
                }
            }) {
                LiveListeningWaveformView(
                    audioLevel: voiceEngine.audioLevel,
                    isPaused: voiceEngine.isPaused
                )
            }
            .buttonStyle(.plain)
            .padding(.vertical, 8)
            
            // Pills de Asociaciones en Tiempo Real (1/5, 2/5...)
            VStack(spacing: 12) {
                HStack {
                    Text("ASOCIACIONES DETECTADAS:")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite)
                    
                    Spacer()
                    
                    Button(action: {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                            showManualInput.toggle()
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "keyboard")
                                .font(.system(size: 10, weight: .bold))
                            Text("Teclado")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                        }
                        .foregroundColor(StudioUI.accentCyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(StudioUI.controlBlackContainer)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    
                    Text("\(voiceEngine.detectedAssociationsPreview.count) / 5")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundColor(voiceEngine.detectedAssociationsPreview.count >= 5 ? StudioUI.amberGold : StudioUI.accentCyan)
                }
                
                // 5 Casillas visuales interactivas: tap en ✕ para eliminar, long-press para editar
                HStack(spacing: 6) {
                    ForEach(0..<5, id: \.self) { slot in
                        if slot < voiceEngine.detectedAssociationsPreview.count {
                            let word = voiceEngine.detectedAssociationsPreview[slot]
                            HStack(spacing: 3) {
                                Text(word)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(StudioUI.primaryWhite)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.65)
                                
                                Button(action: {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                        voiceEngine.removeAssociation(at: slot)
                                        GameSoundEffects.shared.playPauseSound()
                                    }
                                }) {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(StudioUI.mutedWhite.opacity(0.75))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 5)
                            .padding(.vertical, 7)
                            .frame(maxWidth: .infinity)
                            .background(StudioUI.controlBlackContainer)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(StudioUI.accentCyan, lineWidth: 1.0))
                            .contentShape(Rectangle())
                            .onLongPressGesture {
                                wordToEditIndex = slot
                                wordToEditText = word
                                showEditWordDialog = true
                            }
                            .transition(.scale.combined(with: .opacity))
                        } else {
                            HStack(spacing: 3) {
                                Circle()
                                    .fill(StudioUI.subtleBorder.opacity(0.7))
                                    .frame(width: 4, height: 4)
                                Text("P\(slot + 1)")
                                    .font(.system(size: 11, weight: .black, design: .monospaced))
                                    .foregroundColor(StudioUI.mutedWhite.opacity(0.6))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 7)
                            .frame(maxWidth: .infinity)
                            .background(Color.black.opacity(0.35))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(StudioUI.subtleBorder, lineWidth: 0.6))
                        }
                    }
                }
                
                // Guía interactiva
                HStack(spacing: 4) {
                    Image(systemName: "hand.tap.fill")
                        .font(.system(size: 9))
                    Text("Toca ✕ para borrar · Mantén para editar · O di 'borrar'")
                        .font(.system(size: 9, weight: .medium))
                }
                .foregroundColor(StudioUI.mutedWhite.opacity(0.60))
                .padding(.top, 2)
            }
            .padding(14)
            .background(StudioUI.elevatedBlackContainer)
            .cornerRadius(14)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(StudioUI.subtleBorder, lineWidth: 0.8))
            
            // Estado y Guía
            Text(voiceEngine.statusMessage)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(StudioUI.secondaryWhite)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            
            // Zona inferior fija (sin saltos de pantalla): Botón de evaluación y contador fluido
            ZStack {
                if let countdown = voiceEngine.evaluationCountdownRemaining {
                    // Contador minimalista, ultra-fluido y compacto (un solo elemento interactivo con barra continua a 50 FPS)
                    Button(action: {
                        roundTimer?.invalidate()
                        roundTimer = nil
                        voiceEngine.cancelEvaluationCountdown()
                        GameSoundEffects.shared.playRoundFinishSound()
                        voiceEngine.stopListening()
                        submitTurn(words: voiceEngine.detectedAssociationsPreview)
                    }) {
                        VStack(spacing: 5) {
                            HStack(spacing: 8) {
                                HStack(spacing: 5) {
                                    Image(systemName: "timer")
                                        .font(.system(size: 12, weight: .black))
                                        .foregroundColor(StudioUI.amberGold)
                                    Text("EVALUANDO EN \(countdown)S")
                                        .font(.system(size: 11, weight: .black, design: .monospaced))
                                        .foregroundColor(StudioUI.primaryWhite)
                                }
                                
                                Spacer()
                                
                                HStack(spacing: 4) {
                                    Text("PASAR YA")
                                        .font(.system(size: 10, weight: .black, design: .monospaced))
                                        .foregroundColor(StudioUI.accentCyan)
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 10, weight: .black))
                                        .foregroundColor(StudioUI.accentCyan)
                                }
                            }
                            
                            // Barra de progreso continua fluida (50 FPS, cero cortes abruptos)
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color.white.opacity(0.12))
                                        .frame(height: 3)
                                    
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [StudioUI.amberGold, StudioUI.accentCyan],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: max(0, geo.size.width * CGFloat(voiceEngine.evaluationCountdownProgress)), height: 3)
                                }
                            }
                            .frame(height: 3)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(StudioUI.controlBlackContainer)
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(StudioUI.amberGold.opacity(0.7), lineWidth: 1.0)
                        )
                        .shadow(color: StudioUI.amberGold.opacity(0.2), radius: 8, x: 0, y: 2)
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity)
                }
            }
            .frame(height: 48) // Altura fija garantizada: los elementos de arriba NUNCA saltan ni se desplazan
            
            Spacer()
        }
        .padding(.horizontal, 16)
    }
    
    // MARK: - 3. Vista de Procesamiento Neuronal IA Cinemática & Minimalista
    private var aiProcessingView: some View {
        AIProcessingRadarView(
            concept: currentConcept,
            words: submittedWordsForProcessing,
            errorMessage: aiProcessingError,
            onRetry: {
                submitTurn(words: submittedWordsForProcessing)
            },
            onFallbackLocal: {
                evaluateTurnLocally(words: submittedWordsForProcessing)
            },
            onCancel: {
                aiProcessingError = nil
                withAnimation(.easeInOut(duration: 0.25)) {
                    flowPhase = .activeListening
                }
                voiceEngine.startContinuousListening()
            }
        )
    }
    
    // MARK: - 4. Vista de Evaluación Cinematográfica (Con Circular Progress de Nota y Botón CTA Siguiente)
    private func evaluationView(result: RoundResult) -> some View {
        VStack(spacing: 0) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 16) {
                    // Tarjeta Principal de Evaluación
                    VStack(alignment: .leading, spacing: 14) {
                        // Cabecera con concepto y Circular Progress de Nota
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 6) {
                                Button(action: {
                                    #if os(iOS)
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    #endif
                                    conceptDefinitionSheet = ConceptDefinitionSheetItem(concept: result.concept)
                                }) {
                                    HStack(spacing: 6) {
                                        Text(result.concept.uppercased())
                                            .font(.system(size: 28, weight: .black, design: .rounded))
                                            .foregroundColor(StudioUI.primaryWhite)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.60)
                                        
                                        Image(systemName: "info.circle")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundColor(StudioUI.accentCyan.opacity(0.8))
                                    }
                                }
                                .buttonStyle(.plain)
                                
                                HStack(spacing: 8) {
                                    Text("\(result.totalScore)/30 PTS")
                                        .font(.system(size: 14, weight: .black, design: .monospaced))
                                        .foregroundColor(result.totalScore >= 18 ? StudioUI.amberGold : StudioUI.primaryWhite)
                                    
                                    Text("+\(result.xpEarned) XP")
                                        .font(.system(size: 10, weight: .black, design: .monospaced))
                                        .foregroundColor(StudioUI.amberGold)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(StudioUI.amberGold.opacity(0.18))
                                        .clipShape(Capsule())
                                    
                                    if !result.isEvaluatedByAI {
                                        Text("LOCAL · REGLAS")
                                            .font(.system(size: 9, weight: .black, design: .monospaced))
                                            .foregroundColor(StudioUI.amberGold)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(StudioUI.amberGold.opacity(0.12))
                                            .clipShape(Capsule())
                                            .overlay(
                                                Capsule()
                                                    .stroke(StudioUI.amberGold.opacity(0.45), lineWidth: 0.8)
                                            )
                                    }
                                }
                            }
                            
                            Spacer()
                            
                            // Circular Progress Ring para la Nota sobre 10 (gradiente azul de marca)
                            let passingGrade = result.gradeOutOf10 >= 4.0
                            let ringTextColor = passingGrade ? StudioUI.brandBlueLight : StudioUI.recordRed
                            ZStack {
                                Circle()
                                    .fill((passingGrade ? StudioUI.brandBlue : StudioUI.recordRed).opacity(0.12))
                                    .frame(width: 68, height: 68)
                                Circle()
                                    .stroke(StudioUI.controlBlackContainer, lineWidth: 6)
                                    .frame(width: 68, height: 68)
                                
                                Circle()
                                    .trim(from: 0.0, to: CGFloat(min(result.gradeOutOf10 / 10.0, 1.0)))
                                    .stroke(
                                        LinearGradient(
                                            colors: passingGrade
                                                ? [StudioUI.brandBlueLight, StudioUI.brandBlue, StudioUI.brandBlueDeep]
                                                : [StudioUI.recordRed, StudioUI.recordRed.opacity(0.8)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        style: StrokeStyle(lineWidth: 6, lineCap: .round)
                                    )
                                    .rotationEffect(.degrees(-90))
                                    .frame(width: 68, height: 68)
                                    .shadow(color: (passingGrade ? StudioUI.brandBlue : StudioUI.recordRed).opacity(0.45), radius: 7, x: 0, y: 0)
                                
                                VStack(spacing: 0) {
                                    Text(String(format: "%.1f", result.gradeOutOf10))
                                        .font(.system(size: 16, weight: .black, design: .rounded))
                                        .foregroundColor(ringTextColor)
                                    Text("/ 10")
                                        .font(.system(size: 8, weight: .bold))
                                        .foregroundColor(StudioUI.mutedWhite)
                                }
                            }
                        }
                        
                        Divider()
                            .background(StudioUI.subtleBorder)
                        
                        // Lista de las 5 palabras evaluadas (Interactiva: Toca cualquier palabra para ver su análisis)
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("TUS ASOCIACIONES")
                                    .font(.system(size: 9, weight: .black, design: .monospaced))
                                    .foregroundColor(StudioUI.mutedWhite)
                                Spacer()
                                Text("Toca para ver desglose 💡")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(StudioUI.accentCyan)
                            }
                            .padding(.horizontal, 2)
                            
                            ForEach(result.associations) { item in
                                Button(action: {
                                    selectedAlternativeExplanation = LateralGameEngine.shared.getExplanationForEvaluatedAssociation(
                                        item: item,
                                        concept: result.concept,
                                        fallbackAlternatives: result.strongAlternatives
                                    )
                                }) {
                                    HStack {
                                        Text(item.word)
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundColor(StudioUI.primaryWhite)
                                        
                                        Spacer()
                                        
                                        Text(item.scoreDescription)
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundColor(StudioUI.mutedWhite)
                                        
                                        Text("\(item.score) pts")
                                            .font(.system(size: 10, weight: .black))
                                            .foregroundColor(badgeTextColor(for: item.score))
                                            .frame(width: 44, height: 22)
                                            .background(badgeFillStyle(for: item.score))
                                            .clipShape(RoundedRectangle(cornerRadius: 6))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 6)
                                                    .stroke(
                                                        item.score == 5 ? Color.white.opacity(0.55) : badgeColor(for: item.score).opacity(item.score == 4 ? 0.7 : 0.4),
                                                        lineWidth: item.score >= 4 ? 1.0 : 0.8
                                                    )
                                            )
                                            .shadow(color: item.score == 5 ? StudioUI.amberGold.opacity(0.45) : .clear, radius: 4, x: 0, y: 1)
                                        
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 9, weight: .bold))
                                            .foregroundColor(StudioUI.mutedWhite.opacity(0.4))
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(Color.black.opacity(0.35))
                                    .cornerRadius(8)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(StudioUI.subtleBorder.opacity(0.4), lineWidth: 0.6)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        
                        // Resumen de Feedback de la IA
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "sparkle")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(StudioUI.accentCyan)
                                .padding(.top, 2)
                            Text(result.feedbackSummary)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(StudioUI.secondaryWhite)
                                .lineSpacing(3)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(StudioUI.controlBlackContainer)
                        .cornerRadius(8)
                        
                        // Aviso visible del requisito del mundo cuando la nota queda por debajo de 4.0
                        if result.gradeOutOf10 < 4.0 {
                            let requirementProfile = LateralGameEngine.difficultyProfile(forWorld: currentCycle)
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(StudioUI.amberGold)
                                    .padding(.top, 2)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("CÓMO SUBIR A 4.0+ · \(requirementProfile.titleBadge.uppercased())")
                                        .font(.system(size: 9, weight: .black, design: .monospaced))
                                        .foregroundColor(StudioUI.amberGold)
                                    Text(requirementProfile.requirementHint)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(StudioUI.secondaryWhite)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(StudioUI.amberGold.opacity(0.10))
                            .cornerRadius(8)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(StudioUI.amberGold.opacity(0.35), lineWidth: 0.8)
                            )
                        }
                        
                        // Recomendaciones Específicas de Alto Puntaje (+4 / +5 pts)
                        if !result.strongAlternatives.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 5) {
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(StudioUI.amberGold)
                                    Text("RECOMENDACIONES DE ALTO PUNTAJE (+4 / +5 PTS):")
                                        .font(.system(size: 9, weight: .black, design: .monospaced))
                                        .foregroundColor(StudioUI.amberGold)
                                    
                                    Spacer()
                                    
                                    Text("Toca para ver análisis 💡")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(StudioUI.accentCyan)
                                }
                                .padding(.horizontal, 16)
                                
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(result.strongAlternatives, id: \.self) { alt in
                                            Button(action: {
                                                selectedAlternativeExplanation = result.explanation(for: alt) ?? LateralGameEngine.shared.getExplanation(for: alt, concept: result.concept)
                                            }) {
                                                Text(alt)
                                                    .font(.system(size: 12, weight: .bold))
                                                    .foregroundColor(StudioUI.primaryWhite)
                                                    .lineLimit(1)
                                                    .padding(.horizontal, 12)
                                                    .padding(.vertical, 7)
                                                    .background(StudioUI.controlBlackContainer)
                                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                                    .overlay(
                                                        RoundedRectangle(cornerRadius: 8)
                                                            .stroke(StudioUI.accentCyan.opacity(0.7), lineWidth: 1.0)
                                                    )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 4)
                                }
                            }
                            .padding(.vertical, 10)
                            .padding(.horizontal, -16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.black.opacity(0.35))
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(StudioUI.elevatedBlackContainer)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(StudioUI.subtleBorder, lineWidth: 1.0)
                    )
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 8)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .frame(maxWidth: .infinity)
            
            // MARK: - Botón Protagonista Fijo Inferior Manos Libres
            let isCycleEnd = isLastPhaseOrCycleEnd(concept: result.concept)
            
            VStack {
                if isCycleEnd {
                    if isRoadmapFullyMastered {
                        Button(action: {
                            advanceToNextCycleAndStart()
                        }) {
                            HStack(spacing: 12) {
                                Image(systemName: "trophy.fill")
                                    .font(.system(size: 18, weight: .black))
                                    .foregroundColor(.black)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text("¡MUNDO \(currentCycle) SUPERADO! · 15 FASES")
                                            .font(.system(size: 10, weight: .black, design: .monospaced))
                                            .foregroundColor(.black.opacity(0.75))
                                            .lineLimit(1)
                                        Text("(DI 'DESBLOQUEAR' O TOCA)")
                                            .font(.system(size: 9, weight: .black, design: .monospaced))
                                            .foregroundColor(.black.opacity(0.85))
                                            .lineLimit(1)
                                    }
                                    Text("DESBLOQUEAR MUNDO \(currentCycle + 1)")
                                        .font(.system(size: 16, weight: .black, design: .rounded))
                                        .foregroundColor(.black)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                }
                                
                                Spacer()
                                
                                Image(systemName: "arrow.right.circle.fill")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(.black.opacity(0.85))
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 14)
                            .background(StudioUI.primaryButtonBackground)
                            .clipShape(Capsule())
                            .shadow(color: Color.white.opacity(0.16), radius: 12, x: 0, y: 5)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 18)
                        .padding(.bottom, 16)
                    } else {
                        // 🔴 No todas las notas >= 4.0: botón en rojo idéntico al perfil
                        VStack(spacing: 8) {
                            Button(action: {
                                autoAdvanceTimer?.invalidate()
                                autoAdvanceTimer = nil
                                startNextWord(concept: result.concept)
                            }) {
                                HStack(spacing: 8) {
                                    Image(systemName: "arrow.counterclockwise.circle.fill")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(StudioUI.accentCyan)
                                    Text("REINTENTAR '\(result.concept.uppercased())'")
                                        .font(.system(size: 11, weight: .black, design: .monospaced))
                                        .foregroundColor(StudioUI.accentCyan)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .frame(maxWidth: .infinity)
                                .background(StudioUI.controlBlackContainer)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(StudioUI.accentCyan.opacity(0.5), lineWidth: 0.9))
                            }
                            .buttonStyle(.plain)
                            
                            Button(action: {
                                showMasteryRequirementSheet = true
                            }) {
                                HStack(spacing: 12) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .font(.system(size: 18, weight: .black))
                                        .foregroundColor(.white)
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text("REQUIERE NOTA 4.0+ EN TODAS")
                                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                                .foregroundColor(.white.opacity(0.85))
                                                .lineLimit(1)
                                            Text("(\(phasesBelowMasteryRequirement.count) PENDIENTES)")
                                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                                .foregroundColor(.white)
                                                .lineLimit(1)
                                        }
                                        Text("SUBIR NOTAS DE FASES")
                                            .font(.system(size: 16, weight: .black, design: .rounded))
                                            .foregroundColor(.white)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                    }
                                    
                                    Spacer()
                                    
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(.white.opacity(0.8))
                                }
                                .padding(.horizontal, 20)
                                .padding(.vertical, 14)
                                .background(
                                    LinearGradient(
                                        colors: [StudioUI.recordRed, Color(red: 0.85, green: 0.18, blue: 0.22)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .clipShape(Capsule())
                                .shadow(color: StudioUI.recordRed.opacity(0.55), radius: 14, x: 0, y: 6)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 16)
                    }
                } else {
                    VStack(spacing: 8) {
                        // Botón de reintento directo de la misma fase
                        Button(action: {
                            autoAdvanceTimer?.invalidate()
                            autoAdvanceTimer = nil
                            startNextWord(concept: result.concept)
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.counterclockwise.circle.fill")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(StudioUI.accentCyan)
                                Text("REINTENTAR '\(result.concept.uppercased())'")
                                    .font(.system(size: 11, weight: .black, design: .monospaced))
                                    .foregroundColor(StudioUI.accentCyan)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                            .background(StudioUI.controlBlackContainer)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(StudioUI.accentCyan.opacity(0.5), lineWidth: 0.9))
                        }
                        .buttonStyle(.plain)
                        
                        // Botón principal de avance
                        Button(action: {
                            autoAdvanceTimer?.invalidate()
                            autoAdvanceTimer = nil
                            startNextWord(concept: result.nextConcept)
                        }) {
                            HStack(spacing: 10) {
                                Image(systemName: "waveform.and.mic")
                                    .font(.system(size: 18, weight: .black))
                                    .foregroundColor(.black)
                                
                                // Cinta / Badge a la izquierda
                                HStack(spacing: 5) {
                                    Text("SIGUIENTE")
                                        .font(.system(size: 10, weight: .black, design: .monospaced))
                                        .foregroundColor(.black.opacity(0.85))
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                    Text("· MANOS LIBRES")
                                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                                        .foregroundColor(.black.opacity(0.65))
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.black.opacity(0.12))
                                .clipShape(Capsule())
                                .fixedSize(horizontal: true, vertical: false)
                                
                                Spacer(minLength: 4)
                                
                                // Concepto y flecha alineados a la derecha
                                HStack(spacing: 8) {
                                    Text(result.nextConcept.uppercased())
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
                            .shadow(color: Color.white.opacity(0.16), radius: 12, x: 0, y: 5)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 16)
                }
            }
            .background(
                LinearGradient(
                    colors: [StudioUI.sheetBackground.opacity(0.0), StudioUI.sheetBackground],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 80)
            )
        }
    }
    
    // MARK: - Dialog Explicativo de Recomendaciones de Alto Puntaje
    private func explanationSheet(for item: AlternativeExplanation) -> some View {
        ZStack {
            StudioUI.sheetBackground
                .ignoresSafeArea()
            
            VStack(alignment: .leading, spacing: 14) {
                // Indicador de arrastre superior
                HStack {
                    Spacer()
                    Capsule()
                        .fill(StudioUI.subtleBorder)
                        .frame(width: 38, height: 4)
                    Spacer()
                }
                .padding(.top, 8)
                
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        // Cabecera con concepto y término
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(StudioUI.accentCyan)
                                        .frame(width: 6, height: 6)
                                    Text("ANÁLISIS LATERAL")
                                        .font(.system(size: 10, weight: .black, design: .monospaced))
                                        .foregroundColor(StudioUI.accentCyan)
                                    Text("· CONCEPTO: \(item.concept.uppercased())")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(StudioUI.mutedWhite)
                                }
                                
                                Text("\"\(item.word.uppercased())\"")
                                    .font(.system(size: 26, weight: .black, design: .rounded))
                                    .foregroundColor(StudioUI.primaryWhite)
                            }
                            
                            Spacer()
                            
                            // Chip de puntaje
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("+\(item.score) PTS")
                                    .font(.system(size: 15, weight: .black, design: .monospaced))
                                    .foregroundColor(badgeTextColor(for: item.score))
                                Text(item.category)
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(item.score == 5 ? Color.black.opacity(0.75) : StudioUI.mutedWhite)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(badgeFillStyle(for: item.score))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(
                                        item.score == 5 ? Color.white.opacity(0.55) : badgeColor(for: item.score).opacity(item.score == 4 ? 0.7 : 0.4),
                                        lineWidth: item.score >= 4 ? 1.0 : 0.8
                                    )
                            )
                            .shadow(color: item.score == 5 ? StudioUI.amberGold.opacity(0.45) : .clear, radius: 6, x: 0, y: 2)
                        }
                        
                        Divider()
                            .background(StudioUI.subtleBorder)
                        
                        // 1. Significado Breve de la Palabra
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Image(systemName: "book.closed.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(StudioUI.amberGold)
                                Text("SIGNIFICADO DE LA PALABRA:")
                                    .font(.system(size: 10, weight: .black, design: .monospaced))
                                    .foregroundColor(StudioUI.primaryWhite)
                            }
                            
                            Text(item.effectiveDefinition)
                                .font(.system(size: 13, weight: .regular))
                                .foregroundColor(StudioUI.primaryWhite.opacity(0.95))
                                .lineSpacing(3)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(StudioUI.controlBlackContainer)
                                .cornerRadius(10)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(StudioUI.subtleBorder, lineWidth: 0.8)
                                )
                        }
                        
                        // 2. Por qué tiene este puntaje / calificación
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Image(systemName: "brain.head.profile")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(StudioUI.accentCyan)
                                Text(item.score >= 4 ? "¿POR QUÉ TIENE ALTO PUNTAJE PARA '\(item.concept.uppercased())'?" : "¿POR QUÉ TIENE ESTA CALIFICACIÓN PARA '\(item.concept.uppercased())'?")
                                    .font(.system(size: 10, weight: .black, design: .monospaced))
                                    .foregroundColor(StudioUI.primaryWhite)
                            }
                            
                            Text(item.explanation)
                                .font(.system(size: 13, weight: .regular))
                                .foregroundColor(StudioUI.secondaryWhite)
                                .lineSpacing(4)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(StudioUI.controlBlackContainer)
                                .cornerRadius(10)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(StudioUI.subtleBorder, lineWidth: 0.8)
                                )
                        }
                        
                        // 3. Aplicación Práctica / Ejemplo o Consejo Cognitivo con palabra recomendada textual
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Image(systemName: "quote.bubble.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(StudioUI.amberGold)
                                Text(item.score >= 4 ? "APLICACIÓN EN CONVERSACIÓN REAL:" : "CONSEJO COGNITIVO & PALABRA RECOMENDADA (+4 / +5 PTS):")
                                    .font(.system(size: 10, weight: .black, design: .monospaced))
                                    .foregroundColor(StudioUI.primaryWhite)
                            }
                            
                            VStack(alignment: .leading, spacing: 10) {
                                if item.score < 4, let suggested = item.suggestedAlternative, !suggested.isEmpty {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack(spacing: 8) {
                                            Image(systemName: "sparkles")
                                                .font(.system(size: 11, weight: .black))
                                                .foregroundColor(StudioUI.amberGold)
                                            Text("MEJOR OPCIÓN (+4 / +5 PTS):")
                                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                                .foregroundColor(StudioUI.amberGold)
                                            Text("\"\(suggested.uppercased())\"")
                                                .font(.system(size: 12, weight: .black, design: .rounded))
                                                .foregroundColor(.black)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(StudioUI.amberGold)
                                                .clipShape(Capsule())
                                        }
                                        
                                        if let altExp = item.suggestedAlternativeExplanation, !altExp.isEmpty {
                                            Text(altExp)
                                                .font(.system(size: 12, weight: .regular))
                                                .foregroundColor(StudioUI.secondaryWhite)
                                                .lineSpacing(3)
                                        }
                                    }
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(StudioUI.amberGold.opacity(0.10))
                                    .cornerRadius(8)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(StudioUI.amberGold.opacity(0.4), lineWidth: 0.9)
                                    )
                                }
                                
                                Text(item.usageExample)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(StudioUI.primaryWhite)
                                    .lineSpacing(4)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.black.opacity(0.6))
                            .cornerRadius(10)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(StudioUI.selectedBorder, lineWidth: 0.8)
                            )
                        }
                        
                        // 3. Test de Congruencia (Shit Test) para respuestas y recomendaciones de alto puntaje
                        if let shitTest = item.effectiveShitTest {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 6) {
                                    Image(systemName: "flame.fill")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(StudioUI.accentCyan)
                                    Text("TEST DE CONGRUENCIA (SHIT TEST):")
                                        .font(.system(size: 10, weight: .black, design: .monospaced))
                                        .foregroundColor(StudioUI.primaryWhite)
                                    Spacer()
                                    Text("DINÁMICA SOCIAL")
                                        .font(.system(size: 8, weight: .black, design: .monospaced))
                                        .foregroundColor(StudioUI.accentCyan)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(StudioUI.accentCyan.opacity(0.15))
                                        .clipShape(Capsule())
                                }
                                
                                VStack(alignment: .leading, spacing: 10) {
                                    // Desafío de Ella (debe contener el concepto)
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 5) {
                                            Circle()
                                                .fill(StudioUI.amberGold)
                                                .frame(width: 5, height: 5)
                                            Text("ELLA (TEST CON '\(item.concept.uppercased())'):")
                                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                                .foregroundColor(StudioUI.amberGold)
                                        }
                                        Text("“\(shitTest.question)”")
                                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                                            .foregroundColor(StudioUI.primaryWhite.opacity(0.95))
                                            .italic()
                                            .lineSpacing(3)
                                    }
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(StudioUI.amberGold.opacity(0.08))
                                    .cornerRadius(8)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(StudioUI.amberGold.opacity(0.3), lineWidth: 0.8)
                                    )
                                    
                                    // Tu Respuesta Alfa (debe contener la palabra clave de respuesta)
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 5) {
                                            Circle()
                                                .fill(StudioUI.accentCyan)
                                                .frame(width: 5, height: 5)
                                            Text("TU RESPUESTA ALFA (CON '\(item.word.uppercased())'):")
                                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                                .foregroundColor(StudioUI.accentCyan)
                                        }
                                        Text("“\(shitTest.response)”")
                                            .font(.system(size: 12, weight: .bold, design: .rounded))
                                            .foregroundColor(StudioUI.primaryWhite)
                                            .lineSpacing(3)
                                    }
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(StudioUI.accentCyan.opacity(0.08))
                                    .cornerRadius(8)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(StudioUI.accentCyan.opacity(0.35), lineWidth: 0.8)
                                    )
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
                    .padding(.bottom, 8)
                }
                .scrollBounceBehavior(.basedOnSize)
                
                // Botón Entendido
                Button(action: {
                    selectedAlternativeExplanation = nil
                }) {
                    Text("ENTENDIDO")
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(StudioUI.primaryButtonBackground)
                        .clipShape(Capsule())
                }
                .padding(.bottom, 8)
            }
            .padding(.horizontal, 20)
        }
    }
    
    // MARK: - Overlay de Input Manual (Inserta en los slots de palabras)
    private var manualInputOverlay: some View {
        VStack {
            Spacer()
            VStack(spacing: 12) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: "keyboard")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(StudioUI.accentCyan)
                        Text("INGRESAR ASOCIACIÓN")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.primaryWhite)
                    }
                    
                    Spacer()
                    
                    Text("\(voiceEngine.detectedAssociationsPreview.count)/5 PALABRAS")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.accentCyan)
                    
                    Button("Cerrar") {
                        showManualInput = false
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(StudioUI.mutedWhite)
                    .padding(.leading, 8)
                }
                
                HStack(spacing: 8) {
                    TextField("Escribe una o más palabras (ej: pajar)", text: $manualInputText)
                        .padding(10)
                        .background(Color.black)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(StudioUI.accentCyan.opacity(0.8), lineWidth: 1))
                        .onSubmit {
                            addManualWords()
                        }
                    
                    Button("Ingresar") {
                        addManualWords()
                    }
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundColor(.black)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(StudioUI.primaryButtonBackground)
                    .cornerRadius(8)
                }
                
                Text("Puedes ingresar palabras sueltas por teclado y continuar por voz. Al llegar a 5 palabras se evaluará.")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(StudioUI.mutedWhite)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
            .background(StudioUI.elevatedBlackContainer)
            .cornerRadius(16)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(StudioUI.selectedBorder, lineWidth: 1))
            .padding(16)
        }
        .background(Color.black.opacity(0.45).ignoresSafeArea().onTapGesture { showManualInput = false })
    }
    
    private func addManualWords() {
        let raw = manualInputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        
        let words = raw.components(separatedBy: CharacterSet(charactersIn: ",;")).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        for w in words {
            voiceEngine.addAssociationManually(w)
        }
        manualInputText = ""
        if voiceEngine.detectedAssociationsPreview.count >= 5 {
            showManualInput = false
        }
    }
    
    // MARK: - Control de Flujo de Juego
    private func setupVoiceCallbacks() {
        voiceEngine.onFiveAssociationsDetected = { words in
            roundTimer?.invalidate()
            roundTimer = nil
            GameSoundEffects.shared.playRoundFinishSound()
            submitTurn(words: words)
        }
        
        // Comando Manos Libres detectado en evaluación ("siguiente", "vamos", "sí")
        voiceEngine.onNextRoundCommandDetected = {
            if case .evaluation(let result) = flowPhase {
                let isCycleEnd = isLastPhaseOrCycleEnd(concept: result.concept)
                if isCycleEnd {
                    if isRoadmapFullyMastered {
                        advanceToNextCycleAndStart()
                    } else if let firstDeficient = phasesBelowMasteryRequirement.first {
                        startNextWord(concept: firstDeficient.phase.concept)
                    } else {
                        showMasteryRequirementSheet = true
                    }
                } else {
                    autoAdvanceTimer?.invalidate()
                    autoAdvanceTimer = nil
                    startNextWord(concept: result.nextConcept)
                }
            }
        }
        
        // Al terminar la locución del resumen, encender escucha de comandos sin auto-salto abrupto
        voiceEngine.onAgentSpeechFinished = {
            if case .evaluation = flowPhase, !isMuted {
                voiceEngine.startListeningForCommands()
            }
        }
    }
    
    private func advanceToNextCycleAndStart() {
        autoAdvanceTimer?.invalidate()
        autoAdvanceTimer = nil
        autoAdvanceSecondsRemaining = 0
        voiceEngine.isCommandListeningActive = false
        voiceEngine.interruptSpeechImmediately()
        voiceEngine.stopListening()
        
        let cycleInfo = GameStorageService.shared.advanceToNextCycle()
        currentCycle = cycleInfo.newCycle
        activeRoadmap = cycleInfo.newRoadmap
        GameSoundEffects.shared.playCommandSuccessSound()
        startNextWord(concept: cycleInfo.firstConcept)
    }
    
    private func startCountdownAndPlay() {
        hasCleanedUp = false
        evaluationTask?.cancel()
        evaluationTask = nil
        countdownTimer?.invalidate()
        countdownTimer = nil
        roundTimer?.invalidate()
        roundTimer = nil
        
        voiceEngine.interruptSpeechImmediately()
        voiceEngine.stopListening()
        voiceEngine.resetForNewRound()
        voiceEngine.currentConcept = currentConcept
        flowPhase = .countdown(3)
        roundTimeRemaining = 120
        var count = 3
        
        // Pitido inicial en el segundo 3 (Sin voz en la cuenta regresiva para no interferir)
        GameSoundEffects.shared.playCountdownTick()
        
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { timer in
            Task { @MainActor in
                if count > 1 {
                    count -= 1
                    // Pitido corto para los segundos 2 y 1
                    GameSoundEffects.shared.playCountdownTick()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                        self.flowPhase = .countdown(count)
                    }
                } else {
                    timer.invalidate()
                    self.countdownTimer = nil
                    
                    // Pitido largo afirmativo al empezar ("¡Acción!")
                    GameSoundEffects.shared.playRoundStartBeep()
                    
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                        self.flowPhase = .activeListening
                    }
                    self.roundStartTime = Date()
                    self.startRoundTimer()
                    
                    // Delay de 150ms para permitir que el pitido de inicio suene completo y el hardware de audio esté estable
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        self.voiceEngine.interruptSpeechImmediately() // Cortar de inmediato cualquier residuo de voz antes de abrir el micrófono
                        self.voiceEngine.startContinuousListening()
                    }
                }
            }
        }
    }
    
    private func startRoundTimer() {
        roundTimer?.invalidate()
        roundTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [self] timer in
            Task { @MainActor in
                // Si el juego está en pausa por el botón central, congelamos el temporizador
                guard !self.voiceEngine.isPaused else { return }
                
                if self.roundTimeRemaining > 1 {
                    self.roundTimeRemaining -= 1
                } else {
                    // Fin del tiempo límite de 2 minutos
                    self.roundTimeRemaining = 0
                    timer.invalidate()
                    self.roundTimer = nil
                    GameLogger.engine("⏳ ¡Tiempo límite de 2 minutos alcanzado! Evaluando lo entregado...")
                    GameSoundEffects.shared.playRoundFinishSound()
                    
                    let words = self.voiceEngine.commitCurrentAssociations()
                    self.submitTurn(words: words)
                }
            }
        }
    }
    
    private func submitTurn(words: [String]) {
        roundTimer?.invalidate()
        roundTimer = nil
        self.submittedWordsForProcessing = words
        self.aiProcessingError = nil
        let duration = Date().timeIntervalSince(roundStartTime)
        GameLogger.engine("Evaluando turno para concepto: '\(currentConcept)' con palabras: \(words)")
        
        withAnimation(.easeOut(duration: 0.2)) {
            flowPhase = .aiProcessing
        }
        
        evaluationTask?.cancel()
        evaluationTask = Task {
            var result: RoundResult
            do {
                guard GeminiAIService.shared.isConfigured else {
                    throw NSError(domain: "GeminiAIService", code: 401, userInfo: [NSLocalizedDescriptionKey: "Clave de Gemini no disponible."])
                }
                let rank = UserRank.calculate(from: currentXP)
                let avg = roundHistory.isEmpty ? 5.0 : (roundHistory.map { $0.gradeOutOf10 }.reduce(0, +) / Double(roundHistory.count))
                let recentRecommended = roundHistory.suffix(6).flatMap { $0.strongAlternatives }
                let cycleForRound = self.currentCycle
                let aiResponse = try await GeminiAIService.shared.evaluateTurnFull(
                    concept: currentConcept,
                    associations: words,
                    mode: activeMode,
                    userDivision: rank.title,
                    userXP: currentXP,
                    userAvgGrade: avg,
                    recentlyRecommendedWords: recentRecommended,
                    worldCycle: cycleForRound
                )
                var items: [AssociationItem] = aiResponse.scores.map { scored in
                    var item = AssociationItem(
                        word: scored.word,
                        score: scored.score,
                        reason: scored.reason,
                        usageExample: scored.usageExample,
                        shitTestQuestion: scored.shitTestQuestion,
                        shitTestResponse: scored.shitTestResponse,
                        definition: scored.definition,
                        suggestedAlternative: scored.score < 4 ? scored.suggestedAlternative : nil,
                        suggestedAlternativeExplanation: scored.score < 4 ? scored.suggestedAlternativeExplanation : nil
                    )
                    
                    // Coherencia Meritocrática Inter-Sección:
                    // Si la propia IA incluyó esta palabra (o su raíz) entre sus recomendaciones maestras (+4/+5),
                    // aseguramos que el jugador reciba ese puntaje alto y la explicación de alta maestría correspondiente.
                    let cleanWord = scored.word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                    if let matchingAlt = aiResponse.recommendedAlternatives.first(where: {
                        let altClean = $0.word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                        return altClean == cleanWord || (altClean.count > 4 && cleanWord.count > 4 && (altClean.hasPrefix(cleanWord) || cleanWord.hasPrefix(altClean)))
                    }) {
                        if item.score < matchingAlt.score {
                            let upgradedReason = !matchingAlt.explanation.isEmpty
                                ? "¡Excelente visión lateral! Aciertas al conectar '\(currentConcept)' con '\(item.word)': \(matchingAlt.explanation)"
                                : "¡Excelente visión lateral! '\(item.word)' es un giro de alto impacto que conecta directamente con el poder y las consecuencias reales de '\(currentConcept)'."
                            item = AssociationItem(
                                word: item.word,
                                score: max(item.score, matchingAlt.score),
                                reason: upgradedReason,
                                usageExample: matchingAlt.usageExample.isEmpty ? item.usageExample : matchingAlt.usageExample,
                                shitTestQuestion: matchingAlt.shitTestQuestion ?? item.shitTestQuestion,
                                shitTestResponse: matchingAlt.shitTestResponse ?? item.shitTestResponse,
                                definition: matchingAlt.definition ?? item.definition
                            )
                        }
                    }
                    return item
                }
                if items.count > 5 { items = Array(items.prefix(5)) }
                let itemScores = items.map(\.score)
                let baseScore = items.reduce(0) { $0 + $1.score }
                let speedBonusEligible = cycleForRound < 3 || items.contains { $0.score >= 3 }
                let bonuses = (items.contains { $0.score >= 4 } ? 2 : 0) + ((duration <= 60 && speedBonusEligible) ? 1 : 0)
                let totalScore = max(0, min(30, baseScore + bonuses))
                let difficultyProfile = LateralGameEngine.difficultyProfile(forWorld: cycleForRound)
                let passesGate = difficultyProfile.passesGate(scores: itemScores)
                let grade = LateralGameEngine.calculateMeritocraticGrade(
                    totalScore: totalScore,
                    associationScores: itemScores,
                    worldCycle: cycleForRound
                )
                let xp = LateralGameEngine.calculateEarnedXP(totalScore: totalScore, grade: grade)
                let nextConcept = LateralGameEngine.shared.pickNextConcept(excluding: currentConcept)
                
                var richAlternatives: [AlternativeExplanation] = []
                var seenWords = Set<String>()
                let normalizedConcept = currentConcept.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                
                // 1. Agregar alternativas de alta maestría de la IA (deduplicando y excluyendo el propio concepto)
                for alt in aiResponse.recommendedAlternatives {
                    let clean = alt.word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                    if !clean.isEmpty && !seenWords.contains(clean) && clean != normalizedConcept {
                        seenWords.insert(clean)
                        richAlternatives.append(
                            AlternativeExplanation(
                                word: alt.word,
                                concept: currentConcept,
                                score: alt.score,
                                category: alt.category,
                                explanation: alt.explanation,
                                usageExample: alt.usageExample,
                                shitTestQuestion: alt.shitTestQuestion,
                                shitTestResponse: alt.shitTestResponse,
                                definition: alt.definition
                            )
                        )
                    }
                    if richAlternatives.count >= 5 { break }
                }
                
                // 2. Si hay menos de 5, completar con sugerencias de las respuestas evaluadas (sin duplicar)
                for scored in aiResponse.scores where scored.score < 4 && richAlternatives.count < 5 {
                    var candidateWord: String? = scored.suggestedAlternative?.trimmingCharacters(in: .whitespacesAndNewlines)
                    var customExplanation: String? = scored.suggestedAlternativeExplanation?.trimmingCharacters(in: .whitespacesAndNewlines)
                    
                    if candidateWord == nil || candidateWord!.isEmpty {
                        if let example = scored.usageExample {
                            let prefixes = ["Palabra sugerida (+4/+5 pts): '", "Palabra sugerida: '", "'"]
                            for prefix in prefixes {
                                if let range = example.range(of: prefix) {
                                    let rest = example[range.upperBound...]
                                    if let endQuote = rest.firstIndex(of: "'") {
                                        let extracted = String(rest[..<endQuote]).trimmingCharacters(in: .whitespacesAndNewlines)
                                        if !extracted.isEmpty && extracted.count < 30 {
                                            candidateWord = extracted
                                            break
                                        }
                                    }
                                }
                            }
                        }
                    }
                    
                    if customExplanation == nil || customExplanation!.isEmpty {
                        if let example = scored.usageExample {
                            if let startBracket = example.firstIndex(of: "["),
                               let endBracket = example.lastIndex(of: "]"),
                               startBracket < endBracket {
                                let inside = String(example[example.index(after: startBracket)..<endBracket]).trimmingCharacters(in: .whitespacesAndNewlines)
                                if !inside.isEmpty {
                                    customExplanation = inside
                                }
                            } else if let endQuote = example.range(of: "'. ") ?? example.range(of: "': ") ?? example.range(of: "' - ") {
                                let afterQuote = String(example[endQuote.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                                if !afterQuote.isEmpty {
                                    customExplanation = afterQuote
                                }
                            }
                        }
                    }
                    
                    if let word = candidateWord, !word.isEmpty {
                        let clean = word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                        if !seenWords.contains(clean) && clean != normalizedConcept {
                            seenWords.insert(clean)
                            let tailored = LateralGameEngine.shared.getExplanation(for: word, concept: currentConcept)
                            
                            let finalExplanation: String
                            if let exp = customExplanation, !exp.isEmpty && exp.count > 15 {
                                finalExplanation = exp
                            } else {
                                finalExplanation = tailored.explanation
                            }
                            
                            let explanation = AlternativeExplanation(
                                word: word,
                                concept: currentConcept,
                                score: 4,
                                category: "Alternativa Sugerida",
                                explanation: finalExplanation,
                                usageExample: tailored.usageExample,
                                shitTestQuestion: tailored.shitTestQuestion,
                                shitTestResponse: tailored.shitTestResponse,
                                definition: scored.definition ?? tailored.definition
                            )
                            richAlternatives.append(explanation)
                        }
                    }
                }
                
                // 3. Garantizar siempre como máximo 5 recomendaciones
                if richAlternatives.count > 5 {
                    richAlternatives = Array(richAlternatives.prefix(5))
                }
                
                let alternativeWords = richAlternatives.map { $0.word }
                let finalFeedback: String = (!passesGate || grade < 4.0)
                    ? "\(aiResponse.feedback) En \(difficultyProfile.titleBadge): \(difficultyProfile.requirementHint)."
                    : aiResponse.feedback
                
                result = RoundResult(
                    concept: currentConcept,
                    associations: items,
                    bonusPoints: bonuses,
                    penaltyPoints: 0,
                    totalScore: totalScore,
                    gradeOutOf10: grade,
                    feedbackSummary: finalFeedback,
                    strongAlternatives: alternativeWords,
                    explanations: richAlternatives,
                    nextConcept: nextConcept,
                    xpEarned: xp,
                    durationSeconds: duration,
                    mode: activeMode,
                    isEvaluatedByAI: true
                )
                GameLogger.engine("🧠 Turno evaluado exitosamente por Gemini AI con teoría y recomendaciones.")
            } catch {
                GameLogger.engine("⚠️ Error al evaluar con Gemini AI: \(error.localizedDescription)")
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self.aiProcessingError = error.localizedDescription
                    self.showAIErrorAlert = true
                }
                return
            }
            
            guard !Task.isCancelled else {
                GameLogger.engine("🚫 Tarea de evaluación cancelada antes del MainActor.")
                return
            }
            
            await MainActor.run {
                guard !Task.isCancelled && !self.hasCleanedUp else {
                    GameLogger.engine("🚫 Evaluación descartada: el usuario salió de la pantalla o reinició el turno.")
                    return
                }
                if let existingIdx = self.roundHistory.firstIndex(where: { $0.concept.caseInsensitiveCompare(result.concept) == .orderedSame }) {
                    self.roundHistory[existingIdx] = result
                } else {
                    self.roundHistory.append(result)
                }
                self.currentXP += result.xpEarned
                
                GameStorageService.shared.saveRoundResult(result)
                GameStorageService.shared.saveTotalXP(self.currentXP)
                GameStorageService.shared.saveSuggestedConcept(result.nextConcept)
                GameStorageService.shared.recordCompletedRoundToday(passed: result.gradeOutOf10 >= 4.0, concept: result.concept)
                NotificationSchedulerService.shared.rescheduleAllNotifications()
                
                // Actualizar diagnóstico cognitivo global en segundo plano al terminar cada fase
                let currentHistory = self.roundHistory
                let calculatedRank = UserRank.calculate(from: self.currentXP)
                Task.detached(priority: .utility) {
                    let profile = await GeminiAIService.shared.generateGlobalCognitiveDiagnosis(
                        history: currentHistory,
                        rank: calculatedRank
                    )
                    GameStorageService.shared.saveGlobalCognitiveProfile(profile)
                    GameStorageService.shared.saveGlobalCognitiveDiagnosis(profile.detailedAnalysis)
                }
                
                self.voiceEngine.stopListening()
                
                let isCycleEnd = self.isLastPhaseOrCycleEnd(concept: result.concept)
                if !self.isMuted {
                    let spokenFeedback: String
                    if isCycleEnd {
                        if self.isRoadmapFullyMastered {
                            spokenFeedback = "¡Enhorabuena Dan! Tu puntuación para \(result.concept) es \(result.totalScore) sobre 30, con nota \(String(format: "%.1f", result.gradeOutOf10)). ¡Has completado con éxito todas las 15 fases del Mundo \(self.currentCycle) con maestría! Toca el botón para desbloquear el Mundo \(self.currentCycle + 1)."
                        } else {
                            spokenFeedback = "Dan, tu puntuación para \(result.concept) es \(result.totalScore) sobre 30, con nota \(String(format: "%.1f", result.gradeOutOf10)). Has completado las 15 fases, pero tienes \(self.phasesBelowMasteryRequirement.count) fases con nota menor a 4.0. Debes subir su nota para poder desbloquear el Mundo \(self.currentCycle + 1)."
                        }
                    } else {
                        spokenFeedback = "Vale, perfecto. Tu puntuación para \(result.concept) es \(result.totalScore) sobre 30, con nota \(String(format: "%.1f", result.gradeOutOf10)). \(result.feedbackSummary). Di 'siguiente' cuando quieras avanzar hacia \(result.nextConcept)."
                    }
                    self.voiceEngine.speakResponse(spokenFeedback)
                } else {
                    // Si está silenciado, activar la escucha de comandos para poder avanzar por voz o toque cuando el usuario decida
                    self.voiceEngine.startListeningForCommands()
                }
                
                withAnimation(.spring(response: 0.55, dampingFraction: 0.78)) {
                    self.flowPhase = .evaluation(result)
                }
            }
        }
    }
    
    /// Evaluación de contingencia local si la conexión o API de IA presenta demoras o errores
    private func evaluateTurnLocally(words: [String]) {
        self.aiProcessingError = nil
        self.showAIErrorAlert = false
        self.evaluationTask?.cancel()
        self.evaluationTask = nil
        
        let duration = max(5.0, Date().timeIntervalSince(roundStartTime))
        let result = LateralGameEngine.shared.evaluateRound(
            concept: currentConcept,
            rawInputs: words,
            durationSeconds: duration,
            mode: activeMode,
            worldCycle: currentCycle
        )
        
        if let existingIdx = self.roundHistory.firstIndex(where: { $0.concept.caseInsensitiveCompare(result.concept) == .orderedSame }) {
            self.roundHistory[existingIdx] = result
        } else {
            self.roundHistory.append(result)
        }
        self.currentXP += result.xpEarned
        
        GameStorageService.shared.saveRoundResult(result)
        GameStorageService.shared.saveTotalXP(self.currentXP)
        GameStorageService.shared.saveSuggestedConcept(result.nextConcept)
        GameStorageService.shared.recordCompletedRoundToday(passed: result.gradeOutOf10 >= 4.0, concept: result.concept)
        NotificationSchedulerService.shared.rescheduleAllNotifications()
        
        self.voiceEngine.stopListening()
        
        let isCycleEnd = self.isLastPhaseOrCycleEnd(concept: result.concept)
        if !self.isMuted {
            let spokenFeedback: String
            if isCycleEnd {
                if self.isRoadmapFullyMastered {
                    spokenFeedback = "¡Enhorabuena Dan! Tu puntuación para \(result.concept) es \(result.totalScore) sobre 30, con nota \(String(format: "%.1f", result.gradeOutOf10)). ¡Has completado con éxito todas las 15 fases del Mundo \(self.currentCycle) con maestría! Toca el botón para desbloquear el Mundo \(self.currentCycle + 1)."
                } else {
                    spokenFeedback = "Dan, tu puntuación para \(result.concept) es \(result.totalScore) sobre 30, con nota \(String(format: "%.1f", result.gradeOutOf10)). Has completado las 15 fases, pero tienes \(self.phasesBelowMasteryRequirement.count) fases con nota menor a 4.0. Debes subir su nota para poder desbloquear el Mundo \(self.currentCycle + 1)."
                }
            } else {
                spokenFeedback = "Vale, perfecto. Tu puntuación para \(result.concept) es \(result.totalScore) sobre 30, con nota \(String(format: "%.1f", result.gradeOutOf10)). \(result.feedbackSummary). Di 'siguiente' cuando quieras avanzar hacia \(result.nextConcept)."
            }
            self.voiceEngine.speakResponse(spokenFeedback)
        } else {
            self.voiceEngine.startListeningForCommands()
        }
        
        withAnimation(.spring(response: 0.55, dampingFraction: 0.78)) {
            self.flowPhase = .evaluation(result)
        }
        GameLogger.engine("⚙️ Turno evaluado mediante motor local (fallback de contingencia).")
    }
    
    private func startNextWord(concept: String) {
        evaluationTask?.cancel()
        evaluationTask = nil
        autoAdvanceTimer?.invalidate()
        autoAdvanceTimer = nil
        autoAdvanceSecondsRemaining = 0
        voiceEngine.isCommandListeningActive = false
        voiceEngine.interruptSpeechImmediately()
        voiceEngine.stopListening()
        currentConcept = concept
        GameStorageService.shared.saveSuggestedConcept(concept)
        withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
            startCountdownAndPlay()
        }
    }
    
    private func gradePerformanceColor(for grade: Double) -> Color {
        if grade >= 7.0 {
            return StudioUI.accentCyan
        } else if grade >= 5.0 {
            return StudioUI.secondaryWhite
        } else if grade >= 4.0 {
            return StudioUI.mutedWhite
        } else {
            return StudioUI.recordRed
        }
    }
    
    private func badgeColor(for score: Int) -> Color {
        switch score {
        case 5: return StudioUI.amberGold
        case 4: return StudioUI.successGreen
        case 3: return StudioUI.brandBlueLight
        case 2: return StudioUI.secondaryWhite
        default: return StudioUI.mutedWhite
        }
    }
    
    /// Texto del chip de puntuación: el 5 va en negro sobre dorado para destacar al máximo.
    private func badgeTextColor(for score: Int) -> Color {
        score == 5 ? .black : badgeColor(for: score)
    }
    
    /// Fondo del chip de puntuación: 5 con gradiente dorado llamativo, 4 con tinte verde y el resto neutro.
    private func badgeFillStyle(for score: Int) -> AnyShapeStyle {
        if score == 5 {
            return AnyShapeStyle(LinearGradient(
                colors: [
                    StudioUI.amberGold,
                    Color(red: 1.0, green: 0.58, blue: 0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ))
        } else if score == 4 {
            return AnyShapeStyle(StudioUI.successGreen.opacity(0.20))
        }
        return AnyShapeStyle(StudioUI.controlBlackContainer)
    }
    
    // MARK: - Sheet de Requerimiento de Maestría (Subir Nota < 4.0)
    private var masteryRequirementSheet: some View {
        ZStack {
            StudioUI.sheetBackground
                .ignoresSafeArea()
            
            VStack(alignment: .leading, spacing: 18) {
                // Cabecera del modal
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(StudioUI.recordRed)
                                .frame(width: 8, height: 8)
                            Text("MAESTRÍA REQUERIDA (4.0+)")
                                .font(.system(size: 11, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.recordRed)
                        }
                        Text("Subir Nota de Fases")
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                    }
                    
                    Spacer()
                    
                    Button(action: {
                        showMasteryRequirementSheet = false
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(StudioUI.mutedWhite)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 16)
                
                Text("Para desbloquear el Mundo \(currentCycle + 1), cada una de las 15 fases debe tener nota 4.0 o superior. Selecciona una fase deficiente para entrenarla y subir tu nota:")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .lineSpacing(3)
                
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 10) {
                        ForEach(phasesBelowMasteryRequirement, id: \.phase.id) { item in
                            let tier = phasePerformanceTier(for: item.round.gradeOutOf10)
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
                                        Text("Fase \(item.phase.stageNumber) · \(item.phase.worldName)")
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
                                    showMasteryRequirementSheet = false
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                        startNextWord(concept: item.phase.concept)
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
                            .background(StudioUI.elevatedBlackContainer)
                            .cornerRadius(12)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(StudioUI.subtleBorder, lineWidth: 0.8))
                        }
                    }
                    .padding(.bottom, 20)
                }
            }
            .padding(.horizontal, 18)
        }
    }
}

// MARK: - Componente de Visualización Reactiva de Audio & Ondas de Escucha
private struct LiveListeningWaveformView: View {
    let audioLevel: Float
    let isPaused: Bool
    
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let effectiveLevel = isPaused ? 0.0 : max(0.06, CGFloat(audioLevel))
            
            ZStack {
                // 1. Tres anillos concéntricos expansivos que crecen y se desvanecen (efecto radar acústico)
                if !isPaused {
                    ForEach(0..<3) { ringIndex in
                        let delay = Double(ringIndex) * 0.40
                        let waveProgress = (time + delay).truncatingRemainder(dividingBy: 1.6) / 1.6
                        let scale = 1.0 + CGFloat(waveProgress) * 0.85 + CGFloat(effectiveLevel * 0.40)
                        let opacity = (1.0 - waveProgress) * (0.28 + Double(effectiveLevel) * 0.45)
                        
                        Circle()
                            .stroke(StudioUI.accentCyan.opacity(opacity), lineWidth: 1.6)
                            .frame(width: 106, height: 106)
                            .scaleEffect(scale)
                    }
                }
                
                // 2. Halo difuso reactivo
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                (isPaused ? StudioUI.amberGold : StudioUI.accentCyan).opacity(0.18 + Double(effectiveLevel) * 0.30),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 20,
                            endRadius: 75
                        )
                    )
                    .frame(width: 154, height: 154)
                    .scaleEffect(1.0 + effectiveLevel * 0.25)
                
                // 3. Botón central oscuro con borde estilizado
                Circle()
                    .fill(StudioUI.controlBlackContainer)
                    .frame(width: 104, height: 104)
                    .overlay(
                        Circle()
                            .stroke(
                                isPaused ? StudioUI.amberGold : StudioUI.accentCyan.opacity(0.85),
                                lineWidth: 2.5
                            )
                    )
                    .shadow(
                        color: (isPaused ? StudioUI.amberGold : StudioUI.accentCyan).opacity(0.35 + Double(effectiveLevel) * 0.35),
                        radius: 14
                    )
                
                if isPaused {
                    // Estado PAUSADO: Icono de Play prominente y texto "CONTINUAR"
                    VStack(spacing: 4) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 28, weight: .black))
                            .foregroundColor(StudioUI.amberGold)
                            .offset(x: 2)
                        Text("CONTINUAR")
                            .font(.system(size: 8, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.amberGold)
                    }
                } else {
                    // 4. Ecualizador de 7 ondas fluidas que bailan alternadas con cualquier sonido/voz
                    HStack(spacing: 4.5) {
                        ForEach(0..<7) { i in
                            let offset = Double(i) * 0.75
                            let sineOscillation = sin(time * 6.5 + offset)
                            let dynamicHeight = max(8.0, (12.0 + CGFloat(sineOscillation * 7.0)) + CGFloat(effectiveLevel * 54.0) * CGFloat(1.0 - abs(Double(i - 3)) * 0.16))
                            
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(
                                    LinearGradient(
                                        colors: [StudioUI.accentCyan, Color.white],
                                        startPoint: .bottom,
                                        endPoint: .top
                                    )
                                )
                                .frame(width: 4.2, height: dynamicHeight)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Componente de Radar & Procesamiento Neuronal IA Cinemático
private struct AIProcessingRadarView: View {
    let concept: String
    let words: [String]
    var errorMessage: String? = nil
    var onRetry: (() -> Void)? = nil
    var onFallbackLocal: (() -> Void)? = nil
    var onCancel: (() -> Void)? = nil
    
    var body: some View {
        if let err = errorMessage {
            VStack(spacing: 20) {
                Spacer()
                
                // HUD Superior de Error
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(StudioUI.amberGold)
                        .font(.system(size: 12, weight: .bold))
                    Text("ERROR DE CONEXIÓN CON IA")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.amberGold)
                        .tracking(1.2)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(StudioUI.controlBlackContainer)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(StudioUI.amberGold.opacity(0.4), lineWidth: 1.0)
                )
                
                // Icono central
                ZStack {
                    Circle()
                        .stroke(StudioUI.subtleBorder, lineWidth: 1.2)
                        .frame(width: 110, height: 110)
                    
                    Circle()
                        .fill(StudioUI.controlBlackContainer)
                        .frame(width: 84, height: 84)
                        .overlay(Circle().stroke(StudioUI.amberGold.opacity(0.4), lineWidth: 1.2))
                    
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundColor(StudioUI.amberGold)
                }
                .padding(.bottom, 4)
                
                VStack(spacing: 8) {
                    Text(concept.uppercased())
                        .font(.system(size: 26, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                        .tracking(1.2)
                    
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 5) {
                            Image(systemName: "info.circle.fill")
                                .font(.system(size: 10))
                                .foregroundColor(StudioUI.recordRed)
                            Text("DETALLE TÉCNICO DEL ERROR:")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.recordRed)
                        }
                        Text(err)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(StudioUI.secondaryWhite)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(StudioUI.controlBlackContainer)
                    .cornerRadius(10)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(StudioUI.recordRed.opacity(0.5), lineWidth: 0.8)
                    )
                    .padding(.horizontal, 16)
                }
                
                // Botones de acción
                VStack(spacing: 10) {
                    Button(action: {
                        onRetry?()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 13, weight: .bold))
                            Text("REINTENTAR CON GEMINI AI")
                                .font(.system(size: 12, weight: .black, design: .monospaced))
                        }
                        .foregroundColor(Color.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(StudioUI.accentCyan)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    
                    if let onFallback = onFallbackLocal {
                        Button(action: {
                            onFallback()
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "gearshape.fill")
                                    .font(.system(size: 12, weight: .bold))
                                Text("EVALUAR LOCALMENTE (SIN ESPERAR)")
                                    .font(.system(size: 11, weight: .black, design: .monospaced))
                            }
                            .foregroundColor(StudioUI.primaryWhite)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(StudioUI.controlBlackContainer)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(StudioUI.amberGold.opacity(0.6), lineWidth: 0.8)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    
                    Button(action: {
                        onCancel?()
                    }) {
                        Text("VOLVER A ESCUCHAR")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(StudioUI.mutedWhite)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.top, 6)
                
                Spacer()
            }
            .padding(.horizontal, 20)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let pulseScale = 1.0 + CGFloat(sin(time * 3.2)) * 0.06
            let angleOuter = time * 130.0
            let angleInner = -time * 90.0
            let angleConic = time * 160.0
            let nodeBaseAngle = time * 140.0
            
            let stepIndex = Int(time.truncatingRemainder(dividingBy: 6.0) / 2.0)
            let statusText = stepIndex == 0
                ? "CONECTANDO CON RED NEURONAL GEMINI..."
                : (stepIndex == 1 ? "ANALIZANDO DIVERGENCIA Y SUBVERSIÓN..." : "CALIBRANDO TEORÍA Y RECOMENDACIONES...")
            
            VStack(spacing: 24) {
                Spacer()
                
                // HUD Superior de Procesamiento
                HStack(spacing: 8) {
                    Circle()
                        .fill(StudioUI.accentCyan)
                        .frame(width: 7, height: 7)
                        .scaleEffect(pulseScale)
                        .shadow(color: StudioUI.accentCyan.opacity(0.8), radius: 5)
                    Text("PROCESANDO CON IA")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.accentCyan)
                        .tracking(1.5)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(StudioUI.controlBlackContainer)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(StudioUI.accentCyan.opacity(0.35), lineWidth: 0.8)
                )
                
                // 1. Núcleo Giratorio de Procesamiento Neuronal (Sin saltos ni cortes)
                ZStack {
                    // Anillo base estático sutil
                    Circle()
                        .stroke(StudioUI.subtleBorder, lineWidth: 1.2)
                        .frame(width: 126, height: 126)
                    
                    // Anillo secundario con trazos discontinuos
                    Circle()
                        .stroke(Color.white.opacity(0.08), style: StrokeStyle(lineWidth: 1.0, dash: [4, 6]))
                        .frame(width: 140, height: 140)
                    
                    // ONDAS GIRATORIAS EXTERIORES (Sentido horario continuo)
                    Circle()
                        .trim(from: 0.05, to: 0.32)
                        .stroke(
                            LinearGradient(
                                colors: [StudioUI.accentCyan, StudioUI.accentCyan.opacity(0.1)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            style: StrokeStyle(lineWidth: 3.0, lineCap: .round)
                        )
                        .frame(width: 126, height: 126)
                        .rotationEffect(.degrees(angleOuter))
                    
                    Circle()
                        .trim(from: 0.45, to: 0.72)
                        .stroke(
                            LinearGradient(
                                colors: [StudioUI.amberGold, StudioUI.amberGold.opacity(0.1)],
                                startPoint: .bottomTrailing,
                                endPoint: .topLeading
                            ),
                            style: StrokeStyle(lineWidth: 3.0, lineCap: .round)
                        )
                        .frame(width: 126, height: 126)
                        .rotationEffect(.degrees(angleOuter))
                    
                    // ONDAS GIRATORIAS INTERIORES (Sentido antihorario continuo)
                    Circle()
                        .trim(from: 0.15, to: 0.48)
                        .stroke(
                            LinearGradient(
                                colors: [StudioUI.accentCyan.opacity(0.85), Color.clear],
                                startPoint: .trailing,
                                endPoint: .leading
                            ),
                            style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                        )
                        .frame(width: 112, height: 112)
                        .rotationEffect(.degrees(angleInner))
                    
                    Circle()
                        .trim(from: 0.65, to: 0.95)
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.7), Color.clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
                        )
                        .frame(width: 112, height: 112)
                        .rotationEffect(.degrees(angleInner))
                    
                    // Contenedor central oscuro fijo
                    Circle()
                        .fill(StudioUI.controlBlackContainer)
                        .frame(width: 96, height: 96)
                        .overlay(
                            Circle()
                                .stroke(StudioUI.subtleBorder, lineWidth: 1.0)
                        )
                        .shadow(color: StudioUI.accentCyan.opacity(0.2), radius: 12)
                    
                    // Barrido cónico rotativo dentro del núcleo continuo
                    Circle()
                        .fill(
                            AngularGradient(
                                gradient: Gradient(colors: [
                                    StudioUI.accentCyan.opacity(0.22),
                                    StudioUI.accentCyan.opacity(0.04),
                                    Color.clear
                                ]),
                                center: .center
                            )
                        )
                        .frame(width: 94, height: 94)
                        .rotationEffect(.degrees(angleConic))
                    
                    // Nodos / Partículas orbitales que giran suavemente por el perímetro
                    ForEach(0..<3) { i in
                        let nodeAngle = (nodeBaseAngle + Double(i) * 120.0) * .pi / 180.0
                        let radius: CGFloat = 63.0
                        Circle()
                            .fill(i == 0 ? StudioUI.amberGold : StudioUI.accentCyan)
                            .frame(width: 5, height: 5)
                            .offset(x: radius * cos(nodeAngle), y: radius * sin(nodeAngle))
                            .shadow(color: (i == 0 ? StudioUI.amberGold : StudioUI.accentCyan).opacity(0.8), radius: 4)
                    }
                    
                    // Icono central de IA / Cerebro neuronal (distinto de la onda de escucha)
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundColor(StudioUI.primaryWhite)
                        .shadow(color: StudioUI.accentCyan.opacity(0.6), radius: 8)
                }
                .padding(.bottom, 6)
                
                // 2. Información del Concepto Evaluado
                VStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(StudioUI.accentCyan)
                            .frame(width: 6, height: 6)
                            .scaleEffect(pulseScale)
                        Text(statusText)
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.accentCyan)
                    }
                    
                    Text(concept.uppercased())
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                        .tracking(1.5)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                        .padding(.horizontal, 20)
                        .shadow(color: StudioUI.accentCyan.opacity(0.25), radius: 10)
                }
                
                // 3. Tarjeta de Palabras Recibidas en Análisis (Pills minimalistas)
                if !words.isEmpty {
                    VStack(spacing: 10) {
                        Text("ASOCIACIONES EN ANÁLISIS:")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.mutedWhite)
                        
                        // Pills en fila elegante equilibrada
                        HStack(spacing: 6) {
                            ForEach(Array(words.prefix(5)), id: \.self) { word in
                                Text(word)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(StudioUI.primaryWhite)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.72)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 6)
                                    .frame(maxWidth: .infinity)
                                    .background(StudioUI.controlBlackContainer)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule()
                                            .stroke(StudioUI.accentCyan.opacity(0.35), lineWidth: 0.8)
                                    )
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(StudioUI.elevatedBlackContainer.opacity(0.6))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(StudioUI.subtleBorder, lineWidth: 0.8)
                    )
                }
                
                Spacer()
            }
            .padding(.horizontal, 20)
        }
        }
    }
}
