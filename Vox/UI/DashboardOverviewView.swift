import SwiftUI

struct DashboardOverviewView: View {
    @ObservedObject var appModel: VoxAppModel
    let onOpenTranscripts: () -> Void

    @State private var selectedRange: DashboardRange = .thirtyDays
    @State private var selectedRecord: TranscriptionRecord?

    private var allRecords: [TranscriptionRecord] {
        appModel.transcriptionHistoryStore.records
    }

    private var filteredRecords: [TranscriptionRecord] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -selectedRange.dayCount + 1, to: Date()) ?? .distantPast
        return allRecords.filter { $0.createdAt >= cutoff }
    }

    private var summary: DashboardStatsSummary {
        DashboardStatsSummary(records: filteredRecords)
    }

    private var topBackendRows: [BackendUsageSummary] {
        Array(appModel.transcriptionMetrics.backendUsage.prefix(3))
    }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    MetricsCardsView(summary: summary)
                    activityBanner

                    HStack(alignment: .top, spacing: 24) {
                        topSourcesPanel
                        monthlyActivityPanel
                    }

                    recentTranscriptsSection
                }
                .padding(.vertical, 8)
                .padding(.trailing, 8)
            }

            TranscriptionDetailOverlay(
                selectedRecord: $selectedRecord,
                onPlayRecording: appModel.playRecording,
                onShowRecordingInFinder: appModel.showRecordingInFinder,
                onDeleteRecording: appModel.deleteRecording
            )
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Your stats")
                    .font(.system(size: 42, weight: .semibold, design: .rounded))
                    .foregroundStyle(DashboardPalette.textPrimary)
                    .accessibilityIdentifier("dashboard.overview.title")

                Text("Track how much you dictated, how quickly it moved, and which paths succeeded.")
                    .foregroundStyle(DashboardPalette.textMuted)
            }

            Spacer()

            Picker("Range", selection: $selectedRange) {
                ForEach(DashboardRange.allCases) { range in
                    Text(range.label).tag(range)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .dashboardPanel(fill: DashboardPalette.panelStrong, cornerRadius: 16)
        }
    }

    private var activityBanner: some View {
        Text(summary.bannerText(rangeLabel: selectedRange.label))
            .font(.system(size: 24, weight: .medium, design: .monospaced))
            .foregroundStyle(summary.totalWords == 0 ? DashboardPalette.accent : DashboardPalette.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
            .dashboardPanel(fill: Color.black.opacity(0.24), cornerRadius: 18)
    }

    private var topSourcesPanel: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Top sources")
                .font(.system(size: 26, weight: .semibold, design: .monospaced))
                .foregroundStyle(DashboardPalette.textPrimary)

            if topBackendRows.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "chart.bar.xaxis")
                        .font(.system(size: 34))
                        .foregroundStyle(DashboardPalette.textMuted)

                    Text("No sources yet")
                        .font(.system(size: 20, weight: .semibold, design: .monospaced))
                        .foregroundStyle(DashboardPalette.textMuted)

                    Text("Backend usage will appear here after your first completed transcription.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(DashboardPalette.textMuted)
                        .frame(maxWidth: 320)
                }
                .frame(maxWidth: .infinity, minHeight: 250)
                .dashboardPanel(fill: Color.black.opacity(0.18), cornerRadius: 22)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Grouped by transcription backend until app-source capture is added.")
                        .foregroundStyle(DashboardPalette.textMuted)

                    ForEach(Array(topBackendRows.enumerated()), id: \.element.id) { index, backend in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(backend.backend.title)
                                    .foregroundStyle(DashboardPalette.textPrimary)
                                Spacer()
                                Text("\(backend.count)")
                                    .foregroundStyle(DashboardPalette.textMuted)
                            }

                            GeometryReader { proxy in
                                let maxCount = CGFloat(topBackendRows.first?.count ?? 1)
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Color.white.opacity(0.08))
                                    .overlay(alignment: .leading) {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(index == 0 ? DashboardPalette.accent : DashboardPalette.accentSoft.opacity(0.72))
                                            .frame(width: proxy.size.width * CGFloat(backend.count) / max(maxCount, 1))
                                    }
                            }
                            .frame(height: 12)
                        }
                    }
                }
                .padding(22)
                .frame(maxWidth: .infinity, minHeight: 250, alignment: .topLeading)
                .dashboardPanel(fill: Color.black.opacity(0.18), cornerRadius: 22)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var monthlyActivityPanel: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Monthly activity")
                .font(.system(size: 26, weight: .semibold, design: .monospaced))
                .foregroundStyle(DashboardPalette.textPrimary)

            ActivityHeatmapView(records: filteredRecords, days: selectedRange.dayCount)

            HStack(spacing: 8) {
                Text("0 active days")
                    .foregroundStyle(DashboardPalette.textMuted)
                    .opacity(summary.activeDays == 0 ? 1 : 0)

                if summary.activeDays > 0 {
                    Text("\(summary.activeDays) active day\(summary.activeDays == 1 ? "" : "s")")
                        .foregroundStyle(DashboardPalette.textPrimary)
                }
            }
            .font(.system(size: 18, weight: .semibold, design: .monospaced))
        }
        .frame(width: 320, alignment: .leading)
    }

    private var recentTranscriptsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Recent transcripts")
                    .font(.system(size: 30, weight: .semibold, design: .monospaced))
                    .foregroundStyle(DashboardPalette.textPrimary)

                Spacer()

                Button("Open transcript history") {
                    onOpenTranscripts()
                }
                .buttonStyle(.plain)
                .foregroundStyle(DashboardPalette.accent)
            }

            if allRecords.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Nothing recorded yet.")
                        .font(.headline)
                        .foregroundStyle(DashboardPalette.textPrimary)
                    Text("Your latest sessions will land here once Vox completes a transcription.")
                        .foregroundStyle(DashboardPalette.textMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
                .dashboardPanel(fill: Color.black.opacity(0.18), cornerRadius: 22)
            } else {
                VStack(spacing: 18) {
                    ForEach(Array(allRecords.prefix(4))) { record in
                        HStack(alignment: .top, spacing: 18) {
                            Text(record.createdAt.formatted(.dateTime.hour().minute()))
                                .font(.system(size: 24, weight: .semibold, design: .rounded))
                                .foregroundStyle(DashboardPalette.textMuted)
                                .frame(width: 112, alignment: .leading)

                            TranscriptionHistoryCardView(
                                record: record,
                                compact: true,
                                onRetry: appModel.retryTranscription,
                                onPlayRecording: appModel.playRecording,
                                onShowRecordingInFinder: appModel.showRecordingInFinder,
                                onDeleteRecording: appModel.deleteRecording
                            ) {
                                selectedRecord = record
                            }
                        }
                    }
                }
            }
        }
    }
}

