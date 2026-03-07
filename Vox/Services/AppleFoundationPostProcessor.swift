import Foundation
import OSLog

#if canImport(FoundationModels)
import FoundationModels
#endif

enum ApplePostProcessingLocaleResolver {
    static func resolve(
        requested: Locale,
        preferredLanguageIdentifiers: [String],
        supports: (Locale) -> Bool
    ) -> Locale? {
        for candidate in candidateLocales(
            requested: requested,
            preferredLanguageIdentifiers: preferredLanguageIdentifiers
        ) {
            if supports(candidate) {
                return candidate
            }
        }

        return nil
    }

    private static func candidateLocales(
        requested: Locale,
        preferredLanguageIdentifiers: [String]
    ) -> [Locale] {
        var locales: [Locale] = []
        var seenIdentifiers = Set<String>()

        func append(identifier: String) {
            let normalized = identifier
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "-", with: "_")
            guard !normalized.isEmpty else { return }
            guard seenIdentifiers.insert(normalized).inserted else { return }
            locales.append(Locale(identifier: normalized))
        }

        func append(locale: Locale) {
            append(identifier: locale.identifier)

            if let languageIdentifier = languageIdentifier(from: locale.identifier) {
                append(identifier: languageIdentifier)
            }
        }

        append(locale: requested)

        for identifier in preferredLanguageIdentifiers {
            append(identifier: identifier)
        }

        return locales
    }

    private static func languageIdentifier(from identifier: String) -> String? {
        let normalized = identifier.replacingOccurrences(of: "_", with: "-")
        guard let prefix = normalized.split(separator: "-").first else { return nil }
        let languageIdentifier = String(prefix)
        return languageIdentifier.isEmpty ? nil : languageIdentifier
    }
}

/// Post-processor backed by Apple Intelligence (Foundation Models framework).
/// Availability is gated at runtime—returns a deterministic fallback when
/// Foundation Models is not available on the current device/OS.
final class AppleFoundationPostProcessor: PostProcessor {
    private enum ApplePostProcessingError: LocalizedError {
        case timedOut

        var errorDescription: String? {
            switch self {
            case .timedOut:
                return "Apple Intelligence timed out"
            }
        }
    }

    private static let conservativeInstructions = """
    You clean up dictated transcript text conservatively.
    Preserve meaning, order, and facts exactly.
    Remove only filler disfluencies.
    Fix punctuation and capitalization.
    Do not add information.
    Do not rewrite sentences.
    Return only the cleaned text.
    """

    private static let finalIntentInstructions = """
    You rewrite dictated transcript text into the speaker's final intended wording.
    Preserve meaning, facts, and language.
    Remove filler words, false starts, abandoned fragments, and immediate self-corrections when they are clearly replaced by later words.
    When the speaker corrects themselves, keep only the final corrected wording.
    Keep apologies, negations, and corrections only when they are part of the intended meaning.
    Fix punctuation and capitalization.
    Do not add information or new claims.
    Return only the cleaned text.
    """

    private let logger = Logger(subsystem: "Vox", category: "ApplePostProcessor")
    private let deterministicFallback = DeterministicPostProcessor()
    private let minimumResponseTimeout: TimeInterval
    private let maximumResponseTimeout: TimeInterval

