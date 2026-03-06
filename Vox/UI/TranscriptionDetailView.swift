import AppKit
import SwiftUI

struct TranscriptionDetailView: View {
    let record: TranscriptionRecord?

    var body: some View {
        Group {
            if let record {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header(for: record)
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
        .background(Color(nsColor: .textBackgroundColor))
        .accessibilityIdentifier("dashboard.transcriptionDetail")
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
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()
        }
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
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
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
            return .green
        case .failed:
            return .red
        case .cancelled:
            return .orange
        case .dropped:
            return .secondary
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
