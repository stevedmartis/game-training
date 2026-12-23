import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Debrief estructurado de una sesión con Arriane: nota global, 6 competencias,
/// retos detectados, fortalezas, mejoras, ejercicio y transcripción completa.
public struct ConversationDebriefView: View {
    @ObservedObject var viewModel: ConversationViewModel
    public let presentation: DebriefPresentation

    @State private var ringProgress: CGFloat = 0
    @State private var showTranscript = false
    @State private var didCopyReport = false
    @State private var detail: DebriefDetail?
    @State private var showAllTurns = false
    @State private var showResetStoryConfirmation = false

    private enum DebriefDetail: Identifiable {
        case test(ConversationTestEvent)
        case turn(ConversationTurnEvaluation)

        var id: String {
            switch self {
            case .test(let test): return "test-\(test.id.uuidString)"
            case .turn(let turn): return "turn-\(turn.id.uuidString)"
            }
        }
    }

    public init(viewModel: ConversationViewModel, presentation: DebriefPresentation) {
        self.viewModel = viewModel
        self.presentation = presentation
    }

    private var debrief: ConversationDebrief { presentation.debrief }

    /// Sesiones nuevas traen la lectura turno a turno; las antiguas se reconstruyen al vuelo.
    private var turnEvaluations: [ConversationTurnEvaluation] {
        if !debrief.turnEvaluations.isEmpty { return debrief.turnEvaluations }
        return LocalConversationDebriefer.turnEvaluations(
            from: presentation.transcript,
            avatarName: avatarProfile.name,
            avatar: avatarProfile
        )
    }

    /// Sesiones antiguas sin evaluación de apertura guardada la reconstruyen al vuelo.
    private var openerEvaluation: ConversationOpenerEvaluation? {
        debrief.openerEvaluation ?? LocalConversationDebriefer.openerEvaluation(from: presentation.transcript, avatar: avatarProfile)
    }

    private var avatarProfile: AvatarProfile {
        viewModel.avatarProfile(id: presentation.avatarID, snapshot: presentation.avatarSnapshot)
            ?? AvatarCatalog.defaultAvatar
    }

    /// Contacto recién promocionado al guardar esta sesión (para el banner de debrief).
    private var promotedContact: ContactRecord? {
        if let last = viewModel.lastPromotedContact, last.avatarID == presentation.avatarID {
            return last
        }
        return nil
    }

    /// Encuentro de lugar que no consiguió Instagram y no se guardó como contacto.
    private var isEphemeralEncounter: Bool {
        avatarProfile.origin == .locationEncounter && viewModel.contact(for: presentation.avatarID) == nil
    }

    private var suggestedOpeners: [String] {
        if !debrief.suggestedOpeners.isEmpty { return debrief.suggestedOpeners }
        return LocalConversationDebriefer.suggestedOpeners(for: avatarProfile, messages: presentation.transcript)
    }

