import Foundation

// MARK: - FormatId

enum FormatId: String, CaseIterable, Identifiable, Codable {
    case commander
    case pauperCommander = "pauper-commander"
    case standard
    case modern
    case pioneer
    case legacy
    case vintage
    case pauper
    case oathbreaker
    case brawl
    case twoHeadedGiant = "two-headed-giant"
    case twoHeadedGiantEdh = "two-headed-giant-edh"
    case custom

    var id: String { rawValue }
}

// MARK: - GameFormat

struct GameFormat: Identifiable {
    let id: FormatId
    let name: String
    let shortName: String
    let defaultLife: Int
    let hasCommanderDamage: Bool
    let hasPoison: Bool
    let isTeamBased: Bool
    let teamSize: Int?       // nil = not team-based, 2 = pairs
    let defaultPlayerCount: Int
    let maxPlayers: Int
    let description: String
}

// MARK: - Format Definitions

let FORMATS: [FormatId: GameFormat] = [
    .commander: GameFormat(
        id: .commander,
        name: "Commander (EDH)",
        shortName: "EDH",
        defaultLife: 40,
        hasCommanderDamage: true,
        hasPoison: true,
        isTeamBased: false,
        teamSize: nil,
        defaultPlayerCount: 4,
        maxPlayers: 6,
        description: "The most popular multiplayer format"
    ),
    .pauperCommander: GameFormat(
        id: .pauperCommander,
        name: "Pauper Commander (PDH)",
        shortName: "PDH",
        defaultLife: 40,
        hasCommanderDamage: true,
        hasPoison: true,
        isTeamBased: false,
        teamSize: nil,
        defaultPlayerCount: 4,
        maxPlayers: 6,
        description: "Commander with uncommon commanders and common cards"
    ),
    .standard: GameFormat(
        id: .standard,
        name: "Standard",
        shortName: "STD",
        defaultLife: 20,
        hasCommanderDamage: false,
        hasPoison: true,
        isTeamBased: false,
        teamSize: nil,
        defaultPlayerCount: 2,
        maxPlayers: 2,
        description: "Rotating format with recent sets"
    ),
    .modern: GameFormat(
        id: .modern,
        name: "Modern",
        shortName: "MOD",
        defaultLife: 20,
        hasCommanderDamage: false,
        hasPoison: true,
        isTeamBased: false,
        teamSize: nil,
        defaultPlayerCount: 2,
        maxPlayers: 2,
        description: "Non-rotating format from 8th Edition forward"
    ),
    .pioneer: GameFormat(
        id: .pioneer,
        name: "Pioneer",
        shortName: "PIO",
        defaultLife: 20,
        hasCommanderDamage: false,
        hasPoison: true,
        isTeamBased: false,
        teamSize: nil,
        defaultPlayerCount: 2,
        maxPlayers: 2,
        description: "Non-rotating format from Return to Ravnica forward"
    ),
    .legacy: GameFormat(
        id: .legacy,
        name: "Legacy",
        shortName: "LEG",
        defaultLife: 20,
        hasCommanderDamage: false,
        hasPoison: true,
        isTeamBased: false,
        teamSize: nil,
        defaultPlayerCount: 2,
        maxPlayers: 2,
        description: "Eternal format with a ban list"
    ),
    .vintage: GameFormat(
        id: .vintage,
        name: "Vintage",
        shortName: "VIN",
        defaultLife: 20,
        hasCommanderDamage: false,
        hasPoison: true,
        isTeamBased: false,
        teamSize: nil,
        defaultPlayerCount: 2,
        maxPlayers: 2,
        description: "Eternal format with restricted list"
    ),
    .pauper: GameFormat(
        id: .pauper,
        name: "Pauper",
        shortName: "PAU",
        defaultLife: 20,
        hasCommanderDamage: false,
        hasPoison: true,
        isTeamBased: false,
        teamSize: nil,
        defaultPlayerCount: 2,
        maxPlayers: 2,
        description: "Commons only"
    ),
    .oathbreaker: GameFormat(
        id: .oathbreaker,
        name: "Oathbreaker",
        shortName: "OAT",
        defaultLife: 20,
        hasCommanderDamage: true,
        hasPoison: true,
        isTeamBased: false,
        teamSize: nil,
        defaultPlayerCount: 4,
        maxPlayers: 6,
        description: "Planeswalker as commander with signature spell"
    ),
    .brawl: GameFormat(
        id: .brawl,
        name: "Brawl",
        shortName: "BRL",
        defaultLife: 25,
        hasCommanderDamage: true,
        hasPoison: true,
        isTeamBased: false,
        teamSize: nil,
        defaultPlayerCount: 4,
        maxPlayers: 6,
        description: "Standard-legal commander variant"
    ),
    .twoHeadedGiant: GameFormat(
        id: .twoHeadedGiant,
        name: "Two-Headed Giant",
        shortName: "2HG",
        defaultLife: 30,
        hasCommanderDamage: false,
        hasPoison: true,  // 15 poison for the team
        isTeamBased: true,
        teamSize: 2,
        defaultPlayerCount: 4,
        maxPlayers: 4,
        description: "Teams of 2 share life total"
    ),
    .twoHeadedGiantEdh: GameFormat(
        id: .twoHeadedGiantEdh,
        name: "Two-Headed Giant EDH",
        shortName: "2HG-EDH",
        defaultLife: 60,
        hasCommanderDamage: true,
        hasPoison: true,
        isTeamBased: true,
        teamSize: 2,
        defaultPlayerCount: 4,
        maxPlayers: 4,
        description: "Commander in teams of 2"
    ),
    .custom: GameFormat(
        id: .custom,
        name: "Custom",
        shortName: "CUST",
        defaultLife: 20,
        hasCommanderDamage: false,
        hasPoison: true,
        isTeamBased: false,
        teamSize: nil,
        defaultPlayerCount: 2,
        maxPlayers: 8,
        description: "Define your own rules"
    ),
]

