import SwiftUI

/// Estado expresivo del avatar de Arriane.
public enum ArrianeAvatarState: Equatable, Sendable {
    case idle
    case listening
    case thinking
    case speaking
    case amused
}

/// Retrato ilustrado 2D de Arriane (mujer adulta de 20 años), estilizado y no sexualizado.
/// Reacciona al audio: la boca se mueve con el nivel de voz y el aura con la energía de la conversación.
public struct ArrianeAvatarView: View {
    public let state: ArrianeAvatarState
    public let audioLevel: Float
    public let inputLevel: Float
    public var size: CGFloat
    public var palette: AvatarPalette
    public var accessory: AvatarAccessory
    public var accessibilityName: String

    @State private var isBlinking = false
    @State private var isBreathing = false

    public init(
        state: ArrianeAvatarState,
        audioLevel: Float = 0,
        inputLevel: Float = 0,
        size: CGFloat = 220,
        palette: AvatarPalette = .arriane,
        accessory: AvatarAccessory = .none,
        accessibilityName: String = "Arriane"
    ) {
        self.state = state
        self.audioLevel = audioLevel
        self.inputLevel = inputLevel
        self.size = size
        self.palette = palette
        self.accessory = accessory
        self.accessibilityName = accessibilityName
    }

    // MARK: Paleta

    private var skin: Color { palette.skin.color }
    private var skinShade: Color { palette.skinShade.color }
    private var skinShadow: Color { palette.skinShadow.color }
    private var hair: Color { palette.hair.color }
    private var hairShine: Color { palette.hairShine.color }
    private var topColor: Color { palette.top.color }
    private var topShade: Color { palette.topShade.color }
    private var collarCream: Color { palette.collar.color }
    private var lipColor: Color { palette.lip.color }
    private var innerMouth: Color { palette.innerMouth.color }
    private var browColor: Color { palette.brow.color }
    private var irisColor: Color { palette.iris.color }
    private var gold: Color { palette.metal.color }

    private var s: (CGFloat) -> CGFloat { { $0 * size } }

    private var isPouting: Bool { state == .thinking }
    private var isAmused: Bool { state == .amused }

    private var mouthOpen: CGFloat {
        guard state == .speaking else { return 0 }
        return CGFloat(min(max(audioLevel, 0), 1)) * 0.95 + 0.08
    }

    private var smileCurve: CGFloat {
        switch state {
        case .amused: return 1.55
        case .listening: return 1.15
        case .speaking: return 0.85
        case .thinking: return 0.25
        case .idle: return 0.75
        }
    }

    private var activeLevel: Float {
        state == .speaking ? audioLevel : inputLevel
    }

    private var auraColor: Color {
        switch state {
        case .speaking: return StudioUI.arrianeRose
        case .listening: return StudioUI.accentCyan
        case .thinking: return StudioUI.arrianeViolet
        case .amused: return StudioUI.arrianeCoral
        case .idle: return StudioUI.arrianeRose
        }
    }

