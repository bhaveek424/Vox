import SwiftUI

struct MetricsCardsView: View {
    let summary: DashboardStatsSummary

    var body: some View {
        HStack(spacing: 0) {
            DashboardMetricColumn(
                title: "Total words",
                value: "\(summary.totalWords)",
                subtitle: summary.totalWords == 1 ? "Across completed transcription" : "Across completed transcriptions"
            )

            Divider()
                .overlay(DashboardPalette.panelBorder)
                .padding(.vertical, 24)

            DashboardMetricColumn(
                title: "Time saved",
                value: formatDuration(summary.timeSaved),
                subtitle: "Compared against 40 WPM typing"
            )

            Divider()
                .overlay(DashboardPalette.panelBorder)
                .padding(.vertical, 24)

            DashboardMetricColumn(
                title: "Average WPM",
                value: "\(summary.averageWPM)",
                subtitle: "Based on successful recordings"
            )
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [
                    DashboardPalette.panelStrong,
                    Color(red: 0.17, green: 0.17, blue: 0.19)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(alignment: .bottomLeading) {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [DashboardPalette.accent, DashboardPalette.accentSoft],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: 240, height: 8)
                .padding(.leading, 30)
                .padding(.bottom, 16)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(DashboardPalette.panelBorder.opacity(0.9), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

private struct DashboardMetricColumn: View {
    let title: String
    let value: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 18, weight: .medium, design: .monospaced))
                .foregroundStyle(DashboardPalette.textMuted)

            Text(value)
                .font(.system(size: 64, weight: .medium, design: .rounded))
                .foregroundStyle(DashboardPalette.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.6)

            Text(subtitle)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(DashboardPalette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

private func formatDuration(_ value: TimeInterval) -> String {
    if value < 60 {
        return "\(Int(value.rounded()))s"
    }

    let minutes = Int(value) / 60
    let seconds = Int(value) % 60
    return seconds == 0 ? "\(minutes)m" : "\(minutes)m \(seconds)s"
}
