import Foundation

/// Adapter that wraps the existing `RuleBasedTextProcessor` behind the async
/// `PostProcessor` interface.  Always reports `.deterministic` as the
/// effective backend.
final class DeterministicPostProcessor: PostProcessor {
    private let ruleProcessor = RuleBasedTextProcessor()

    func process(
        raw: String,
        backend: PostProcessingBackend,
        context: PostProcessingContext
    ) async -> PostProcessingResult {
        let cleaned = ruleProcessor.process(raw: raw)
        return PostProcessingResult(
            text: cleaned,
            selectedBackend: backend,
            effectiveBackend: .deterministic,
            warning: nil
        )
    }
}