// MARK: - Ordered Format List

let FORMAT_LIST: [GameFormat] = [
    FORMATS[.commander]!,
    FORMATS[.pauperCommander]!,
    FORMATS[.standard]!,
    FORMATS[.modern]!,
    FORMATS[.pioneer]!,
    FORMATS[.legacy]!,
    FORMATS[.vintage]!,
    FORMATS[.pauper]!,
    FORMATS[.oathbreaker]!,
    FORMATS[.brawl]!,
    FORMATS[.twoHeadedGiant]!,
    FORMATS[.twoHeadedGiantEdh]!,
    FORMATS[.custom]!,
]

// MARK: - Helpers

/// Get a format by its ID.
func getFormat(_ id: FormatId) -> GameFormat {
    FORMATS[id]!
}

/// Formats grouped by category for UI presentation.
func getFormatsByCategory() -> (
    multiplayer: [GameFormat],
    competitive: [GameFormat],
    teamBased: [GameFormat],
    other: [GameFormat]
) {
    return (
        multiplayer: [
            FORMATS[.commander]!,
            FORMATS[.pauperCommander]!,
            FORMATS[.oathbreaker]!,
            FORMATS[.brawl]!,
        ],
        competitive: [
            FORMATS[.standard]!,
            FORMATS[.modern]!,
            FORMATS[.pioneer]!,
            FORMATS[.legacy]!,
            FORMATS[.vintage]!,
            FORMATS[.pauper]!,
        ],
        teamBased: [
            FORMATS[.twoHeadedGiant]!,
            FORMATS[.twoHeadedGiantEdh]!,
        ],
        other: [
            FORMATS[.custom]!,
        ]
    )
}

/// Determine if commander damage is enabled for a session.
/// Uses custom override if set, otherwise falls back to format default.
func hasCommanderDamage(format: GameFormat?, customCommanderDamage: Bool?) -> Bool {
    customCommanderDamage ?? format?.hasCommanderDamage ?? false
}