    /// Whether Apple Intelligence is available on this device.
    var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            return SystemLanguageModel.default.isAvailable
        }
        #endif
        return false
    }

    init(
        responseTimeout: TimeInterval = 4,
        maximumResponseTimeout: TimeInterval = 8
    ) {
        self.minimumResponseTimeout = responseTimeout
        self.maximumResponseTimeout = max(responseTimeout, maximumResponseTimeout)
    }

    func process(
        raw: String,
        backend: PostProcessingBackend,
        context: PostProcessingContext
    ) async -> PostProcessingResult {
        guard isAvailable else {
            logger.info("Apple Intelligence not available, falling back to deterministic")
            let fallback = await deterministicFallback.process(raw: raw, backend: backend, context: context)
            return PostProcessingResult(
                text: fallback.text,
                selectedBackend: backend,
                effectiveBackend: .deterministic,
                warning: "Apple Intelligence not available on this device"
            )
        }

        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            return await processWithFoundationModels(raw: raw, backend: backend, context: context)
        }
        #endif

        // Should not reach here if isAvailable returned true, but safety net.
        let fallback = await deterministicFallback.process(raw: raw, backend: backend, context: context)
        return PostProcessingResult(
            text: fallback.text,
            selectedBackend: backend,
            effectiveBackend: .deterministic,
            warning: "Apple Intelligence not available"
        )
    }

    // MARK: - Foundation Models Implementation

    #if canImport(FoundationModels)
    func prepare(
        backend: PostProcessingBackend,
        context: PostProcessingContext
    ) async {
        _ = backend
        guard isAvailable else { return }
        if #available(macOS 26.0, *) {
            guard let locale = supportedLocale(for: context.locale) else { return }

            let session = makeSession()
            if locale.identifier != context.locale.identifier {
                logger.info(
                    "Apple Intelligence prepare locale fallback \(context.locale.identifier, privacy: .public) -> \(locale.identifier, privacy: .public)"
                )
            }
            session.prewarm()
        }
    }

    @available(macOS 26.0, *)
    private func processWithFoundationModels(
        raw: String,
        backend: PostProcessingBackend,
        context: PostProcessingContext
    ) async -> PostProcessingResult {
        guard let supportedLocale = supportedLocale(for: context.locale) else {
            logger.info("Apple Intelligence does not support locale \(context.locale.identifier, privacy: .public)")
            let fallback = await deterministicFallback.process(raw: raw, backend: backend, context: context)
            return PostProcessingResult(
                text: fallback.text,
                selectedBackend: backend,
                effectiveBackend: .deterministic,
                warning: "Apple Intelligence does not support \(context.locale.identifier)"
            )
        }

        do {
            if supportedLocale.identifier != context.locale.identifier {
                logger.info(
                    "Apple Intelligence locale fallback \(context.locale.identifier, privacy: .public) -> \(supportedLocale.identifier, privacy: .public)"
                )
            }

            let prompt = """
            Locale: \(supportedLocale.identifier)
            Transcript:
            \(raw)
            """

            let timeoutBudget = timeoutBudget(for: raw)
            logger.info(
                "Apple Intelligence request words=\(self.wordCount(for: raw), privacy: .public) timeout=\(timeoutBudget, privacy: .public)s"
            )

            let cleaned = try await respondWithTimeout(
                prompt: prompt,
                transcript: raw,
                instructions: instructions(for: context),
                timeoutBudget: timeoutBudget
            )
                .trimmingCharacters(in: .whitespacesAndNewlines)

            guard !cleaned.isEmpty else {
                logger.warning("Apple Intelligence returned empty output")
                let fallback = await deterministicFallback.process(raw: raw, backend: backend, context: context)
                return PostProcessingResult(
                    text: fallback.text,
                    selectedBackend: backend,
                    effectiveBackend: .deterministic,
                    warning: "Apple Intelligence returned empty output"
                )
            }

            return PostProcessingResult(
                text: cleaned,
                selectedBackend: backend,
                effectiveBackend: .apple,
                warning: nil
            )
        } catch {
            logger.error("Apple Intelligence error: \(error.localizedDescription, privacy: .public)")
            let fallback = await deterministicFallback.process(raw: raw, backend: backend, context: context)
            return PostProcessingResult(
                text: fallback.text,
                selectedBackend: backend,
                effectiveBackend: .deterministic,
                warning: "Apple Intelligence error: \(error.localizedDescription)"
            )
        }
    }

    @available(macOS 26.0, *)
    private func respondWithTimeout(
        prompt: String,
        transcript: String,
        instructions: String,
        timeoutBudget: TimeInterval
    ) async throws -> String {
        let options = generationOptions(for: transcript)

        let stream = AsyncThrowingStream<String, Error> { continuation in
            let responseTask = Task.detached(priority: .userInitiated) { [options, prompt, instructions] in
                do {
                    let session = LanguageModelSession(instructions: instructions)
                    let response = try await session.respond(to: prompt, options: options)
                    continuation.yield(response.content)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            let timeoutTask = Task.detached(priority: .userInitiated) { [timeoutBudget] in
                try? await Task.sleep(for: .seconds(timeoutBudget))
                continuation.finish(throwing: ApplePostProcessingError.timedOut)
            }

            continuation.onTermination = { _ in
                responseTask.cancel()
                timeoutTask.cancel()
            }
        }

        for try await value in stream {
            return value
        }

        throw ApplePostProcessingError.timedOut
    }

    @available(macOS 26.0, *)
    private func makeSession() -> LanguageModelSession {
        LanguageModelSession(instructions: Self.finalIntentInstructions)
    }

    @available(macOS 26.0, *)
    private func generationOptions(for transcript: String) -> GenerationOptions {
        GenerationOptions(
            sampling: .greedy,
            maximumResponseTokens: maxResponseTokens(for: transcript)
        )
    }

    private func maxResponseTokens(for transcript: String) -> Int {
        let words = wordCount(for: transcript)
        return min(64, max(24, words * 3))
    }

    private func instructions(for context: PostProcessingContext) -> String {
        context.conservativeMode ? Self.conservativeInstructions : Self.finalIntentInstructions
    }

    private func timeoutBudget(for transcript: String) -> TimeInterval {
        let words = wordCount(for: transcript)
        let extraSeconds = max(0, Double(words - 20)) / 25.0
        return min(maximumResponseTimeout, minimumResponseTimeout + extraSeconds)
    }

    private func wordCount(for text: String) -> Int {
        text.split { $0.isWhitespace || $0.isNewline }.count
    }

    private func supportedLocale(for requestedLocale: Locale) -> Locale? {
        ApplePostProcessingLocaleResolver.resolve(
            requested: requestedLocale,
            preferredLanguageIdentifiers: Locale.preferredLanguages,
            supports: supports
        )
    }

    private func supports(_ locale: Locale) -> Bool {
        if #available(macOS 26.0, *) {
            return SystemLanguageModel.default.supportsLocale(locale)
        }

        return false
    }
    #endif
}