    private func suggestion(for test: ConversationTestEvent) -> String {
        let existing = (test.suggestedResponse ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !existing.isEmpty { return existing }
        return ConversationResponseCoach.suggestion(for: test.question, userResponse: test.response, verdict: test.verdict, avatar: avatarProfile)
    }

    public var body: some View {
        ZStack {
            background
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    topBar
                    if let saved = promotedContact {
                        savedContactBanner(saved)
                    }
                    heroCard
                    storyOutcomeCard
                    if let outcome = debrief.storyOutcome,
                       outcome.advanced,
                       outcome.stageAfter != .encuentro {
                        nextStageCard(outcome.stageAfter)
                    }
                    if let opener = openerEvaluation {
                        openerCard(opener)
                    }
                    if !suggestedOpeners.isEmpty {
                        suggestedOpenersCard
                    }
                    relationshipCard
                    skillsCard
                    testsCard
                    if !turnEvaluations.isEmpty {
                        turnByTurnCard
                    }
                    feedbackCard
                    exerciseCard
                    if let line = debrief.strongestLine, !line.isEmpty {
                        strongestLineCard(line)
                    }
                    trainingSynergyCard
                    transcriptCard
                    footerActions
                    disclaimer
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 30)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.8)) {
                ringProgress = CGFloat(debrief.scoreOutOf100) / 100.0
            }
        }
        .sheet(item: $detail) { item in
            switch item {
            case .test(let test):
                TestDetailSheet(test: test, avatarName: avatarProfile.name)
            case .turn(let turn):
                TurnDetailSheet(turn: turn, avatarName: avatarProfile.name)
            }
        }
        .confirmationDialog(
            "¿Empezar la historia de cero con \(avatarProfile.name)?",
            isPresented: $showResetStoryConfirmation,
            titleVisibility: .visible
        ) {
            Button("Empezar de cero", role: .destructive) {
                viewModel.restartFreshStory()
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Se borrarán las sesiones, estadísticas y memoria de \(avatarProfile.name): la historia vuelve a Primer encuentro con Chispa y Conexión a 0, sin nombre, temas, hechos, bromas ni etapa avanzada. También se descuenta el XP ganado en esas charlas.")
        }
        .preferredColorScheme(.dark)
    }

    private var background: some View {
        ZStack {
            StudioUI.sheetBackground.ignoresSafeArea()
            RadialGradient(
                colors: [
                    StudioUI.arrianeViolet.opacity(0.16),
                    StudioUI.arrianeRose.opacity(0.06),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.05),
                startRadius: 10,
                endRadius: 460
            )
            .ignoresSafeArea()
        }
    }

    // MARK: Barra superior

    private var topBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("DEBRIEF")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.arrianeRose)
                    .tracking(1.4)
                Text("\(presentation.mode.title) · Nivel \(presentation.difficulty.rawValue) · \(presentation.date.formatted(date: .abbreviated, time: .shortened))")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer()
            Button(action: copySessionReport) {
                HStack(spacing: 5) {
                    Image(systemName: didCopyReport ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11, weight: .black))
                    Text(didCopyReport ? "Copiado" : "Copiar")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .lineLimit(1)
                }
                .foregroundColor(didCopyReport ? StudioUI.successGreen : StudioUI.primaryWhite)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(Capsule().fill(StudioUI.controlBlackContainer))
                .overlay(Capsule().stroke(didCopyReport ? StudioUI.successGreen.opacity(0.45) : StudioUI.subtleBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Copiar informe completo de la sesión")
            Button(action: { viewModel.closeDebrief() }) {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .black))
                    Text("Volver")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .lineLimit(1)
                }
                .foregroundColor(StudioUI.primaryWhite)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(Capsule().fill(StudioUI.controlBlackContainer))
                .overlay(Capsule().stroke(StudioUI.subtleBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    private func copySessionReport() {
        let report = ConversationSessionExporter.plainText(from: presentation, avatarName: avatarProfile.name)
        #if canImport(UIKit)
        UIPasteboard.general.string = report
        #endif
        GameLogger.conversation("📋 Informe de sesión copiado al portapapeles (\(report.count) caracteres).")
        withAnimation(.easeInOut(duration: 0.18)) {
            didCopyReport = true
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            withAnimation(.easeInOut(duration: 0.18)) {
                didCopyReport = false
            }
        }
    }

    // MARK: Hero

    /// Resultado del nivel de historia: avanzó o motivo por el que no.
    @ViewBuilder
    private var storyOutcomeCard: some View {
        if let outcome = debrief.storyOutcome {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    sectionHeader(
                        title: outcome.advanced ? "NIVEL SUPERADO" : "HISTORIA CON ARRIANE",
                        icon: outcome.advanced ? "checkmark.seal.fill" : "book.closed.fill"
                    )
                    Spacer()
                    HStack(spacing: 5) {
                        stagePill(outcome.stageBefore, isActive: false)
                        Image(systemName: outcome.advanced ? "arrow.right" : "equal")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(StudioUI.mutedWhite)
                        stagePill(outcome.stageAfter, isActive: outcome.advanced)
                    }
                }

                Text(outcome.title)
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundColor(outcome.advanced ? StudioUI.successGreen : StudioUI.primaryWhite)
                    .fixedSize(horizontal: false, vertical: true)

                Text(outcome.message)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .fixedSize(horizontal: false, vertical: true)

                if !outcome.advanced, let next = outcome.nextGoal, !next.isEmpty {
                    HStack(alignment: .top, spacing: 7) {
                        Image(systemName: "target")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(StudioUI.amberGold)
                        Text("Siguiente objetivo: \(next)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground)
        }
    }

    /// Tarjeta separada para la etapa que empieza tras superar un nivel: evita que
    /// los medidores de la etapa cerrada se lean como si fueran de la siguiente.
    private func nextStageCard(_ stage: RelationshipStage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                sectionHeader(title: "PRÓXIMA ETAPA", icon: "arrow.right.circle.fill")
                Spacer()
                HStack(spacing: 5) {
                    Image(systemName: stage.icon)
                        .font(.system(size: 10, weight: .black))
                    Text(stage.title)
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .foregroundColor(StudioUI.accentCyan)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule().fill(StudioUI.accentCyan.opacity(0.10)))
                .overlay(Capsule().stroke(StudioUI.accentCyan.opacity(0.28), lineWidth: 1))
            }
            Text("La próxima conversación empieza en \(stage.shortTitle). Objetivo: \(stage.goal).")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .fixedSize(horizontal: false, vertical: true)
            Text("Los medidores de abajo son los de la etapa que acaba de cerrar; la nueva etapa arranca desde aquí.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.mutedWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private func stagePill(_ stage: RelationshipStage, isActive: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: stage.icon)
                .font(.system(size: 9, weight: .black))
            Text(stage.shortTitle)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundColor(isActive ? StudioUI.arrianeRose : StudioUI.mutedWhite)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Capsule().fill(isActive ? StudioUI.arrianeRose.opacity(0.14) : Color.white.opacity(0.04)))
        .overlay(Capsule().stroke(isActive ? StudioUI.arrianeRose.opacity(0.45) : StudioUI.subtleBorder, lineWidth: 0.8))
    }

    // MARK: Evaluación de apertura

    private func openerCard(_ opener: ConversationOpenerEvaluation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: "APERTURA", icon: "hand.wave.fill")

            Text("Cómo arrancaste la charla: tu primer mensaje (abridor) y tu seguimiento (segundo abridor). Un abridor gracioso, creativo o situacional, y un segundo abridor con juego y sin validación, valen mucho.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.mutedWhite)
                .fixedSize(horizontal: false, vertical: true)

            openerRow(
                title: "ABRIDOR",
                text: opener.opener,
                verdict: opener.openerVerdict,
                note: opener.openerNote,
                suggestion: opener.openerSuggestion
            )

            if let second = opener.secondOpener, !second.isEmpty,
               let secondVerdict = opener.secondOpenerVerdict {
                openerRow(
                    title: "SEGUNDO ABRIDOR",
                    text: second,
                    verdict: secondVerdict,
                    note: opener.secondOpenerNote ?? "",
                    suggestion: opener.secondOpenerSuggestion
                )
            }
        }
        .padding(18)
        .background(cardBackground)
    }

    private func openerRow(
        title: String,
        text: String,
        verdict: ConversationTurnVerdict,
        note: String,
        suggestion: String?
    ) -> some View {
        let tint = turnVerdictColor(verdict)
        let isWeak = verdict == .mejorable

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.mutedWhite)
                    .tracking(0.8)
                Spacer()
                HStack(spacing: 5) {
                    Image(systemName: verdict.iconName)
                        .font(.system(size: 10, weight: .bold))
                    Text(verdict.title.uppercased())
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .tracking(0.7)
                }
                .foregroundColor(tint)
            }
            Text("Tú: \(text)")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .fixedSize(horizontal: false, vertical: true)
            if !note.isEmpty {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: isWeak ? "arrow.up.right.circle.fill" : "text.bubble.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(tint)
                        .padding(.top, 1)
                    Text(note)
                        .font(.system(size: 11, weight: isWeak ? .semibold : .medium, design: .rounded))
                        .foregroundColor(isWeak ? StudioUI.primaryWhite : StudioUI.secondaryWhite)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let suggestion, !suggestion.isEmpty {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(StudioUI.amberGold)
                        .padding(.top, 1)
                    Text("Prueba: \(suggestion)")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(StudioUI.amberGold.opacity(0.10)))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(StudioUI.amberGold.opacity(0.28), lineWidth: 1))
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(tint.opacity(isWeak ? 0.09 : 0.05)))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(tint.opacity(isWeak ? 0.38 : 0.18), lineWidth: 1)
        )
    }

    private var suggestedOpenersCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            sectionHeader(title: "ABRIDORES SUGERIDOS", icon: "lightbulb.fill")

            Text("Alternativas cortas, situacionales y con humor para arrancar con \(avatarProfile.name) la próxima vez. La idea es provocar risa desde algo evidente de la persona o del momento, sin sonar hiriente.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.mutedWhite)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(Array(suggestedOpeners.enumerated()), id: \.offset) { index, line in
                HStack(alignment: .top, spacing: 9) {
                    Text("\(index + 1)")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(.black)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(StudioUI.amberGold))
                    Text("«\(line)»")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button(action: { copySuggestedOpener(line) }) {
                        Image(systemName: "doc.on.doc.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(StudioUI.amberGold)
                            .padding(6)
                            .background(Circle().fill(StudioUI.amberGold.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Copiar abridor sugerido")
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(StudioUI.amberGold.opacity(0.07)))
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(StudioUI.amberGold.opacity(0.22), lineWidth: 1))
            }
        }
        .padding(18)
        .background(cardBackground)
    }

    private func copySuggestedOpener(_ line: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = line
        #endif
    }

    private var relationshipCard: some View {
        let didAdvance = debrief.storyOutcome?.advanced == true
        return Group {
            if let relationship = debrief.relationship {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        sectionHeader(title: "CHISPA Y CONEXIÓN", icon: "flame.fill")
                        Spacer()
                        HStack(spacing: 5) {
                            Image(systemName: relationship.stage.icon)
                                .font(.system(size: 10, weight: .black))
                            Text(relationship.stage.shortTitle)
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                        }
                        .foregroundColor(StudioUI.accentCyan)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(StudioUI.accentCyan.opacity(0.10)))
                        .overlay(Capsule().stroke(StudioUI.accentCyan.opacity(0.28), lineWidth: 1))
                    }

                    relationshipMeter(
                        title: "Chispa / marco",
                        value: relationship.spark,
                        tint: StudioUI.arrianeRose,
                        hint: "Calma, humor, juego lateral y preguntas que devuelven el foco."
                    )
                    relationshipMeter(
                        title: "Conexión / comodidad",
                        value: relationship.connection,
                        tint: StudioUI.accentCyan,
                        hint: "Temas reales, anécdotas propias, escucha y callbacks."
                    )

                    HStack(spacing: 8) {
                        badge(
                            text: didAdvance ? "Objetivo cumplido" : relationship.statusTitle,
                            icon: didAdvance ? "checkmark.seal.fill" : "heart.fill",
                            tint: StudioUI.arrianeViolet
                        )
                        Spacer(minLength: 0)
                    }

                    Text(relationship.statusSummary(avatarName: avatarProfile.name))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(StudioUI.mutedWhite)
                        .fixedSize(horizontal: false, vertical: true)

                    if didAdvance {
                        HStack(alignment: .top, spacing: 7) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(StudioUI.successGreen)
                            Text("Medidores al cierre de la etapa: \(relationship.stage.title).")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(StudioUI.primaryWhite)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else if !relationship.stage.isCompleted {
                        HStack(alignment: .top, spacing: 7) {
                            Image(systemName: "target")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(StudioUI.amberGold)
                            Text("Objetivo de la etapa: \(relationship.stage.goal).")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(StudioUI.primaryWhite)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(18)
                .background(cardBackground)
            }
        }
    }

    private func relationshipMeter(title: String, value: Int, tint: Color, hint: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                Spacer()
                Text("\(value)/100")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(tint)
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(LinearGradient(colors: [tint.opacity(0.55), tint], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(6, geometry.size.width * CGFloat(value) / 100.0))
                }
            }
            .frame(height: 8)
            Text(hint)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.mutedWhite)
        }
    }

    private var heroCard: some View {
        VStack(spacing: 16) {
            HStack(alignment: .center, spacing: 16) {
                ZStack {
                    Circle()
                        .fill(StudioUI.brandBlue.opacity(0.10))
                        .frame(width: 92, height: 92)
                    Circle()
                        .stroke(Color.white.opacity(0.08), lineWidth: 9)
                    Circle()
                        .trim(from: 0, to: ringProgress)
                        .stroke(
                            AngularGradient(
                                colors: [
                                    StudioUI.brandBlueLight,
                                    StudioUI.brandBlue,
                                    StudioUI.brandBlueDeep,
                                    StudioUI.brandBlueLight
                                ],
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: 9, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .shadow(color: StudioUI.brandBlue.opacity(0.45), radius: 8, x: 0, y: 0)
                    VStack(spacing: 0) {
                        Text(debrief.gradeText)
                            .font(.system(size: 26, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                        Text("de 10")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(StudioUI.mutedWhite)
                    }
                }
                .frame(width: 92, height: 92)

                VStack(alignment: .leading, spacing: 6) {
                    Text(debrief.headline)
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        if presentation.xpEarned > 0 {
                            badge(text: "+\(presentation.xpEarned) XP", icon: "bolt.fill", tint: StudioUI.amberGold)
                        }
                        badge(
                            text: debrief.generatedByAI ? "Análisis IA" : "Análisis local",
                            icon: debrief.generatedByAI ? "sparkles" : "cpu",
                            tint: StudioUI.arrianeViolet
                        )
                    }
                }
                Spacer(minLength: 0)
            }

            Text(debrief.summary)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                badge(text: presentation.sourceLabel, icon: "waveform", tint: StudioUI.accentCyan)
                badge(
                    text: "\(presentation.transcript.filter { $0.speaker == .user }.count) turnos tuyos",
                    icon: "person.fill",
                    tint: StudioUI.secondaryWhite
                )
                Spacer(minLength: 0)
            }

            if !debrief.generatedByAI {
                retryAIButton
            }
        }
        .padding(18)
        .background(cardBackground)
    }

    private var retryAIButton: some View {
        Button(action: { viewModel.retryAIDebrief() }) {
            HStack(spacing: 8) {
                if viewModel.isGeneratingDebrief {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(StudioUI.arrianeRose)
                        .scaleEffect(0.8)
                } else {
                    Image(systemName: "sparkles")
                        .font(.system(size: 12, weight: .black))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(viewModel.isGeneratingDebrief ? "Analizando con IA…" : "Reintentar análisis con IA")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                    Text("Este informe se generó con reglas locales. La IA lee la transcripción completa y afina los veredictos.")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(StudioUI.mutedWhite)
                        .fixedSize(horizontal: false, vertical: true)
                    if let notice = debrief.analysisNotice, !notice.isEmpty {
                        Text(notice)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundColor(StudioUI.amberGold)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .foregroundColor(StudioUI.primaryWhite)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(StudioUI.controlBlackContainer))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(StudioUI.arrianeViolet.opacity(0.45), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isGeneratingDebrief)
        .accessibilityLabel("Reintentar el análisis del informe con IA")
    }

    private func badge(text: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .black))
            Text(text)
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .lineLimit(1)
        }
        .foregroundColor(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Capsule().fill(tint.opacity(0.13)))
        .overlay(Capsule().stroke(tint.opacity(0.35), lineWidth: 0.8))
    }

    // MARK: Competencias

    private var skillsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader(title: "COMPETENCIAS", icon: "chart.bar.fill")
            ForEach(debrief.skills) { skill in
                skillRow(skill)
            }
        }
        .padding(18)
        .background(cardBackground)
    }

    private func skillRow(_ skill: ConversationSkillScore) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(skillColor(skill).opacity(0.16))
                        .frame(width: 30, height: 30)
                    Image(systemName: skill.iconName)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(skillColor(skill))
                }
                Text(skill.title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                Spacer()
                Text(String(format: "%.1f", skill.score))
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundColor(skillColor(skill))
                Text("/5")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(StudioUI.mutedWhite)
                    .padding(.top, 2)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [skillColor(skill).opacity(0.85), skillColor(skill)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(6, geometry.size.width * CGFloat(skill.normalized)))
                        .animation(.easeOut(duration: 0.6), value: skill.normalized)
                }
            }
            .frame(height: 7)

            Text(skill.note)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func skillColor(_ skill: ConversationSkillScore) -> Color {
        if skill.score >= 4.0 { return StudioUI.successGreen }
        if skill.score >= 2.8 { return StudioUI.accentCyan }
        if skill.score >= 1.8 { return StudioUI.amberGold }
        return StudioUI.arrianeSoftRed
    }

    // MARK: Retos

    private var testsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                sectionHeader(title: "RETOS DE CONGRUENCIA", icon: "theatermasks.fill")
                Spacer()
                if !debrief.tests.isEmpty {
                    Text("\(debrief.passedTestsCount)/\(debrief.tests.count) superados")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.accentCyan)
                }
            }

            Text("Son los momentos de mayor tensión de la charla (provocaciones, preguntas con doble fondo o evasivas). Toca el botón de información de cada reto para ver el detalle y una respuesta ejemplo. La conversación completa se evalúa turno a turno más abajo.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.mutedWhite)
                .fixedSize(horizontal: false, vertical: true)

            if debrief.tests.isEmpty {
                Text("No aparecieron retos claros en esta charla. Prueba el modo Retos o Presión para más sparring.")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(debrief.tests) { test in
                    testCard(test)
                }
            }
        }
        .padding(18)
        .background(cardBackground)
    }

    private func testCard(_ test: ConversationTestEvent) -> some View {
        let tint = verdictColor(test.verdict)
        let isWeak = test.verdict == .titubeo || test.verdict == .sinRespuesta
        let suggestion = suggestion(for: test)
        let hasSuggestion = !suggestion.isEmpty

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: test.verdict.iconName)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(tint)
                Text(test.verdict.title.uppercased())
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(tint)
                    .tracking(0.8)
                if isWeak {
                    Text("· FOCO DE MEJORA")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(tint.opacity(0.9))
                        .tracking(0.6)
                }
                Spacer(minLength: 4)
                Button {
                    detail = .test(test)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "info.circle.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(hasSuggestion ? "Respuesta ejemplo" : "Detalle")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundColor(StudioUI.primaryWhite)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(StudioUI.controlBlackContainer))
                    .overlay(Capsule().stroke(tint.opacity(0.35), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ver detalle y respuesta ejemplo del reto")
            }

            speechRow(label: "ARRIANE", text: test.question, tint: StudioUI.arrianeRose)

            if let response = test.response, !response.isEmpty {
                speechRow(label: "TÚ", text: response, tint: StudioUI.accentCyan)
            } else {
                HStack(spacing: 7) {
                    Image(systemName: "minus.circle.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(tint)
                    Text("No respondiste: la llamada se cortó antes de contestar.")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(tint.opacity(0.10)))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(isWeak ? "POR QUÉ FALLÓ Y CÓMO MEJORARLO" : "ANÁLISIS")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(tint)
                    .tracking(0.8)
                Text(test.note)
                    .font(.system(size: 12, weight: isWeak ? .semibold : .medium, design: .rounded))
                    .foregroundColor(isWeak ? StudioUI.primaryWhite : StudioUI.secondaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(tint.opacity(isWeak ? 0.13 : 0.09)))

            if isWeak, hasSuggestion {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 5) {
                        Image(systemName: "lightbulb.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text("RESPUESTA QUE SÍ FUNCIONA")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .tracking(0.8)
                    }
                    .foregroundColor(StudioUI.successGreen)
                    Text("«\(suggestion)»")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        detail = .test(test)
                    } label: {
                        HStack(spacing: 4) {
                            Text("Ver detalle y por qué funciona")
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9, weight: .black))
                        }
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(StudioUI.successGreen)
                    }
                    .buttonStyle(.plain)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(StudioUI.successGreen.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(StudioUI.successGreen.opacity(0.28), lineWidth: 1))
            }
        }
        .padding(13)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(isWeak ? 0.05 : 0.035)))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(tint.opacity(isWeak ? 0.45 : 0.25), lineWidth: isWeak ? 1.4 : 1)
        )
    }

    private func speechRow(label: String, text: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(label)
                .font(.system(size: 8, weight: .black, design: .monospaced))
                .foregroundColor(.black)
                .padding(.horizontal, 5)
                .padding(.vertical, 3)
                .background(Capsule().fill(tint.opacity(0.9)))
            Text(text)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(label == "TÚ" ? StudioUI.secondaryWhite : StudioUI.primaryWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func verdictColor(_ verdict: ConversationTestVerdict) -> Color {
        switch verdict {
        case .superado: return StudioUI.successGreen
        case .aceptable: return StudioUI.accentCyan
        case .titubeo: return StudioUI.amberGold
        case .sinRespuesta: return StudioUI.arrianeSoftRed
        }
    }

    // MARK: Lectura turno a turno

    private var turnByTurnCard: some View {
        let turns = turnEvaluations
        let counts = Dictionary(grouping: turns, by: \.verdict).mapValues(\.count)
        let visibleTurns = showAllTurns ? turns : Array(turns.prefix(6))
        let hiddenCount = max(0, turns.count - visibleTurns.count)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionHeader(title: "LECTURA TURNO A TURNO", icon: "list.bullet.rectangle.portrait.fill")
                Spacer()
                Text("\(turns.count) turnos")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.mutedWhite)
            }

            Text("Cada intervención tuya, evaluada igual que los retos. Toca una fila para ver el análisis completo y una respuesta ejemplo.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.mutedWhite)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 7) {
                turnCountBadge(verdict: .solida, count: counts[.solida] ?? 0)
                turnCountBadge(verdict: .correcta, count: counts[.correcta] ?? 0)
                turnCountBadge(verdict: .mejorable, count: counts[.mejorable] ?? 0)
            }

            ForEach(visibleTurns) { turn in
                turnRow(turn)
            }

            if hiddenCount > 0 {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showAllTurns = true }
                } label: {
                    Text("Ver las \(hiddenCount) intervenciones restantes")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(StudioUI.accentCyan)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(StudioUI.accentCyan.opacity(0.10)))
                        .overlay(Capsule().stroke(StudioUI.accentCyan.opacity(0.28), lineWidth: 1))
                }
                .buttonStyle(.plain)
            } else if turns.count > 6 {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showAllTurns = false }
                } label: {
                    Text("Mostrar solo las primeras 6")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(StudioUI.secondaryWhite)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .background(cardBackground)
    }

    private func turnCountBadge(verdict: ConversationTurnVerdict, count: Int) -> some View {
        let tint = turnVerdictColor(verdict)
        return HStack(spacing: 4) {
            Image(systemName: verdict.iconName)
                .font(.system(size: 9, weight: .bold))
            Text("\(count) \(verdict.title.lowercased())")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundColor(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Capsule().fill(tint.opacity(0.11)))
        .overlay(Capsule().stroke(tint.opacity(0.28), lineWidth: 0.8))
    }

    private func turnRow(_ turn: ConversationTurnEvaluation) -> some View {
        let tint = turnVerdictColor(turn.verdict)
        let isWeak = turn.verdict == .mejorable

        return Button {
            detail = .turn(turn)
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 7) {
                    Text("\(turn.index)")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(.black)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(tint.opacity(0.9)))
                    Image(systemName: turn.verdict.iconName)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(tint)
                    Text(turn.verdict.title.uppercased())
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(tint)
                        .tracking(0.7)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(StudioUI.mutedWhite)
                }
                if let prompt = turn.prompt, !prompt.isEmpty {
                    Text("\(avatarProfile.name): \(prompt)")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(StudioUI.mutedWhite)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Text("Tú: \(turn.response)")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: isWeak ? "arrow.up.right.circle.fill" : "text.bubble.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(tint)
                        .padding(.top, 1)
                    Text(turn.note)
                        .font(.system(size: 11, weight: isWeak ? .semibold : .medium, design: .rounded))
                        .foregroundColor(isWeak ? StudioUI.primaryWhite : StudioUI.secondaryWhite)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(tint.opacity(isWeak ? 0.09 : 0.05)))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(tint.opacity(isWeak ? 0.38 : 0.18), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Turno \(turn.index): \(turn.verdict.title). Toca para ver detalle y respuesta ejemplo.")
    }

    private func turnVerdictColor(_ verdict: ConversationTurnVerdict) -> Color {
        switch verdict {
        case .solida: return StudioUI.successGreen
        case .correcta: return StudioUI.accentCyan
        case .mejorable: return StudioUI.amberGold
        case .sinRespuesta: return StudioUI.arrianeSoftRed
        }
    }

    // MARK: Fortalezas y mejoras

    private var feedbackCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader(title: "LO QUE FUNCIONÓ", icon: "checkmark.seal.fill")
            ForEach(Array(debrief.strengths.enumerated()), id: \.offset) { _, item in
                bulletRow(text: item, icon: "checkmark.circle.fill", tint: StudioUI.successGreen)
            }

            Divider()
                .background(StudioUI.subtleBorder)
                .padding(.vertical, 2)

            sectionHeader(title: "A PULIR", icon: "arrow.up.right.circle.fill")
            ForEach(Array(debrief.improvements.enumerated()), id: \.offset) { _, item in
                bulletRow(text: item, icon: "arrow.up.right.circle.fill", tint: StudioUI.amberGold)
            }
        }
        .padding(18)
        .background(cardBackground)
    }

    private func bulletRow(text: String, icon: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(tint)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    // MARK: Ejercicio y frase

    private var exerciseCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(StudioUI.arrianeViolet.opacity(0.18))
                        .frame(width: 32, height: 32)
                    Image(systemName: "target")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(StudioUI.arrianeViolet)
                }
                Text("TU PRÓXIMA MISIÓN")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.arrianeViolet)
                    .tracking(1.0)
            }
            Text(debrief.exercise)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [StudioUI.arrianeViolet.opacity(0.16), StudioUI.arrianeRose.opacity(0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(StudioUI.arrianeViolet.opacity(0.35), lineWidth: 1)
        )
    }

    private func strongestLineCard(_ line: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "quote.opening")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(StudioUI.arrianeRose)
                Text("TU MEJOR FRASE")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.arrianeRose)
                    .tracking(1.0)
            }
            Text("“\(line)”")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .italic()
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var trainingSynergyCard: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "arrow.triangle.branch")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(StudioUI.accentCyan)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                Text("Sinergia con Gaming Training")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                Text("Si las respuestas bajo presión te han costado, entrena asociaciones laterales y ambigüedad en la pestaña Gaming Training: mismo músculo, otro formato.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(StudioUI.accentCyan.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(StudioUI.accentCyan.opacity(0.22), lineWidth: 1))
    }

    // MARK: Transcripción

    private var transcriptPreview: [ConversationMessage] {
        Array(presentation.transcript.suffix(2))
    }

    private var transcriptCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: {
                withAnimation(.easeInOut(duration: 0.22)) {
                    showTranscript.toggle()
                }
            }) {
                HStack {
                    sectionHeader(title: "TRANSCRIPCIÓN COMPLETA", icon: "text.bubble.fill")
                    Text("\(presentation.transcript.count)")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .rotationEffect(.degrees(showTranscript ? 180 : 0))
                }
            }
            .buttonStyle(.plain)

            Text("Aquí está toda la conversación, sin recortes. Los retos de congruencia son solo los momentos destacados; la lectura turno a turno evalúa cada intervención tuya.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.mutedWhite)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)

            if showTranscript {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(presentation.transcript) { message in
                        transcriptMessageRow(message)
                    }
                }
                .padding(.top, 14)

                if presentation.transcript.count > 4 {
                    Button {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            showTranscript = false
                        }
                    } label: {
                        Text("Contraer conversación")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(StudioUI.secondaryWhite)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(StudioUI.controlBlackContainer))
                            .overlay(Capsule().stroke(StudioUI.subtleBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 12)
                }
            } else if !presentation.transcript.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("ÚLTIMOS MENSAJES")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite)
                        .tracking(0.8)
                    ForEach(transcriptPreview) { message in
                        transcriptMessageRow(message)
                    }
                    Button {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            showTranscript = true
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "text.bubble.fill")
                                .font(.system(size: 11, weight: .bold))
                            Text("Ver la conversación completa (\(presentation.transcript.count) mensajes)")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(StudioUI.accentCyan)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(StudioUI.accentCyan.opacity(0.10)))
                        .overlay(Capsule().stroke(StudioUI.accentCyan.opacity(0.28), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 12)
            }
        }
        .padding(18)
        .background(cardBackground)
    }

    private func transcriptMessageRow(_ message: ConversationMessage) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Text(message.speaker == .user ? "TÚ" : "ARRIANE")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(message.speaker == .user ? StudioUI.accentCyan : StudioUI.arrianeRose)
                Text("· \(message.date.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundColor(StudioUI.mutedWhite)
                if message.isInterrupted {
                    Text("· interrumpida")
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundColor(StudioUI.amberGold)
                }
            }
            Text(message.text)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white.opacity(0.035)))
    }

    // MARK: Contacto guardado y encuentro efímero

    private func savedContactBanner(_ contact: ContactRecord) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(StudioUI.successGreen.opacity(0.16))
                    .frame(width: 44, height: 44)
                Image(systemName: "person.crop.circle.badge.checkmark")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(StudioUI.successGreen)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Contacto guardado")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                Text("\(contact.avatar.name) ya está en Contactos · \(contact.instagramHandle)")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(StudioUI.successGreen)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Podrás escribirle o llamarle cuando quieras.")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(StudioUI.successGreen.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(StudioUI.successGreen.opacity(0.45), lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Contacto guardado: \(contact.avatar.name), \(contact.instagramHandle)")
    }

    private var ephemeralEncounterNotice: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "hourglass")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(StudioUI.amberGold)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text("Encuentro efímero")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                Text("\(avatarProfile.name) no se guardó como contacto porque no conseguiste su Instagram. Al salir del lugar no podrás volver a llamarle; esta sesión queda en el historial.")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(StudioUI.amberGold.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(StudioUI.amberGold.opacity(0.35), lineWidth: 1))
    }

    // MARK: Acciones

    private var continueStoryLabel: String {
        if debrief.storyOutcome?.isStoryCompleted == true || debrief.relationship?.stage.isCompleted == true {
            return "Seguir charlando con \(avatarProfile.name)"
        }
        return "Continuar historia con \(avatarProfile.name)"
    }

    private var footerActions: some View {
        VStack(spacing: 10) {
            if isEphemeralEncounter {
                ephemeralEncounterNotice
            } else {
                Button(action: { viewModel.restartSession() }) {
                    HStack(spacing: 8) {
                        Image(systemName: debrief.storyOutcome?.isStoryCompleted == true ? "bubble.left.and.bubble.right.fill" : "arrow.right.circle.fill")
                            .font(.system(size: 14, weight: .black))
                        Text(continueStoryLabel)
                            .font(.system(size: 16, weight: .black, design: .rounded))
                    }
                    .foregroundColor(StudioUI.primaryButtonForeground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(StudioUI.primaryButtonBackground)
                    .clipShape(Capsule())
                    .shadow(color: Color.white.opacity(0.18), radius: 14, x: 0, y: 6)
                }
                .buttonStyle(.plain)

                Button(action: { showResetStoryConfirmation = true }) {
                    HStack(spacing: 7) {
                        Image(systemName: "arrow.counterclockwise.circle.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("Empezar de cero")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(StudioUI.arrianeRose)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(StudioUI.arrianeRose.opacity(0.10)))
                    .overlay(Capsule().stroke(StudioUI.arrianeRose.opacity(0.35), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Empezar la historia con \(avatarProfile.name) desde cero")
            }

            Button(action: copySessionReport) {
                HStack(spacing: 7) {
                    Image(systemName: didCopyReport ? "checkmark.circle.fill" : "doc.on.doc.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text(didCopyReport ? "Informe copiado al portapapeles" : "Copiar informe completo")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .foregroundColor(didCopyReport ? StudioUI.successGreen : StudioUI.primaryWhite)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(Capsule().fill(StudioUI.controlBlackContainer))
                .overlay(Capsule().stroke(didCopyReport ? StudioUI.successGreen.opacity(0.45) : StudioUI.buttonBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Copia nota, competencias, retos, feedback y transcripción completa en texto plano")

            Button(action: { viewModel.closeDebrief() }) {
                Text("Volver al inicio")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(Capsule().fill(StudioUI.controlBlackContainer))
                    .overlay(Capsule().stroke(StudioUI.subtleBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 4)
    }

    private var disclaimer: some View {
        Text("\(avatarProfile.name) es un personaje de roleplay y una entrenadora IA. No es una persona real. La práctica está pensada para conversación auténtica y respetuosa, sin contenido sexual.")
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundColor(StudioUI.mutedWhite)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .padding(.top, 4)
    }

    // MARK: Piezas compartidas

    private func sectionHeader(title: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(StudioUI.arrianeRose)
            Text(title)
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.secondaryWhite)
                .tracking(1.0)
        }
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(StudioUI.cardSurface)
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(StudioUI.subtleBorder, lineWidth: 1)
            )
    }
}

// MARK: - Modales de detalle (retos y turnos)

private struct DebriefSpeechBlock: View {
    let label: String
    let text: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundColor(tint)
                .tracking(0.9)
            Text(text)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(tint.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(tint.opacity(0.22), lineWidth: 1))
    }
}

private struct DebriefAnalysisBlock: View {
    let title: String
    let text: String
    let tint: Color
    let isEmphatic: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundColor(tint)
                .tracking(0.8)
            Text(text)
                .font(.system(size: 13, weight: isEmphatic ? .semibold : .medium, design: .rounded))
                .foregroundColor(isEmphatic ? StudioUI.primaryWhite : StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(tint.opacity(isEmphatic ? 0.13 : 0.08)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(tint.opacity(isEmphatic ? 0.30 : 0.18), lineWidth: 1))
    }
}

private struct DebriefSuggestionBlock: View {
    let title: String
    let suggestion: String
    @State private var didCopy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 5) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 10, weight: .bold))
                Text(title)
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .tracking(0.8)
            }
            .foregroundColor(StudioUI.successGreen)

            Text("«\(suggestion)»")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: copy) {
                HStack(spacing: 5) {
                    Image(systemName: didCopy ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 10, weight: .bold))
                    Text(didCopy ? "Respuesta copiada" : "Copiar respuesta")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                }
                .foregroundColor(didCopy ? StudioUI.successGreen : StudioUI.primaryWhite)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Capsule().fill(StudioUI.controlBlackContainer))
                .overlay(Capsule().stroke(didCopy ? StudioUI.successGreen.opacity(0.45) : StudioUI.subtleBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(StudioUI.successGreen.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(StudioUI.successGreen.opacity(0.30), lineWidth: 1))
    }

    private func copy() {
        #if canImport(UIKit)
        UIPasteboard.general.string = suggestion
        #endif
        withAnimation(.easeInOut(duration: 0.18)) { didCopy = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            withAnimation(.easeInOut(duration: 0.18)) { didCopy = false }
        }
    }
}

private struct DebriefBulletRow: View {
    let text: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(tint)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

private struct TestDetailSheet: View {
    let test: ConversationTestEvent
    let avatarName: String
    @Environment(\.dismiss) private var dismiss

    private var isWeak: Bool {
        test.verdict == .titubeo || test.verdict == .sinRespuesta
    }

    private var tint: Color {
        switch test.verdict {
        case .superado: return StudioUI.successGreen
        case .aceptable: return StudioUI.accentCyan
        case .titubeo: return StudioUI.amberGold
        case .sinRespuesta: return StudioUI.arrianeSoftRed
        }
    }

    private var suggestion: String {
        let existing = (test.suggestedResponse ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !existing.isEmpty { return existing }
        return ConversationResponseCoach.suggestion(for: test.question, userResponse: test.response, verdict: test.verdict)
    }

    var body: some View {
        ZStack {
            StudioUI.sheetBackground.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("DETALLE DEL RETO")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.arrianeRose)
                                .tracking(1.2)
                            HStack(spacing: 6) {
                                Image(systemName: test.verdict.iconName)
                                Text(test.verdict.title.uppercased())
                            }
                            .font(.system(size: 12, weight: .black, design: .monospaced))
                            .foregroundColor(tint)
                        }
                        Spacer()
                        Button("Cerrar") { dismiss() }
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(StudioUI.controlBlackContainer))
                    }

                    DebriefSpeechBlock(label: avatarName.uppercased(), text: test.question, tint: StudioUI.arrianeRose)

                    if let response = test.response, !response.isEmpty {
                        DebriefSpeechBlock(label: "TU RESPUESTA", text: response, tint: StudioUI.accentCyan)
                    } else {
                        DebriefSpeechBlock(
                            label: "TU RESPUESTA",
                            text: "No respondiste. La llamada se cortó antes de contestar.",
                            tint: StudioUI.arrianeSoftRed
                        )
                    }

                    DebriefAnalysisBlock(
                        title: isWeak ? "POR QUÉ FALLÓ Y CÓMO MEJORARLO" : "ANÁLISIS",
                        text: test.note,
                        tint: tint,
                        isEmphatic: isWeak
                    )

                    if !suggestion.isEmpty {
                        DebriefSuggestionBlock(title: "RESPUESTA EJEMPLO", suggestion: suggestion)
                    }

                    VStack(alignment: .leading, spacing: 7) {
                        Text("POR QUÉ FUNCIONA")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.secondaryWhite)
                            .tracking(0.8)
                        DebriefBulletRow(text: "Es breve y no se justifica ni pide permiso.", tint: StudioUI.successGreen)
                        DebriefBulletRow(text: "Devuelve una pregunta o una suposición con juego.", tint: StudioUI.successGreen)
                        DebriefBulletRow(text: "Mantiene el marco: propone en vez de reaccionar.", tint: StudioUI.successGreen)
                        if isWeak {
                            DebriefBulletRow(text: "No deja la pregunta de \(avatarName) sin contestar.", tint: StudioUI.successGreen)
                        }
                    }
                    .padding(13)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.035)))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
                }
                .padding(20)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }
}

