import Foundation
import Testing
@testable import Vox

@MainActor
struct DictationCoordinatorTests {
    @Test
    func shortHoldDoesNotPasteOutput() async throws {
        let hotkey = MockHotkeyMonitor()
        let recorder = MockRecorder()
        let asr = MockAsrEngine(result: "hello world")
        let processor = MockPostProcessor(result: "Hello world")
        let injector = MockTextInjector()
        let sounds = MockSoundPlayer()

        let coordinator = DictationCoordinator(
            hotkeyMonitor: hotkey,
            recorder: recorder,
            asrEngine: asr,
            postProcessor: processor,
            textInjector: injector,
            soundEffectsPlayer: sounds,
            minimumHoldDurationForProcessing: 1.0
        )

        coordinator.start()
        hotkey.simulateDown()
        hotkey.simulateUp()

        try await Task.sleep(for: .milliseconds(120))

        #expect(coordinator.state == .idle)
        #expect(injector.pastedTexts.isEmpty)
    }

    @Test
    func successfulPipelinePastesProcessedText() async throws {
        let hotkey = MockHotkeyMonitor()
        let recorder = MockRecorder()
        let asr = MockAsrEngine(result: "raw transcript")
        let processor = MockPostProcessor(result: "Processed transcript")
        let injector = MockTextInjector()
        let sounds = MockSoundPlayer()

        let coordinator = DictationCoordinator(
            hotkeyMonitor: hotkey,
            recorder: recorder,
            asrEngine: asr,
            postProcessor: processor,
            textInjector: injector,
            soundEffectsPlayer: sounds,
            minimumHoldDurationForProcessing: 0
        )

        coordinator.start()
        hotkey.simulateDown()
        try await Task.sleep(for: .milliseconds(20))
        hotkey.simulateUp()

        try await Task.sleep(for: .milliseconds(220))

        #expect(coordinator.state == .idle)
        #expect(injector.pastedTexts == ["Processed transcript"])
        #expect(coordinator.lastProcessedText == "Processed transcript")
        #expect(coordinator.lastCompletedSession?.status == .success)
        #expect(coordinator.lastCompletedSession?.processedText == "Processed transcript")
    }

    @Test
    func selectedBackendIsPassedThroughAndLastResultIsStored() async throws {
        let hotkey = MockHotkeyMonitor()
        let recorder = MockRecorder()
        let asr = MockAsrEngine(result: "raw transcript")
        let processor = MockPostProcessor(
            result: "Processed transcript",
            effectiveBackend: .apple
        )
        let injector = MockTextInjector()
        let sounds = MockSoundPlayer()

        let coordinator = DictationCoordinator(
            hotkeyMonitor: hotkey,
            recorder: recorder,
            asrEngine: asr,
            postProcessor: processor,
            textInjector: injector,
            soundEffectsPlayer: sounds,
            minimumHoldDurationForProcessing: 0
        )
        coordinator.selectedBackend = .apple

        coordinator.start()
        hotkey.simulateDown()
        try await Task.sleep(for: .milliseconds(20))
        hotkey.simulateUp()

        try await Task.sleep(for: .milliseconds(220))

        #expect(processor.lastBackend == .apple)
        #expect(coordinator.lastPostProcessingResult?.selectedBackend == .apple)
        #expect(coordinator.lastPostProcessingResult?.effectiveBackend == .apple)
        #expect(coordinator.lastCompletedSession?.effectiveBackend == .apple)
    }

    @Test
    func pipelineFailurePublishesFailedSession() async throws {
        let hotkey = MockHotkeyMonitor()
        let recorder = MockRecorder()
        let asr = ThrowingMockAsrEngine()
        let processor = MockPostProcessor(result: "Processed transcript")
        let injector = MockTextInjector()
        let sounds = MockSoundPlayer()

        let coordinator = DictationCoordinator(
            hotkeyMonitor: hotkey,
            recorder: recorder,
            asrEngine: asr,
            postProcessor: processor,
            textInjector: injector,
            soundEffectsPlayer: sounds,
            minimumHoldDurationForProcessing: 0
        )

        coordinator.start()
        hotkey.simulateDown()
        try await Task.sleep(for: .milliseconds(20))
        hotkey.simulateUp()

        try await Task.sleep(for: .milliseconds(220))

        #expect(coordinator.lastCompletedSession?.status == .failed)
        #expect(coordinator.lastCompletedSession?.error == "ASR failure")
    }

