import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

private struct VoiceFooterHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private struct TextFooterHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Pantalla inmersiva de sesión con Arriane: voz en vivo (avatar + rolling captions)
/// o modo texto con burbujas. Se muestra a pantalla completa sobre el bottom nav.
public struct LiveConversationView: View {
    @ObservedObject var viewModel: ConversationViewModel
    @State private var isPinnedToBottom: Bool = true
    @State private var showNoInteractionExitAlert: Bool = false
    @State private var showDiscardExitAlert: Bool = false
    @State private var showOpenerGuide: Bool = false
    @State private var keyboardOverlap: CGFloat = 0
    @State private var voiceFooterHeight: CGFloat = 112
    @State private var textFooterHeight: CGFloat = 68
    @FocusState private var inputFocused: Bool

    public init(viewModel: ConversationViewModel) {
        self.viewModel = viewModel
    }

    private var isLiveVoiceStage: Bool {
        viewModel.isLiveVoiceActive && viewModel.phase == .active
    }

    private var isConnecting: Bool {
        viewModel.phase == .connecting
    }

    private var isTextStage: Bool {
        viewModel.phase == .active && !viewModel.isLiveVoiceActive
    }

    private var avatarState: ArrianeAvatarState {
        if viewModel.phase == .connecting || viewModel.isArrianeThinking { return .thinking }
        if viewModel.isArrianeSpeaking { return .speaking }
        if viewModel.isMuted { return .idle }
        if viewModel.inputLevel > 0.10 { return .listening }
        return .listening
    }

    private var statusText: String {
        if viewModel.phase == .connecting { return "Conectando con \(viewModel.selectedAvatar.name)…" }
        if viewModel.isArrianeSpeaking { return "Hablando…" }
        if viewModel.isArrianeThinking { return "Pensando…" }
        if viewModel.isMuted && viewModel.isLiveVoiceActive { return "Micrófono silenciado" }
        if viewModel.isLiveVoiceActive && viewModel.isUserDictating {
            return viewModel.inputLevel > 0.08 ? "Escuchando…" : "Micrófono encendido"
        }
        if viewModel.isLiveVoiceActive && !trimmedLiveUserDraft.isEmpty {
            return "Tu turno: revisa y envía"
        }
        if viewModel.isLiveVoiceActive && viewModel.messages.isEmpty && viewModel.storyScene != nil {
            return "Tu turno: abre la charla"
        }
        return "En línea"
    }

    private var statusColor: Color {
        if viewModel.isArrianeSpeaking { return StudioUI.arrianeRose }
        if viewModel.isArrianeThinking || viewModel.phase == .connecting { return StudioUI.arrianeViolet }
        if viewModel.isMuted && viewModel.isLiveVoiceActive { return StudioUI.mutedWhite }
        if viewModel.isUserDictating || viewModel.inputLevel > 0.08 { return StudioUI.accentCyan }
        return StudioUI.successGreen
    }

    private var statusIconName: String {
        if viewModel.phase == .connecting || viewModel.isArrianeThinking { return "ellipsis" }
        if viewModel.isArrianeSpeaking { return "waveform" }
        if viewModel.isMuted && viewModel.isLiveVoiceActive { return "mic.slash.fill" }
        if viewModel.isUserDictating { return "mic.fill" }
        if viewModel.isLiveVoiceActive { return "phone.fill" }
        return "circle.fill"
    }

    public var body: some View {
        keyboardObserver(baseContent)
    }