private struct TurnDetailSheet: View {
    let turn: ConversationTurnEvaluation
    let avatarName: String
    @Environment(\.dismiss) private var dismiss

    private var isWeak: Bool { turn.verdict == .mejorable }

    private var tint: Color {
        switch turn.verdict {
        case .solida: return StudioUI.successGreen
        case .correcta: return StudioUI.accentCyan
        case .mejorable: return StudioUI.amberGold
        case .sinRespuesta: return StudioUI.arrianeSoftRed
        }
    }

    private var suggestion: String {
        (turn.suggestedResponse ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ZStack {
            StudioUI.sheetBackground.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("LECTURA · TURNO \(turn.index)")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.accentCyan)
                                .tracking(1.2)
                            HStack(spacing: 6) {
                                Image(systemName: turn.verdict.iconName)
                                Text(turn.verdict.title.uppercased())
                            }
                            .font(.system(size: 12, weight: .black, design: .monospaced))
                            .foregroundColor(tint)
                        }
                        Spacer()
                        Button("Cerrar") { dismiss() }
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(StudioUI.controlBlackContainer))
                    }

                    if let prompt = turn.prompt, !prompt.isEmpty {
                        DebriefSpeechBlock(label: avatarName.uppercased(), text: prompt, tint: StudioUI.arrianeRose)
                    }

                    DebriefSpeechBlock(label: "TU RESPUESTA", text: turn.response, tint: StudioUI.accentCyan)

                    DebriefAnalysisBlock(
                        title: isWeak ? "CÓMO MEJORARLO" : "ANÁLISIS",
                        text: turn.note,
                        tint: tint,
                        isEmphatic: isWeak
                    )

                    if !suggestion.isEmpty {
                        DebriefSuggestionBlock(
                            title: isWeak ? "VERSIÓN MEJORADA" : "RESPUESTA EJEMPLO",
                            suggestion: suggestion
                        )
                    }

                    VStack(alignment: .leading, spacing: 7) {
                        Text("CÓMO USARLA")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.secondaryWhite)
                            .tracking(0.8)
                        DebriefBulletRow(text: "Afirma lo que piensas sin pedir permiso y sonríe con la voz.", tint: StudioUI.successGreen)
                        DebriefBulletRow(text: "Cierra con una pregunta o una suposición que obligue a \(avatarName) a mojarse.", tint: StudioUI.successGreen)
                        if isWeak {
                            DebriefBulletRow(text: "Si te bloqueas, respira: una frase corta siempre gana a una explicación larga.", tint: StudioUI.successGreen)
                        }
                    }
                    .padding(13)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.035)))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
                }
                .padding(20)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }
}