    @Test
    func cancelPublishesCancelledSession() async throws {
        let hotkey = MockHotkeyMonitor()
        let recorder = MockRecorder()
        let asr = SlowMockAsrEngine()
        let processor = MockPostProcessor(result: "Processed transcript")
        let injector = MockTextInjector()
        let sounds = MockSoundPlayer()

        let coordinator = DictationCoordinator(
            hotkeyMonitor: hotkey,
            recorder: recorder,
            asrEngine: asr,
            postProcessor: processor,
            textInjector: injector,
            soundEffectsPlayer: sounds,
            minimumHoldDurationForProcessing: 0
        )

        coordinator.start()
        hotkey.simulateDown()
        try await Task.sleep(for: .milliseconds(20))
        hotkey.simulateUp()
        try await Task.sleep(for: .milliseconds(40))
        hotkey.onCancel?()

        try await Task.sleep(for: .milliseconds(220))

        #expect(coordinator.lastCompletedSession?.status == .cancelled)
    }
}

final class MockHotkeyMonitor: HotkeyMonitor {
    var onHotkeyDown: (() -> Void)?
    var onHotkeyUp: (() -> Void)?
    var onCancel: (() -> Void)?

    private(set) var isRunning = false

    func start() throws {
        isRunning = true
    }

    func stop() {
        isRunning = false
    }

    func simulateDown() {
        onHotkeyDown?()
    }

    func simulateUp() {
        onHotkeyUp?()
    }
}

final class MockRecorder: Recorder {
    private let fileURL: URL

    init() {
        let path = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("m4a")
        try? Data([1, 2, 3]).write(to: path)
        fileURL = path
    }

    func start(microphoneID: String?) {
        _ = microphoneID
    }

    func stop() async throws -> URL {
        fileURL
    }
}

final class MockAsrEngine: AsrEngine {
    private let result: String

    init(result: String) {
        self.result = result
    }

    func transcribe(audioURL: URL) async throws -> String {
        _ = audioURL
        return result
    }
}

final class ThrowingMockAsrEngine: AsrEngine {
    func transcribe(audioURL: URL) async throws -> String {
        _ = audioURL
        throw NSError(domain: "DictationCoordinatorTests", code: 1, userInfo: [
            NSLocalizedDescriptionKey: "ASR failure"
        ])
    }
}

final class SlowMockAsrEngine: AsrEngine {
    func transcribe(audioURL: URL) async throws -> String {
        _ = audioURL
        try await Task.sleep(for: .milliseconds(500))
        return "slow transcript"
    }
}

/// Mock post-processor that returns a fixed result with deterministic backend.
final class MockPostProcessor: PostProcessor {
    private let result: String
    private let effectiveBackend: PostProcessingBackend
    private(set) var lastBackend: PostProcessingBackend?

    init(result: String, effectiveBackend: PostProcessingBackend = .deterministic) {
        self.result = result
        self.effectiveBackend = effectiveBackend
    }

    func process(
        raw: String,
        backend: PostProcessingBackend,
        context: PostProcessingContext
    ) async -> PostProcessingResult {
        _ = raw
        lastBackend = backend
        return PostProcessingResult(
            text: result,
            selectedBackend: backend,
            effectiveBackend: effectiveBackend,
            warning: nil
        )
    }
}

@MainActor
final class MockTextInjector: TextInjector {
    private(set) var pastedTexts: [String] = []

    func paste(text: String) async throws {
        pastedTexts.append(text)
    }
}

final class MockSoundPlayer: SoundPlaying {
    private(set) var cues: [SoundCue] = []

    func play(_ cue: SoundCue) {
        cues.append(cue)
    }
}
