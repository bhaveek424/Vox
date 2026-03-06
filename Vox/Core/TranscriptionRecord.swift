import Foundation

enum TranscriptionStatus: String, Codable, CaseIterable, Sendable {
    case success
    case failed
    case cancelled
    case dropped

    var title: String {
        switch self {
        case .success:
            return "Success"
        case .failed:
            return "Failed"
        case .cancelled:
            return "Cancelled"
        case .dropped:
            return "Dropped"
        }
    }
}

struct DictationSessionOutcome: Identifiable, Equatable, Sendable {
    let id: UUID
    let createdAt: Date
    let recordingFilePath: String?
    let rawTranscript: String
    let processedText: String
    let selectedBackend: PostProcessingBackend
    let effectiveBackend: PostProcessingBackend?
    let warning: String?
    let error: String?
    let recordingDuration: TimeInterval?
    let transcriptionDuration: TimeInterval?
    let processingDuration: TimeInterval?
    let pasteDuration: TimeInterval?
    let totalDuration: TimeInterval?
    let status: TranscriptionStatus
}

struct TranscriptionRecord: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let createdAt: Date
    let recordingFilePath: String?
    let rawTranscript: String
    let processedText: String
    let selectedBackend: PostProcessingBackend
    let effectiveBackend: PostProcessingBackend?
    let warning: String?
    let error: String?
    let recordingDuration: TimeInterval?
    let transcriptionDuration: TimeInterval?
    let processingDuration: TimeInterval?
    let pasteDuration: TimeInterval?
    let totalDuration: TimeInterval?
    let status: TranscriptionStatus

    init(outcome: DictationSessionOutcome) {
        id = outcome.id
        createdAt = outcome.createdAt
        recordingFilePath = outcome.recordingFilePath
        rawTranscript = outcome.rawTranscript
        processedText = outcome.processedText
        selectedBackend = outcome.selectedBackend
        effectiveBackend = outcome.effectiveBackend
        warning = outcome.warning
        error = outcome.error
        recordingDuration = outcome.recordingDuration
        transcriptionDuration = outcome.transcriptionDuration
        processingDuration = outcome.processingDuration
        pasteDuration = outcome.pasteDuration
        totalDuration = outcome.totalDuration
        status = outcome.status
    }

    init(
        id: UUID,
        createdAt: Date,
        recordingFilePath: String?,
        rawTranscript: String,
        processedText: String,
        selectedBackend: PostProcessingBackend,
        effectiveBackend: PostProcessingBackend?,
        warning: String?,
        error: String?,
        recordingDuration: TimeInterval?,
        transcriptionDuration: TimeInterval?,
        processingDuration: TimeInterval?,
        pasteDuration: TimeInterval?,
        totalDuration: TimeInterval?,
        status: TranscriptionStatus
    ) {
        self.id = id
        self.createdAt = createdAt
        self.recordingFilePath = recordingFilePath
        self.rawTranscript = rawTranscript
        self.processedText = processedText
        self.selectedBackend = selectedBackend
        self.effectiveBackend = effectiveBackend
        self.warning = warning
        self.error = error
        self.recordingDuration = recordingDuration
        self.transcriptionDuration = transcriptionDuration
        self.processingDuration = processingDuration
        self.pasteDuration = pasteDuration
        self.totalDuration = totalDuration
        self.status = status
    }

    var didFallback: Bool {
        guard let effectiveBackend else { return false }
        return effectiveBackend != selectedBackend
    }

    var displayPreview: String {
        let trimmedProcessed = processedText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedProcessed.isEmpty {
            return trimmedProcessed
        }

        let trimmedRaw = rawTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedRaw.isEmpty {
            return trimmedRaw
        }

        if let error, !error.isEmpty {
            return error
        }

        return status.title
    }

    var backendUsedForMetrics: PostProcessingBackend {
        effectiveBackend ?? selectedBackend
    }

    var recordingURL: URL? {
        guard let recordingFilePath, !recordingFilePath.isEmpty else { return nil }
        return URL(fileURLWithPath: recordingFilePath).standardizedFileURL
    }

    func withRecordingFilePath(_ recordingFilePath: String?) -> TranscriptionRecord {
        TranscriptionRecord(
            id: id,
            createdAt: createdAt,
            recordingFilePath: recordingFilePath,
            rawTranscript: rawTranscript,
            processedText: processedText,
            selectedBackend: selectedBackend,
            effectiveBackend: effectiveBackend,
            warning: warning,
            error: error,
            recordingDuration: recordingDuration,
            transcriptionDuration: transcriptionDuration,
            processingDuration: processingDuration,
            pasteDuration: pasteDuration,
            totalDuration: totalDuration,
            status: status
        )
    }
}
