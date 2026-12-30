import SwiftUI

/// Vista de acercamiento a un encuentro de lugar: muestra al avatar arriba,
/// información superficial debajo (apariencia, qué está haciendo y contexto)
/// y un contador de 3–6 s antes de entrar al chat normal con la guía de abridores.
/// Se puede cancelar sin iniciar sesión ni guardar nada.
struct EncounterApproachView: View {
    @ObservedObject var viewModel: ConversationViewModel

    private var avatar: AvatarProfile { viewModel.selectedAvatar }
    private var totalSeconds: Int { max(1, viewModel.approachTotalSeconds) }
    private var remainingSeconds: Int { max(0, viewModel.approachRemainingSeconds) }
    private var progress: CGFloat {
        CGFloat(remainingSeconds) / CGFloat(totalSeconds)
    }

    /// Los encuentros de lugar son efímeros; los personajes propios que viven
    /// en un lugar muestran ese lugar como distintivo.
    private var isEphemeralEncounter: Bool {
        avatar.origin == .locationEncounter && viewModel.contact(for: avatar.id) == nil
    }

    private var approachBadgeText: String {
        if isEphemeralEncounter { return "ENCUENTRO EFÍMERO" }
        if let location = viewModel.location(id: avatar.locationID ?? "") {
            return "EN \(location.name.uppercased())"
        }
        return "PERSONAJE PROPIO"
    }

    private var approachBadgeTint: Color {
        isEphemeralEncounter ? StudioUI.amberGold : StudioUI.accentCyan
    }

    var body: some View {
        ZStack {
            StudioUI.sheetBackground.ignoresSafeArea()
            RadialGradient(
                colors: [avatar.palette.accent.color.opacity(0.16), Color.clear],
                center: UnitPoint(x: 0.5, y: 0.24),
                startRadius: 16,
                endRadius: 380
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 18)
                    .padding(.top, 10)

                Spacer(minLength: 10)

                avatarHero

                infoCard
                    .padding(.horizontal, 20)
                    .padding(.top, 22)

                Spacer(minLength: 14)

                footerActions
                    .padding(.horizontal, 20)
                    .padding(.bottom, 26)
            }
        }
        .preferredColorScheme(.dark)
        .accessibilityElement(children: .contain)
    }

    // MARK: - Cabecera

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("ACERCÁNDOTE")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(StudioUI.mutedWhite)
                Text("Un primer paso, sin prisa")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
            }
            Spacer(minLength: 0)
            Button(action: { viewModel.cancelApproach() }) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .black))
                    .foregroundColor(StudioUI.primaryWhite)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(StudioUI.controlBlackContainer))
                    .overlay(Circle().stroke(StudioUI.subtleBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancelar acercamiento")
        }
    }

    // MARK: - Avatar y contador

    private var avatarHero: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 5)
                    .frame(width: 244, height: 244)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        StudioUI.primaryWhite,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 244, height: 244)
                    .animation(.linear(duration: 0.9), value: progress)

                ArrianeAvatarView(
                    state: .amused,
                    audioLevel: 0,
                    inputLevel: 0,
                    size: 192,
                    palette: avatar.palette,
                    accessory: avatar.accessory,
                    accessibilityName: avatar.name
                )
            }
            .frame(width: 252, height: 252)

            VStack(spacing: 4) {
                Text(avatar.name)
                    .font(.system(size: 27, weight: .black, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                HStack(spacing: 6) {
                    Text(approachBadgeText)
                        .font(.system(size: 8.5, weight: .black, design: .monospaced))
                        .tracking(0.8)
                        .foregroundColor(approachBadgeTint)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(approachBadgeTint.opacity(0.14)))
                        .overlay(Capsule().stroke(approachBadgeTint.opacity(0.28), lineWidth: 1))
                    Text("Acercándote… \(remainingSeconds)")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundColor(StudioUI.secondaryWhite)
                        .monospacedDigit()
                }
            }
        }
    }

    // MARK: - Información superficial

    private var infoCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            infoRow(icon: "tshirt.fill", label: "Apariencia", value: avatar.outfit)
            Divider().overlay(StudioUI.subtleBorder)
            infoRow(icon: "figure.walk", label: "Ahora", value: avatar.activity)
            Divider().overlay(StudioUI.subtleBorder)
            infoRow(icon: "mappin.and.ellipse", label: "Contexto", value: avatar.contextTitle)
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(StudioUI.cardSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(StudioUI.subtleBorder, lineWidth: 1)
        )
    }

    private func infoRow(icon: String, label: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(StudioUI.secondaryWhite)
                .frame(width: 18)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(label.uppercased())
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .tracking(0.9)
                    .foregroundColor(StudioUI.mutedWhite)
                Text(value)
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundColor(StudioUI.primaryWhite)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Acciones

    private var footerActions: some View {
        VStack(spacing: 10) {
            Button(action: { viewModel.completeApproach() }) {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 15, weight: .black))
                    Text("Empezar ahora")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                    Spacer()
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.system(size: 14, weight: .black))
                }
                .foregroundColor(StudioUI.primaryButtonForeground)
                .padding(.horizontal, 20)
                .padding(.vertical, 15)
                .background(StudioUI.primaryButtonBackground)
                .clipShape(Capsule())
                .shadow(color: Color.white.opacity(0.16), radius: 12, x: 0, y: 5)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Salta el contador y abre la conversación")

            HStack(spacing: 10) {
                Button(action: { viewModel.completeApproach(inputMode: .texto) }) {
                    HStack(spacing: 6) {
                        Image(systemName: "keyboard.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("Prefiero escribir")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(StudioUI.secondaryWhite)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Color.white.opacity(0.05)))
                    .overlay(Capsule().stroke(StudioUI.subtleBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Abre el chat en modo texto en lugar de voz")

                Button(action: { viewModel.cancelApproach() }) {
                    Text("Cancelar")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundColor(StudioUI.mutedWhite)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