    public var body: some View {
        ZStack {
            auraRings

            portrait
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(
                            LinearGradient(
                                colors: [
                                    palette.accent.color.opacity(0.9),
                                    palette.accentSecondary.color.opacity(0.75),
                                    Color.white.opacity(0.18)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: max(2, s(0.011))
                        )
                )
                .shadow(color: auraColor.opacity(0.28 + Double(activeLevel) * 0.25), radius: s(0.12), x: 0, y: s(0.04))
                .scaleEffect(isBreathing ? 1.012 : 1.0)
                .animation(.easeInOut(duration: 3.4).repeatForever(autoreverses: true), value: isBreathing)
        }
        .frame(width: size * 1.16, height: size * 1.16)
        .onAppear {
            isBreathing = true
        }
        .task {
            while !Task.isCancelled {
                let pause = UInt64.random(in: 2_400_000_000...4_600_000_000)
                try? await Task.sleep(nanoseconds: pause)
                guard !Task.isCancelled else { break }
                withAnimation(.easeInOut(duration: 0.07)) { isBlinking = true }
                try? await Task.sleep(nanoseconds: 115_000_000)
                guard !Task.isCancelled else { break }
                withAnimation(.easeInOut(duration: 0.09)) { isBlinking = false }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Avatar de \(accessibilityName)")
    }

    // MARK: Aura

    private var auraRings: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [auraColor.opacity(0.30), Color.clear],
                        center: .center,
                        startRadius: size * 0.42,
                        endRadius: size * 0.66
                    )
                )
                .frame(width: size * 1.28, height: size * 1.28)
                .opacity(0.65 + Double(activeLevel) * 0.35)

            Circle()
                .stroke(auraColor.opacity(0.34), lineWidth: max(1.2, s(0.009)))
                .frame(width: size * (1.04 + CGFloat(activeLevel) * 0.10), height: size * (1.04 + CGFloat(activeLevel) * 0.10))
                .opacity(state == .idle || state == .thinking ? 0.45 : 1.0)

            Circle()
                .stroke(StudioUI.arrianeViolet.opacity(0.22), lineWidth: max(1, s(0.006)))
                .frame(width: size * (1.11 + CGFloat(activeLevel) * 0.16), height: size * (1.11 + CGFloat(activeLevel) * 0.16))
                .opacity(state == .idle || state == .thinking ? 0.25 : 0.8)
        }
        .animation(.easeOut(duration: 0.14), value: activeLevel)
        .animation(.easeInOut(duration: 0.3), value: state)
    }

    // MARK: Retrato

    private var portrait: some View {
        ZStack {
            // Fondo
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            palette.backdropTop.color,
                            palette.backdropBottom.color
                        ],
                        center: UnitPoint(x: 0.5, y: 0.34),
                        startRadius: s(0.02),
                        endRadius: s(0.62)
                    )
                )

            // Decoración de fondo
            Circle()
                .fill(palette.accent.color.opacity(0.10))
                .frame(width: s(0.86), height: s(0.86))
                .offset(x: s(0.24), y: -s(0.24))
            Circle()
                .fill(palette.accentSecondary.color.opacity(0.07))
                .frame(width: s(0.58), height: s(0.58))
                .offset(x: -s(0.30), y: s(0.28))

            // Pelo trasero
            Ellipse()
                .fill(hair)
                .frame(width: s(0.74), height: s(0.86))
                .offset(y: s(0.02))
            Capsule()
                .fill(hair)
                .frame(width: s(0.20), height: s(0.58))
                .rotationEffect(.degrees(10))
                .offset(x: -s(0.30), y: s(0.14))
            Capsule()
                .fill(hair)
                .frame(width: s(0.20), height: s(0.58))
                .rotationEffect(.degrees(-10))
                .offset(x: s(0.30), y: s(0.14))

            // Moño alto
            Circle()
                .fill(hair)
                .frame(width: s(0.23), height: s(0.23))
                .offset(x: s(0.04), y: -s(0.38))
            Circle()
                .fill(hairShine.opacity(0.55))
                .frame(width: s(0.10), height: s(0.10))
                .offset(x: s(0.01), y: -s(0.42))
            Capsule()
                .fill(palette.accent.color.opacity(0.85))
                .frame(width: s(0.16), height: s(0.035))
                .rotationEffect(.degrees(-14))
                .offset(x: s(0.02), y: -s(0.285))

            // Cuello
            RoundedRectangle(cornerRadius: s(0.06), style: .continuous)
                .fill(skinShade)
                .frame(width: s(0.15), height: s(0.28))
                .offset(y: s(0.16))

            // Hombros / torso (jersey de cuello redondo, estética universitaria)
            RoundedRectangle(cornerRadius: s(0.22), style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [topColor, topShade],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: s(0.78), height: s(0.46))
                .offset(y: s(0.45))
            // Cuello de la prenda
            Ellipse()
                .fill(collarCream)
                .frame(width: s(0.24), height: s(0.055))
                .offset(y: s(0.255))
            Ellipse()
                .fill(skinShade)
                .frame(width: s(0.17), height: s(0.04))
                .offset(y: s(0.252))
            // Cordón / detalle sutil
            Capsule()
                .fill(collarCream.opacity(0.35))
                .frame(width: s(0.012), height: s(0.08))
                .rotationEffect(.degrees(8))
                .offset(x: -s(0.035), y: s(0.33))

            // Orejas
            Circle()
                .fill(skinShade)
                .frame(width: s(0.065), height: s(0.075))
                .offset(x: -s(0.205), y: s(0.005))
            Circle()
                .fill(skinShade)
                .frame(width: s(0.065), height: s(0.075))
                .offset(x: s(0.205), y: s(0.005))
            // Pendientes
            Circle()
                .fill(gold)
                .frame(width: s(0.038), height: s(0.038))
                .offset(x: -s(0.212), y: s(0.085))
            Circle()
                .fill(Color.white.opacity(0.7))
                .frame(width: s(0.012), height: s(0.012))
                .offset(x: -s(0.218), y: s(0.078))
            Circle()
                .fill(gold)
                .frame(width: s(0.038), height: s(0.038))
                .offset(x: s(0.212), y: s(0.085))
            Circle()
                .fill(Color.white.opacity(0.7))
                .frame(width: s(0.012), height: s(0.012))
                .offset(x: s(0.206), y: s(0.078))

            // Cara
            RoundedRectangle(cornerRadius: s(0.19), style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [skin, skin.opacity(0.96), skinShade.opacity(0.92)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: s(0.40), height: s(0.455))
                .offset(y: -s(0.03))
                .shadow(color: skinShadow.opacity(0.35), radius: s(0.02), x: 0, y: s(0.015))

            // Pelo frontal: volumen superior + flequillo lateral
            Ellipse()
                .fill(hair)
                .frame(width: s(0.48), height: s(0.27))
                .offset(y: -s(0.235))
            ArrianeFringeShape()
                .fill(
                    LinearGradient(
                        colors: [hair, hairShade],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: s(0.45), height: s(0.25))
                .offset(y: -s(0.165))
            Capsule()
                .fill(hairShine.opacity(0.55))
                .frame(width: s(0.17), height: s(0.035))
                .rotationEffect(.degrees(-18))
                .offset(x: -s(0.075), y: -s(0.245))
            // Mechones laterales que enmarcan la cara
            Capsule()
                .fill(hair)
                .frame(width: s(0.095), height: s(0.46))
                .rotationEffect(.degrees(5))
                .offset(x: -s(0.215), y: s(0.0))
            Capsule()
                .fill(hair)
                .frame(width: s(0.095), height: s(0.44))
                .rotationEffect(.degrees(-5))
                .offset(x: s(0.215), y: s(0.01))
            Capsule()
                .fill(hairShine.opacity(0.32))
                .frame(width: s(0.02), height: s(0.30))
                .rotationEffect(.degrees(5))
                .offset(x: -s(0.20), y: -s(0.02))
            Capsule()
                .fill(hairShine.opacity(0.26))
                .frame(width: s(0.02), height: s(0.26))
                .rotationEffect(.degrees(-5))
                .offset(x: s(0.20), y: 0)

            // Cejas
            Capsule()
                .fill(browColor)
                .frame(width: s(0.085), height: s(0.017))
                .rotationEffect(.degrees(-6))
                .offset(x: -s(0.093), y: -s(0.098) - (isAmused ? s(0.010) : 0))
            Capsule()
                .fill(browColor)
                .frame(width: s(0.085), height: s(0.017))
                .rotationEffect(.degrees(isPouting ? 16 : (isAmused ? 8 : 6)))
                .offset(
                    x: s(0.093),
                    y: -s(0.098) - (isPouting ? s(0.016) : (isAmused ? s(0.014) : 0))
                )

            // Ojos
            eye(offsetX: -s(0.092), gazeX: isPouting ? s(0.014) : 0, gazeY: isPouting ? -s(0.006) : 0)
            eye(offsetX: s(0.092), gazeX: isPouting ? s(0.014) : 0, gazeY: isPouting ? -s(0.006) : 0)

            // Nariz
            Capsule()
                .fill(skinShade.opacity(0.85))
                .frame(width: s(0.016), height: s(0.042))
                .rotationEffect(.degrees(8))
                .offset(x: s(0.008), y: s(0.022))
            Circle()
                .fill(skinShadow.opacity(0.45))
                .frame(width: s(0.010), height: s(0.008))
                .offset(x: s(0.022), y: s(0.038))

            // Mejillas
            Ellipse()
                .fill(palette.blush.color.opacity(isAmused ? 0.34 : 0.20))
                .frame(width: s(0.082), height: s(0.048))
                .offset(x: -s(0.13), y: s(0.042))
            Ellipse()
                .fill(palette.blush.color.opacity(isAmused ? 0.34 : 0.20))
                .frame(width: s(0.082), height: s(0.048))
                .offset(x: s(0.13), y: s(0.042))

            // Boca
            mouth

            // Lunares / detalle
            Circle()
                .fill(skinShadow.opacity(0.55))
                .frame(width: s(0.010), height: s(0.010))
                .offset(x: s(0.105), y: s(0.058))

            accessoryLayer

            // Luz ambiental superior
            Ellipse()
                .fill(Color.white.opacity(0.07))
                .frame(width: s(0.60), height: s(0.26))
                .offset(y: -s(0.40))
                .blur(radius: s(0.04))
        }
        .animation(.easeInOut(duration: 0.18), value: state)
    }

    private var hairShade: Color { palette.hairShade.color }

    @ViewBuilder
    private var accessoryLayer: some View {
        switch accessory {
        case .none:
            EmptyView()
        case .glasses:
            ZStack {
                RoundedRectangle(cornerRadius: s(0.018), style: .continuous)
                    .stroke(palette.metal.color.opacity(0.9), lineWidth: max(1.2, s(0.008)))
                    .frame(width: s(0.13), height: s(0.085))
                    .offset(x: -s(0.092), y: -s(0.048))
                RoundedRectangle(cornerRadius: s(0.018), style: .continuous)
                    .stroke(palette.metal.color.opacity(0.9), lineWidth: max(1.2, s(0.008)))
                    .frame(width: s(0.13), height: s(0.085))
                    .offset(x: s(0.092), y: -s(0.048))
                Capsule()
                    .fill(palette.metal.color.opacity(0.9))
                    .frame(width: s(0.06), height: max(1, s(0.007)))
                    .offset(y: -s(0.048))
            }
        case .headphones:
            ZStack {
                Circle()
                    .trim(from: 0.52, to: 0.98)
                    .stroke(palette.accent.color, style: StrokeStyle(lineWidth: max(2, s(0.014)), lineCap: .round))
                    .frame(width: s(0.46), height: s(0.46))
                    .offset(y: -s(0.10))
                RoundedRectangle(cornerRadius: s(0.025), style: .continuous)
                    .fill(palette.accent.color)
                    .frame(width: s(0.07), height: s(0.15))
                    .offset(x: -s(0.235), y: -s(0.035))
                RoundedRectangle(cornerRadius: s(0.025), style: .continuous)
                    .fill(palette.accent.color)
                    .frame(width: s(0.07), height: s(0.15))
                    .offset(x: s(0.235), y: -s(0.035))
            }
        case .scarf:
            RoundedRectangle(cornerRadius: s(0.03), style: .continuous)
                .fill(palette.accentSecondary.color.opacity(0.92))
                .frame(width: s(0.34), height: s(0.09))
                .offset(y: s(0.255))
                .rotationEffect(.degrees(-3))
        case .beanie:
            ZStack {
                RoundedRectangle(cornerRadius: s(0.10), style: .continuous)
                    .fill(palette.accent.color)
                    .frame(width: s(0.38), height: s(0.19))
                    .offset(y: -s(0.255))
                Capsule()
                    .fill(palette.accentSecondary.color.opacity(0.95))
                    .frame(width: s(0.40), height: s(0.065))
                    .offset(y: -s(0.195))
            }
        case .cap:
            ZStack {
                RoundedRectangle(cornerRadius: s(0.09), style: .continuous)
                    .fill(palette.accentSecondary.color)
                    .frame(width: s(0.38), height: s(0.15))
                    .offset(y: -s(0.265))
                Capsule()
                    .fill(palette.accentSecondary.color.opacity(0.88))
                    .frame(width: s(0.26), height: s(0.045))
                    .offset(x: s(0.10), y: -s(0.205))
                    .rotationEffect(.degrees(4))
            }
        case .earrings:
            ZStack {
                Circle()
                    .fill(palette.metal.color)
                    .frame(width: s(0.045), height: s(0.045))
                    .offset(x: -s(0.215), y: s(0.095))
                Circle()
                    .fill(palette.metal.color)
                    .frame(width: s(0.045), height: s(0.045))
                    .offset(x: s(0.215), y: s(0.095))
            }
        case .beret:
            ZStack {
                Ellipse()
                    .fill(palette.accent.color)
                    .frame(width: s(0.42), height: s(0.16))
                    .offset(y: -s(0.27))
                    .rotationEffect(.degrees(-9))
                Circle()
                    .fill(palette.accentSecondary.color)
                    .frame(width: s(0.04), height: s(0.04))
                    .offset(x: -s(0.04), y: -s(0.35))
            }
        }
    }

    private func eye(offsetX: CGFloat, gazeX: CGFloat, gazeY: CGFloat) -> some View {
        ZStack {
            // Sombra de párpado
            Ellipse()
                .fill(skinShadow.opacity(0.30))
                .frame(width: s(0.095), height: s(0.052))
                .offset(y: -s(0.008))
            // Blanco
            Ellipse()
                .fill(Color(red: 0.99, green: 0.97, blue: 0.95))
                .frame(width: s(0.080), height: s(0.050))
            // Iris
            Circle()
                .fill(
                    RadialGradient(
                        colors: [irisColor, Color(red: 0.16, green: 0.09, blue: 0.06)],
                        center: .center,
                        startRadius: 0,
                        endRadius: s(0.022)
                    )
                )
                .frame(width: s(0.038), height: s(0.038))
                .offset(x: gazeX, y: gazeY)
            // Pupila
            Circle()
                .fill(Color.black)
                .frame(width: s(0.019), height: s(0.019))
                .offset(x: gazeX, y: gazeY)
            // Brillo
            Circle()
                .fill(Color.white.opacity(0.92))
                .frame(width: s(0.011), height: s(0.011))
                .offset(x: gazeX - s(0.007), y: gazeY - s(0.008))
            // Línea de pestañas
            Capsule()
                .fill(browColor.opacity(0.9))
                .frame(width: s(0.082), height: s(0.010))
                .offset(y: -s(0.024))
        }
        .frame(width: s(0.10), height: s(0.07))
        .scaleEffect(x: 1, y: isBlinking ? 0.08 : 1, anchor: .center)
        .offset(x: offsetX, y: -s(0.048))
    }

    @ViewBuilder
    private var mouth: some View {
        if mouthOpen > 0.04 {
            ZStack {
                Ellipse()
                    .fill(lipColor)
                    .frame(width: s(0.070) + s(0.040) * mouthOpen, height: s(0.020) + s(0.085) * mouthOpen)
                Ellipse()
                    .fill(innerMouth)
                    .frame(width: s(0.042) + s(0.030) * mouthOpen, height: s(0.006) + s(0.058) * mouthOpen)
                    .offset(y: s(0.004))
                // Brillo del labio inferior
                Capsule()
                    .fill(Color.white.opacity(0.22))
                    .frame(width: s(0.030), height: s(0.008))
                    .offset(y: s(0.012) + s(0.060) * mouthOpen)
            }
            .offset(y: s(0.118))
            .animation(.easeOut(duration: 0.08), value: mouthOpen)
        } else {
            ArrianeSmileShape(curve: smileCurve)
                .stroke(lipColor, style: StrokeStyle(lineWidth: max(1.6, s(0.016)), lineCap: .round))
                .frame(width: s(0.105), height: s(0.040) + s(0.018) * (smileCurve - 0.75))
                .offset(y: s(0.115))
                .animation(.easeInOut(duration: 0.18), value: smileCurve)
        }
    }
}

