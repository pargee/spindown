import SwiftUI

// MARK: - Theme Palette

struct ThemePalette: Sendable {
    // Crown/accent
    let accentPrimary: Color
    let accentSecondary: Color
    let accentDim: Color
    let accentBorder: Color
    let accentGlow: Color

    // Backgrounds
    let bgPage: Color
    let bgSurface: Color
    let bgSurfaceRaised: Color
    let bgSurfaceHover: Color

    // Mana
    let manaWhite: Color
    let manaBlue: Color
    let manaBlack: Color
    let manaRed: Color
    let manaGreen: Color

    // Mana life text colors (per-theme tints for life totals)
    let manaLifeWhite: Color
    let manaLifeBlue: Color
    let manaLifeBlack: Color
    let manaLifeRed: Color
    let manaLifeGreen: Color
}

// MARK: - Mana Color

enum ManaColor: Int, CaseIterable, Sendable {
    case white = 0, blue, black, red, green

    static func forSeat(_ index: Int) -> ManaColor {
        let allCases = ManaColor.allCases
        return allCases[index % allCases.count]
    }

    @MainActor var color: Color {
        let p = ThemeManager.shared.palette
        switch self {
        case .white: return p.manaWhite
        case .blue: return p.manaBlue
        case .black: return p.manaBlack
        case .red: return p.manaRed
        case .green: return p.manaGreen
        }
    }

    @MainActor var bgColor: Color { color.opacity(0.08) }
    @MainActor var borderColor: Color { color.opacity(0.20) }

    @MainActor var lifeColor: Color {
        let p = ThemeManager.shared.palette
        switch self {
        case .white: return p.manaLifeWhite
        case .blue: return p.manaLifeBlue
        case .black: return p.manaLifeBlack
        case .red: return p.manaLifeRed
        case .green: return p.manaLifeGreen
        }
    }
}

// MARK: - App Theme

enum AppTheme: String, CaseIterable, Codable, Sendable {
    case voidCrown
    case chromaticRegal
    case frostSovereign
    case emberCrown
    case twilightArcane
    case verdantThrone

    var displayName: String {
        switch self {
        case .voidCrown: return "Void Crown"
        case .chromaticRegal: return "Chromatic Regal"
        case .frostSovereign: return "Frost Sovereign"
        case .emberCrown: return "Ember Crown"
        case .twilightArcane: return "Twilight Arcane"
        case .verdantThrone: return "Verdant Throne"
        }
    }

