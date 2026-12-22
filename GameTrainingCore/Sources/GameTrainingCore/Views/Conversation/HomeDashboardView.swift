import SwiftUI

/// Home unificado: progreso compartido (XP, rango, notas), acceso rápido a Gaming Training
/// y a la conversación con el avatar activo, y actividad reciente.
public struct HomeDashboardView: View {
    @ObservedObject var conversation: ConversationViewModel
    let onSelectTab: (AppTab) -> Void

    @State private var totalXP: Int = 0
    @State private var roundHistory: [RoundResult] = []
    @State private var suggestedConcept: String = ""
    @State private var todayRounds: Int = 0
    @State private var hasAppeared = false

    public init(conversation: ConversationViewModel, onSelectTab: @escaping (AppTab) -> Void) {
        self.conversation = conversation
        self.onSelectTab = onSelectTab
    }

    private var rank: UserRank {
        UserRank.calculate(from: totalXP)
    }

    private var lateralAverage: Double? {
        guard !roundHistory.isEmpty else { return nil }
        let sum = roundHistory.reduce(0.0) { $0 + $1.gradeOutOf10 }
        return (sum / Double(roundHistory.count) * 10).rounded() / 10
    }

    private var lastRound: RoundResult? {
        roundHistory.max(by: { $0.date < $1.date })
    }

    private var lastConversation: ConversationSessionRecord? {
        conversation.sessions.first
    }

