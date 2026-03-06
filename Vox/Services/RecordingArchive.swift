import Foundation
import OSLog

enum RecordingArchive {
    static let retentionDays = 14

    static func newRecordingURL(fileManager: FileManager = .default) throws -> URL {
        try recordingsDirectory(fileManager: fileManager)
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("m4a")
    }

    @discardableResult
    static func purgeExpiredRecordings(
        fileManager: FileManager = .default,
        logger: Logger? = nil,
        now: Date = Date()
    ) -> Set<String> {
        let directoryURL: URL

        do {
            directoryURL = try recordingsDirectory(fileManager: fileManager)
        } catch {
            logger?.error("Failed to create recordings directory: \(error.localizedDescription, privacy: .public)")
            return []
        }

        let expirationCutoff = now.addingTimeInterval(-Double(retentionDays) * 24 * 60 * 60)

        let fileURLs: [URL]
        do {
            fileURLs = try fileManager.contentsOfDirectory(
                at: directoryURL,
                includingPropertiesForKeys: [.contentModificationDateKey, .creationDateKey],
                options: [.skipsHiddenFiles]
            )
        } catch {
            logger?.error("Failed to enumerate recordings directory: \(error.localizedDescription, privacy: .public)")
            return []
        }

        var deletedPaths = Set<String>()

        for fileURL in fileURLs {
            do {
                let values = try fileURL.resourceValues(forKeys: [.contentModificationDateKey, .creationDateKey])
                let fileDate = values.contentModificationDate ?? values.creationDate ?? .distantPast

                guard fileDate < expirationCutoff else { continue }

                try fileManager.removeItem(at: fileURL)
                deletedPaths.insert(fileURL.standardizedFileURL.path)
            } catch {
                logger?.error("Failed to remove expired recording \(fileURL.path, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }

        return deletedPaths
    }

    static func recordingsDirectory(fileManager: FileManager = .default) throws -> URL {
        let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directoryURL = appSupportURL
            .appendingPathComponent("Vox", isDirectory: true)
            .appendingPathComponent("recordings", isDirectory: true)

        try fileManager.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )

        return directoryURL
    }
}