    private var baseContent: some View {
        ZStack {
            background
            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 18)
                    .padding(.top, 8)

                if let notice = viewModel.noticeMessage {
                    noticeBanner(notice)
                        .padding(.horizontal, 18)
                        .padding(.top, 10)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if let achieved = viewModel.liveAchievedStoryOutcome {
                    stageAchievedBanner(achieved)
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if viewModel.selectedAvatar.origin == .locationEncounter,
                   viewModel.contact(for: viewModel.selectedAvatar.id) == nil {
                    encounterSaveBanner
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if isConnecting {
                    connectingStage
                } else if isLiveVoiceStage {
                    voiceStage
                } else if isTextStage {
                    textStage
                } else {
                    Spacer()
                }
            }

            if viewModel.phase == .ending {
                debriefLoadingOverlay
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: viewModel.phase)
        .animation(.easeInOut(duration: 0.2), value: viewModel.noticeMessage)
        // El teclado no debe encoger ni empujar toda la pantalla: solo el composer
        // se desplaza por encima del teclado y el resto queda fijo detrás.
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .preferredColorScheme(.dark)
        .alert("Sin interacción", isPresented: $showNoInteractionExitAlert) {
            Button("Seguir aquí", role: .cancel) {}
            Button("Salir al lobby", role: .destructive) {
                viewModel.cancelSessionIfNoInteraction()
            }
        } message: {
            Text("No has enviado ningún mensaje, así que no se evaluará ni guardará esta sesión. Lo que dictaste o escribiste sin enviar no cuenta como interacción.")
        }
        .alert("¿Cerrar sin evaluar?", isPresented: $showDiscardExitAlert) {
            Button("Seguir en la sesión", role: .cancel) {}
            Button("Cerrar sin evaluar", role: .destructive) {
                viewModel.discardSessionWithoutEvaluating()
            }
        } message: {
            Text("Se descartará esta conversación sin análisis: no se guardará el avance, ni la memoria, ni se sumará XP. Para analizarla, usa «Terminar y evaluar» o el botón «Evaluar».")
        }
        .sheet(isPresented: $showOpenerGuide) {
            OpenerGuideSheet(viewModel: viewModel)
        }
    }

    @ViewBuilder
    private func keyboardObserver<Content: View>(_ content: Content) -> some View {
        #if os(iOS)
        content
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { notification in
                updateKeyboardOverlap(from: notification)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                withAnimation(.easeOut(duration: 0.22)) {
                    keyboardOverlap = 0
                }
            }
        #else
        content
        #endif
    }

    #if os(iOS)
    private var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
    }

    /// Calcula cuánto sobresale el teclado por encima del área segura inferior.
    private func updateKeyboardOverlap(from notification: Notification) {
        guard let frameValue = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue else { return }
        let endFrame = frameValue.cgRectValue
        let screenHeight = keyWindow?.bounds.height ?? UIScreen.main.bounds.height
        let bottomInset = keyWindow?.safeAreaInsets.bottom ?? 0
        let overlap = max(0, screenHeight - endFrame.minY - bottomInset)
        let duration = (notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double) ?? 0.25
        let clamped = overlap > 1 ? overlap : 0
        if abs(clamped - keyboardOverlap) > 0.5 {
            GameLogger.stt("⌨️ Teclado · fin=\(Int(endFrame.minY)) · pantalla=\(Int(screenHeight)) · inset=\(Int(bottomInset)) → solape=\(Int(clamped))")
        }
        withAnimation(.easeOut(duration: duration)) {
            keyboardOverlap = clamped
        }
    }

    /// Cuánto debe subir visualmente el composer para quedar 8 pt por encima del
    /// teclado sin alterar el layout del resto de la pantalla.
    ///
    /// El composer está justo encima del footer (altura `footerHeight`) dentro del
    /// área segura inferior; el teclado tapa `keyboardOverlap` desde el borde seguro.
    /// Para que el borde inferior del composer quede en `teclado - margen` hay que
    /// subirlo `overlap + margen - footerHeight` (en valor absoluto).
    private func composerKeyboardShift(footerHeight: CGFloat) -> CGFloat {
        guard keyboardOverlap > 0 else { return 0 }
        return max(0, keyboardOverlap + 8 - footerHeight)
    }
    #endif

    private func dismissKeyboard() {
        if inputFocused { inputFocused = false }
    }

    /// La X (y Cancelar durante la conexión) solo cierra con confirmación y nunca
    /// evalúa: si hubo interacción se descarta sin análisis; si no la hubo se avisa
    /// que no se evaluará ni guardará. La evaluación se dispara únicamente desde el
    /// botón inferior o el banner «Evaluar».
    private func requestExit() {
        dismissKeyboard()
        if viewModel.hasEvaluableInteraction {
            showDiscardExitAlert = true
        } else {
            showNoInteractionExitAlert = true
        }
    }

    /// Único camino de la UI hacia la evaluación: botón inferior o banner «Evaluar».
    private func finishAndEvaluate() {
        dismissKeyboard()
        if viewModel.hasEvaluableInteraction {
            viewModel.finishSession()
        } else {
            showNoInteractionExitAlert = true
        }
    }

    private var stageGoalAchieved: Bool {
        viewModel.liveAchievedStoryOutcome != nil
    }

    private var stageGoalText: String {
        let stage = viewModel.currentStoryStage
        if stage.isCompleted { return "Historia completada · modo libre" }
        if stageGoalAchieved { return "Objetivo cumplido" }
        return "Objetivo: \(stage.goal)"
    }

    /// Aviso en vivo de que el objetivo de la etapa ya cuenta (Arriane aceptó de
    /// forma explícita) con acceso directo a terminar y evaluar.
    private func stageAchievedBanner(_ outcome: StoryOutcome) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(StudioUI.successGreen)
            VStack(alignment: .leading, spacing: 2) {
                Text(outcome.title)
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Text(stageGoalAchieved && viewModel.selectedAvatar.origin == .locationEncounter
                     ? "Termina la sesión para guardar el contacto."
                     : "Ya lo conseguiste. Termina y evalúa para guardar el avance.")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button(action: {
                finishAndEvaluate()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text("Evaluar")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                }
                .foregroundColor(.black)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(StudioUI.successGreen))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Terminar y evaluar")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(red: 0.06, green: 0.11, blue: 0.09))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(StudioUI.successGreen.opacity(0.55), lineWidth: 1)
        )
        .shadow(color: StudioUI.successGreen.opacity(0.16), radius: 12, x: 0, y: 4)
    }