enum DashboardRange: String, CaseIterable, Identifiable {
    case sevenDays
    case thirtyDays
    case ninetyDays

    var id: String { rawValue }

    var dayCount: Int {
        switch self {
        case .sevenDays: return 7
        case .thirtyDays: return 30
        case .ninetyDays: return 90
        }
    }

    var label: String {
        switch self {
        case .sevenDays: return "7 days"
        case .thirtyDays: return "30 days"
        case .ninetyDays: return "90 days"
        }
    }
}

struct DashboardStatsSummary {
    let totalWords: Int
    let timeSaved: TimeInterval
    let averageWPM: Int
    let activeDays: Int

    init(records: [TranscriptionRecord]) {
        let successfulRecords = records.filter { $0.status == .success }
        totalWords = successfulRecords.reduce(0) { $0 + $1.metricWordCount }

        let recordingSeconds = successfulRecords.compactMap(\.recordingDuration).reduce(0, +)
        let pipelineSeconds = successfulRecords.compactMap(\.totalDuration).reduce(0, +)
        let typingSeconds = Double(totalWords) / 40.0 * 60.0
        timeSaved = max(0, typingSeconds - pipelineSeconds)
        averageWPM = recordingSeconds > 0 ? Int(round(Double(totalWords) / (recordingSeconds / 60.0))) : 0

        let days = Set(
            records.map { Calendar.current.startOfDay(for: $0.createdAt) }
        )
        activeDays = days.count
    }

    func bannerText(rangeLabel: String) -> String {
        if totalWords == 0 {
            return "Start writing in the next \(rangeLabel.lowercased()) to see your progress."
        }

        return "\(totalWords) words captured in the last \(rangeLabel.lowercased())."
    }
}

private struct ActivityHeatmapView: View {
    let rows: [[ActivityCell]]

    init(records: [TranscriptionRecord], days: Int) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let start = calendar.date(byAdding: .day, value: -(days - 1), to: today) ?? today

        let counts = Dictionary(
            grouping: records,
            by: { calendar.startOfDay(for: $0.createdAt) }
        )
        .mapValues(\.count)

        var allCells: [ActivityCell] = []
        for offset in 0..<days {
            let date = calendar.date(byAdding: .day, value: offset, to: start) ?? today
            allCells.append(ActivityCell(date: date, count: counts[date] ?? 0))
        }

        var chunked: [[ActivityCell]] = []
        var current = allCells
        while !current.isEmpty {
            chunked.append(Array(current.prefix(7)))
            current.removeFirst(min(7, current.count))
        }
        rows = chunked
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                ForEach(["S", "M", "T", "W", "T", "F", "S"], id: \.self) { value in
                    Text(value)
                        .font(.system(size: 16, weight: .medium, design: .monospaced))
                        .foregroundStyle(DashboardPalette.textMuted)
                        .frame(width: 24)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 10) {
                        ForEach(row) { cell in
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(cell.color)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .stroke(cell.stroke, lineWidth: 1)
                                )
                                .frame(width: 24, height: 24)
                                .help(cell.tooltip)
                        }
                    }
                }
            }
        }
        .padding(22)
        .dashboardPanel(fill: Color.black.opacity(0.18), cornerRadius: 22)
    }
}

private struct ActivityCell: Identifiable {
    let date: Date
    let count: Int

    var id: Date { date }

    var color: Color {
        switch count {
        case 0:
            return Color.black.opacity(0.24)
        case 1:
            return DashboardPalette.accent.opacity(0.24)
        case 2...3:
            return DashboardPalette.accent.opacity(0.55)
        default:
            return DashboardPalette.accent
        }
    }

    var stroke: Color {
        count == 0 ? DashboardPalette.panelBorder : DashboardPalette.accent.opacity(0.92)
    }

    var tooltip: String {
        "\(date.formatted(date: .abbreviated, time: .omitted)): \(count) session\(count == 1 ? "" : "s")"
    }
}

private extension TranscriptionRecord {
    var metricWordCount: Int {
        let source = processedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? rawTranscript : processedText
        return source.split(whereSeparator: \.isWhitespace).count
    }
}
