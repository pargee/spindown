import SwiftUI

struct SetupView: View {
    @Environment(AppState.self) private var appState
    @State private var authVM = AuthVM()
    @FocusState private var focusedField: Field?

    private enum Field {
        case username, displayName
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            VStack(spacing: DS.spacingXXL) {
                Spacer()

                // Header
                VStack(spacing: DS.spacingS) {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .font(.system(size: 48))
                        .foregroundStyle(Color.monarchColor)

                    Text("Set Up Your Profile")
                        .font(.system(size: DS.fontTitle1, weight: .bold))
                        .foregroundStyle(Color.textPrimary)

                    Text("Choose a username so friends can find you")
                        .font(.system(size: DS.fontBody))
                        .foregroundStyle(Color.textSecondary)
                        .multilineTextAlignment(.center)
                }

                // Form
                VStack(spacing: DS.spacingL) {
                    // Username
                    VStack(alignment: .leading, spacing: DS.spacingXS) {
                        Text("Username")
                            .font(.system(size: DS.fontSmall, weight: .medium))
                            .foregroundStyle(Color.textSecondary)

                        TextField("", text: $authVM.username, prompt: Text("e.g. jace_mind")
                            .foregroundStyle(Color.textMuted))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($focusedField, equals: .username)
                            .padding(DS.spacingM)
                            .background(Color.cardBackground)
                            .foregroundStyle(Color.textPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                            .overlay(
                                RoundedRectangle(cornerRadius: DS.radiusMedium)
                                    .strokeBorder(
                                        authVM.usernameError != nil ? Color.red : Color.borderDefault,
                                        lineWidth: 1
                                    )
                            )

                        if let error = authVM.usernameError {
                            Text(error)
                                .font(.system(size: DS.fontCaption))
                                .foregroundStyle(.red)
                        } else {
                            Text("3-20 characters, letters, numbers, underscores")
                                .font(.system(size: DS.fontCaption))
                                .foregroundStyle(Color.textMuted)
                        }
                    }

                    // Display Name (optional)
                    VStack(alignment: .leading, spacing: DS.spacingXS) {
                        Text("Display Name (optional)")
                            .font(.system(size: DS.fontSmall, weight: .medium))
                            .foregroundStyle(Color.textSecondary)

                        TextField("", text: $authVM.displayName, prompt: Text("How others see you")
                            .foregroundStyle(Color.textMuted))
                            .focused($focusedField, equals: .displayName)
                            .padding(DS.spacingM)
                            .background(Color.cardBackground)
                            .foregroundStyle(Color.textPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                            .overlay(
                                RoundedRectangle(cornerRadius: DS.radiusMedium)
                                    .strokeBorder(Color.borderDefault, lineWidth: 1)
                            )
                    }
                }
                .padding(.horizontal, DS.spacingXXL)

                Spacer()

                // Continue button
                Button {
                    authVM.submitProfile(appState: appState)
                } label: {
                    Text("Continue")
                        .font(.system(size: DS.fontBody, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(authVM.canSubmitProfile ? Color.monarchColor : Color.zinc700)
                        .foregroundStyle(authVM.canSubmitProfile ? Color.black : Color.textMuted)
                        .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                }
                .disabled(!authVM.canSubmitProfile)
                .padding(.horizontal, DS.spacingXXL)
                .padding(.bottom, DS.spacing3XL)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            focusedField = .username
        }
    }
}

#Preview {
    SetupView()
        .environment(AppState())
}
