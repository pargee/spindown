import SwiftUI

struct JoinSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var vm = SessionVM()
    @FocusState private var isCodeFocused: Bool

    let onJoined: (String) -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                VStack(spacing: DS.spacingXXL) {
                    Spacer()

                    // Icon
                    Image(systemName: "rectangle.and.pencil.and.ellipsis")
                        .font(.system(size: 48))
                        .foregroundStyle(Color.monarchColor)

                    // Title
                    VStack(spacing: DS.spacingS) {
                        Text("Join a Game")
                            .font(.system(size: DS.fontTitle1, weight: .bold))
                            .foregroundStyle(Color.textPrimary)

                        Text("Enter the 5-character session code")
                            .font(.system(size: DS.fontBody))
                            .foregroundStyle(Color.textSecondary)
                    }

                    // Code Input
                    TextField("", text: $vm.joinCode, prompt: Text("XXXXX")
                        .foregroundStyle(Color.textMuted))
                        .font(.system(size: DS.fontTitle1, weight: .bold, design: .monospaced))
                        .multilineTextAlignment(.center)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .focused($isCodeFocused)
                        .padding(DS.spacingL)
                        .background(Color.cardBackground)
                        .foregroundStyle(Color.textPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.radiusMedium)
                                .strokeBorder(Color.borderDefault, lineWidth: 1)
                        )
                        .padding(.horizontal, DS.spacing3XL)
                        .onChange(of: vm.joinCode) { _, newValue in
                            // Auto-uppercase and limit to 5 chars
                            let filtered = String(newValue.uppercased()
                                .filter { AppConstants.sessionCodeCharacters.contains($0) }
                                .prefix(AppConstants.sessionCodeLength))
                            if filtered != newValue {
                                vm.joinCode = filtered
                            }
                        }

                    // Error
                    if let error = vm.error {
                        Text(error)
                            .font(.system(size: DS.fontSmall))
                            .foregroundStyle(.red)
                    }

                    // Join Button
                    Button {
                        Task {
                            if let sessionId = await vm.joinSessionByCode() {
                                onJoined(sessionId)
                            }
                        }
                    } label: {
                        if vm.isJoining {
                            ProgressView()
                                .tint(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .background(Color.monarchColor)
                                .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                        } else {
                            Text("Join")
                                .font(.system(size: DS.fontBody, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .background(
                                    vm.joinCode.count == AppConstants.sessionCodeLength
                                        ? Color.monarchColor
                                        : Color.zinc700
                                )
                                .foregroundStyle(
                                    vm.joinCode.count == AppConstants.sessionCodeLength
                                        ? Color.black
                                        : Color.textMuted
                                )
                                .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                        }
                    }
                    .disabled(vm.joinCode.count != AppConstants.sessionCodeLength || vm.isJoining)
                    .padding(.horizontal, DS.spacingXXL)

                    Spacer()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            isCodeFocused = true
        }
    }
}
