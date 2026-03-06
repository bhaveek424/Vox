import Foundation
import Testing
@testable import Vox

@MainActor
struct TranscriptionHistoryStoreTests {
    @Test
    func appendPersistsAndReloadsRecords() throws {
        let fileURL = makeFileURL()
        let store = TranscriptionHistoryStore(fileURL: fileURL, maxRecordCount: 10)
        let record = makeRecord(
            createdAt: Date(timeIntervalSince1970: 100),
            selectedBackend: .apple,
            effectiveBackend: .deterministic,
            status: .success
        )

        store.append(record)

        let reloadedStore = TranscriptionHistoryStore(fileURL: fileURL, maxRecordCount: 10)

        #expect(reloadedStore.records == [record])
        #expect(reloadedStore.metrics.totalCount == 1)
        #expect(reloadedStore.metrics.fallbackCount == 1)
    }

    @Test
    func retentionCapKeepsNewestRecords() throws {
        let fileURL = makeFileURL()
        let store = TranscriptionHistoryStore(fileURL: fileURL, maxRecordCount: 2)
        let first = makeRecord(createdAt: Date(timeIntervalSince1970: 100), status: .success)
        let second = makeRecord(createdAt: Date(timeIntervalSince1970: 200), status: .failed)
        let third = makeRecord(createdAt: Date(timeIntervalSince1970: 300), status: .cancelled)

        store.append(first)
        store.append(second)
        store.append(third)

        #expect(store.records.map(\.id) == [third.id, second.id])
    }

    private func makeFileURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("history.json", isDirectory: false)
    }

    private func makeRecord(
        createdAt: Date,
        selectedBackend: PostProcessingBackend = .deterministic,
        effectiveBackend: PostProcessingBackend? = .deterministic,
        status: TranscriptionStatus
    ) -> TranscriptionRecord {
        TranscriptionRecord(
            outcome: DictationSessionOutcome(
                id: UUID(),
                createdAt: createdAt,
                rawTranscript: "raw",
                processedText: "processed",
                selectedBackend: selectedBackend,
                effectiveBackend: effectiveBackend,
                warning: effectiveBackend != selectedBackend ? "Fallback occurred" : nil,
                error: status == .failed ? "Failure" : nil,
                recordingDuration: 0.5,
                transcriptionDuration: 0.4,
                processingDuration: 0.2,
                pasteDuration: 0.1,
                totalDuration: 1.2,
                status: status
            )
        )
    }
}
