import Foundation

enum AppConstants {
    // Supabase + Google — values live in the gitignored Secrets.swift
    // (copy Secrets.swift.example → Spindown/Utils/Secrets.swift).
    static let supabaseURL = Secrets.supabaseURL
    static let supabaseKey = Secrets.supabaseKey
    static let googleClientId = Secrets.googleClientId
    static let googleWebClientId = Secrets.googleWebClientId

    // Game thresholds
    static let poisonLethalThreshold = 10
    static let commanderDamageLethalThreshold = 21

    // Aggregation
    static let aggregationBufferTimeout: TimeInterval = 1.5

    // Session codes
    static let sessionCodeLength = 5
    static let sessionCodeCharacters = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

    // Placeholder names (Magic planeswalkers)
    static let placeholderNames = [
        "Jace", "Chandra", "Liliana", "Nissa", "Gideon",
        "Ajani", "Teferi", "Sorin", "Vraska", "Kaya"
    ]

    // Player limits
    static let minPlayers = 2
    static let maxPlayers = 8

    // Generate a random session code
    static func generateSessionCode() -> String {
        String((0..<sessionCodeLength).map { _ in
            sessionCodeCharacters.randomElement()!
        })
    }
}
