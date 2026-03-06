import Foundation
import Testing
@testable import Vox

struct TranscriptionMetricsCalculatorTests {
    @Test
    func calculatesCountsAveragesAndBackendUsage() {
        let records = [
            makeRecord(
                createdAt: Date(timeIntervalSince1970: 200),
                selectedBackend: .apple,
                effectiveBackend: .apple,
                totalDuration: 2.0,
                transcriptionDuration: 1.0,
                processingDuration: 0.4,
                status: .success
            ),
            makeRecord(
                createdAt: Date(timeIntervalSince1970: 150),
                selectedBackend: .apple,
                effectiveBackend: .deterministic,
                totalDuration: 4.0,
                transcriptionDuration: 2.0,
                processingDuration: 0.8,
                status: .success
            ),
            makeRecord(
                createdAt: Date(timeIntervalSince1970: 100),
                selectedBackend: .deterministic,
                effectiveBackend: nil,
                totalDuration: nil,
                transcriptionDuration: nil,
                processingDuration: nil,
                status: .failed
            )
        ]

        let metrics = TranscriptionMetricsCalculator.calculate(from: records)

        #expect(metrics.totalCount == 3)
        #expect(metrics.successCount == 2)
        #expect(metrics.failedCount == 1)
        #expect(metrics.fallbackCount == 1)
        #expect(metrics.averageTotalTime == 3.0)
        #expect(metrics.averageTranscriptionTime == 1.5)
        #expect(metrics.averageProcessingTime == 0.6)
        #expect(metrics.backendUsage.count == 2)
        #expect(metrics.backendUsage.first?.backend == .deterministic)
        #expect(metrics.lastTranscriptionAt == Date(timeIntervalSince1970: 200))
    }

    private func makeRecord(
        createdAt: Date,
        selectedBackend: PostProcessingBackend,
        effectiveBackend: PostProcessingBackend?,
        totalDuration: TimeInterval?,
        transcriptionDuration: TimeInterval?,
        processingDuration: TimeInterval?,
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
                warning: effectiveBackend != nil && effectiveBackend != selectedBackend ? "Fallback" : nil,
                error: status == .failed ? "Failure" : nil,
                recordingDuration: 0.4,
                transcriptionDuration: transcriptionDuration,
                processingDuration: processingDuration,
                pasteDuration: 0.1,
                totalDuration: totalDuration,
                status: status
            )
        )
    }
}
