import Combine
import Foundation
import OSLog

@MainActor
final class TranscriptionHistoryStore: ObservableObject {
    @Published private(set) var records: [TranscriptionRecord]
    @Published private(set) var metrics: TranscriptionMetrics

    private let fileURL: URL
    private let maxRecordCount: Int
    private let fileManager: FileManager
    private let logger: Logger
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(
        fileURL: URL? = nil,
        maxRecordCount: Int = 500,
        fileManager: FileManager = .default
    ) {
        let logger = Logger(subsystem: "Vox", category: "TranscriptionHistory")
        self.fileURL = fileURL ?? Self.defaultFileURL(fileManager: fileManager)
        self.maxRecordCount = maxRecordCount
        self.fileManager = fileManager
        self.logger = logger

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder

        let loadedRecords = Self.loadRecords(
            from: self.fileURL,
            decoder: decoder,
            logger: logger
        )
        let boundedRecords = Array(
            loadedRecords
                .sorted { $0.createdAt > $1.createdAt }
                .prefix(maxRecordCount)
        )
        let reconciliation = Self.reconcileRecordingFiles(
            in: boundedRecords,
            fileManager: fileManager,
            logger: logger
        )
        records = reconciliation.records
        metrics = TranscriptionMetricsCalculator.calculate(from: reconciliation.records)

        if reconciliation.didChange {
            persistRecords()
        }
    }

    func append(_ record: TranscriptionRecord) {
        records.insert(record, at: 0)
        if records.count > maxRecordCount {
            records.removeLast(records.count - maxRecordCount)
        }
        pruneExpiredRecordings()
        persistRecords()
    }

    func clear() {
        records.forEach(deleteRecordingFileIfPresent)
        records = []
        persistRecords()
    }

    func deleteRecording(for id: UUID) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }

        deleteRecordingFileIfPresent(records[index])
        records[index] = records[index].withRecordingFilePath(nil)
        persistRecords()
    }

    private func persistRecords() {
        metrics = TranscriptionMetricsCalculator.calculate(from: records)

        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try encoder.encode(records)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            logger.error("Failed to persist transcription history: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func pruneExpiredRecordings() {
        let reconciliation = Self.reconcileRecordingFiles(
            in: records,
            fileManager: fileManager,
            logger: logger
        )

        if reconciliation.didChange {
            records = reconciliation.records
        }
    }

    private func deleteRecordingFileIfPresent(_ record: TranscriptionRecord) {
        guard let recordingURL = record.recordingURL else { return }

        do {
            if fileManager.fileExists(atPath: recordingURL.path) {
                try fileManager.removeItem(at: recordingURL)
            }
        } catch {
            logger.error("Failed to delete recording file \(recordingURL.path, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func loadRecords(
        from fileURL: URL,
        decoder: JSONDecoder,
        logger: Logger
    ) -> [TranscriptionRecord] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return []
        }

        do {
            let data = try Data(contentsOf: fileURL)
            return try decoder.decode([TranscriptionRecord].self, from: data)
        } catch {
            logger.error("Failed to load transcription history: \(error.localizedDescription, privacy: .public)")
            return []
        }
    }

    private static func defaultFileURL(fileManager: FileManager) -> URL {
        let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return appSupportURL
            .appendingPathComponent("Vox", isDirectory: true)
            .appendingPathComponent("transcription-history.json", isDirectory: false)
    }

    private static func reconcileRecordingFiles(
        in records: [TranscriptionRecord],
        fileManager: FileManager,
        logger: Logger
    ) -> (records: [TranscriptionRecord], didChange: Bool) {
        let expiredPaths = RecordingArchive.purgeExpiredRecordings(
            fileManager: fileManager,
            logger: logger
        )

        var didChange = false
        let updatedRecords = records.map { record in
            guard let recordingURL = record.recordingURL else { return record }

            let standardizedPath = recordingURL.standardizedFileURL.path
            let fileExists = fileManager.fileExists(atPath: standardizedPath)
            guard expiredPaths.contains(standardizedPath) || !fileExists else {
                return record
            }

            didChange = true
            return record.withRecordingFilePath(nil)
        }

        return (updatedRecords, didChange)
    }
}
