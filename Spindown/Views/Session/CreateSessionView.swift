import SwiftUI

struct CreateSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var vm = SessionVM()
    @State private var showFormatPicker = false

    let onCreated: (String) -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: DS.spacingXXL) {
                        // Format Selection
                        VStack(alignment: .leading, spacing: DS.spacingS) {
                            Text("FORMAT")
                                .font(.system(size: DS.fontCaption, weight: .semibold))
                                .foregroundStyle(Color.textMuted)

                            Button {
                                showFormatPicker = true
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(vm.selectedFormatInfo?.name ?? "Select Format")
                                            .font(.system(size: DS.fontBody, weight: .medium))
                                            .foregroundStyle(Color.textPrimary)
                                        if let format = vm.selectedFormatInfo {
                                            Text("\(format.defaultLife) life \(format.hasCommanderDamage ? "| Commander DMG" : "")")
                                                .font(.system(size: DS.fontCaption))
                                                .foregroundStyle(Color.textMuted)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .foregroundStyle(Color.textMuted)
                                }
                                .padding(DS.spacingL)
                                .cardStyle()
                            }
                            .buttonStyle(.plain)
                        }

                        // Player Count
                        VStack(alignment: .leading, spacing: DS.spacingS) {
                            Text("PLAYERS")
                                .font(.system(size: DS.fontCaption, weight: .semibold))
                                .foregroundStyle(Color.textMuted)

                            let maxPlayers = vm.selectedFormatInfo?.maxPlayers ?? AppConstants.maxPlayers
                            let minPlayers = AppConstants.minPlayers

                            if maxPlayers > minPlayers {
                                HStack(spacing: DS.spacingS) {
                                    ForEach(minPlayers...maxPlayers, id: \.self) { count in
                                        Button {
                                            vm.playerCount = count
                                        } label: {
                                            Text("\(count)")
                                                .font(.system(size: DS.fontBody, weight: .medium))
                                                .frame(width: 44, height: 44)
                                                .background(
                                                    vm.playerCount == count
                                                        ? Color.monarchColor
                                                        : Color.cardBackground
                                                )
                                                .foregroundStyle(
                                                    vm.playerCount == count
                                                        ? Color.black
                                                        : Color.textPrimary
                                                )
                                                .clipShape(RoundedRectangle(cornerRadius: DS.radiusSmall))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: DS.radiusSmall)
                                                        .strokeBorder(
                                                            vm.playerCount == count
                                                                ? Color.clear
                                                                : Color.borderDefault,
                                                            lineWidth: 1
                                                        )
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            } else {
                                Text("\(maxPlayers) players")
                                    .font(.system(size: DS.fontBody))
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }

                        // Custom Settings (for Custom format)
                        if vm.selectedFormat == .custom {
                            customSettings
                        }

                        // Error
                        if let error = vm.error {
                            Text(error)
                                .font(.system(size: DS.fontSmall))
                                .foregroundStyle(.red)
                        }
                    }
                    .padding(DS.spacingL)
                }
            }
            .navigationTitle("New Game")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Color.textSecondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task {
                            if let sessionId = await vm.createSession() {
                                onCreated(sessionId)
                            }
                        }
                    } label: {
                        if vm.isCreating {
                            ProgressView().tint(Color.monarchColor)
                        } else {
                            Text("Create")
                                .fontWeight(.semibold)
                                .foregroundStyle(Color.monarchColor)
                        }
                    }
                    .disabled(vm.isCreating)
                }
            }
            .sheet(isPresented: $showFormatPicker) {
                NavigationStack {
                    FormatPickerView(selectedFormat: $vm.selectedFormat) { formatId in
                        vm.updateFormat(formatId)
                        showFormatPicker = false
                    }
                    .navigationTitle("Choose Format")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbarColorScheme(.dark, for: .navigationBar)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Done") { showFormatPicker = false }
                                .foregroundStyle(Color.monarchColor)
                        }
                    }
                }
                .presentationDetents([.large])
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Custom Settings

    private var customSettings: some View {
        VStack(alignment: .leading, spacing: DS.spacingM) {
            Text("CUSTOM RULES")
                .font(.system(size: DS.fontCaption, weight: .semibold))
                .foregroundStyle(Color.textMuted)

            // Starting Life
            HStack {
                Text("Starting Life")
                    .font(.system(size: DS.fontBody))
                    .foregroundStyle(Color.textPrimary)
                Spacer()
                Stepper(
                    value: Binding(
                        get: { vm.customStartingLife ?? 20 },
                        set: { vm.customStartingLife = $0 }
                    ),
                    in: 1...999
                ) {
                    Text("\(vm.customStartingLife ?? 20)")
                        .font(.system(size: DS.fontBody, design: .monospaced))
                        .foregroundStyle(Color.textPrimary)
                }
                .tint(Color.monarchColor)
            }
            .padding(DS.spacingM)
            .cardStyle()

            // Commander Damage
            Toggle(isOn: Binding(
                get: { vm.customCommanderDamage ?? false },
                set: { vm.customCommanderDamage = $0 }
            )) {
                Text("Commander Damage")
                    .font(.system(size: DS.fontBody))
                    .foregroundStyle(Color.textPrimary)
            }
            .tint(Color.monarchColor)
            .padding(DS.spacingM)
            .cardStyle()

            // Poison Counters
            Toggle(isOn: Binding(
                get: { vm.customPoison ?? true },
                set: { vm.customPoison = $0 }
            )) {
                Text("Poison Counters")
                    .font(.system(size: DS.fontBody))
                    .foregroundStyle(Color.textPrimary)
            }
            .tint(Color.monarchColor)
            .padding(DS.spacingM)
            .cardStyle()
        }
    }
}