    public var body: some View {
        ZStack {
            StudioUI.sheetBackground.ignoresSafeArea()
            RadialGradient(
                colors: [
                    StudioUI.accentCyan.opacity(0.08),
                    StudioUI.arrianeRose.opacity(0.06),
                    Color.clear
                ],
                center: UnitPoint(x: 0.2, y: 0.0),
                startRadius: 10,
                endRadius: 420
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    rankCard
                    quickStatsGrid
                    trainingCard
                    arrianeCard
                    if let lastRound {
                        recentLateralCard(lastRound)
                    }
                    footerHint
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
        }
        .onAppear {
            loadData()
        }
        .onChange(of: conversation.stats) { _ in
            loadData()
        }
    }

    private func loadData() {
        let storage = GameStorageService.shared
        totalXP = storage.loadTotalXP()
        roundHistory = storage.loadRoundHistory()
        suggestedConcept = storage.loadSuggestedConcept()
        todayRounds = storage.loadTodayPracticeStats().roundsPlayed
        conversation.refreshHistory()
    }

    // MARK: Cabecera

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("INICIO")
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundColor(StudioUI.accentCyan)
                .tracking(1.6)
            Text("Tu progreso")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(StudioUI.primaryWhite)
            Text("Pensamiento lateral y conversación real, en un solo lugar.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(StudioUI.secondaryWhite)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Tarjeta de rango y XP

    private var rankCard: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.08), lineWidth: 9)
                Circle()
                    .trim(from: 0, to: max(0.02, CGFloat(rank.progress)))
                    .stroke(
                        AngularGradient(
                            colors: [StudioUI.accentCyan, StudioUI.successGreen, StudioUI.amberGold, StudioUI.accentCyan],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 9, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.9), value: rank.progress)
                VStack(spacing: 0) {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 13, weight: .black))
                        .foregroundColor(StudioUI.amberGold)
                    Text(rank.title)
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .padding(.horizontal, 4)
            }
            .frame(width: 92, height: 92)

            VStack(alignment: .leading, spacing: 5) {
                Text("TU RANGO")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.mutedWhite)
                    .tracking(1.0)
                Text(rank.fixedCognitiveTitle)
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.accentCyan)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(rank.rankDescription)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    Text("\(totalXP) XP")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                    if rank.tier != .maestro {
                        Text("· \(max(0, rank.nextRankXP - totalXP)) XP para subir")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(StudioUI.mutedWhite)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    } else {
                        Text("· rango máximo")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(StudioUI.amberGold)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.10, green: 0.13, blue: 0.18),
                            Color(red: 0.07, green: 0.07, blue: 0.11)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(StudioUI.accentCyan.opacity(0.22), lineWidth: 1)
        )
    }

    // MARK: Estadísticas rápidas

    private var quickStatsGrid: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
            spacing: 10
        ) {
            quickStat(
                icon: "arrow.triangle.branch",
                value: lateralAverage.map { String(format: "%.1f", $0) } ?? "—",
                label: "Nota lateral",
                tint: StudioUI.accentCyan
            )
            quickStat(
                icon: "checkmark.circle.fill",
                value: "\(roundHistory.count)",
                label: "Rondas jugadas",
                tint: StudioUI.successGreen
            )
            quickStat(
                icon: "bubble.left.and.bubble.right.fill",
                value: "\(conversation.stats.totalSessions)",
                label: "Charlas",
                tint: StudioUI.arrianeRose
            )
            quickStat(
                icon: "flame.fill",
                value: "\(todayRounds)",
                label: "Actividades hoy",
                tint: StudioUI.amberGold
            )
        }
    }

    private func quickStat(icon: String, value: String, label: String, tint: Color) -> some View {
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
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(label)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(StudioUI.mutedWhite)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(StudioUI.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
    }

    // MARK: Tarjeta Gaming Training

    private var trainingCard: some View {
        Button(action: { onSelectTab(.training) }) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(StudioUI.accentCyan.opacity(0.16))
                            .frame(width: 44, height: 44)
                        Image(systemName: "arrow.triangle.branch")
                            .font(.system(size: 18, weight: .black))
                            .foregroundColor(StudioUI.accentCyan)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("GAMING TRAINING")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.accentCyan)
                            .tracking(1.0)
                        Text("Entrenamiento lateral")
                            .font(.system(size: 18, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(StudioUI.mutedWhite)
                }

                Text("Sigue tu roadmap de mundos y entrena asociaciones, ambigüedad y notas bajo presión con voz.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Text("SIGUIENTE")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(.black)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(StudioUI.accentCyan))
                    Text((suggestedConcept.isEmpty ? "Tu siguiente fase" : suggestedConcept).uppercased())
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                    if let lastRound {
                        Text("Última \(String(format: "%.1f", lastRound.gradeOutOf10))/10")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(StudioUI.mutedWhite)
                            .lineLimit(1)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(StudioUI.cardSurface))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(StudioUI.accentCyan.opacity(0.28), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Tarjeta Arriane

    private var arrianeCard: some View {
        Button(action: { onSelectTab(.conversation) }) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    ArrianeAvatarView(
                        state: .amused,
                        audioLevel: 0.25,
                        inputLevel: 0,
                        size: 56,
                        palette: conversation.selectedAvatar.palette,
                        accessory: conversation.selectedAvatar.accessory,
                        accessibilityName: conversation.selectedAvatar.name
                    )
                    .frame(width: 66, height: 66)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("CONVERSACIÓN")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.arrianeRose)
                            .tracking(1.0)
                        Text("Habla con \(conversation.selectedAvatar.name)")
                            .font(.system(size: 18, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                        Text("Voz en vivo · Retos de congruencia · Debrief")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(StudioUI.secondaryWhite)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(StudioUI.mutedWhite)
                }

                if let last = lastConversation {
                    HStack(spacing: 9) {
                        Text(last.debrief.gradeText)
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundColor(.black)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(StudioUI.arrianeRose))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Última charla · \(last.date.formatted(date: .abbreviated, time: .shortened))")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.mutedWhite)
                            Text(last.debrief.headline)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundColor(StudioUI.primaryWhite)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Text("+\(last.xpEarned) XP")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.amberGold)
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black.opacity(0.28)))
                } else {
                    Text("Elige avatar, contexto y modo. Tú abres la conversación y el personaje responde con su propio carácter.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                StudioUI.arrianeRose.opacity(0.16),
                                StudioUI.arrianeViolet.opacity(0.10),
                                Color.black.opacity(0.35)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(StudioUI.arrianeRose.opacity(0.36), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Actividad reciente

    private func recentLateralCard(_ round: RoundResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("ÚLTIMA RONDA LATERAL")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .tracking(1.0)
                Spacer()
                Text(round.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundColor(StudioUI.mutedWhite)
            }
            HStack(spacing: 10) {
                Text(String(format: "%.1f", round.gradeOutOf10))
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.accentCyan)
                VStack(alignment: .leading, spacing: 2) {
                    Text(round.concept)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(StudioUI.primaryWhite)
                    Text(round.feedbackSummary)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(StudioUI.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
    }

    private var footerHint: some View {
        Text("La XP es compartida: las rondas de pensamiento lateral y las charlas con tus avatares suman a tu rango.")
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundColor(StudioUI.mutedWhite)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
            .padding(.top, 2)
    }
}
