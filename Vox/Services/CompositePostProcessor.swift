import Foundation
import OSLog

/// Central post-processing router.  Delegates to the backend matching the
/// caller's selection.  If the selected backend is unavailable or returns an
/// empty result, falls back to deterministic processing with a warning.
@MainActor
final class CompositePostProcessor: PostProcessor {
    private let logger = Logger(subsystem: "Vox", category: "PostProcessor")

    /// Registered backend processors, keyed by backend type.
    /// Deterministic is always present; others are added as features ship.
    private var backends: [PostProcessingBackend: PostProcessor] = [:]

    /// Hard fallback — always available.
    private let deterministicProcessor = DeterministicPostProcessor()

    init() {
        backends[.deterministic] = deterministicProcessor
        backends[.apple] = AppleFoundationPostProcessor()
    }

    // MARK: - Backend Registration

    /// Register or replace a backend processor.
    func register(_ processor: PostProcessor, for backend: PostProcessingBackend) {
        backends[backend] = processor
    }

    // MARK: - PostProcessor

    nonisolated func process(
        raw: String,
        backend: PostProcessingBackend,
        context: PostProcessingContext
    ) async -> PostProcessingResult {
        // Route to selected backend if registered.
        if let selected = await backends(for: backend) {
            let result = await selected.process(raw: raw, backend: backend, context: context)

            // Guard against empty AI output — treat as failure.
            let trimmed = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return result
            }

            // Empty output → fall through to deterministic.
            await log("Empty output from \(backend.rawValue), falling back to deterministic")
        } else {
            await log("\(backend.rawValue) backend not available, falling back to deterministic")
        }

        // Deterministic fallback.
        let fallbackResult = await deterministicProcessor.process(
            raw: raw,
            backend: backend,
            context: context
        )
        return PostProcessingResult(
            text: fallbackResult.text,
            selectedBackend: backend,
            effectiveBackend: .deterministic,
            warning: "\(backend.rawValue.capitalized) unavailable — used deterministic fallback"
        )
    }

    // MARK: - Helpers

    private func backends(for backend: PostProcessingBackend) -> PostProcessor? {
        backends[backend]
    }

    private func log(_ message: String) {
        logger.warning("\(message, privacy: .public)")
    }

    nonisolated func prepare(
        backend: PostProcessingBackend,
        context: PostProcessingContext
    ) async {
        guard let selected = await backends(for: backend) else { return }
        await selected.prepare(backend: backend, context: context)
    }
}
