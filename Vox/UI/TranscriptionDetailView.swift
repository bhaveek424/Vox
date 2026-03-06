import AppKit
import SwiftUI

struct TranscriptionDetailView: View {
    let record: TranscriptionRecord?
    var onPlayRecording: ((TranscriptionRecord) -> Void)? = nil
    var onShowRecordingInFinder: ((TranscriptionRecord) -> Void)? = nil
    var onDeleteRecording: ((TranscriptionRecord) -> Void)? = nil

    var body: some View {
        Group {
            if let record {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header(for: record)
                        if record.recordingURL != nil {
                            recordingSection(for: record)
                        }
                        backendSection(for: record)
                        timingsSection(for: record)
                        transcriptSection(
                            title: "Processed Transcript",
                            text: record.processedText,
                            copyLabel: "Copy Processed"
                        )
                        transcriptSection(
                            title: "Raw Transcript",
                            text: record.rawTranscript,
                            copyLabel: "Copy Raw"
                        )

                        if let warning = record.warning, !warning.isEmpty {
                            messageSection(
                                title: "Warning",
                                text: warning,
                                tint: .orange
                            )
                        }

                        if let error = record.error, !error.isEmpty {
                            messageSection(
                                title: "Error",
                                text: error,
                                tint: .red
                            )
                        }
                    }
                    .padding(20)
                }
                .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                ContentUnavailableView(
                    "Select a transcription",
                    systemImage: "sidebar.left",
                    description: Text("Choose a row to inspect the full transcript, timing breakdown, and backend outcome.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(DashboardPalette.detailBackground)
        .accessibilityIdentifier("dashboard.transcriptionDetail")
    }

    private func recordingSection(for record: TranscriptionRecord) -> some View {
        GroupBox("Recording") {
            HStack(spacing: 10) {
                Button("Play recording") {
                    onPlayRecording?(record)
                }

                Button("Show in Finder") {
                    onShowRecordingInFinder?(record)
                }

                Button("Delete recording", role: .destructive) {
                    onDeleteRecording?(record)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func header(for record: TranscriptionRecord) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Text(record.displayPreview)
                    .font(.title3.weight(.semibold))
                    .textSelection(.enabled)

                HStack(spacing: 10) {
                    statusPill(for: record.status)
                    Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(DashboardPalette.textMuted)
                }
            }

            Spacer()
        }
        .foregroundStyle(DashboardPalette.textPrimary)
    }

    private func backendSection(for record: TranscriptionRecord) -> some View {
        GroupBox("Backend") {
            VStack(alignment: .leading, spacing: 10) {
                detailRow("Selected", value: record.selectedBackend.title)
                detailRow("Effective", value: record.effectiveBackend?.title ?? "Not reached")
                detailRow("Fallback", value: record.didFallback ? "Yes" : "No")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func timingsSection(for record: TranscriptionRecord) -> some View {
        GroupBox("Timing Breakdown") {
            VStack(alignment: .leading, spacing: 10) {
                detailRow("Recording", value: formatDuration(record.recordingDuration))
                detailRow("Transcription", value: formatDuration(record.transcriptionDuration))
                detailRow("Processing", value: formatDuration(record.processingDuration))
                detailRow("Paste", value: formatDuration(record.pasteDuration))
                detailRow("Total", value: formatDuration(record.totalDuration))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func transcriptSection(title: String, text: String, copyLabel: String) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title)
                        .font(.headline)
                    Spacer()
                    Button(copyLabel) {
                        copyToPasteboard(text)
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Text(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "No text recorded." : text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func messageSection(title: String, text: String, tint: Color) -> some View {
        GroupBox(title) {
            Text(text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(tint)
                .textSelection(.enabled)
        }
    }

    private func detailRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(DashboardPalette.textMuted)
            Spacer()
            Text(value)
                .fontWeight(.medium)
                .foregroundStyle(DashboardPalette.textPrimary)
        }
    }

    private func statusPill(for status: TranscriptionStatus) -> some View {
        Text(status.title)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(statusColor(for: status).opacity(0.15))
            .foregroundStyle(statusColor(for: status))
            .clipShape(Capsule())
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

    private func formatDuration(_ duration: TimeInterval?) -> String {
        guard let duration else { return "n/a" }
        return String(format: "%.2fs", duration)
    }

    private func copyToPasteboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}

struct TranscriptionDetailOverlay: View {
    @Binding var selectedRecord: TranscriptionRecord?
    var onPlayRecording: ((TranscriptionRecord) -> Void)? = nil
    var onShowRecordingInFinder: ((TranscriptionRecord) -> Void)? = nil
    var onDeleteRecording: ((TranscriptionRecord) -> Void)? = nil

    var body: some View {
        if let record = selectedRecord {
            ZStack {
                Color.black.opacity(0.58)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedRecord = nil
                    }

                VStack(spacing: 0) {
                    HStack {
                        Spacer()

                        Button {
                            selectedRecord = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(DashboardPalette.textPrimary)
                                .frame(width: 32, height: 32)
                                .background(Color.white.opacity(0.08))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut(.cancelAction)
                    }
                    .padding(18)
                    .padding(.bottom, -6)

                    TranscriptionDetailView(
                        record: record,
                        onPlayRecording: onPlayRecording,
                        onShowRecordingInFinder: onShowRecordingInFinder,
                        onDeleteRecording: { record in
                            onDeleteRecording?(record)
                            selectedRecord = record.withRecordingFilePath(nil)
                        }
                    )
                        .frame(minWidth: 680, minHeight: 520)
                }
                .frame(maxWidth: 1040, maxHeight: 760)
                .background(DashboardPalette.detailBackground)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(DashboardPalette.panelBorder.opacity(0.9), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.35), radius: 40, y: 18)
                .padding(40)
            }
            .transition(.opacity)
            .zIndex(1)
        }
    }
}
