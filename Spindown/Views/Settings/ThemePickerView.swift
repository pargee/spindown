import SwiftUI

struct ThemePickerView: View {
    @State private var themeManager = ThemeManager.shared

    private let columns = [
        GridItem(.flexible(), spacing: DS.spacingM),
        GridItem(.flexible(), spacing: DS.spacingM),
    ]

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            ScrollView {
                LazyVGrid(columns: columns, spacing: DS.spacingM) {
                    ForEach(AppTheme.allCases, id: \.self) { theme in
                        themeCard(theme)
                    }
                }
                .padding(DS.spacingL)
            }
        }
        .navigationTitle("Theme")
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    private func themeCard(_ theme: AppTheme) -> some View {
        let isSelected = themeManager.currentTheme == theme
        let palette = theme.palette

        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                themeManager.currentTheme = theme
            }
        } label: {
            VStack(spacing: DS.spacingM) {
                // Mini preview gradient
                ZStack {
                    RoundedRectangle(cornerRadius: DS.radiusSmall)
                        .fill(palette.bgPage)
                        .frame(height: 60)

                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(palette.bgSurfaceRaised)
                            .frame(width: 80, height: 16)
                        HStack(spacing: 4) {
                            Circle().fill(palette.manaWhite).frame(width: 8, height: 8)
                            Circle().fill(palette.manaBlue).frame(width: 8, height: 8)
                            Circle().fill(palette.manaBlack).frame(width: 8, height: 8)
                            Circle().fill(palette.manaRed).frame(width: 8, height: 8)
                            Circle().fill(palette.manaGreen).frame(width: 8, height: 8)
                        }
                    }
                }

                // Accent color swatch
                RoundedRectangle(cornerRadius: 4)
                    .fill(palette.accentPrimary)
                    .frame(height: 4)

                // Theme name
                Text(theme.displayName)
                    .font(.system(size: DS.fontSmall, weight: .medium))
                    .foregroundStyle(isSelected ? palette.accentPrimary : Color.textSecondary)
            }
            .padding(DS.spacingM)
            .background(isSelected ? palette.bgSurfaceRaised : Color.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusMedium)
                    .strokeBorder(
                        isSelected ? palette.accentPrimary : Color.borderDefault,
                        lineWidth: isSelected ? 2 : 1
                    )
            )
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(palette.accentPrimary)
                        .padding(DS.spacingS)
                }
            }
        }
        .buttonStyle(.plain)
    }
}
