import SwiftUI

/// Fondo animado de ondas fluidas para la card de Arriane en la llamada en vivo.
///
/// Refleja el estado de la conversación: ondas cian cuando el micrófono está
/// encendido escuchando al usuario, rosas cuando Arriane habla, violetas cuando
/// piensa y un reposo muy suave el resto del tiempo. La energía de las ondas
/// acompaña el nivel de audio para que se note que está "encendido" en vivo.
struct ArrianeListeningWaves: View {
    enum Mode: Equatable {
        case listening
        case speaking
        case thinking
        case idle
    }

    let mode: Mode
    let level: Float

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(mode: Mode, level: Float) {
        self.mode = mode
        self.level = level
    }

    private var palette: (primary: Color, secondary: Color) {
        switch mode {
        case .listening:
            return (StudioUI.accentCyan, Color(red: 0.20, green: 0.52, blue: 1.0))
        case .speaking:
            return (StudioUI.arrianeRose, StudioUI.arrianeViolet)
        case .thinking:
            return (StudioUI.arrianeViolet, Color(red: 0.36, green: 0.40, blue: 0.98))
        case .idle:
            return (StudioUI.arrianeRose.opacity(0.55), StudioUI.arrianeViolet.opacity(0.55))
        }
    }

    private var energy: Double {
        let clampedLevel = Double(min(max(level, 0), 1))
        switch mode {
        case .listening:
            // Aunque no llegue audio todavía, las ondas respiran para mostrar que
            // el micrófono está activo.
            return 0.42 + clampedLevel * 0.58
        case .speaking:
            return 0.50 + clampedLevel * 0.50
        case .thinking:
            return 0.30
        case .idle:
            return 0.16
        }
    }

