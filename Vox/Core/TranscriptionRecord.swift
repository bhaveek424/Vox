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
}
