import SwiftUI

struct LifeTouchZone: View {
    let life: Int
    let pendingDelta: Int
    let playerName: String
    let isCurrentUser: Bool
    let isPlaceholder: Bool
    let isOnline: Bool
    let seatIndex: Int
    let hasMonarch: Bool
    let pulseKey: String
    let pulseTrigger: GameBoardVM.PulseInfo?
    let poisonCount: Int
    let commanderDamageEntries: [(dealerSeatIndex: Int, damage: Int)]

    let onIncrement: () -> Void
    let onDecrement: () -> Void
    let onIncrementFive: () -> Void
    let onDecrementFive: () -> Void
    let onClearPulse: () -> Void

    @State private var pulseOpacity: Double = 0
    @State private var pulseColor: Color = .clear
    @State private var pulseGradientStart: UnitPoint = .top
    @State private var pulseGradientEnd: UnitPoint = .bottom
    @State private var textGlowColor: Color = .clear
    @State private var deltaScale: CGFloat = 1.0
    @State private var lifeTotalScale: CGFloat = 1.0

    private var manaColor: ManaColor { .forSeat(seatIndex) }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Mana-tinted background gradient
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [manaColor.bgColor, Color.cardBackground],
                            startPoint: .topLeading,
                            endPoint: .center
                        )
                    )

                // Pulse overlay — directional gradient, screen blend
                Rectangle()
                    .fill(LinearGradient(
                        colors: [pulseColor, pulseColor.opacity(0)],
                        startPoint: pulseGradientStart,
                        endPoint: pulseGradientEnd
                    ))
                    .opacity(pulseOpacity)
                    .blendMode(.screen)

                // Inset border with mana accent
                Rectangle()
                    .strokeBorder(
                        isCurrentUser ? Color.monarchColor.opacity(0.4) : manaColor.color.opacity(0.10),
                        lineWidth: 1
                    )

                // Left mana accent bar — full height, flush edge
                HStack {
                    Rectangle()
                        .fill(manaColor.color)
                        .frame(width: min(3, geo.size.width * 0.015))
                    Spacer()
                }

                VStack(spacing: 0) {
                    // + zone (top half)
                    Button {
                        onIncrement()
                    } label: {
                        Color.clear
                    }
                    .frame(height: geo.size.height / 2)

                    // - zone (bottom half)
                    Button {
                        onDecrement()
                    } label: {
                        Color.clear
                    }
                    .frame(height: geo.size.height / 2)
                }

                // Content overlay (pass through taps to zones beneath)
                VStack(spacing: DS.spacingXS) {
                    // Player name — pushed toward top
                    HStack(spacing: 4) {
                        if isOnline {
                            Circle()
                                .fill(Color.statusActive)
                                .frame(width: 6, height: 6)
                        }
                        Text(playerName)
                            .font(.system(size: DS.fontSmall, weight: .medium))
                            .foregroundStyle(isCurrentUser ? Color.monarchColor : Color.textSecondary)
                        if isPlaceholder {
                            Text("PROXY")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(manaColor.color)
                                .padding(.horizontal, 3)
                                .padding(.vertical, 1)
                                .background(manaColor.color.opacity(0.15))
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.top, DS.spacingL)

                    Spacer()

                    // Crown icon for monarch
                    if hasMonarch {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(manaColor.color)
                            .shadow(color: manaColor.color.opacity(0.5), radius: 4)
                    }

                    // Life total (serif, mana-colored) with floating delta overlay
                    Text("\(life)")
                        .font(DS.fontDisplaySerif(size: DS.fontLifeTotal * 1.5))
                        .foregroundStyle(manaColor.lifeColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.horizontal, DS.spacingL)
                        .contentTransition(.numericText())
                        .scaleEffect(lifeTotalScale)
                        .shadow(color: textGlowColor.opacity(0.6), radius: 8)
                        .shadow(color: textGlowColor.opacity(0.3), radius: 16)
                        .overlay(alignment: .top) {
                            if pendingDelta != 0 {
                                Text(pendingDelta > 0 ? "+\(pendingDelta)" : "\(pendingDelta)")
                                    .font(.system(size: DS.fontTitle2, weight: .semibold, design: .rounded))
                                    .foregroundStyle(pendingDelta > 0 ? Color.lifePositive : Color.lifeNegative)
                                    .scaleEffect(deltaScale)
                                    .transition(.scale.combined(with: .opacity))
                                    .offset(y: -DS.spacingXXL)
                            }
                        }

                    Spacer()
                }
                .allowsHitTesting(false)

                // Life adjustment pills — true bottom
                VStack {
                    Spacer()

                    // Poison/Commander pills
                    poisonCommanderPills

                    HStack(spacing: DS.spacingS) {
                        lifePill("-5") { onDecrementFive() }
                        lifePill("+5") { onIncrementFive() }
                    }
                    .padding(.bottom, DS.spacingS)
                }
            }
        }
        .onChange(of: pulseTrigger?.timestamp) { _, _ in
            triggerPulse()
        }
        .onChange(of: pendingDelta) { _, _ in
            deltaScale = 1.3
            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
                deltaScale = 1.0
            }
        }
    }

    // MARK: - Poison / Commander Pills

    @ViewBuilder
    private var poisonCommanderPills: some View {
        let hasPoison = poisonCount > 0
        let hasCommander = commanderDamageEntries.contains { $0.damage > 0 }

        if hasPoison || hasCommander {
            HStack(spacing: DS.spacingS) {
                if hasPoison {
                    let isLethal = poisonCount >= AppConstants.poisonLethalThreshold
                    HStack(spacing: 3) {
                        Image(systemName: "drop.fill")
                            .font(.system(size: 10))
                        Text("\(poisonCount)")
                            .font(.system(size: DS.fontSmall, weight: .semibold, design: .monospaced))
                    }
                    .foregroundStyle(isLethal ? Color.poisonLethal : Color.poisonColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background((isLethal ? Color.poisonLethal : Color.poisonColor).opacity(0.15))
                    .clipShape(Capsule())
                }

                Spacer()

                ForEach(Array(commanderDamageEntries.enumerated()), id: \.offset) { _, entry in
                    if entry.damage > 0 {
                        let entryManaColor = ManaColor.forSeat(entry.dealerSeatIndex)
                        HStack(spacing: 3) {
                            Image(systemName: "shield.fill")
                                .font(.system(size: 10))
                            Text("\(entry.damage)")
                                .font(.system(size: DS.fontSmall, weight: .semibold, design: .monospaced))
                        }
                        .foregroundStyle(entryManaColor.color)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(entryManaColor.color.opacity(0.15))
                        .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, DS.spacingS)
            .padding(.bottom, DS.spacingXS)
            .allowsHitTesting(false)
        }
    }

    private func lifePill(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: DS.fontSmall, weight: .semibold))
                .foregroundStyle(manaColor.color)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(manaColor.color.opacity(0.15))
                .clipShape(Capsule())
                .overlay(
                    Capsule().strokeBorder(manaColor.color.opacity(0.30), lineWidth: 1)
                )
        }
    }

    private func triggerPulse() {
        guard let trigger = pulseTrigger else { return }
        pulseColor = trigger.direction == .positive ? Color.lifePositive : Color.lifeNegative

        // Directional gradient: positive flashes from top, negative from bottom
        if trigger.direction == .positive {
            pulseGradientStart = .top
            pulseGradientEnd = .bottom
        } else {
            pulseGradientStart = .bottom
            pulseGradientEnd = .top
        }

        // Text glow
        textGlowColor = pulseColor
        withAnimation(.easeIn(duration: 0.2)) {
            textGlowColor = .clear
        }

        // Life total "hit" scale
        withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) {
            lifeTotalScale = 1.08
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) {
                lifeTotalScale = 1.0
            }
        }

        // Pulse flash — snappier, bumped opacity
        withAnimation(.easeOut(duration: 0.08)) {
            pulseOpacity = trigger.intensity == .heavy ? 0.5 : 0.3
        }
        withAnimation(.easeIn(duration: 0.15).delay(0.08)) {
            pulseOpacity = 0
            onClearPulse()
        }
    }
}
