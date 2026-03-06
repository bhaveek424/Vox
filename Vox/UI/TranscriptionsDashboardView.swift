import SwiftUI

struct TranscriptionsDashboardView: View {
    @ObservedObject var appModel: VoxAppModel

    @State private var searchText = ""
    @State private var selectedRecord: TranscriptionRecord?
    @State private var isShowingClearHistoryConfirmation = false

    private var records: [TranscriptionRecord] {
        appModel.transcriptionHistoryStore.records
    }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(spacing: 16) {
                        HStack(spacing: 14) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 22, weight: .medium))
                                .foregroundStyle(DashboardPalette.textMuted)

                            TextField("", text: $searchText, prompt: Text("Search transcripts by word or sentence").foregroundStyle(DashboardPalette.textMuted))
                                .textFieldStyle(.plain)
                                .font(.system(size: 24, weight: .semibold, design: .monospaced))
                                .foregroundStyle(DashboardPalette.textPrimary)
                        }
                        .padding(.horizontal, 22)
                        .padding(.vertical, 22)
                        .dashboardPanel(fill: Color.black.opacity(0.24), cornerRadius: 22)

                        Button("Clear history", role: .destructive) {
                            isShowingClearHistoryConfirmation = true
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(records.isEmpty ? DashboardPalette.textMuted : DashboardPalette.danger)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .dashboardPanel(fill: DashboardPalette.panelStrong, cornerRadius: 16)
                        .disabled(records.isEmpty)
                    }

                    HStack(spacing: 12) {
                        Image(systemName: "info.circle")
                            .foregroundStyle(DashboardPalette.textMuted)
                        Text("Audio files are kept locally for 14 days, then deleted automatically. You can also delete a retained recording yourself.")
                            .foregroundStyle(DashboardPalette.textMuted)
                    }
                    .font(.system(size: 18, weight: .medium, design: .rounded))
                    .padding(.horizontal, 22)
                    .padding(.vertical, 18)
                    .dashboardPanel(fill: Color.black.opacity(0.16), cornerRadius: 18)

                    Text("Transcriptions")
                        .font(.system(size: 1, weight: .regular))
                        .foregroundStyle(.clear)
                        .accessibilityIdentifier("dashboard.transcriptions.title")

                    TranscriptionListView(
                        sections: filteredRecords.groupedByDay(),
                        emptyState: emptyState,
                        onRetry: appModel.retryTranscription,
                        onPlayRecording: appModel.playRecording,
                        onShowRecordingInFinder: appModel.showRecordingInFinder,
                        onDeleteRecording: appModel.deleteRecording,
                        onSelect: { record in
                            selectedRecord = record
                        }
                    )
                }
            }

            TranscriptionDetailOverlay(
                selectedRecord: $selectedRecord,
                onPlayRecording: appModel.playRecording,
                onShowRecordingInFinder: appModel.showRecordingInFinder,
                onDeleteRecording: appModel.deleteRecording
            )
        }
        .alert("Clear transcription history?", isPresented: $isShowingClearHistoryConfirmation) {
            Button("Clear History", role: .destructive) {
                appModel.transcriptionHistoryStore.clear()
                selectedRecord = nil
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the locally stored transcription history from the dashboard.")
        }
        .padding(.vertical, 8)
        .padding(.trailing, 8)
    }

    private var filteredRecords: [TranscriptionRecord] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return records }

        return records.filter { record in
            let haystack = [
                record.processedText,
                record.rawTranscript,
                record.error ?? "",
                record.warning ?? "",
                record.selectedBackend.title,
                record.effectiveBackend?.title ?? ""
            ]
            .joined(separator: "\n")

            return haystack.localizedCaseInsensitiveContains(query)
        }
    }

    private var emptyState: EmptyState {
        if records.isEmpty {
            return EmptyState(
                title: "No transcription history yet",
                message: "Dictation attempts will appear here after you start using Vox."
            )
        }

        return EmptyState(
            title: "No transcripts match your search",
            message: "Try a shorter phrase or search by backend, warning text, or transcript content."
        )
    }
}
