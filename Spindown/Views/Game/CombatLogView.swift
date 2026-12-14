import SwiftUI

struct CombatLogView: View {
    let vm: GameBoardVM
    @Environment(\.dismiss) private var dismiss
    @State private var undoTarget: GameEvent?

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                if vm.events.isEmpty {
                    VStack(spacing: DS.spacingM) {
                        Image(systemName: "scroll")
                            .font(.system(size: 32))
                            .foregroundStyle(Color.textMuted)
                        Text("No events yet")
                            .foregroundStyle(Color.textSecondary)
                    }
                } else {
                    List(vm.events, id: \.id) { event in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(eventDescription(event))
                                    .font(.system(size: DS.fontBody))
                                    .foregroundStyle(Color.textPrimary)
                                Text("#\(event.sequence)")
                                    .font(.system(size: DS.fontCaption))
                                    .foregroundStyle(Color.textMuted)
                            }

                            Spacer()

                            if isUndoable(event) {
                                Button {
                                    undoTarget = event
                                } label: {
                                    Text("Undo")
                                        .font(.system(size: DS.fontCaption, weight: .medium))
                                        .foregroundStyle(Color.monarchColor)
                                        .padding(.horizontal, DS.spacingS)
                                        .padding(.vertical, DS.spacingXS)
                                        .background(Color.monarchColor.opacity(0.15))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                        .listRowBackground(Color.cardBackground)
                    }
                    .scrollContentBackground(.hidden)
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Combat Log")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Color.monarchColor)
                }
            }
        }
        .preferredColorScheme(.dark)
        .task { await vm.refreshEvents() }
        .confirmationDialog(
            "Undo this action?",
            isPresented: Binding(
                get: { undoTarget != nil },
                set: { if !$0 { undoTarget = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Undo", role: .destructive) {
                if let target = undoTarget {
                    Task { await vm.undo(eventSequence: target.sequence) }
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {
                undoTarget = nil
            }
        } message: {
            if let target = undoTarget {
                Text("\(eventDescription(target))\nThis will revert the game to event #\(target.sequence)")
            }
        }
    }

    private func playerName(_ id: String?) -> String {
        guard let id else { return "Player" }
        return vm.playerDisplayNameById(id)
    }

    private func eventDescription(_ event: GameEvent) -> String {
        let name = playerName(event.targetPlayerId)
        let p = event.payload

        switch event.eventType {
        case .lifeChange:
            if let delta = p?["delta"], let before = p?["before"], let after = p?["after"] {
                let sign = (Int(delta) ?? 0) >= 0 ? "+" : ""
                return "\(name): \(sign)\(delta) life (\(before)\u{2192}\(after))"
            }
            return "\(name): life change"

        case .poisonChange:
            if let delta = p?["delta"], let before = p?["before"], let after = p?["after"] {
                let sign = (Int(delta) ?? 0) >= 0 ? "+" : ""
                return "\(name): \(sign)\(delta) poison (\(before)\u{2192}\(after))"
            }
            return "\(name): poison change"

        case .commanderDamage:
            let dealerName = playerName(p?["dealer_id"])
            if let delta = p?["delta"] {
                let sign = (Int(delta) ?? 0) >= 0 ? "+" : ""
                return "\(name): \(sign)\(delta) commander damage from \(dealerName)"
            }
            return "\(name): commander damage from \(dealerName)"

        case .monarchChange:
            return "\(name) became the Monarch"

        case .initiativeChange:
            return "\(name) took the Initiative"

        case .turnChange:
            return "Turn changed"

        case .playerJoin:
            return "\(name) joined"

        case .playerLeave:
            return "\(name) left"

        case .gameStart:
            return "Game started"

        case .gameEnd:
            if p?["is_draw"] == "true" {
                return "Game ended \u{2014} Draw"
            }
            return "Game ended"
        }
    }

    private func isUndoable(_ event: GameEvent) -> Bool {
        switch event.eventType {
        case .lifeChange, .poisonChange, .commanderDamage, .monarchChange, .initiativeChange, .gameEnd:
            return true
        default:
            return false
        }
    }
}
