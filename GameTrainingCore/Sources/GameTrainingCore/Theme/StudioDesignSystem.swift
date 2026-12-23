import SwiftUI

/// Sistema de Diseño extraído directamente de Live Director AI
/// Monocromático: Contenedores Black Pro + Iconos/Textos Blancos + Acentos Dinámicos
public enum StudioUI {
    // MARK: - Fondos y Contenedores
    public static let sheetBackground = Color(red: 0.05, green: 0.05, blue: 0.07)
    public static let cardSurface = Color.black.opacity(0.55)
    public static let elevatedBlackContainer = Color.black.opacity(0.78)
    public static let controlBlackContainer = Color.black.opacity(0.68)
    public static let chipInactiveContainer = Color.black.opacity(0.42)
    public static let chipSelectedContainer = Color.black.opacity(0.92)
    
    // MARK: - Botón Activo / Indicador
    public static let topButtonActiveWhiteContainer = Color.white.opacity(0.28)
    
    // MARK: - Textos e Iconos
    public static let primaryWhite = Color.white
    public static let secondaryWhite = Color(white: 0.75)
    public static let mutedWhite = Color(white: 0.52)
    
    // MARK: - Bordes y Trazos
    public static let subtleBorder = Color.white.opacity(0.14)
    public static let buttonBorder = Color.white.opacity(0.24)
    public static let selectedBorder = Color.white.opacity(0.85)
    
    // MARK: - Acentos Semánticos (blanco + estados puntuales)
    /// Acento activo / neutral. En el rediseño monocromático estilo Live Director,
    /// los estados activos y el énfasis se resuelven en gama blanca, no en colores.
    public static let accentCyan = Color(white: 0.92)
    public static let successGreen = Color(red: 0.20, green: 0.78, blue: 0.45)
    public static let recordRed = Color(red: 1.0, green: 0.33, blue: 0.33)
    public static let amberGold = Color(red: 1.0, green: 0.76, blue: 0.30)

    // MARK: - Gradiente azul de marca (acento puntual para anillos, notas y bordes)
    /// Azul app en tres pasos (cian → azul eléctrico → azul profundo) para
    /// contraste sobre los contenedores negros sin convertir toda la UI en color.
    public static let brandBlueLight = Color(red: 0.22, green: 0.80, blue: 1.0)
    public static let brandBlue = Color(red: 0.16, green: 0.50, blue: 1.0)
    public static let brandBlueDeep = Color(red: 0.36, green: 0.34, blue: 0.98)
    public static let brandBlueColors: [Color] = [
        StudioUI.brandBlueLight,
        StudioUI.brandBlue,
        StudioUI.brandBlueDeep
    ]
    public static let brandBlueGradient = LinearGradient(
        colors: StudioUI.brandBlueColors,
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    public static let brandBlueHorizontalGradient = LinearGradient(
        colors: StudioUI.brandBlueColors,
        startPoint: .leading,
        endPoint: .trailing
    )
    public static let brandBlueAngularGradient = AngularGradient(
        colors: [
            StudioUI.brandBlueLight,
            StudioUI.brandBlue,
            StudioUI.brandBlueDeep,
            StudioUI.brandBlueLight
        ],
        center: .center
    )

    // MARK: - Acentos Arriane (Conversación) → neutralizados al estándar
    public static let arrianeRose = Color.white
    public static let arrianeCoral = Color(white: 0.82)
    public static let arrianeViolet = Color(white: 0.68)
    public static let arrianeSoftRed = Color(red: 1.0, green: 0.42, blue: 0.44)
    public static let arrianeGradient = LinearGradient(
        colors: [
            Color.white,
            Color(white: 0.72)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // MARK: - Acción protagonista (botón primario): blanco sobre negro, letra negra
    public static let primaryButtonBackground = Color.white
    public static let primaryButtonForeground = Color.black

    // MARK: - Fondo del drawer lateral
    public static let drawerBackground = Color(red: 0.075, green: 0.075, blue: 0.095)
}

/// Botón circular estándar de la barra superior estilo Live Director
public struct StudioTopBarCircleButton: View {
    public let systemImage: String
    public var isActive: Bool = false
    public var size: CGFloat = 34
    public var iconSize: CGFloat = 14
    public let action: () -> Void
    
    public init(
        systemImage: String,
        isActive: Bool = false,
        size: CGFloat = 34,
        iconSize: CGFloat = 14,
        action: @escaping () -> Void
    ) {
        self.systemImage = systemImage
        self.isActive = isActive
        self.size = size
        self.iconSize = iconSize
        self.action = action
    }
    
    public var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: iconSize, weight: .bold))
                .foregroundColor(StudioUI.primaryWhite)
                .frame(width: size, height: size)
                .background(
                    Circle()
                        .fill(isActive ? StudioUI.topButtonActiveWhiteContainer : StudioUI.controlBlackContainer)
                )
                .overlay(
                    Circle()
                        .stroke(isActive ? Color.white.opacity(0.65) : StudioUI.subtleBorder, lineWidth: isActive ? 1.2 : 0.8)
                )
        }
        .buttonStyle(.plain)
    }
}

/// Chip selector con estética de consola de Live Director
public struct StudioChip: View {
    public let title: String
    public var icon: String? = nil
    public let isSelected: Bool
    public let action: () -> Void
    
    public init(title: String, icon: String? = nil, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.isSelected = isSelected
        self.action = action
    }
    
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 12, weight: isSelected ? .bold : .medium))
            }
            .foregroundColor(isSelected ? StudioUI.primaryWhite : StudioUI.secondaryWhite)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(isSelected ? StudioUI.chipSelectedContainer : StudioUI.chipInactiveContainer)
            )
            .overlay(
                Capsule()
                    .stroke(isSelected ? StudioUI.selectedBorder : StudioUI.subtleBorder, lineWidth: isSelected ? 1.0 : 0.6)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Color Hex Initializer
extension Color {
    public init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 255, 255, 255)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