    /// Aviso en vivo para encuentros de lugar: solo se guardan como contacto si
    /// consigues su Instagram y terminas la sesión (no si descartas con la X).
    private var encounterSaveBanner: some View {
        let achieved = stageGoalAchieved
        return HStack(alignment: .center, spacing: 10) {
            Image(systemName: achieved ? "person.crop.circle.badge.checkmark" : "person.crop.circle.badge.plus")
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(achieved ? StudioUI.successGreen : StudioUI.amberGold)
            VStack(alignment: .leading, spacing: 2) {
                Text(achieved
                     ? "Termina la sesión para guardar el contacto"
                     : "Consigue su Instagram para guardar el contacto")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Si sales sin guardar, \(viewModel.selectedAvatar.name) desaparece al dejar el lugar.")
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill((achieved ? StudioUI.successGreen : StudioUI.amberGold).opacity(0.09))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke((achieved ? StudioUI.successGreen : StudioUI.amberGold).opacity(0.4), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    // MARK: Fondo

    private var background: some View {
        ZStack {
            StudioUI.sheetBackground.ignoresSafeArea()
            RadialGradient(
                colors: [
                    StudioUI.arrianeRose.opacity(0.16),
                    StudioUI.arrianeViolet.opacity(0.08),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.28),
                startRadius: 10,
                endRadius: 420
            )
            .ignoresSafeArea()
        }
        .contentShape(Rectangle())
        .onTapGesture { dismissKeyboard() }
    }

    // MARK: Barra superior

    private var topBar: some View {
        HStack(spacing: 12) {
            Button(action: { requestExit() }) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(StudioUI.primaryWhite)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(StudioUI.controlBlackContainer))
                    .overlay(Circle().stroke(StudioUI.subtleBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cerrar sin evaluar")
            .accessibilityHint("Pide confirmación y descarta la sesión sin analizarla. Para evaluar, usa el botón Terminar y evaluar o Evaluar.")

            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.selectedAvatar.name.uppercased())
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.arrianeRose)
                    .tracking(1.4)
                Text("\(viewModel.mode.title) · Nivel \(viewModel.difficulty.rawValue)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                HStack(spacing: 4) {
                    Image(systemName: stageGoalAchieved ? "checkmark.seal.fill" : "target")
                        .font(.system(size: 9, weight: .bold))
                    Text(stageGoalText)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .foregroundColor(stageGoalAchieved ? StudioUI.successGreen : StudioUI.amberGold)
            }

            Spacer()

            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 7, height: 7)
                Text(viewModel.formattedElapsed)
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundColor(StudioUI.primaryWhite)
                    .monospacedDigit()
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(Capsule().fill(StudioUI.controlBlackContainer))
            .overlay(Capsule().stroke(StudioUI.subtleBorder, lineWidth: 1))
        }
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded { dismissKeyboard() })
    }

    private func noticeBanner(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(StudioUI.amberGold)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(StudioUI.amberGold.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(StudioUI.amberGold.opacity(0.3), lineWidth: 1))
    }

    // MARK: Conectando

    private var connectingStage: some View {
        VStack(spacing: 18) {
            Spacer()
            ArrianeAvatarView(
                state: .thinking,
                audioLevel: 0,
                inputLevel: 0,
                size: 210,
                palette: viewModel.selectedAvatar.palette,
                accessory: viewModel.selectedAvatar.accessory,
                accessibilityName: viewModel.selectedAvatar.name
            )
            VStack(spacing: 6) {
                Text("Llamando a \(viewModel.selectedAvatar.name)")
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                Text("Preparando la voz en vivo…")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.mutedWhite)
            }
            Spacer()
            Button(action: { requestExit() }) {
                Text("Cancelar")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(StudioUI.controlBlackContainer))
                    .overlay(Capsule().stroke(StudioUI.buttonBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .padding(.bottom, 28)
        }
    }

    // MARK: Voz en vivo

    private var voiceStage: some View {
        VStack(spacing: 0) {
            voiceHeader
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 10)

            chatCard
                .padding(.horizontal, 12)

            voiceOrTextComposer
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .zIndex(1)
                .offset(y: -voiceComposerKeyboardShift)

            voiceControls
                .padding(.top, 12)
                .padding(.bottom, 18)
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: VoiceFooterHeightKey.self, value: proxy.size.height)
                    }
                )
                .onPreferenceChange(VoiceFooterHeightKey.self) { height in
                    if height > 0, abs(height - voiceFooterHeight) > 0.5 {
                        voiceFooterHeight = height
                    }
                }
        }
    }

    private var voiceComposerKeyboardShift: CGFloat {
        #if os(iOS)
        composerKeyboardShift(footerHeight: voiceFooterHeight)
        #else
        0
        #endif
    }

    private var voiceHeaderWaveMode: ArrianeListeningWaves.Mode {
        if viewModel.phase == .connecting || viewModel.isArrianeThinking { return .thinking }
        if viewModel.isArrianeSpeaking { return .speaking }
        if viewModel.isUserDictating { return .listening }
        return .idle
    }

    private var voiceHeaderWaveLevel: Float {
        if viewModel.isArrianeSpeaking { return viewModel.outputLevel }
        if viewModel.isUserDictating { return viewModel.inputLevel }
        return 0
    }

    private var voiceHeaderBorderColor: Color {
        switch voiceHeaderWaveMode {
        case .listening:
            let level = Double(min(max(viewModel.inputLevel, 0), 1))
            return StudioUI.accentCyan.opacity(0.42 + 0.28 * level)
        case .speaking:
            return StudioUI.arrianeRose.opacity(0.52)
        case .thinking:
            return StudioUI.arrianeViolet.opacity(0.45)
        case .idle:
            return StudioUI.subtleBorder
        }
    }

    private var voiceHeaderGlowColor: Color {
        switch voiceHeaderWaveMode {
        case .listening:
            return StudioUI.accentCyan.opacity(0.22)
        case .speaking:
            return StudioUI.arrianeRose.opacity(0.24)
        case .thinking:
            return StudioUI.arrianeViolet.opacity(0.20)
        case .idle:
            return Color.black.opacity(0.28)
        }
    }

    private var voiceHeader: some View {
        HStack(spacing: 12) {
            ArrianeAvatarView(
                state: avatarState,
                audioLevel: viewModel.outputLevel,
                inputLevel: viewModel.inputLevel,
                size: 62,
                palette: viewModel.selectedAvatar.palette,
                accessory: viewModel.selectedAvatar.accessory,
                accessibilityName: viewModel.selectedAvatar.name
            )

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(viewModel.selectedAvatar.name)
                        .font(.system(size: 17, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                    Text("\(viewModel.selectedAvatar.age)")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(viewModel.selectedAvatar.palette.accent.color)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(viewModel.selectedAvatar.palette.accent.color.opacity(0.16)))
                        .overlay(Capsule().stroke(viewModel.selectedAvatar.palette.accent.color.opacity(0.4), lineWidth: 0.8))
                }
                Text("\(viewModel.selectedAvatar.contextTitle) · \(viewModel.selectedAvatar.activity)")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                HStack(spacing: 5) {
                    Image(systemName: statusIconName)
                        .font(.system(size: 9.5, weight: .black))
                        .symbolEffect(
                            .pulse,
                            options: .repeating,
                            isActive: viewModel.isUserDictating && !viewModel.isMuted && !viewModel.isArrianeSpeaking
                        )
                    Text(statusText)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .tracking(0.3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
                .foregroundColor(statusColor)
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(Capsule(style: .continuous).fill(Color.black.opacity(0.38)))
                .overlay(Capsule(style: .continuous).stroke(statusColor.opacity(0.32), lineWidth: 0.8))
            }

            Spacer(minLength: 0)

            ZStack(alignment: .trailing) {
                if viewModel.isArrianeSpeaking {
                    Button(action: { viewModel.interruptArriane() }) {
                        HStack(spacing: 5) {
                            Image(systemName: "stop.fill")
                                .font(.system(size: 9, weight: .bold))
                            Text("Interrumpir")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(StudioUI.primaryWhite)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(StudioUI.controlBlackContainer))
                        .overlay(Capsule().stroke(StudioUI.arrianeRose.opacity(0.55), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity)
                }
            }
            .frame(height: 30)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(red: 0.075, green: 0.07, blue: 0.105).opacity(0.92))
                ArrianeListeningWaves(mode: voiceHeaderWaveMode, level: voiceHeaderWaveLevel)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                // Viñeta suave para que nombre, estado y avatar se lean siempre bien.
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.black.opacity(0.34),
                                Color.black.opacity(0.04),
                                Color.black.opacity(0.26)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(voiceHeaderBorderColor, lineWidth: 1)
        )
        .shadow(color: voiceHeaderGlowColor, radius: 14, x: 0, y: 4)
        .animation(.easeInOut(duration: 0.35), value: voiceHeaderWaveMode)
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded { dismissKeyboard() })
    }

    private var trimmedLiveUserDraft: String {
        viewModel.liveUserDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedLiveArrianeDraft: String {
        viewModel.liveArrianeDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Composer único de la vista de voz: muestra en tiempo real la transcripción
    /// dictada en un campo editable. Nada se envía solo: el usuario corrige y pulsa
    /// enviar. El botón del micrófono inicia o detiene el dictado hacia el borrador.
    private var voiceOrTextComposer: some View {
        HStack(alignment: .bottom, spacing: 8) {
                Button(action: toggleDictation) {
                    Image(systemName: dictationIconName)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(dictationIconColor)
                        .frame(width: 36, height: 40)
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.isUserDictating && (viewModel.isArrianeSpeaking || viewModel.isArrianeThinking))
                .accessibilityLabel(viewModel.isUserDictating ? "Detener dictado" : "Dictar mensaje")

                TextField(voiceComposerPlaceholder, text: voiceDraftBinding, axis: .vertical)
                    .lineLimit(1...4)
                    .focused($inputFocused)
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .tint(StudioUI.arrianeRose)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.white.opacity(0.08)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(
                                viewModel.isUserDictating
                                    ? StudioUI.accentCyan.opacity(0.55)
                                    : StudioUI.subtleBorder,
                                lineWidth: 1
                            )
                    )
                    .onSubmit { sendVoiceDraft() }

                Button(action: sendVoiceDraft) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .black))
                        .foregroundColor(canSendVoiceDraft ? .black : StudioUI.mutedWhite)
                        .frame(width: 40, height: 40)
                        .background(
                            Circle().fill(canSendVoiceDraft ? StudioUI.arrianeRose : Color.white.opacity(0.10))
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canSendVoiceDraft)
                .accessibilityLabel("Enviar mensaje confirmado")
                .padding(.bottom, 1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(solidComposerSurface)
    }

    /// Fondo completamente opaco del composer: al subir con el teclado debe tapar
    /// el historial de burbujas que queda detrás, sin transparencias.
    private var solidComposerSurface: some View {
        RoundedRectangle(cornerRadius: 25, style: .continuous)
            .fill(Color(red: 0.07, green: 0.066, blue: 0.095))
            .overlay(
                RoundedRectangle(cornerRadius: 25, style: .continuous)
                    .stroke(StudioUI.buttonBorder.opacity(0.85), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.55), radius: 18, x: 0, y: 8)
    }

    private var voiceDraftBinding: Binding<String> {
        Binding(
            get: { viewModel.liveUserDraft },
            set: { viewModel.updateUserDraft($0) }
        )
    }

    private var canSendVoiceDraft: Bool {
        !trimmedLiveUserDraft.isEmpty
    }

    private var dictationIconName: String {
        if viewModel.isUserDictating { return "stop.circle.fill" }
        if viewModel.isMuted { return "mic.slash.fill" }
        return viewModel.inputLevel > 0.08 ? "waveform" : "mic.fill"
    }

    private var dictationIconColor: Color {
        if viewModel.isUserDictating { return StudioUI.accentCyan }
        if viewModel.isMuted { return StudioUI.arrianeRose }
        if viewModel.isArrianeSpeaking || viewModel.isArrianeThinking { return StudioUI.mutedWhite.opacity(0.5) }
        return StudioUI.primaryWhite
    }

    private func toggleDictation() {
        if viewModel.isUserDictating {
            viewModel.stopDictation()
        } else {
            inputFocused = false
            viewModel.startDictation()
        }
    }

    private func sendVoiceDraft() {
        let clean = viewModel.liveUserDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        inputFocused = false
        isPinnedToBottom = true
        viewModel.sendUserDraft()
    }

    private var voiceComposerPlaceholder: String {
        if viewModel.messages.isEmpty, let scene = viewModel.storyScene {
            return scene.placeholder
        }
        return "Habla con el micrófono o escribe aquí…"
    }

    private var voiceControls: some View {
        HStack(spacing: 34) {
            roundControlButton(
                icon: "sparkles",
                label: "Reto",
                tint: StudioUI.amberGold,
                size: 50
            ) {
                viewModel.requestChallenge()
            }

            roundControlButton(
                icon: viewModel.isMuted ? "mic.slash.fill" : "mic.fill",
                label: viewModel.isMuted ? "Activar mic" : "Silenciar",
                tint: viewModel.isMuted ? StudioUI.arrianeRose : StudioUI.primaryWhite,
                size: 64,
                filled: viewModel.isMuted
            ) {
                viewModel.toggleMute()
            }

            roundControlButton(
                icon: "phone.down.fill",
                label: "Evaluar",
                tint: .white,
                background: StudioUI.recordRed,
                size: 64,
                filled: true
            ) {
                finishAndEvaluate()
            }
        }
    }

    private func roundControlButton(
        icon: String,
        label: String,
        tint: Color,
        background: Color? = nil,
        size: CGFloat,
        filled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 7) {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.system(size: size * 0.36, weight: .bold))
                    .foregroundColor(filled && background == nil ? .black : tint)
                    .frame(width: size, height: size)
                    .background(
                        Circle().fill(
                            background
                                ?? (filled ? StudioUI.arrianeRose : StudioUI.controlBlackContainer)
                        )
                    )
                    .overlay(
                        Circle().stroke(
                            background == nil && !filled ? StudioUI.buttonBorder : Color.clear,
                            lineWidth: 1
                        )
                    )
                    .shadow(color: (background ?? tint).opacity(0.28), radius: 10, x: 0, y: 4)
            }
            .buttonStyle(.plain)

            Text(label)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(StudioUI.mutedWhite)
        }
    }

    // MARK: Texto

    private var textStage: some View {
        VStack(spacing: 0) {
            chatCard
                .padding(.horizontal, 12)
                .padding(.top, 8)
            textComposer
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .zIndex(1)
                .offset(y: -textComposerKeyboardShift)
            textControls
                .padding(.top, 10)
                .padding(.bottom, 18)
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: TextFooterHeightKey.self, value: proxy.size.height)
                    }
                )
                .onPreferenceChange(TextFooterHeightKey.self) { height in
                    if height > 0, abs(height - textFooterHeight) > 0.5 {
                        textFooterHeight = height
                    }
                }
        }
    }

    private var textComposerKeyboardShift: CGFloat {
        #if os(iOS)
        composerKeyboardShift(footerHeight: textFooterHeight)
        #else
        0
        #endif
    }

    /// Card fija y compartida para voz y texto: historial de chat con scroll propio.
    private var chatCard: some View {
        transcriptView
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .simultaneousGesture(TapGesture().onEnded { dismissKeyboard() })
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.black.opacity(0.40))
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(StudioUI.subtleBorder.opacity(0.8), lineWidth: 1)
            )
    }

    private var transcriptView: some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .bottomTrailing) {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 10) {
                        if let scene = viewModel.storyScene {
                            storySceneCard(scene)
                                .id("chat-hint")
                        } else if viewModel.messages.isEmpty && trimmedLiveArrianeDraft.isEmpty && !viewModel.isArrianeThinking {
                            emptyChatHint
                                .id("chat-hint")
                        }
                        ForEach(viewModel.messages) { message in
                            messageBubble(message)
                                .id(message.id)
                        }
                        if !trimmedLiveArrianeDraft.isEmpty {
                            streamingArrianeBubble(trimmedLiveArrianeDraft)
                                .id("arriane-draft")
                        }
                        if viewModel.isArrianeThinking {
                            typingIndicator
                                .id("typing-indicator")
                        }
                        Color.clear
                            .frame(height: 1)
                            .id("transcript-bottom")
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 14)
                    .padding(.bottom, 10)
                }
                .scrollDismissesKeyboard(.interactively)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 8)
                        .onChanged { value in
                            // Deslizar hacia abajo lleva al historial: se pausa el auto-scroll.
                            if value.translation.height > 12 {
                                isPinnedToBottom = false
                            }
                        }
                )
                .onChange(of: viewModel.messages.count) { newCount in
                    if newCount == 0 { isPinnedToBottom = true }
                    scrollTranscriptToBottom(proxy)
                }
                .onChange(of: viewModel.isArrianeThinking) { _ in
                    scrollTranscriptToBottom(proxy)
                }
                .onChange(of: viewModel.liveArrianeDraft) { _ in
                    scrollTranscriptToBottom(proxy)
                }
                .onChange(of: viewModel.isLiveVoiceActive) { _ in
                    isPinnedToBottom = true
                    scrollTranscriptToBottom(proxy, force: true, animated: false)
                }
                .onAppear {
                    scrollTranscriptToBottom(proxy, force: true, animated: false)
                }

                if !isPinnedToBottom {
                    Button(action: {
                        isPinnedToBottom = true
                        scrollTranscriptToBottom(proxy, force: true)
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.down")
                                .font(.system(size: 10, weight: .black))
                            Text("Últimos")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(StudioUI.primaryWhite)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(StudioUI.elevatedBlackContainer))
                        .overlay(Capsule().stroke(StudioUI.buttonBorder, lineWidth: 1))
                        .shadow(color: Color.black.opacity(0.35), radius: 8, x: 0, y: 3)
                    }
                    .buttonStyle(.plain)
                    .padding(12)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .animation(.easeInOut(duration: 0.18), value: isPinnedToBottom)
        }
    }

    /// Tarjeta de escena del avatar activo: contexto real (lugar, actividad, ropa),
    /// cómo está, carnada y objetivo. Sirve de guía de abridores: al tocarla o
    /// pulsar el icono de información se abren 2–3 abridores posibles.
    private func storySceneCard(_ scene: StoryScene) -> some View {
        let avatar = viewModel.selectedAvatar
        let accent = avatar.palette.accent.color
        let accentSecondary = avatar.palette.accentSecondary.color
        return VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 10) {
                ArrianeAvatarView(
                    state: avatarState,
                    audioLevel: 0,
                    inputLevel: 0,
                    size: 44,
                    palette: avatar.palette,
                    accessory: avatar.accessory,
                    accessibilityName: avatar.name
                )
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(avatar.name)
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                        Text("\(avatar.age)")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundColor(accent)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(accent.opacity(0.16)))
                            .overlay(Capsule().stroke(accent.opacity(0.4), lineWidth: 0.8))
                    }
                    Text(avatar.contextTitle)
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .lineLimit(2)
                }
                Spacer(minLength: 6)
                Button(action: { showOpenerGuide = true }) {
                    HStack(spacing: 4) {
                        Image(systemName: "info.circle.fill")
                            .font(.system(size: 14, weight: .bold))
                        Text("Abridores")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                    }
                    .foregroundColor(accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(accent.opacity(0.14)))
                    .overlay(Capsule().stroke(accent.opacity(0.42), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ver abridores para \(avatar.name)")
            }

            HStack(spacing: 6) {
                Image(systemName: scene.stage.icon)
                    .font(.system(size: 11, weight: .black))
                Text(scene.title.uppercased())
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .tracking(1.2)
            }
            .foregroundColor(accent)

            VStack(alignment: .leading, spacing: 4) {
                Label("CÓMO ESTÁ", systemImage: "person.fill")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .tracking(1.0)
                    .foregroundColor(StudioUI.mutedWhite)
                Text("\(avatar.name) está \(avatar.activity), en \(avatar.location). Lleva \(avatar.outfit).")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(accent.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(accent.opacity(0.22), lineWidth: 1))

            Text(scene.context)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .fixedSize(horizontal: false, vertical: true)

            if let bait = scene.bait, !bait.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "camera.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(StudioUI.accentCyan)
                    Text("Carnada: \(bait)")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(StudioUI.accentCyan.opacity(0.10)))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(StudioUI.accentCyan.opacity(0.28), lineWidth: 1))
            }

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "target")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(StudioUI.amberGold)
                Text(scene.objective)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(scene.instruction)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(accent)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 5) {
                Image(systemName: "hand.tap.fill")
                    .font(.system(size: 10, weight: .bold))
                Text("Toca la tarjeta o el icono de información para ver 2–3 abridores para esta escena.")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundColor(accentSecondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [accent.opacity(0.14), accentSecondary.opacity(0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(accent.opacity(0.34), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture { showOpenerGuide = true }
    }

    private var emptyChatHint: some View {
        HStack(spacing: 8) {
            Image(systemName: "waveform")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(StudioUI.arrianeRose)
            Text("Pulsa el micrófono y habla cuando \(viewModel.selectedAvatar.name) termine. Tu texto aparece abajo en un borrador editable: corrígelo y envíalo solo cuando quieras.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(StudioUI.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
    }

    private func scrollTranscriptToBottom(_ proxy: ScrollViewProxy, force: Bool = false, animated: Bool = true) {
        guard force || isPinnedToBottom else { return }
        if animated {
            withAnimation(.easeOut(duration: 0.2)) {
                proxy.scrollTo("transcript-bottom", anchor: .bottom)
            }
        } else {
            proxy.scrollTo("transcript-bottom", anchor: .bottom)
        }
    }

    private var arrianeAvatar: some View {
        ZStack {
            Circle()
                .fill(StudioUI.arrianeGradient)
                .frame(width: 26, height: 26)
            Text("A")
                .font(.system(size: 12, weight: .black, design: .rounded))
                .foregroundColor(.white)
        }
    }

    private func messageBubble(_ message: ConversationMessage) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            if message.speaker == .user {
                Spacer(minLength: 44)
                VStack(alignment: .trailing, spacing: 3) {
                    bubbleText(message.text, isUser: true)
                    if message.isInterrupted {
                        Text("interrumpida")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundColor(StudioUI.amberGold)
                    }
                }
            } else {
                arrianeAvatar
                VStack(alignment: .leading, spacing: 3) {
                    bubbleText(message.text, isUser: false)
                    if message.isInterrupted {
                        Text("interrumpida")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundColor(StudioUI.amberGold)
                    }
                }
                Spacer(minLength: 30)
            }
        }
        .frame(maxWidth: .infinity, alignment: message.speaker == .user ? .trailing : .leading)
    }

    /// Burbuja en vivo de Arriane: el texto crece palabra a palabra mientras llega la transcripción.
    private func streamingArrianeBubble(_ text: String) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            arrianeAvatar
            bubbleText(text, isUser: false, isStreaming: true)
            Spacer(minLength: 30)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private func bubbleText(_ text: String, isUser: Bool, isStreaming: Bool = false) -> some View {
        let content: Text = {
            let base = Text(text)
            guard isStreaming else { return base }
            return base + Text(" ▍").foregroundColor(StudioUI.arrianeRose)
        }()
        return content
            .font(.system(size: 15, weight: .medium, design: .rounded))
            .foregroundColor(isUser ? .black : StudioUI.primaryWhite)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        isUser
                            ? AnyShapeStyle(
                                LinearGradient(
                                    colors: [StudioUI.accentCyan, Color(red: 0.25, green: 0.82, blue: 0.98)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            : AnyShapeStyle(StudioUI.cardSurface)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isUser ? Color.clear : (isStreaming ? StudioUI.arrianeRose.opacity(0.35) : StudioUI.subtleBorder), lineWidth: 1)
            )
    }

    private var typingIndicator: some View {
        HStack {
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(StudioUI.arrianeRose.opacity(0.85))
                        .frame(width: 6, height: 6)
                        .opacity(viewModel.isArrianeThinking ? 1 : 0.3)
                        .animation(
                            .easeInOut(duration: 0.6)
                                .repeatForever(autoreverses: true)
                                .delay(Double(index) * 0.16),
                            value: viewModel.isArrianeThinking
                        )
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(StudioUI.cardSurface))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
            Spacer()
        }
    }

    private var composerPlaceholder: String {
        if viewModel.messages.isEmpty, let scene = viewModel.storyScene {
            return scene.placeholder
        }
        return "Escribe a \(viewModel.selectedAvatar.name)…"
    }

    private var canSendDraft: Bool {
        !viewModel.liveUserDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !viewModel.isArrianeThinking
    }

    private var textComposer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField(composerPlaceholder, text: voiceDraftBinding, axis: .vertical)
                .lineLimit(1...4)
                .focused($inputFocused)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .tint(StudioUI.arrianeRose)
                .padding(.horizontal, 15)
                .padding(.vertical, 11)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
                .onSubmit { sendVoiceDraft() }

            Button(action: sendVoiceDraft) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 16, weight: .black))
                    .foregroundColor(canSendDraft ? .black : StudioUI.mutedWhite)
                    .frame(width: 44, height: 44)
                    .background(
                        Circle().fill(canSendDraft ? StudioUI.arrianeRose : Color.white.opacity(0.10))
                    )
            }
            .buttonStyle(.plain)
            .disabled(!canSendDraft)
            .accessibilityLabel("Enviar mensaje")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(solidComposerSurface)
    }

    private var textControls: some View {
        HStack(spacing: 12) {
            Button(action: { viewModel.requestChallenge() }) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 12, weight: .bold))
                    Text("Reto")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                }
                .foregroundColor(StudioUI.amberGold)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Capsule().fill(StudioUI.controlBlackContainer))
                .overlay(Capsule().stroke(StudioUI.amberGold.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button(action: { viewModel.toggleMute() }) {
                HStack(spacing: 6) {
                    Image(systemName: viewModel.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text(viewModel.isMuted ? "Voz off" : "Voz on")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                }
                .foregroundColor(viewModel.isMuted ? StudioUI.arrianeRose : StudioUI.secondaryWhite)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Capsule().fill(StudioUI.controlBlackContainer))
                .overlay(Capsule().stroke(StudioUI.subtleBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Spacer()

            Button(action: { finishAndEvaluate() }) {
                HStack(spacing: 7) {
                    Image(systemName: "phone.down.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text("Terminar y evaluar")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Capsule().fill(StudioUI.recordRed))
                .shadow(color: StudioUI.recordRed.opacity(0.35), radius: 10, x: 0, y: 4)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Overlay de debrief

    private var debriefLoadingOverlay: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
            VStack(spacing: 16) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: StudioUI.arrianeRose))
                    .scaleEffect(1.25)
                Text("Analizando tu conversación…")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                Text("\(viewModel.selectedAvatar.name) está preparando tu debrief estructurado.")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 34)
            .padding(.vertical, 28)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(StudioUI.elevatedBlackContainer))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
        }
    }
}

// MARK: - Guía de abridores de la llamada

/// Panel que se abre desde la tarjeta de escena de la llamada. Muestra el contexto
/// real del avatar (lugar, actividad, outfit y situación) y 2–3 abridores posibles
/// pensados para esa escena concreta.
private struct OpenerGuideSheet: View {
    @ObservedObject var viewModel: ConversationViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var copiedIndex: Int?

    private var avatar: AvatarProfile { viewModel.selectedAvatar }

    private var openers: [String] {
        LocalConversationDebriefer.coachingOpeners(
            for: avatar,
            messages: viewModel.messages,
            limit: 3
        )
    }

    var body: some View {
        let accent = avatar.palette.accent.color
        let accentSecondary = avatar.palette.accentSecondary.color
        ZStack {
            StudioUI.sheetBackground.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .center, spacing: 12) {
                        ArrianeAvatarView(
                            state: .idle,
                            audioLevel: 0,
                            inputLevel: 0,
                            size: 54,
                            palette: avatar.palette,
                            accessory: avatar.accessory,
                            accessibilityName: avatar.name
                        )
                        VStack(alignment: .leading, spacing: 3) {
                            Text("ABRIDORES PARA \(avatar.name.uppercased())")
                                .font(.system(size: 10.5, weight: .black, design: .monospaced))
                                .tracking(1.1)
                                .foregroundColor(accent)
                            Text(avatar.contextTitle)
                                .font(.system(size: 16, weight: .black, design: .rounded))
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

                    Text("Abridores posibles para esta escena. La idea es provocar risa desde algo evidente de \(avatar.name) o del momento, dicho de forma ambigua y graciosa, nunca hiriente.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .fixedSize(horizontal: false, vertical: true)

                    contextCard(accent: accent)

                    VStack(alignment: .leading, spacing: 10) {
                        Label("ABRIDORES POSIBLES", systemImage: "lightbulb.fill")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .tracking(1.0)
                            .foregroundColor(accentSecondary)

                        if openers.isEmpty {
                            Text("No hay abridores disponibles para esta escena.")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(StudioUI.mutedWhite)
                        } else {
                            ForEach(Array(openers.enumerated()), id: \.offset) { index, line in
                                HStack(alignment: .top, spacing: 10) {
                                    Text("\(index + 1)")
                                        .font(.system(size: 10, weight: .black, design: .monospaced))
                                        .foregroundColor(.black)
                                        .frame(width: 22, height: 22)
                                        .background(Circle().fill(accentSecondary))
                                    Text("«\(line)»")
                                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                                        .foregroundColor(StudioUI.primaryWhite)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                    Button(action: { copy(line, index: index) }) {
                                        Image(systemName: copiedIndex == index ? "checkmark" : "doc.on.doc.fill")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(accentSecondary)
                                            .padding(7)
                                            .background(Circle().fill(accentSecondary.opacity(0.14)))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Copiar abridor")
                                }
                                .padding(11)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(accent.opacity(0.08)))
                                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(accent.opacity(0.24), lineWidth: 1))
                            }
                        }
                    }
                }
                .padding(20)
            }
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func contextCard(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            contextRow(icon: "mappin.and.ellipse", title: "Lugar", value: avatar.location, accent: accent)
            contextRow(icon: "figure.walk", title: "Actividad", value: avatar.activity, accent: accent)
            contextRow(icon: "tshirt.fill", title: "Outfit", value: avatar.outfit, accent: accent)
            contextRow(icon: "text.bubble.fill", title: "Situación", value: avatar.situation, accent: accent)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
    }

    private func contextRow(icon: String, title: String, value: String, accent: Color) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(accent)
                .frame(width: 18, alignment: .center)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 1) {
                Text(title.uppercased())
                    .font(.system(size: 8.5, weight: .black, design: .monospaced))
                    .tracking(0.8)
                    .foregroundColor(StudioUI.mutedWhite)
                Text(value)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func copy(_ line: String, index: Int) {
        #if canImport(UIKit)
        UIPasteboard.general.string = line
        #endif
        copiedIndex = index
    }
}
