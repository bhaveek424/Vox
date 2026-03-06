import Foundation
import Testing
@testable import Vox

@MainActor
struct CompositePostProcessorTests {
    private let defaultContext = PostProcessingContext(
        locale: Locale(identifier: "en_US"),
        conservativeMode: true
    )

    @Test
    func deterministicBackendUsesRuleBasedProcessor() async {
        let composite = CompositePostProcessor()
        let result = await composite.process(
            raw: "hello world",
            backend: .deterministic,
            context: defaultContext
        )

        #expect(result.effectiveBackend == .deterministic)
        #expect(result.selectedBackend == .deterministic)
        #expect(result.warning == nil)
        #expect(result.text == "Hello world")
    }

    @Test
    func appleBackendFallsToDeterministicWhenUnavailable() async {
        let composite = CompositePostProcessor()
        let result = await composite.process(
            raw: "hello world",
            backend: .apple,
            context: defaultContext
        )

        #expect(result.effectiveBackend == .deterministic)
        #expect(result.selectedBackend == .apple)
        #expect(result.warning != nil)
        #expect(result.text == "Hello world")
    }

    @Test
    func qwenBackendFallsToDeterministicWhenNotRegistered() async {
        let composite = CompositePostProcessor()
        let result = await composite.process(
            raw: "hello world",
            backend: .qwen,
            context: defaultContext
        )

        #expect(result.effectiveBackend == .deterministic)
        #expect(result.selectedBackend == .qwen)
        #expect(result.warning != nil)
        #expect(result.text == "Hello world")
    }

    @Test
    func registeredBackendIsUsed() async {
        let composite = CompositePostProcessor()
        let stubProcessor = StubPostProcessor(resultText: "AI cleaned text")
        composite.register(stubProcessor, for: .qwen)

        let result = await composite.process(
            raw: "hello world",
            backend: .qwen,
            context: defaultContext
        )

        #expect(result.effectiveBackend == .qwen)
        #expect(result.selectedBackend == .qwen)
        #expect(result.warning == nil)
        #expect(result.text == "AI cleaned text")
    }

    @Test
    func emptyOutputFromBackendFallsToDeterministic() async {
        let composite = CompositePostProcessor()
        let emptyProcessor = StubPostProcessor(resultText: "   ")
        composite.register(emptyProcessor, for: .qwen)

        let result = await composite.process(
            raw: "hello world",
            backend: .qwen,
            context: defaultContext
        )

        #expect(result.effectiveBackend == .deterministic)
        #expect(result.selectedBackend == .qwen)
        #expect(result.warning != nil)
        #expect(result.text == "Hello world")
    }
}

// MARK: - Helpers

/// Stub processor that returns a fixed result with the requested backend as effective.
private final class StubPostProcessor: PostProcessor {
    private let resultText: String

    init(resultText: String) {
        self.resultText = resultText
    }

    func process(
        raw: String,
        backend: PostProcessingBackend,
        context: PostProcessingContext
    ) async -> PostProcessingResult {
        PostProcessingResult(
            text: resultText,
            selectedBackend: backend,
            effectiveBackend: backend,
            warning: nil
        )
    }
}