/// Flequillo lateral estilizado.
private struct ArrianeFringeShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: w * 0.02, y: h * 0.95))
        path.addCurve(
            to: CGPoint(x: w * 0.10, y: h * 0.20),
            control1: CGPoint(x: w * 0.0, y: h * 0.62),
            control2: CGPoint(x: w * 0.03, y: h * 0.38)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.92, y: h * 0.12),
            control1: CGPoint(x: w * 0.36, y: h * -0.08),
            control2: CGPoint(x: w * 0.72, y: h * -0.06)
        )
        path.addCurve(
            to: CGPoint(x: w * 1.0, y: h * 0.80),
            control1: CGPoint(x: w * 0.99, y: h * 0.28),
            control2: CGPoint(x: w * 1.0, y: h * 0.55)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.58, y: h * 0.42),
            control1: CGPoint(x: w * 0.86, y: h * 0.58),
            control2: CGPoint(x: w * 0.74, y: h * 0.44)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.16, y: h * 1.02),
            control1: CGPoint(x: w * 0.42, y: h * 0.56),
            control2: CGPoint(x: w * 0.30, y: h * 0.86)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.02, y: h * 0.95),
            control1: CGPoint(x: w * 0.10, y: h * 1.03),
            control2: CGPoint(x: w * 0.05, y: h * 1.0)
        )
        path.closeSubpath()
        return path
    }
}

/// Sonrisa de Arriane (curva que se acentúa según el estado).
private struct ArrianeSmileShape: Shape {
    var curve: CGFloat

    var animatableData: CGFloat {
        get { curve }
        set { curve = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: 0, y: h * 0.28))
        path.addQuadCurve(
            to: CGPoint(x: w, y: h * 0.28),
            control: CGPoint(x: w * 0.5, y: h * (0.35 + curve * 0.55))
        )
        return path
    }
}

#Preview {
    ZStack {
        StudioUI.sheetBackground.ignoresSafeArea()
        HStack(spacing: 8) {
            ArrianeAvatarView(state: .listening, audioLevel: 0, inputLevel: 0.5, size: 150)
            ArrianeAvatarView(state: .speaking, audioLevel: 0.7, inputLevel: 0, size: 150, palette: .xiomara, accessory: .headphones, accessibilityName: "Xiomara")
        }
    }
}