    var palette: ThemePalette {
        switch self {
        case .voidCrown:
            return ThemePalette(
                accentPrimary: Color(hex: "D0D8E8"),
                accentSecondary: Color(hex: "A0A8C0"),
                accentDim: Color(hex: "606880"),
                accentBorder: Color(hex: "D0D8E8").opacity(0.4),
                accentGlow: Color(hex: "D0D8E8").opacity(0.15),
                bgPage: Color(hex: "040408"),
                bgSurface: Color(hex: "0C0C14"),
                bgSurfaceRaised: Color(hex: "14141E"),
                bgSurfaceHover: Color(hex: "1C1C28"),
                manaWhite: Color(hex: "F0E8FF"),
                manaBlue: Color(hex: "4488DD"),
                manaBlack: Color(hex: "9944CC"),
                manaRed: Color(hex: "FF5544"),
                manaGreen: Color(hex: "44BB66"),
                manaLifeWhite: Color(hex: "E4DCF0"),
                manaLifeBlue: Color(hex: "5498ED"),
                manaLifeBlack: Color(hex: "A954DC"),
                manaLifeRed: Color(hex: "FF6654"),
                manaLifeGreen: Color(hex: "44BB66")
            )
        case .chromaticRegal:
            return ThemePalette(
                accentPrimary: Color(hex: "D4AF37"),
                accentSecondary: Color(hex: "B8962E"),
                accentDim: Color(hex: "7A6420"),
                accentBorder: Color(hex: "D4AF37").opacity(0.4),
                accentGlow: Color(hex: "D4AF37").opacity(0.15),
                bgPage: Color(hex: "080808"),
                bgSurface: Color(hex: "121212"),
                bgSurfaceRaised: Color(hex: "1A1A1A"),
                bgSurfaceHover: Color(hex: "222222"),
                manaWhite: Color(hex: "F5F0E0"),
                manaBlue: Color(hex: "3B82F6"),
                manaBlack: Color(hex: "6B21A8"),
                manaRed: Color(hex: "DC2626"),
                manaGreen: Color(hex: "16A34A"),
                manaLifeWhite: Color(hex: "F5F0E0"),
                manaLifeBlue: Color(hex: "5B9CF6"),
                manaLifeBlack: Color(hex: "9B51D8"),
                manaLifeRed: Color(hex: "EC4646"),
                manaLifeGreen: Color(hex: "36C46A")
            )
        case .frostSovereign:
            return ThemePalette(
                accentPrimary: Color(hex: "B8C4D0"),
                accentSecondary: Color(hex: "8A98A8"),
                accentDim: Color(hex: "5A6878"),
                accentBorder: Color(hex: "B8C4D0").opacity(0.4),
                accentGlow: Color(hex: "B8C4D0").opacity(0.15),
                bgPage: Color(hex: "050810"),
                bgSurface: Color(hex: "0A0E18"),
                bgSurfaceRaised: Color(hex: "101620"),
                bgSurfaceHover: Color(hex: "161E2A"),
                manaWhite: Color(hex: "E8EBF0"),
                manaBlue: Color(hex: "6BB3F0"),
                manaBlack: Color(hex: "7B6B99"),
                manaRed: Color(hex: "C94444"),
                manaGreen: Color(hex: "5CAA7A"),
                manaLifeWhite: Color(hex: "E8EBF0"),
                manaLifeBlue: Color(hex: "8BC3F0"),
                manaLifeBlack: Color(hex: "9B8BB9"),
                manaLifeRed: Color(hex: "D96464"),
                manaLifeGreen: Color(hex: "7CCA9A")
            )
        case .emberCrown:
            return ThemePalette(
                accentPrimary: Color(hex: "C87533"),
                accentSecondary: Color(hex: "A86028"),
                accentDim: Color(hex: "6B3D1A"),
                accentBorder: Color(hex: "C87533").opacity(0.4),
                accentGlow: Color(hex: "C87533").opacity(0.15),
                bgPage: Color(hex: "0A0705"),
                bgSurface: Color(hex: "140E0A"),
                bgSurfaceRaised: Color(hex: "1E1510"),
                bgSurfaceHover: Color(hex: "281C16"),
                manaWhite: Color(hex: "F5E6C8"),
                manaBlue: Color(hex: "3A8B9E"),
                manaBlack: Color(hex: "6B4D8A"),
                manaRed: Color(hex: "E86B30"),
                manaGreen: Color(hex: "5B8C3D"),
                manaLifeWhite: Color(hex: "F5E6C8"),
                manaLifeBlue: Color(hex: "5AABBF"),
                manaLifeBlack: Color(hex: "8B6DAA"),
                manaLifeRed: Color(hex: "F88B50"),
                manaLifeGreen: Color(hex: "7BAC5D")
            )
        case .twilightArcane:
            return ThemePalette(
                accentPrimary: Color(hex: "C07878"),
                accentSecondary: Color(hex: "9A5E5E"),
                accentDim: Color(hex: "6A4040"),
                accentBorder: Color(hex: "C07878").opacity(0.4),
                accentGlow: Color(hex: "C07878").opacity(0.15),
                bgPage: Color(hex: "08060C"),
                bgSurface: Color(hex: "100E16"),
                bgSurfaceRaised: Color(hex: "181420"),
                bgSurfaceHover: Color(hex: "201C2A"),
                manaWhite: Color(hex: "E8D8E8"),
                manaBlue: Color(hex: "6B5CB8"),
                manaBlack: Color(hex: "3A3A5C"),
                manaRed: Color(hex: "D45B8A"),
                manaGreen: Color(hex: "6BA67A"),
                manaLifeWhite: Color(hex: "E8D8E8"),
                manaLifeBlue: Color(hex: "8B7CD8"),
                manaLifeBlack: Color(hex: "5A5A7C"),
                manaLifeRed: Color(hex: "E47BAA"),
                manaLifeGreen: Color(hex: "8BC69A")
            )
        case .verdantThrone:
            return ThemePalette(
                accentPrimary: Color(hex: "8B7A3A"),
                accentSecondary: Color(hex: "6E6030"),
                accentDim: Color(hex: "4A4020"),
                accentBorder: Color(hex: "8B7A3A").opacity(0.4),
                accentGlow: Color(hex: "8B7A3A").opacity(0.15),
                bgPage: Color(hex: "050806"),
                bgSurface: Color(hex: "0C100E"),
                bgSurfaceRaised: Color(hex: "141A16"),
                bgSurfaceHover: Color(hex: "1C221E"),
                manaWhite: Color(hex: "E8E0CC"),
                manaBlue: Color(hex: "4A7B99"),
                manaBlack: Color(hex: "5C5066"),
                manaRed: Color(hex: "B85A3A"),
                manaGreen: Color(hex: "3DAA55"),
                manaLifeWhite: Color(hex: "E8E0CC"),
                manaLifeBlue: Color(hex: "6A9BB9"),
                manaLifeBlack: Color(hex: "7C7086"),
                manaLifeRed: Color(hex: "D87A5A"),
                manaLifeGreen: Color(hex: "5DCA75")
            )
        }
    }
}

// MARK: - Theme Manager

@Observable @MainActor
final class ThemeManager {
    static let shared = ThemeManager()

    var currentTheme: AppTheme {
        didSet {
            UserDefaults.standard.set(currentTheme.rawValue, forKey: "app_theme")
        }
    }

    var palette: ThemePalette { currentTheme.palette }

    private init() {
        if let saved = UserDefaults.standard.string(forKey: "app_theme"),
           let theme = AppTheme(rawValue: saved) {
            currentTheme = theme
        } else {
            currentTheme = .voidCrown
        }
    }
}
