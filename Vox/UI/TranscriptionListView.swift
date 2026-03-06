import SwiftUI

struct TranscriptionListView: View {
    let sections: [TranscriptDaySection]
    let emptyState: EmptyState
    let onSelect: (TranscriptionRecord) -> Void

    var body: some View {
        if sections.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(emptyState.title)
                    .font(.headline)
                    .foregroundStyle(DashboardPalette.textPrimary)
                Text(emptyState.message)
                    .foregroundStyle(DashboardPalette.textMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(28)
            .dashboardPanel(fill: Color.black.opacity(0.18), cornerRadius: 22)
        } else {
            VStack(alignment: .leading, spacing: 28) {
                ForEach(sections) { section in
                    VStack(alignment: .leading, spacing: 18) {
                        Text(section.title)
                            .font(.system(size: 18, weight: .bold, design: .monospaced))
                            .foregroundStyle(DashboardPalette.textPrimary)

                        VStack(spacing: 18) {
                            ForEach(section.records) { record in
                                HStack(alignment: .top, spacing: 22) {
                                    Text(record.createdAt.formatted(.dateTime.hour().minute()))
                                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                                        .foregroundStyle(DashboardPalette.textMuted)
                                        .frame(width: 120, alignment: .leading)

                                    TranscriptionHistoryCardView(record: record) {
                                        onSelect(record)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

struct TranscriptDaySection: Identifiable {
    let day: Date
    let records: [TranscriptionRecord]

    var id: Date { day }

    var title: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) {
            return "TODAY"
        }

        if calendar.isDateInYesterday(day) {
            return "YESTERDAY"
        }

        return day.formatted(.dateTime.month(.abbreviated).day().year())
            .uppercased()
    }
}

struct EmptyState {
    let title: String
    let message: String
}

struct TranscriptionHistoryCardView: View {
    let record: TranscriptionRecord
    var compact: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: compact ? 14 : 18) {
                HStack(alignment: .top) {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(iconBackground)
                            Image(systemName: iconName)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(iconTint)
                        }
                        .frame(width: 32, height: 32)

                        VStack(alignment: .leading, spacing: 5) {
                            Text(record.effectiveBackend?.title ?? record.selectedBackend.title)
                                .font(.system(size: 18, weight: .semibold, design: .rounded))
                                .foregroundStyle(DashboardPalette.textPrimary)
                            Text(record.statusLine)
                                .font(.system(size: 15, weight: .medium, design: .rounded))
                                .foregroundStyle(statusColor(for: record.status))
                        }
                    }

                    Spacer(minLength: 12)

                    if record.didFallback {
                        badge("Fallback", tint: DashboardPalette.warning)
                    } else {
                        badge(record.status.title, tint: statusColor(for: record.status))
                    }
                }

                Text(record.displayPreview)
                    .font(.system(size: compact ? 19 : 21, weight: .medium, design: .rounded))
                    .foregroundStyle(DashboardPalette.textPrimary)
                    .lineLimit(compact ? 2 : 3)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 10) {
                    metadataChip(record.selectedBackend.shortTitle)
                    metadataChip(record.effectiveBackend?.shortTitle ?? "No backend")
                    metadataChip(record.totalDurationLabel)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(compact ? 22 : 24)
            .dashboardPanel(fill: Color.white.opacity(0.05), stroke: Color.white.opacity(0.08), cornerRadius: 22)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("dashboard.transcriptionList")
    }

    private func metadataChip(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 13, weight: .medium, design: .monospaced))
            .foregroundStyle(DashboardPalette.textMuted)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .dashboardPanel(fill: Color.black.opacity(0.18), stroke: Color.clear, cornerRadius: 12)
    }

    private func badge(_ value: String, tint: Color) -> some View {
        Text(value)
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(tint.opacity(0.12))
            .clipShape(Capsule())
    }

    private var iconName: String {
        switch record.status {
        case .success:
            return "checkmark.waveform"
        case .failed:
            return "exclamationmark.triangle.fill"
        case .cancelled:
            return "stop.fill"
        case .dropped:
            return "waveform.badge.xmark"
        }
    }

    private var iconTint: Color {
        statusColor(for: record.status)
    }

    private var iconBackground: Color {
        statusColor(for: record.status).opacity(0.16)
    }

    private func statusColor(for status: TranscriptionStatus) -> Color {
        switch status {
        case .success:
            return DashboardPalette.success
        case .failed:
            return DashboardPalette.danger
        case .cancelled:
            return DashboardPalette.warning
        case .dropped:
            return DashboardPalette.textMuted
        }
    }
}

extension Array where Element == TranscriptionRecord {
    func groupedByDay() -> [TranscriptDaySection] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: self) { record in
            calendar.startOfDay(for: record.createdAt)
        }

        return grouped
            .map { key, value in
                TranscriptDaySection(
                    day: key,
                    records: value.sorted { $0.createdAt > $1.createdAt }
                )
            }
            .sorted { $0.day > $1.day }
    }
}

private extension TranscriptionRecord {
    var statusLine: String {
        switch status {
        case .success:
            return "Completed successfully"
        case .failed:
            return error ?? "Request failed"
        case .cancelled:
            return "Cancelled before completion"
        case .dropped:
            return warning ?? "Dropped before processing"
        }
    }

    var totalDurationLabel: String {
        guard let totalDuration else { return "n/a" }
        return String(format: "%.1fs", totalDuration)
    }
}
