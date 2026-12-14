import UIKit

@Observable
@MainActor
final class HapticService {
    static let shared = HapticService()

    var isEnabled: Bool = true

    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let selectionFeedback = UISelectionFeedbackGenerator()
    private let notificationFeedback = UINotificationFeedbackGenerator()

    private init() {
        prepareGenerators()
    }

    // Pre-warm generators for low-latency response
    func prepareGenerators() {
        lightImpact.prepare()
        mediumImpact.prepare()
        heavyImpact.prepare()
        selectionFeedback.prepare()
        notificationFeedback.prepare()
    }

    // MARK: - Game Actions

    /// Light tap for ±1 life changes
    func lightTap() {
        guard isEnabled else { return }
        lightImpact.impactOccurred()
        lightImpact.prepare()
    }

    /// Medium tap for ±5 life changes
    func mediumTap() {
        guard isEnabled else { return }
        mediumImpact.impactOccurred()
        mediumImpact.prepare()
    }

    /// Heavy tap for significant actions (commander damage, poison)
    func heavyTap() {
        guard isEnabled else { return }
        heavyImpact.impactOccurred()
        heavyImpact.prepare()
    }

    /// Success feedback - game start, seat claimed, action completed
    func success() {
        guard isEnabled else { return }
        notificationFeedback.notificationOccurred(.success)
        notificationFeedback.prepare()
    }

    /// Warning feedback - approaching lethal thresholds
    func warning() {
        guard isEnabled else { return }
        notificationFeedback.notificationOccurred(.warning)
        notificationFeedback.prepare()
    }

    /// Error feedback - failed actions, validation errors
    func error() {
        guard isEnabled else { return }
        notificationFeedback.notificationOccurred(.error)
        notificationFeedback.prepare()
    }

    /// Selection changed - picker changes, toggle switches
    func selectionChanged() {
        guard isEnabled else { return }
        selectionFeedback.selectionChanged()
        selectionFeedback.prepare()
    }

    // MARK: - Convenience for Life Tracking

    /// Appropriate haptic for a life delta
    func lifeDelta(_ delta: Int) {
        if abs(delta) >= 5 {
            mediumTap()
        } else {
            lightTap()
        }
    }

    /// Haptic for counter reaching lethal threshold
    func lethalThreshold() {
        heavyTap()
        // Double-tap for emphasis
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.heavyTap()
        }
    }
}
