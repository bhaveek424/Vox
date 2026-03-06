import AppKit
import SwiftUI

struct TranscriptionListView: View {
    let sections: [TranscriptDaySection]
    let emptyState: EmptyState
    let onRetry: (TranscriptionRecord) -> Void
    let onPlayRecording: (TranscriptionRecord) -> Void
    let onShowRecordingInFinder: (TranscriptionRecord) -> Void
    let onDeleteRecording: (TranscriptionRecord) -> Void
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

                                    TranscriptionHistoryCardView(
                                        record: record,
                                        onRetry: onRetry,
                                        onPlayRecording: onPlayRecording,
                                        onShowRecordingInFinder: onShowRecordingInFinder,
                                        onDeleteRecording: onDeleteRecording
                                    ) {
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
    var onRetry: ((TranscriptionRecord) -> Void)? = nil
    var onPlayRecording: ((TranscriptionRecord) -> Void)? = nil
    var onShowRecordingInFinder: ((TranscriptionRecord) -> Void)? = nil
    var onDeleteRecording: ((TranscriptionRecord) -> Void)? = nil
    let action: () -> Void

    @State private var isHovered = false

    private var showsHoverActions: Bool {
        isHovered && record.status == .success
    }

    private var showsInlineFailureActions: Bool {
        record.status != .success
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 14 : 16) {
            HStack(alignment: .top, spacing: 14) {
                brandBadge

                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        Text("Vox")
                            .font(.system(size: compact ? 15 : 17, weight: .semibold, design: .rounded))
                            .foregroundStyle(DashboardPalette.textMuted)

                        Spacer(minLength: 12)

                        if record.status == .success {
                            Text(record.summaryLabel)
                                .font(.system(size: compact ? 13 : 15, weight: .semibold, design: .monospaced))
                                .foregroundStyle(DashboardPalette.textMuted)
                        }
                    }

                    if record.status == .success {
                        Text(record.displayPreview)
                            .font(.system(size: compact ? 18 : 20, weight: .semibold, design: .monospaced))
                            .foregroundStyle(DashboardPalette.textPrimary)
                            .lineLimit(compact ? 2 : 3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        HStack(spacing: 14) {
                            HStack(spacing: 12) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(DashboardPalette.danger)

                                Text(record.compactFailureText)
                                    .font(.system(size: compact ? 16 : 18, weight: .semibold, design: .rounded))
                                    .foregroundStyle(DashboardPalette.textMuted)
                            }

                            if let onRetry, record.recordingURL != nil {
                                retryButton(action: { onRetry(record) })
                            }

                            Spacer(minLength: 0)
                        }
                    }
                }
            }

            if showsHoverActions {
                HStack(spacing: 10) {
                    Spacer()

                    if let onRetry, record.recordingURL != nil {
                        retryButton(action: { onRetry(record) })
                    }

                    iconButton(systemName: "doc.on.doc") {
                        copyText(record.displayPreview)
                    }

                    Menu {
                        Button("View details") {
                            action()
                        }

                        if let onPlayRecording, record.recordingURL != nil {
                            Button("Play recording") {
                                onPlayRecording(record)
                            }
                        }

                        if let onShowRecordingInFinder, record.recordingURL != nil {
                            Button("Show in Finder") {
                                onShowRecordingInFinder(record)
                            }
                        }

                        if let onDeleteRecording, record.recordingURL != nil {
                            Divider()
                            Button("Delete recording", role: .destructive) {
                                onDeleteRecording(record)
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(DashboardPalette.textMuted)
                            .frame(width: 38, height: 38)
                            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, compact ? 18 : 22)
        .padding(.vertical, compact ? 18 : 22)
        .frame(minHeight: compact ? 112 : 132, alignment: .topLeading)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(cardBorder, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onHover { hovered in
            withAnimation(.spring(response: 0.22, dampingFraction: 0.88)) {
                isHovered = hovered
            }
        }
        .onTapGesture(perform: action)
        .contextMenu {
            Button("View details") {
                action()
            }

            if let onRetry, record.recordingURL != nil {
                Button("Retry transcription") {
                    onRetry(record)
                }
            }

            if let onPlayRecording, record.recordingURL != nil {
                Button("Play recording") {
                    onPlayRecording(record)
                }
            }

            if let onShowRecordingInFinder, record.recordingURL != nil {
                Button("Show in Finder") {
                    onShowRecordingInFinder(record)
                }
            }

            if let onDeleteRecording, record.recordingURL != nil {
                Divider()
                Button("Delete recording", role: .destructive) {
                    onDeleteRecording(record)
                }
            }
        }
        .accessibilityIdentifier("dashboard.transcriptionList")
    }

    private var brandBadge: some View {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.96),
                        Color(red: 0.86, green: 0.88, blue: 0.9)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: 30, height: 30)
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(Color.white.opacity(0.22), lineWidth: 1)
            )
    }

    private var cardBackground: some ShapeStyle {
        LinearGradient(
            colors: [
                Color.white.opacity(isHovered ? 0.12 : 0.09),
                Color.white.opacity(isHovered ? 0.09 : 0.06)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var cardBorder: Color {
        Color.white.opacity(isHovered ? 0.08 : 0.03)
    }

    private func retryButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 15, weight: .medium))
                Text("Retry")
                    .font(.system(size: compact ? 16 : 18, weight: .medium, design: .monospaced))
            }
            .foregroundStyle(DashboardPalette.textPrimary)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(Color.black.opacity(0.28))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.white.opacity(0.05), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func iconButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(DashboardPalette.textMuted)
                .frame(width: 34, height: 34)
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func copyText(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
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
    var summaryLabel: String {
        let duration = totalDuration.map { Int(round($0)) } ?? 0
        return "\(duration)s • \(metricWordCount) word\(metricWordCount == 1 ? "" : "s")"
    }

    var compactFailureText: String {
        switch status {
        case .failed:
            return "Request failed"
        case .cancelled:
            return "Cancelled"
        case .dropped:
            return "Recording dropped"
        case .success:
            return displayPreview
        }
    }

    var metricWordCount: Int {
        let source = processedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? rawTranscript : processedText
        return source.split(whereSeparator: \.isWhitespace).count
    }
}
