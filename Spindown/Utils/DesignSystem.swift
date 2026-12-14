import SwiftUI

// MARK: - Colors
extension Color {
    // Zinc palette (dark theme base)
    static let zinc50 = Color(hex: "FAFAFA")
    static let zinc100 = Color(hex: "F4F4F5")
    static let zinc200 = Color(hex: "E4E4E7")
    static let zinc300 = Color(hex: "D4D4D8")
    static let zinc400 = Color(hex: "A1A1AA")
    static let zinc500 = Color(hex: "71717A")
    static let zinc600 = Color(hex: "52525B")
    static let zinc700 = Color(hex: "3F3F46")
    static let zinc800 = Color(hex: "27272A")
    static let zinc900 = Color(hex: "18181B")
    static let zinc950 = Color(hex: "09090B")
}

// MARK: - Semantic Colors (Theme-driven)
extension Color {
    // Backgrounds — driven by theme
    @MainActor static var appBackground: Color { ThemeManager.shared.palette.bgPage }
    @MainActor static var surfaceBackground: Color { ThemeManager.shared.palette.bgSurface }
    @MainActor static var cardBackground: Color { ThemeManager.shared.palette.bgSurfaceRaised }
    @MainActor static var cardBackgroundElevated: Color { ThemeManager.shared.palette.bgSurfaceHover }

    // Text — zinc-based (consistent across themes)
    static let textPrimary = Color.zinc50
    static let textSecondary = Color.zinc400
    static let textMuted = Color.zinc500

    // Borders — accent-tinted (theme-driven)
    @MainActor static var borderDefault: Color { ThemeManager.shared.palette.accentPrimary.opacity(0.20) }
    @MainActor static var borderSubtle: Color { ThemeManager.shared.palette.accentPrimary.opacity(0.10) }
    @MainActor static var borderHighlight: Color { ThemeManager.shared.palette.accentPrimary.opacity(0.35) }

    // Accent — driven by theme
    @MainActor static var monarchColor: Color { ThemeManager.shared.palette.accentPrimary }
    @MainActor static var accentBorder: Color { ThemeManager.shared.palette.accentBorder }
    @MainActor static var accentGlow: Color { ThemeManager.shared.palette.accentGlow }

    // Game state — static (not theme-varying)
    static let lifePositive = Color.green
    static let lifeNegative = Color.red
    static let poisonColor = Color(hex: "22C55E") // green-500
    static let poisonLethal = Color(hex: "EF4444") // red-500
    static let commanderDamage = Color(hex: "F97316") // orange-500
    static let commanderLethal = Color(hex: "EF4444") // red-500
    static let initiativeColor = Color(hex: "A855F7") // purple-500

    // Team colors
    static let teamA = Color(hex: "3B82F6") // blue-500
    static let teamB = Color(hex: "EF4444") // red-500

    // Status
    static let statusWaiting = Color(hex: "F59E0B") // amber-500
    static let statusActive = Color(hex: "22C55E") // green-500
    static let statusEnded = Color.zinc500
}

// MARK: - Design Tokens
enum DS {
    // Corner radii
    static let radiusSmall: CGFloat = 6
    static let radiusMedium: CGFloat = 12
    static let radiusLarge: CGFloat = 16
    static let radiusXL: CGFloat = 20

    // Spacing
    static let spacingXS: CGFloat = 4
    static let spacingS: CGFloat = 8
    static let spacingM: CGFloat = 12
    static let spacingL: CGFloat = 16
    static let spacingXL: CGFloat = 20
    static let spacingXXL: CGFloat = 24
    static let spacing3XL: CGFloat = 32

    // Font sizes
    static let fontCaption: CGFloat = 11
    static let fontSmall: CGFloat = 13
    static let fontBody: CGFloat = 15
    static let fontTitle3: CGFloat = 17
    static let fontTitle2: CGFloat = 22
    static let fontTitle1: CGFloat = 28
    static let fontLargeTitle: CGFloat = 34
    static let fontLifeTotal: CGFloat = 48
    static let fontLifeTotalCompact: CGFloat = 36

    // Serif display font (Playfair Display)
    static func fontDisplaySerif(size: CGFloat) -> Font {
        .custom("PlayfairDisplay-Regular", size: size)
    }
    static func fontDisplaySerifBold(size: CGFloat) -> Font {
        .custom("PlayfairDisplay-Bold", size: size)
    }
}

// MARK: - Card Style
struct CardStyle: ViewModifier {
    var elevated: Bool = false

    func body(content: Content) -> some View {
        content
            .background(elevated ? Color.cardBackgroundElevated : Color.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusMedium)
                    .strokeBorder(Color.borderDefault, lineWidth: 1)
            )
    }
}

extension View {
    func cardStyle(elevated: Bool = false) -> some View {
        modifier(CardStyle(elevated: elevated))
    }
}

// MARK: - Pulse Animation Modifier
struct PulseModifier: ViewModifier {
    let isPositive: Bool
    @State private var isPulsing = false

    func body(content: Content) -> some View {
        content
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusMedium)
                    .fill(isPositive ? Color.lifePositive : Color.lifeNegative)
                    .opacity(isPulsing ? 0.15 : 0)
            )
    }

    func trigger() {
        withAnimation(.easeOut(duration: 0.3)) {
            isPulsing = true
        }
        withAnimation(.easeIn(duration: 0.3).delay(0.3)) {
            isPulsing = false
        }
    }
}