    var body: some View {
        let palette = palette
        let energy = energy
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                draw(
                    in: &context,
                    size: size,
                    time: reduceMotion ? 0.8 : time,
                    palette: palette,
                    energy: energy
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(
        in context: inout GraphicsContext,
        size: CGSize,
        time: Double,
        palette: (primary: Color, secondary: Color),
        energy: Double
    ) {
        let w = size.width
        let h = size.height
        guard w > 1, h > 1 else { return }

        // Resplandor ambiental que respira y se desplaza lentamente por la card.
        let glowBreath = 0.5 + 0.5 * sin(time * 1.25)
        let glowCenter = CGPoint(
            x: w * CGFloat(0.18 + 0.07 * sin(time * 0.55)),
            y: h * CGFloat(0.42 + 0.10 * cos(time * 0.70))
        )
        let glowRadius = max(w * 0.36, h * 1.10)
        let glowRect = CGRect(
            x: glowCenter.x - glowRadius,
            y: glowCenter.y - glowRadius,
            width: glowRadius * 2,
            height: glowRadius * 2
        )
        context.fill(
            Path(ellipseIn: glowRect),
            with: .radialGradient(
                Gradient(colors: [
                    palette.primary.opacity((0.12 + 0.16 * energy) * (0.75 + 0.25 * glowBreath)),
                    palette.secondary.opacity(0.06),
                    Color.clear
                ]),
                center: glowCenter,
                startRadius: 0,
                endRadius: glowRadius
            )
        )

        // Ondas rellenas tipo líquido, en varias capas con velocidades distintas.
        let fillLayers: [(base: CGFloat, amplitude: CGFloat, wavelength: CGFloat, phase: Double, speed: Double, alpha: Double)] = [
            (h * 0.66, h * (0.11 + CGFloat(energy) * 0.16), w * 0.95, 0.0, 1.10, 0.17),
            (h * 0.78, h * (0.13 + CGFloat(energy) * 0.18), w * 0.72, 1.7, 1.35, 0.21),
            (h * 0.90, h * (0.10 + CGFloat(energy) * 0.14), w * 0.58, 3.1, -0.95, 0.25)
        ]
        for layer in fillLayers {
            var path = waveLine(
                width: w,
                baseY: layer.base,
                amplitude: layer.amplitude,
                wavelength: layer.wavelength,
                phase: layer.phase,
                time: time,
                speed: layer.speed
            )
            path.addLine(to: CGPoint(x: w, y: h))
            path.addLine(to: CGPoint(x: 0, y: h))
            path.closeSubpath()
            context.fill(
                path,
                with: .linearGradient(
                    Gradient(colors: [
                        palette.primary.opacity(layer.alpha * (0.55 + 0.45 * energy)),
                        palette.secondary.opacity(layer.alpha * 0.55),
                        Color.clear
                    ]),
                    startPoint: CGPoint(x: 0, y: layer.base - layer.amplitude),
                    endPoint: CGPoint(x: 0, y: h)
                )
            )
        }

        // Líneas de onda nítidas que flotan sobre el relleno.
        let strokeLayers: [(base: CGFloat, amplitude: CGFloat, wavelength: CGFloat, phase: Double, speed: Double, alpha: Double)] = [
            (h * 0.40, h * (0.07 + CGFloat(energy) * 0.12), w * 1.15, 0.9, 1.55, 0.38),
            (h * 0.56, h * (0.06 + CGFloat(energy) * 0.10), w * 0.82, 2.6, -1.25, 0.30),
            (h * 0.72, h * (0.08 + CGFloat(energy) * 0.12), w * 0.64, 4.2, 1.05, 0.24)
        ]
        for line in strokeLayers {
            let path = waveLine(
                width: w,
                baseY: line.base,
                amplitude: line.amplitude,
                wavelength: line.wavelength,
                phase: line.phase,
                time: time,
                speed: line.speed
            )
            context.stroke(
                path,
                with: .linearGradient(
                    Gradient(colors: [
                        Color.clear,
                        palette.primary.opacity(line.alpha * (0.6 + 0.4 * energy)),
                        palette.secondary.opacity(line.alpha * 0.7),
                        Color.clear
                    ]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: w, y: 0)
                ),
                lineWidth: 1.1
            )
        }

        // Puntos de luz que flotan con el movimiento.
        let dotCount = 5
        for index in 0..<dotCount {
            let fraction = Double(index) / Double(max(dotCount - 1, 1))
            let cycle = time * (0.35 + 0.12 * Double(index % 3)) + fraction * 6.28
            let x = w * CGFloat((fraction + 0.10 * sin(cycle)) * 0.96 + 0.02)
            let y = h * CGFloat(0.30 + 0.36 * fraction + 0.14 * cos(cycle * 1.3))
            let radius = CGFloat(1.2 + 0.9 * abs(sin(cycle * 1.7)))
            let alpha = (mode == .idle ? 0.12 : 0.28) * (0.55 + 0.45 * energy)
            context.fill(
                Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                with: .color(palette.primary.opacity(alpha))
            )
        }
    }

    private func waveLine(
        width: CGFloat,
        baseY: CGFloat,
        amplitude: CGFloat,
        wavelength: CGFloat,
        phase: Double,
        time: Double,
        speed: Double
    ) -> Path {
        var path = Path()
        let step: CGFloat = 4
        let t = phase + time * speed
        let clampedWavelength = max(wavelength, 1)
        var x: CGFloat = -step
        var first = true
        while x <= width + step {
            let angle = Double(x / clampedWavelength) * .pi * 2
            let y = baseY
                + CGFloat(sin(angle + t)) * amplitude
                + CGFloat(sin(angle * 0.5 + t * 0.62)) * amplitude * 0.42
                + CGFloat(cos(angle * 1.35 - t * 0.85)) * amplitude * 0.18
            let point = CGPoint(x: x, y: y)
            if first {
                path.move(to: point)
                first = false
            } else {
                path.addLine(to: point)
            }
            x += step
        }
        return path
    }
}
