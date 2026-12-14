import SwiftUI

struct FormatPickerView: View {
    @Binding var selectedFormat: FormatId
    let onSelect: (FormatId) -> Void

    private let categories = getFormatsByCategory()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.spacingXXL) {
                formatSection("Multiplayer", formats: categories.multiplayer)
                formatSection("Competitive", formats: categories.competitive)
                formatSection("Team", formats: categories.teamBased)
                formatSection("Other", formats: categories.other)
            }
            .padding(DS.spacingL)
        }
        .background(Color.appBackground)
    }

    private func formatSection(_ title: String, formats: [GameFormat]) -> some View {
        VStack(alignment: .leading, spacing: DS.spacingM) {
            Text(title)
                .font(.system(size: DS.fontSmall, weight: .semibold))
                .foregroundStyle(Color.textMuted)
                .textCase(.uppercase)

            ForEach(formats) { format in
                Button {
                    selectedFormat = format.id
                    onSelect(format.id)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(format.name)
                                .font(.system(size: DS.fontBody, weight: .medium))
                                .foregroundStyle(Color.textPrimary)

                            HStack(spacing: DS.spacingS) {
                                Text("\(format.defaultLife) life")
                                    .font(.system(size: DS.fontCaption))
                                if format.hasCommanderDamage {
                                    Text("Commander DMG")
                                        .font(.system(size: DS.fontCaption))
                                }
                                if format.isTeamBased {
                                    Text("Teams")
                                        .font(.system(size: DS.fontCaption))
                                }
                            }
                            .foregroundStyle(Color.textMuted)
                        }

                        Spacer()

                        if selectedFormat == format.id {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color.monarchColor)
                        }
                    }
                    .padding(DS.spacingM)
                    .background(
                        selectedFormat == format.id
                            ? Color.zinc700
                            : Color.cardBackground
                    )
                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusMedium))
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.radiusMedium)
                            .strokeBorder(
                                selectedFormat == format.id
                                    ? Color.monarchColor.opacity(0.5)
                                    : Color.borderDefault,
                                lineWidth: 1
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}
