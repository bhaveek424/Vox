import Foundation

struct BackendUsageSummary: Identifiable, Equatable, Sendable {
    let backend: PostProcessingBackend
    let count: Int

    var id: PostProcessingBackend { backend }

    var label: String {
        "\(backend.shortTitle) \(count)"
    }
}

struct TranscriptionMetrics: Equatable, Sendable {
    let totalCount: Int
    let successCount: Int
    let failedCount: Int
    let cancelledCount: Int
    let droppedCount: Int
    let fallbackCount: Int
    let averageTotalTime: TimeInterval?
    let averageTranscriptionTime: TimeInterval?
    let averageProcessingTime: TimeInterval?
    let backendUsage: [BackendUsageSummary]
    let lastTranscriptionAt: Date?

    static let empty = TranscriptionMetrics(
        totalCount: 0,
        successCount: 0,
        failedCount: 0,
        cancelledCount: 0,
        droppedCount: 0,
        fallbackCount: 0,
        averageTotalTime: nil,
        averageTranscriptionTime: nil,
        averageProcessingTime: nil,
        backendUsage: [],
        lastTranscriptionAt: nil
    )
}

enum TranscriptionMetricsCalculator {
    static func calculate(from records: [TranscriptionRecord]) -> TranscriptionMetrics {
        guard !records.isEmpty else { return .empty }

        let successes = records.filter { $0.status == .success }
        let backendUsage = Dictionary(records.map { ($0.backendUsedForMetrics, 1) }, uniquingKeysWith: +)
            .map { BackendUsageSummary(backend: $0.key, count: $0.value) }
            .sorted { lhs, rhs in
                if lhs.count == rhs.count {
                    return lhs.backend.rawValue < rhs.backend.rawValue
                }
                return lhs.count > rhs.count
            }

        return TranscriptionMetrics(
            totalCount: records.count,
            successCount: successes.count,
            failedCount: records.filter { $0.status == .failed }.count,
            cancelledCount: records.filter { $0.status == .cancelled }.count,
            droppedCount: records.filter { $0.status == .dropped }.count,
            fallbackCount: records.filter(\.didFallback).count,
            averageTotalTime: average(for: successes, keyPath: \.totalDuration),
            averageTranscriptionTime: average(for: successes, keyPath: \.transcriptionDuration),
            averageProcessingTime: average(for: successes, keyPath: \.processingDuration),
            backendUsage: backendUsage,
            lastTranscriptionAt: records.first?.createdAt
        )
    }

    private static func average(
        for records: [TranscriptionRecord],
        keyPath: KeyPath<TranscriptionRecord, TimeInterval?>
    ) -> TimeInterval? {
        let values = records.compactMap { $0[keyPath: keyPath] }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }
}
